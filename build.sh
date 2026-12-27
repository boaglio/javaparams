#!/usr/bin/env bash
#
# Build javaparams: run tests and produce target/javaparams.jar.
#
# Usage:
#     ./build.sh              # clean, test, package
#     ./build.sh --fast       # package, skip tests
#
# Uses the Maven wrapper when present, otherwise a system `mvn`. GitHub OAuth
# env vars are referenced by the tests; dummy values are injected if unset.

set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

# Tests wire up the OAuth2 client, so these must be present (dummies are fine).
export GITHUB_CLIENT_ID="${GITHUB_CLIENT_ID:-dummy}"
export GITHUB_CLIENT_SECRET="${GITHUB_CLIENT_SECRET:-dummy}"

# Keep the build's own heap modest (a caller's MAVEN_OPTS comes last, so it wins); unrelated to the app's runtime tuning.
export MAVEN_OPTS="-Xmx512m ${MAVEN_OPTS:-}"

if [[ -x ./mvnw ]] && [[ -f .mvn/wrapper/maven-wrapper.jar ]]; then
  MVN=./mvnw
else
  MVN="$(command -v mvn)" || { echo "No Maven wrapper and no 'mvn' on PATH." >&2; exit 1; }
fi

if [[ "${1:-}" == "--fast" ]]; then
  echo "==> Building jar (skipping tests)"
  "$MVN" -B -DskipTests clean package
else
  echo "==> Building jar (with tests)"
  "$MVN" -B clean package
fi

echo "==> Done: $(ls -1sh target/javaparams.jar)"
