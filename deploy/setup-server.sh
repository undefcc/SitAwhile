#!/usr/bin/env bash
# One-time server setup for SitAwhile (Ubuntu).
# Usage: sudo bash setup-server.sh
set -euo pipefail

apt-get update -qq
apt-get install -y nginx certbot python3-certbot-nginx

mkdir -p /var/www/sitawhile/releases
ln -sfn /var/www/sitawhile/releases /var/www/sitawhile/current 2>/dev/null || true

cp "$(dirname "$0")/nginx-sitawhile.conf" /etc/nginx/sites-available/sitawhile
ln -sfn /etc/nginx/sites-available/sitawhile /etc/nginx/sites-enabled/sitawhile
rm -f /etc/nginx/sites-enabled/default

nginx -t
systemctl reload nginx
echo "nginx ready. Next: certbot --nginx -d play.caelus.cc -d cn.caelus.cc"
