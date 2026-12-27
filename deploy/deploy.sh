#!/usr/bin/env bash
#
# Build the jar on this PC (with tests), copy it to the server and restart the service.
#
# Usage:
#     deploy/deploy.sh [host] [ssh-user]      # default: boaglio.com root
#     SSH_PORT=22 deploy/deploy.sh other-host # default port: 2288

set -euo pipefail

REMOTE="${2:-root}@${1:-boaglio.com}"
SSH_PORT="${SSH_PORT:-2288}"

cd "$(dirname "${BASH_SOURCE[0]}")/.."

./build.sh
JAR=target/javaparams.jar

echo "==> Uploading to $REMOTE (port $SSH_PORT)"
scp -P "$SSH_PORT" "$JAR" "$REMOTE:/opt/javaparams/javaparams.jar.new"
ssh -p "$SSH_PORT" "$REMOTE" 'bash -s' <<'REMOTE_CMDS'
set -euo pipefail
ENV_FILE=/etc/javaparams/javaparams.env
cd /opt/javaparams
if grep -q '^GITHUB_CLIENT_.*=changeme' "$ENV_FILE"; then
  echo "ERROR: set GITHUB_CLIENT_ID and GITHUB_CLIENT_SECRET in $ENV_FILE first" >&2
  exit 1
fi
PORT=$(sed -n 's/^SERVER_PORT=//p' "$ENV_FILE")
chown root:root javaparams.jar.new
chmod 644 javaparams.jar.new
mv javaparams.jar.new javaparams.jar
systemctl restart javaparams
for _ in $(seq 60); do
  if curl -fs -o /dev/null --max-time 5 "http://127.0.0.1:$PORT/actuator/health"; then
    echo "==> Deployed: the app answers on port $PORT"
    exit 0
  fi
  sleep 1
done
echo "ERROR: no answer on port $PORT after 1 minute" >&2
journalctl -u javaparams -n 30 --no-pager >&2
exit 1
REMOTE_CMDS
