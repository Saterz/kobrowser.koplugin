#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLATFORM="${1:?Usage: build.sh <linux|kindlehf>}"

LOG_PREFIX="netsurf"

source "$ROOT/scripts/common.sh"
source "$ROOT/scripts/env.sh" "$PLATFORM"

SOURCE="$ROOT/build/sources/netsurf"
WORK="$ROOT/build/$PLATFORM/work/netsurf"
DEST="$ROOT/dest/$PLATFORM"

FRONTEND=monkey
JOBS="${JOBS:-$(nproc)}"

# --------------------------------------------------
# Configure dependency discovery
# --------------------------------------------------

export PKG_CONFIG_PATH=""
export PKG_CONFIG_LIBDIR="$PREFIX/lib/pkgconfig:$PREFIX/share/pkgconfig"

export CFLAGS="${CFLAGS:-} $CPPFLAGS"

# --------------------------------------------------
# Validate dependencies
# --------------------------------------------------

[[ -d "$SOURCE/.git" ]] ||
    fail "NetSurf source not found. Run devsetup.sh first."

[[ -x "$ROOT/build/host-tools/bin/nsgenbind" ]] ||
    fail "nsgenbind not found. Run internal.sh first."

for library in libcss libdom libnsutils libcurl openssl; do
    pkg-config --exists "$library" ||
        fail "Missing dependency: $library"
done

# --------------------------------------------------
# Prepare source
# --------------------------------------------------

log "Preparing NetSurf source"

rm -rf "$WORK"
mkdir -p "$WORK" "$DEST"

git -C "$SOURCE" archive kobrowser |
    tar -xf - -C "$WORK"

# --------------------------------------------------
# Build NetSurf
# --------------------------------------------------

log "Building NetSurf for $PLATFORM"

make -C "$WORK" \
    -j"$JOBS" \
    TARGET="$FRONTEND" \
    CC="$CC" \
    CXX="$CXX" \
    BUILD_CC=gcc \
    STRIP="$STRIP" \
    PREFIX="$PREFIX" \
    PKG_CONFIG="pkg-config --static" \
    NETSURF_USE_JPEGXL=NO \
    NETSURF_USE_NSSVG=NO \
    NETSURF_USE_ROSPRITE=NO \
    NETSURF_USE_HARU_PDF=NO \
    NETSURF_MONKEY_RESOURCES=./res/

# --------------------------------------------------
# Package executable and resources
# --------------------------------------------------

[[ -f "$WORK/nsmonkey" ]] ||
    fail "NetSurf executable was not generated"

log "Copying executable and resources"

install -m 755 "$WORK/nsmonkey" "$DEST/nsmonkey"

mkdir -p "$DEST/res"

cp -a "$WORK/frontends/monkey/res/." "$DEST/res/"

log "NetSurf built successfully"
log "Executable: $DEST/nsmonkey"
