#!/usr/bin/env bash

set -euo pipefail

PLATFORM="${1:?Usage: internal.sh <linux|kindlehf>}"

LOG_PREFIX="internal"
BUILD_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "$BUILD_SCRIPT_DIR/../common.sh"

SOURCES="$ROOT/build/sources"
WORK="$ROOT/build/$PLATFORM/work"
HOST_TOOLS="$ROOT/build/host-tools"
NSSHARED="$SOURCES/buildsystem"

JOBS="${JOBS:-$(nproc)}"

LIBRARIES=(
    libwapcaplet
    libparserutils
    libhubbub
    libdom
    libcss
    libnsgif
    libnsbmp
    libnsutils
    libnspsl
    libnslog
)

# --------------------------------------------------
# Utility functions
# --------------------------------------------------

prepare_source() {
    local name="$1"
    local destination="$2"

    [[ -d "$SOURCES/$name/.git" ]] ||
        fail "Missing source: $name. Run devsetup.sh first."

    rm -rf "$destination"
    mkdir -p "$destination"

    git -C "$SOURCES/$name" archive HEAD |
        tar -xf - -C "$destination"
}

# --------------------------------------------------
# Native build tools
# --------------------------------------------------

build_host_tools() (
    unset CC CXX AR RANLIB STRIP
    unset CFLAGS CXXFLAGS CPPFLAGS LDFLAGS
    unset PKG_CONFIG_PATH PKG_CONFIG_LIBDIR
    unset PKG_CONFIG_SYSROOT_DIR NS_ENV_CC

    source "$ROOT/scripts/lib/target-env.sh" linux

    export PREFIX="$HOST_TOOLS"
    export CPPFLAGS="-I$PREFIX/include"
    export LDFLAGS="-L$PREFIX/lib"

    export PKG_CONFIG_PATH=""
    export PKG_CONFIG_LIBDIR="$PREFIX/lib/pkgconfig:$PREFIX/share/pkgconfig"

    local source_dir="$HOST_TOOLS/work/nsgenbind"

    log "Building native nsgenbind"

    prepare_source nsgenbind "$source_dir"

    make -C "$source_dir" \
        -j"$JOBS" \
        BUILD="$BUILD" \
        HOST="$BUILD" \
        PREFIX="$PREFIX" \
        NSSHARED="$NSSHARED" \
        install

    [[ -x "$PREFIX/bin/nsgenbind" ]] ||
        fail "nsgenbind was not installed"

    rm -rf "$source_dir"
)

# --------------------------------------------------
# Target libraries
# --------------------------------------------------

build_library() {
    local name="$1"
    local source_dir="$WORK/$name"

    log "Building $name for $PLATFORM"

    prepare_source "$name" "$source_dir"

    make -C "$source_dir" \
        -j"$JOBS" \
        BUILD="$BUILD" \
        HOST="$HOST" \
        PREFIX="$PREFIX" \
        NSSHARED="$NSSHARED" \
        COMPONENT_TYPE=lib-static \
        install

    [[ -f "$PREFIX/lib/$name.a" ]] ||
        fail "$name was not installed"

    log "Successfully built $name"

    rm -rf "$source_dir"
}

# --------------------------------------------------
# Validate sources
# --------------------------------------------------

[[ -f "$NSSHARED/makefiles/Makefile.tools" ]] ||
    fail "Missing buildsystem. Run devsetup.sh first."

# --------------------------------------------------
# Build native tools
# --------------------------------------------------

build_host_tools

# --------------------------------------------------
# Configure target environment
# --------------------------------------------------

source "$ROOT/scripts/lib/target-env.sh" "$PLATFORM"

export PKG_CONFIG_PATH=""
export PKG_CONFIG_LIBDIR="$PREFIX/lib/pkgconfig:$PREFIX/share/pkgconfig"

mkdir -p "$WORK" "$PREFIX"

# --------------------------------------------------
# Build internal libraries
# --------------------------------------------------

for library in "${LIBRARIES[@]}"; do
    build_library "$library"
done

log "All internal dependencies built successfully"
