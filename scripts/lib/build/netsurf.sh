#!/usr/bin/env bash

set -euo pipefail

PLATFORM="${1:?Usage: build.sh <linux|kindlehf>}"

LOG_PREFIX="netsurf"
BUILD_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "$BUILD_SCRIPT_DIR/../common.sh"
source "$ROOT/scripts/lib/target-env.sh" "$PLATFORM"

SOURCE="$ROOT/build/sources/netsurf"
WORK="$ROOT/build/$PLATFORM/work/netsurf"
DEST="$ROOT/dest/$PLATFORM"

FRONTEND=kobrowser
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

rsync -a --exclude=.git "$SOURCE/" "$WORK/"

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
    PKG_CONFIG="pkg-config --static"

# --------------------------------------------------
# Package executable and resources
# --------------------------------------------------

[[ -f "$WORK/nskobrowser" ]] ||
    fail "NetSurf executable was not generated"

log "Copying executable and resources"

install -m 755 "$WORK/nskobrowser" "$DEST/nskobrowser"

mkdir -p "$DEST/res"

cp -a "$WORK/frontends/kobrowser/res/." "$DEST/res/"

log "NetSurf built successfully"
log "Executable: $DEST/nskobrowser"
