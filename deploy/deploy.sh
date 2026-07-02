#!/usr/bin/env bash
#
# Build the jar locally and ship it to the Droplet, then restart the service.
# Building here (not on the 512 MB server) keeps the server lean.
#
# Usage:
#     ./deploy/deploy.sh <server-host-or-ip> [ssh-user]
#
# Example:
#     ./deploy/deploy.sh 203.0.113.10 root

set -euo pipefail

SERVER="${1:?Usage: deploy.sh <server-host-or-ip> [ssh-user]}"
SSH_USER="${2:-root}"
REMOTE="$SSH_USER@$SERVER"

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_DIR"

echo "==> Building jar locally"
if [[ -x ./mvnw ]] && [[ -f .mvn/wrapper/maven-wrapper.jar ]]; then MVN=./mvnw; else MVN=mvn; fi
$MVN -q -DskipTests clean package
JAR=target/javaparams.jar
[[ -f "$JAR" ]] || { echo "Build produced no $JAR" >&2; exit 1; }
echo "    built $(du -h "$JAR" | cut -f1) $JAR"

echo "==> Uploading to $REMOTE"
# Stage to a temp path, then move into place and restart (minimizes downtime
# and avoids a half-written jar).
scp "$JAR" "$REMOTE:/tmp/javaparams.jar.new"
ssh "$REMOTE" 'bash -s' <<'REMOTE_CMDS'
set -euo pipefail
install -o javaparams -g javaparams -m 644 /tmp/javaparams.jar.new /opt/javaparams/javaparams.jar
rm -f /tmp/javaparams.jar.new
systemctl restart javaparams
sleep 3
systemctl --no-pager --lines=0 status javaparams | head -5
REMOTE_CMDS

echo "==> Deployed. Health check:"
ssh "$REMOTE" 'curl -s -o /dev/null -w "app /actuator/health -> HTTP %{http_code}\n" http://127.0.0.1:8080/actuator/health || true'
