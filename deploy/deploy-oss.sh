#!/usr/bin/env bash
# Build, park the build in OSS, then let the server pull it over the fast
# Alibaba-internal path. Use this when GitHub Actions cannot reach Shenzhen
# (US -> CN uploads stall at ~20 KB/s).
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-/Users/cc/Downloads/Godot.app/Contents/MacOS/Godot}"
SSH_KEY_FILE="${SSH_KEY:-$HOME/Downloads/secret/caelus2.pem}"
TARGET="${SITAWHILE_HOST:-root@47.115.57.172}"
CRED_DIR="${CRED_DIR:-$(dirname "$PROJECT_DIR")/credentials}"
SHA="$(git -C "$PROJECT_DIR" rev-parse --short HEAD)"

# OSS credentials: env wins, otherwise read the local credentials file
if [ -z "${OSS_ACCESS_KEY_ID:-}" ] && [ -f "$CRED_DIR/oss.env" ]; then
  set -a; . "$CRED_DIR/oss.env"; set +a
fi
: "${OSS_ACCESS_KEY_ID:?set OSS_ACCESS_KEY_ID or provide credentials/oss.env}"
: "${OSS_ACCESS_KEY_SECRET:?set OSS_ACCESS_KEY_SECRET or provide credentials/oss.env}"

echo "== build $SHA"
if [ "${SKIP_BUILD:-0}" != "1" ]; then
  "$GODOT" --headless --path "$PROJECT_DIR" --import >/dev/null 2>&1
  rm -rf "$PROJECT_DIR/build/web"
  mkdir -p "$PROJECT_DIR/build/web"
  "$GODOT" --headless --path "$PROJECT_DIR" --export-release "Web" "$PROJECT_DIR/build/web/index.html"
  gzip -9 -k -f "$PROJECT_DIR/build/web/index.wasm" "$PROJECT_DIR/build/web/index.pck"
fi

TAR="/tmp/sitawhile-$SHA.tar.gz"
COPYFILE_DISABLE=1 tar --no-xattrs -czf "$TAR" -C "$PROJECT_DIR/build/web" .
echo "== upload to oss://$OSS_BUCKET/sitawhile/$SHA.tar.gz ($(du -h "$TAR" | cut -f1))"
URL="$(python3 "$PROJECT_DIR/deploy/oss.py" upload "$TAR" "sitawhile/$SHA.tar.gz")"

echo "== server pulls from OSS"
ssh -i "$SSH_KEY_FILE" -o StrictHostKeyChecking=accept-new "$TARGET" "
  set -e
  mkdir -p /var/www/sitawhile/releases/$SHA
  curl -sSf -o /tmp/$SHA.tar.gz '$URL'
  tar -xzf /tmp/$SHA.tar.gz -C /var/www/sitawhile/releases/$SHA
  rm -f /tmp/$SHA.tar.gz
  ln -sfn /var/www/sitawhile/releases/$SHA /var/www/sitawhile/current
  echo live: $SHA"
