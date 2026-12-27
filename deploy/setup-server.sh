#!/usr/bin/env bash
#
# One-time setup of javaparams on the boaglio.com server, next to the blog and the other apps.
# Run as root on the server, from a copy of this repository:
#
#     sudo bash deploy/setup-server.sh
#
# Safe to run again. It installs no packages: Apache, certbot, Maven and JDK 25 are already on that server.
# It only adds files of its own; the sites of the other apps are not changed.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_USER=javaparams
APP_HOME=/opt/javaparams
ENV_FILE=/etc/javaparams/javaparams.env
DOMAIN=javaparams.boaglio.com
SITES=/etc/apache2/sites-available

fail() { echo "ERROR: $*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || fail "please run as root (sudo)"
for c in java javac mvn git apachectl a2ensite certbot curl ss; do command -v "$c" >/dev/null || fail "$c not found"; done
java -version 2>&1 | grep -q '"25' || fail "Java 25 is needed: $(java -version 2>&1 | head -1)"

echo "==> 1/4  Service user and folders"
id -u "$APP_USER" >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin "$APP_USER"
install -d -o "$APP_USER" -g "$APP_USER" "$APP_HOME" "$APP_HOME/data"
install -d /etc/javaparams

echo "==> 2/4  Settings ($ENV_FILE)"
if [[ ! -f $ENV_FILE ]]; then
  install -o root -g root -m 600 "$SCRIPT_DIR/javaparams.env" "$ENV_FILE"
else
  echo "    kept the existing file"
fi
PORT=$(sed -n 's/^SERVER_PORT=//p' "$ENV_FILE")
grep -q "http://127.0.0.1:$PORT/" "$SCRIPT_DIR/apache/$DOMAIN-le-ssl.conf" \
  || fail "SERVER_PORT=$PORT is not the port in deploy/apache/$DOMAIN-le-ssl.conf"
if ! systemctl is-active --quiet javaparams && [[ -n $(ss -Hltn "sport = :$PORT") ]]; then
  fail "port $PORT is used by another program: change it in $ENV_FILE and in deploy/apache/$DOMAIN-le-ssl.conf"
fi

echo "==> 3/4  systemd service"
install -o root -g root -m 644 "$SCRIPT_DIR/javaparams.service" /etc/systemd/system/javaparams.service
systemctl daemon-reload
systemctl enable javaparams

echo "==> 4/4  Apache and certificate"
# enable_site FILE: installs one site and reloads Apache; if Apache says no, puts back what was there
enable_site() {
  local site=$SITES/$1 before=""
  if [[ -f $site ]]; then before=$(mktemp); cp -p "$site" "$before"; fi
  install -o root -g root -m 644 "$SCRIPT_DIR/apache/$1" "$site"
  a2ensite -q "${1%.conf}"
  if apachectl configtest; then
    systemctl reload apache2
    [[ -z $before ]] || rm -f "$before"
    return 0
  fi
  if [[ -n $before ]]; then mv "$before" "$site"; else a2dissite -q "${1%.conf}"; rm -f "$site"; fi
  fail "Apache rejected $1: undone, nothing reloaded"
}

a2enmod -q proxy proxy_http headers rewrite ssl
# port 80 first: certbot needs a site with this name to answer the challenge
enable_site "$DOMAIN.conf"
if [[ ! -f /etc/letsencrypt/live/$DOMAIN/fullchain.pem ]]; then
  certbot certonly --apache --non-interactive --cert-name "$DOMAIN" -d "$DOMAIN" \
    || fail "no certificate: fix the problem above and run this again"
fi
enable_site "$DOMAIN-le-ssl.conf"

cat <<EOF

Done. Next steps:
  1. GitHub OAuth App callback:  https://$DOMAIN/login/oauth2/code/github
  2. Its id and secret:          editor $ENV_FILE
  3. Here, on the server:        deploy/deploy.sh
EOF
