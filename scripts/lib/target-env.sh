#!/usr/bin/env bash

LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "$LIB_DIR/common.sh"

TARGET="${1:?Specify a target}"
KOX_ROOT="${KOX_ROOT:-$HOME/x-tools}"

export BUILD
BUILD="$(gcc -dumpmachine)"

export PREFIX="$ROOT/build/$TARGET/prefix"

case "$TARGET" in
linux)
    export CC=gcc
    export CXX=g++
    export AR=ar
    export RANLIB=ranlib
    export STRIP=strip
    ;;

kindlehf)
    TRIPLET="arm-kindlehf-linux-gnueabihf"

    export PATH="$KOX_ROOT/$TRIPLET/bin:$PATH"

    export CC="$TRIPLET-gcc"
    export CXX="$TRIPLET-g++"
    export AR="$TRIPLET-ar"
    export RANLIB="$TRIPLET-ranlib"
    export STRIP="$TRIPLET-strip"
    ;;

*)
    printf 'Unsupported target: %s\n' "$TARGET" >&2
    return 1
    ;;
esac

CC="$(command -v "$CC")"
CXX="$(command -v "$CXX")"
AR="$(command -v "$AR")"
RANLIB="$(command -v "$RANLIB")"
STRIP="$(command -v "$STRIP")"

export HOST
HOST="$("$CC" -dumpmachine)"

export PATH="$ROOT/build/host-tools/bin:$PATH"

export CPPFLAGS="-I$PREFIX/include"
export LDFLAGS="-L$PREFIX/lib"

export PKG_CONFIG_PATH=""

if [[ "$TARGET" == "kindlehf" ]]; then
    export CFLAGS="-O2 -march=armv7-a -mtune=cortex-a7 -mfpu=neon -mfloat-abi=hard -mthumb"
    export PKG_CONFIG_LIBDIR="$PREFIX/lib/pkgconfig:$PREFIX/share/pkgconfig"
else
    unset PKG_CONFIG_LIBDIR
    export PKG_CONFIG_PATH="$PREFIX/lib/pkgconfig:$PREFIX/share/pkgconfig"
fi

mkdir -p "$PREFIX"
