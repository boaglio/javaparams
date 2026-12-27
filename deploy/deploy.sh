#!/usr/bin/env bash
#
# Update javaparams. Run as root on the server, in its clone of this repository (after setup-server.sh, once):
# git pull, build with tests, restart the service. If the new version doesn't answer, the previous jar comes back.
#
#     deploy/deploy.sh             # pull, test, build, restart
#     deploy/deploy.sh --fast      # the same without the tests (less memory and time)
#     deploy/deploy.sh --no-pull   # build what is already here
#
# Everything happens on this machine: no ssh, no copy to another server.

set -euo pipefail

APP_HOME=/opt/javaparams
ENV_FILE=/etc/javaparams/javaparams.env

fail() { echo "ERROR: $*" >&2; exit 1; }

# healthy PORT: waits up to 2 minutes, the server is small
healthy() {
  local end=$((SECONDS + 120))
  while ((SECONDS < end)); do
    if curl -fs -o /dev/null --max-time 5 "http://127.0.0.1:$1/actuator/health"; then return 0; fi
    sleep 2
  done
  return 1
}

# In a function, so bash has read all of it before git pull changes this file
main() {
  local pull=yes build_args=() arg port jar=$APP_HOME/javaparams.jar
  for arg in "$@"; do
    case $arg in
      --fast) build_args+=(--fast) ;;
      --no-pull) pull=no ;;
      *) fail "unknown option $arg (use --fast or --no-pull)" ;;
    esac
  done

  [[ $EUID -eq 0 ]] || fail "please run as root, on the server"
  [[ -f $ENV_FILE && -d $APP_HOME ]] || fail "run deploy/setup-server.sh first"
  if grep -q '^GITHUB_CLIENT_.*=changeme' "$ENV_FILE"; then
    fail "set GITHUB_CLIENT_ID and GITHUB_CLIENT_SECRET in $ENV_FILE first"
  fi
  port=$(sed -n 's/^SERVER_PORT=//p' "$ENV_FILE")
  [[ -n $port ]] || fail "SERVER_PORT is missing in $ENV_FILE"
  command -v javac >/dev/null || fail "javac not found: install openjdk-25-jdk-headless"

  cd "$(dirname "${BASH_SOURCE[0]}")/.."
  if [[ $pull == yes ]]; then git pull --ff-only; fi

  # the running app is not touched until the build is ready
  MAVEN_OPTS="-Xmx256m" ./build.sh "${build_args[@]}"

  install -o root -g root -m 644 target/javaparams.jar "$jar.new"
  if [[ -f $jar ]]; then cp -p "$jar" "$jar.previous"; fi
  mv "$jar.new" "$jar"
  echo "==> Restarting"
  if systemctl restart javaparams && healthy "$port"; then
    echo "==> Deployed $(git log -1 --format='%h %s'): the app answers on port $port"
    return 0
  fi

  journalctl -u javaparams -n 30 --no-pager >&2 || true
  [[ -f $jar.previous ]] || fail "the app does not answer on port $port (first deploy: no previous version)"
  echo "==> No answer: going back to the previous version" >&2
  mv "$jar.previous" "$jar"
  if systemctl restart javaparams && healthy "$port"; then
    fail "the new version did not answer; the previous one is running again"
  fi
  fail "the new version did not answer, and the previous one does not either"
}

main "$@"
exit
