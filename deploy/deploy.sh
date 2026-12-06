#!/usr/bin/env bash
# Deploy a built web/ directory to the server.
# Usage: ./deploy.sh build/web <sha>
set -euo pipefail
SRC="${1:-build/web}"
SHA="${2:-$(date +%Y%m%d%H%M%S)}"
HOST="${SITAWHILE_HOST:-47.115.57.172}"
USER="${SITAWHILE_USER:-root}"
RELEASE="/var/www/sitawhile/releases/$SHA"

rsync -az --delete "$SRC/" "$USER@$HOST:$RELEASE/"
ssh "$USER@$HOST" "ln -sfn $RELEASE /var/www/sitawhile/current && nginx -t && systemctl reload nginx"
echo "deployed $SHA"
