#!/usr/bin/env bash
#
# build-native.sh — compile javaparams to a GraalVM native image.
#
# Produces target/javaparams: a single standalone binary (no JVM required),
# with a tiny memory footprint and near-instant startup — ideal for a small,
# resource-constrained server.
#
# The native compile itself is CPU/RAM heavy (needs ~4 GB free and a C toolchain);
# run it on a build machine, then copy the resulting binary to the server.
#
# Usage:
#   ./build-native.sh                 # build with GraalVM CE (auto-installed)
#   GRAALVM_VERSION=24.0.2-graalce ./build-native.sh
#   ./build-native.sh -Ob             # extra args are passed through to native:compile
#
set -euo pipefail
cd "$(dirname "$0")"

export MAVEN_OPTS="-Xmx4g -Xms2g"

GRAALVM_VERSION="${GRAALVM_VERSION:-25-graalce}"

# ---- 1. Ensure a GraalVM native-image toolchain -----------------------------
if ! command -v native-image >/dev/null 2>&1; then
    echo "==> native-image not found; installing GraalVM '$GRAALVM_VERSION' via SDKMAN."
    SDKMAN_INIT="${SDKMAN_DIR:-$HOME/.sdkman}/bin/sdkman-init.sh"
    if [ -s "$SDKMAN_INIT" ]; then
        set +u; source "$SDKMAN_INIT"; set -u
        if ! sdk use java "$GRAALVM_VERSION" 2>/dev/null; then
            if ! sdk install java "$GRAALVM_VERSION"; then
                echo "ERROR: could not install GraalVM '$GRAALVM_VERSION'." >&2
                echo "       List the available builds with:  sdk list java | grep graalce" >&2
                echo "       then re-run:  GRAALVM_VERSION=<id> ./build-native.sh" >&2
                exit 1
            fi
            sdk use java "$GRAALVM_VERSION"
        fi
    else
        echo "ERROR: native-image is not on PATH and SDKMAN is not installed." >&2
        echo "       Install SDKMAN (https://sdkman.io) then: sdk install java $GRAALVM_VERSION" >&2
        echo "       or point JAVA_HOME at a GraalVM distribution and re-run." >&2
        exit 1
    fi
fi

# Older GraalVM distributions ship native-image as a separate component.
if ! command -v native-image >/dev/null 2>&1 && command -v gu >/dev/null 2>&1; then
    gu install native-image || true
fi

if ! command -v native-image >/dev/null 2>&1; then
    echo "ERROR: native-image is still unavailable after setup." >&2
    exit 1
fi

# ---- 2. Sanity-check the build host ----------------------------------------
echo "==> Toolchain:"
native-image --version | head -1 | sed 's/^/    /'
java -version 2>&1 | head -1 | sed 's/^/    /'

if ! command -v cc >/dev/null 2>&1 && ! command -v gcc >/dev/null 2>&1 && ! command -v clang >/dev/null 2>&1; then
    echo "WARNING: no C compiler found — native-image needs one." >&2
    echo "         Debian/Ubuntu: sudo apt-get install build-essential zlib1g-dev" >&2
    echo "         Fedora/RHEL:   sudo dnf install gcc glibc-devel zlib-devel libstdc++-static" >&2
fi

# ---- 3. Build --------------------------------------------------------------
# The GITHUB_CLIENT_ID/SECRET startup guard skips during AOT (spring.aot.processing),
# so no credentials are needed to build.
if [ -f .mvn/wrapper/maven-wrapper.properties ] && [ -x ./mvnw ]; then
    MVN="./mvnw"
else
    MVN="mvn"
fi

echo "==> Building native image (a few minutes; CPU/RAM intensive)..."
"$MVN" -Pnative -DskipTests clean native:compile "$@"

# ---- 4. Report -------------------------------------------------------------
BIN="target/javaparams"
if [ ! -x "$BIN" ]; then
    echo "ERROR: native build finished but $BIN was not produced." >&2
    exit 1
fi

echo
echo "==> Done."
ls -lh "$BIN" | awk '{print "    binary: " $9 "  (" $5 ")"}'
cat <<'EOF'

Deploy: copy target/javaparams to the server (it needs no JVM). Run it with the
required GitHub OAuth credentials, and cap the heap for a tiny box, e.g.:

    GITHUB_CLIENT_ID=xxxxx \
    GITHUB_CLIENT_SECRET=yyyyy \
    SPRING_PROFILES_ACTIVE=prod \
    JAVAPARAMS_DB=/opt/javaparams/data/javaparams-db.json \
    ./javaparams -Xmx48m

The binary is dynamically linked against the build host's glibc — build on the
same (or an older) Linux/libc as the server, or rebuild there.
EOF
