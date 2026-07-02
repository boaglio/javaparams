#!/usr/bin/env bash
#
# One-time server bootstrap for javaparams on a small Ubuntu/Debian Droplet.
# Run as root on the server, from the repo's deploy/ directory:
#
#     sudo bash setup-server.sh
#
# Idempotent: safe to re-run. Installs a swap file, a Temurin 25 JRE, nginx +
# certbot, a dedicated service user, and the systemd/nginx units. It does NOT
# fetch TLS certs or start the app — see the printed next steps.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_USER=javaparams
APP_HOME=/opt/javaparams
SWAP_FILE=/swapfile
SWAP_SIZE=1G
DOMAIN=javaparams.boaglio.com

if [[ $EUID -ne 0 ]]; then echo "Please run as root (sudo)." >&2; exit 1; fi

echo "==> 1/6  Swap file ($SWAP_SIZE) — essential on a 512 MB box"
if ! swapon --show | grep -q "$SWAP_FILE"; then
  if [[ ! -f "$SWAP_FILE" ]]; then
    fallocate -l "$SWAP_SIZE" "$SWAP_FILE" || dd if=/dev/zero of="$SWAP_FILE" bs=1M count=1024
    chmod 600 "$SWAP_FILE"
    mkswap "$SWAP_FILE"
  fi
  swapon "$SWAP_FILE"
  grep -q "$SWAP_FILE" /etc/fstab || echo "$SWAP_FILE none swap sw 0 0" >> /etc/fstab
fi
# Only lean on swap under real pressure.
sysctl -w vm.swappiness=20 >/dev/null
grep -q '^vm.swappiness' /etc/sysctl.conf || echo 'vm.swappiness=20' >> /etc/sysctl.conf

echo "==> 2/6  Packages: Temurin 25 JRE, nginx, certbot"
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y wget gnupg ca-certificates nginx certbot python3-certbot-nginx
# Adoptium (Temurin) apt repo for a headless JRE 25.
if ! command -v java >/dev/null || ! java -version 2>&1 | grep -q '"25'; then
  mkdir -p /etc/apt/keyrings
  wget -qO - https://packages.adoptium.net/artifactory/api/gpg/key/public \
    | gpg --dearmor -o /etc/apt/keyrings/adoptium.gpg
  echo "deb [signed-by=/etc/apt/keyrings/adoptium.gpg] https://packages.adoptium.net/artifactory/deb $(. /etc/os-release; echo "$VERSION_CODENAME") main" \
    > /etc/apt/sources.list.d/adoptium.list
  apt-get update -y
  apt-get install -y temurin-25-jre
fi

echo "==> 3/6  Service user and directories"
id -u "$APP_USER" >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin "$APP_USER"
mkdir -p "$APP_HOME/data" /etc/javaparams
chown -R "$APP_USER:$APP_USER" "$APP_HOME"

echo "==> 4/6  Environment file (/etc/javaparams/javaparams.env)"
if [[ ! -f /etc/javaparams/javaparams.env ]]; then
  cp "$SCRIPT_DIR/javaparams.env" /etc/javaparams/javaparams.env
  echo "    !! Edit /etc/javaparams/javaparams.env and set GITHUB_CLIENT_ID / GITHUB_CLIENT_SECRET"
else
  echo "    kept existing /etc/javaparams/javaparams.env"
fi
chmod 600 /etc/javaparams/javaparams.env
chown root:root /etc/javaparams/javaparams.env

echo "==> 5/6  systemd service"
cp "$SCRIPT_DIR/javaparams.service" /etc/systemd/system/javaparams.service
systemctl daemon-reload
systemctl enable javaparams >/dev/null

echo "==> 6/6  nginx site (HTTP; certbot adds HTTPS)"
cp "$SCRIPT_DIR/nginx-javaparams.conf" /etc/nginx/sites-available/javaparams
ln -sf /etc/nginx/sites-available/javaparams /etc/nginx/sites-enabled/javaparams
[[ -e /etc/nginx/sites-enabled/default ]] && rm -f /etc/nginx/sites-enabled/default
nginx -t && systemctl reload nginx

cat <<EOF

Done. Next steps:
  1. Point DNS: an A record  $DOMAIN  ->  this Droplet's public IP.
  2. Edit secrets:  sudo nano /etc/javaparams/javaparams.env   (GitHub OAuth creds)
  3. Deploy the jar from your dev machine:  ./deploy/deploy.sh <server-ip-or-host>
  4. Get TLS:  sudo certbot --nginx -d $DOMAIN --redirect -m boaglio@gmail.com --agree-tos
  5. Set the GitHub OAuth callback to:
        https://$DOMAIN/login/oauth2/code/github
EOF
