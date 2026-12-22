#!/usr/bin/env bash
# Build the web export locally and push it to the Aliyun server.
# GitHub Actions cannot upload to Shenzhen reliably (US -> CN is ~20 KB/s),
# so the Mac does the transfer: ~40 MB in a few seconds.
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-/Users/cc/Downloads/Godot.app/Contents/MacOS/Godot}"
SSH_KEY_FILE="${SSH_KEY:-$HOME/Downloads/secret/caelus2.pem}"
TARGET="${SITAWHILE_HOST:-root@47.115.57.172}"
SHA="$(git -C "$PROJECT_DIR" rev-parse --short HEAD)"

echo "== build $SHA"
"$GODOT" --headless --path "$PROJECT_DIR" --import >/dev/null 2>&1
rm -rf "$PROJECT_DIR/build/web"
mkdir -p "$PROJECT_DIR/build/web"
"$GODOT" --headless --path "$PROJECT_DIR" --export-release "Web" "$PROJECT_DIR/build/web/index.html"
# pre-compress the big files: nginx gzip_static then serves them with a
# Content-Length, which is what makes the loading progress bar work
gzip -9 -k -f "$PROJECT_DIR/build/web/index.wasm" "$PROJECT_DIR/build/web/index.pck"

echo "== upload"
ssh -i "$SSH_KEY_FILE" -o StrictHostKeyChecking=accept-new "$TARGET" "mkdir -p /var/www/sitawhile/releases/$SHA"
rsync -az --delete -e "ssh -i $SSH_KEY_FILE -o StrictHostKeyChecking=accept-new" \
  "$PROJECT_DIR/build/web/" "$TARGET:/var/www/sitawhile/releases/$SHA/"

echo "== switch"
ssh -i "$SSH_KEY_FILE" "$TARGET" \
  "ln -sfn /var/www/sitawhile/releases/$SHA /var/www/sitawhile/current && echo live: $SHA"
