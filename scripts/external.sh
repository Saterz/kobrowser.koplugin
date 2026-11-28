#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLATFORM="${1:?Usage: external.sh <linux|kindlehf>}"

source "$ROOT/scripts/env.sh" "$PLATFORM"

DOWNLOADS="$ROOT/build/downloads"
WORK="$ROOT/build/$PLATFORM/work"
LOCKFILE="$ROOT/external.lock"
STAMP="$PREFIX/.external-build"

JOBS="${JOBS:-$(nproc)}"

mkdir -p "$DOWNLOADS" "$WORK" "$PREFIX"

# Prevent pkg-config from finding unpinned system libraries.
export PKG_CONFIG_PATH=""
export PKG_CONFIG_LIBDIR="$PREFIX/lib/pkgconfig:$PREFIX/share/pkgconfig"

# --------------------------------------------------
# Utility functions
# --------------------------------------------------

log() {
    printf '[external] %s\n' "$*" >&2
}

fail() {
    log "ERROR: $*"
    exit 1
}

verify_checksum() {
    local archive="$1"
    local checksum="$2"

    printf '%s  %s\n' "$checksum" "$archive" |
        sha256sum --check --status
}

download() {
    local name="$1"
    local url="$2"
    local checksum="$3"

    local archive="$DOWNLOADS/$checksum-${url##*/}"

    if [[ -f "$archive" ]]; then
        if verify_checksum "$archive" "$checksum"; then
            log "Using cached archive: $name"
            printf '%s\n' "$archive"
            return 0
        fi

        log "Removing invalid cached archive: $name"
        rm -f "$archive"
    fi

    log "Downloading $name"

    curl \
        --fail \
        --location \
        --retry 3 \
        --output "$archive.part" \
        "$url"

    if ! verify_checksum "$archive.part" "$checksum"; then
        rm -f "$archive.part"
        fail "Checksum mismatch for $name"
    fi

    mv "$archive.part" "$archive"

    printf '%s\n' "$archive"
}

build_cmake() {
    local -a cross_args=()

    if [[ "$PLATFORM" == "kindlehf" ]]; then
        cross_args=(
            -DCMAKE_SYSTEM_NAME=Linux
            -DCMAKE_SYSTEM_PROCESSOR=arm
            "-DCMAKE_FIND_ROOT_PATH=$PREFIX;$("$CC" -print-sysroot)"
            -DCMAKE_FIND_ROOT_PATH_MODE_PROGRAM=NEVER
            -DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=ONLY
            -DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=ONLY
            -DCMAKE_FIND_ROOT_PATH_MODE_PACKAGE=ONLY
        )
    fi

    cmake -S . -B _build \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX="$PREFIX" \
        -DCMAKE_INSTALL_LIBDIR=lib \
        -DCMAKE_PREFIX_PATH="$PREFIX" \
        -DCMAKE_C_COMPILER="$CC" \
        -DCMAKE_CXX_COMPILER="$CXX" \
        -DCMAKE_AR="$AR" \
        -DCMAKE_RANLIB="$RANLIB" \
        -DBUILD_SHARED_LIBS=OFF \
        "${cross_args[@]}" \
        "$@"

    cmake --build _build --parallel "$JOBS"
    cmake --install _build
}

# --------------------------------------------------
# Dependency-specific build functions
# --------------------------------------------------

build_zlib() {
    ./configure \
        --prefix="$PREFIX" \
        --static

    make -j"$JOBS"
    make install
}

build_openssl() {
    local openssl_target

    case "$PLATFORM" in
    linux)
        case "$HOST" in
        x86_64-*)
            openssl_target="linux-x86_64"
            ;;
        aarch64-*)
            openssl_target="linux-aarch64"
            ;;
        *)
            fail "Unsupported OpenSSL host: $HOST"
            ;;
        esac
        ;;
    kindlehf)
        openssl_target="linux-armv4"
        ;;
    *)
        fail "Unsupported platform: $PLATFORM"
        ;;
    esac

    ./Configure "$openssl_target" \
        --prefix="$PREFIX" \
        --libdir=lib \
        --openssldir=/etc/ssl \
        no-shared \
        no-tests \
        no-module

    make -j"$JOBS"
    make install_sw
}

build_libpng() {
    ./configure \
        --build="$BUILD" \
        --host="$HOST" \
        --prefix="$PREFIX" \
        --disable-shared \
        --enable-static

    make -j"$JOBS"
    make install
}

build_curl() {
    ./configure \
        --build="$BUILD" \
        --host="$HOST" \
        --prefix="$PREFIX" \
        --disable-shared \
        --enable-static \
        --with-openssl="$PREFIX" \
        --with-zlib="$PREFIX" \
        --without-libpsl \
        --without-libidn2 \
        --without-brotli \
        --without-zstd \
        --without-nghttp2 \
        --without-nghttp3 \
        --without-ngtcp2 \
        --without-libssh2 \
        --without-librtmp \
        --without-gssapi \
        --disable-ldap \
        --disable-ldaps \
        --disable-manual

    make -j"$JOBS"
    make install
}

build_expat() {
    build_cmake \
        -DEXPAT_SHARED_LIBS=OFF \
        -DEXPAT_BUILD_TOOLS=OFF \
        -DEXPAT_BUILD_EXAMPLES=OFF \
        -DEXPAT_BUILD_TESTS=OFF \
        -DEXPAT_BUILD_DOCS=OFF
}

build_libjpeg_turbo() {
    build_cmake \
        -DENABLE_SHARED=OFF \
        -DENABLE_STATIC=ON \
        -DWITH_TURBOJPEG=OFF \
        -DWITH_SIMD=ON
}

build_libwebp() {
    build_cmake \
        -DWEBP_BUILD_ANIM_UTILS=OFF \
        -DWEBP_BUILD_CWEBP=OFF \
        -DWEBP_BUILD_DWEBP=OFF \
        -DWEBP_BUILD_GIF2WEBP=OFF \
        -DWEBP_BUILD_IMG2WEBP=OFF \
        -DWEBP_BUILD_VWEBP=OFF \
        -DWEBP_BUILD_WEBPINFO=OFF \
        -DWEBP_BUILD_WEBPMUX=OFF \
        -DWEBP_BUILD_LIBWEBPMUX=OFF \
        -DWEBP_BUILD_EXTRAS=OFF \
        -DWEBP_BUILD_WEBP_JS=OFF
}

build_utf8proc() {
    build_cmake \
        -DUTF8PROC_INSTALL=ON \
        -DUTF8PROC_ENABLE_TESTING=OFF
}

build_freetype() {
    ./configure \
        --build="$BUILD" \
        --host="$HOST" \
        --prefix="$PREFIX" \
        --disable-shared \
        --enable-static \
        --with-zlib=yes \
        --with-png=yes \
        --with-bzip2=no \
        --with-brotli=no \
        --with-harfbuzz=no

    make -j"$JOBS"
    make install
}

# --------------------------------------------------
# Generic dependency builder
# --------------------------------------------------

build_dependency() {
    local name="$1"
    local url="$2"
    local checksum="$3"

    local archive
    local source_dir="$WORK/$name"

    archive="$(download "$name" "$url" "$checksum")"

    log "Extracting $name"

    rm -rf "$source_dir"
    mkdir -p "$source_dir"

    tar -xf "$archive" \
        -C "$source_dir" \
        --strip-components=1

    log "Building $name for $PLATFORM"

    (
        cd "$source_dir"

        case "$name" in
        zlib) build_zlib ;;
        openssl) build_openssl ;;
        libpng) build_libpng ;;
        curl) build_curl ;;
        expat) build_expat ;;
        libjpeg-turbo) build_libjpeg_turbo ;;
        libwebp) build_libwebp ;;
        utf8proc) build_utf8proc ;;
        freetype) build_freetype ;;
        *) fail "No build recipe for $name" ;;
        esac
    )

    log "Successfully built $name"

    rm -rf "$source_dir"
}

# --------------------------------------------------
# Read and validate the lockfile
# --------------------------------------------------

declare -A URLS
declare -A CHECKSUMS

while read -r name url checksum extra; do
    [[ -z "$name" || "$name" == \#* ]] && continue

    [[ "$name" =~ ^[a-zA-Z0-9_-]+$ ]] ||
        fail "Invalid dependency name: $name"

    [[ "$url" == https://* ]] ||
        fail "Invalid URL for $name"

    [[ "$checksum" =~ ^[a-fA-F0-9]{64}$ ]] ||
        fail "Invalid SHA-256 checksum for $name"

    [[ -z "$extra" ]] ||
        fail "Unexpected lockfile fields for $name"

    [[ -z "${URLS[$name]+x}" ]] ||
        fail "Duplicate dependency: $name"

    URLS["$name"]="$url"
    CHECKSUMS["$name"]="$checksum"

done <"$LOCKFILE"

ORDER=(
    zlib
    openssl
    libpng
    curl
    expat
    libjpeg-turbo
    libwebp
    utf8proc
    freetype
)

for name in "${ORDER[@]}"; do
    [[ -n "${URLS[$name]+x}" ]] ||
        fail "Missing dependency: $name"
done

[[ "${#URLS[@]}" -eq "${#ORDER[@]}" ]] ||
    fail "Some dependencies have no build recipe"

# --------------------------------------------------
# Dependency cache
# --------------------------------------------------

dependencies_installed() {
    local libraries=(
        libz.a
        libssl.a
        libcrypto.a
        libpng.a
        libcurl.a
        libexpat.a
        libjpeg.a
        libwebp.a
        libsharpyuv.a
        libutf8proc.a
        libfreetype.a
    )

    local library

    for library in "${libraries[@]}"; do
        [[ -f "$PREFIX/lib/$library" ]] || return 1
    done

    return 0
}

FINGERPRINT="$(
    {
        cat "$LOCKFILE"
        cat "${BASH_SOURCE[0]}"
        cat "$ROOT/scripts/env.sh"
        cat "$ROOT/toolchains.lock"

        printf '%s\n' \
            "$PLATFORM" \
            "$BUILD" \
            "$HOST" \
            "$PREFIX" \
            "$CC" \
            "$AR" \
            "$RANLIB" \
            "${CFLAGS:-}" \
            "${CPPFLAGS:-}" \
            "${LDFLAGS:-}"

        "$CC" --version

    } | sha256sum | cut -d ' ' -f 1
)"

if [[ -f "$STAMP" ]] &&
   [[ "$(cat "$STAMP")" == "$FINGERPRINT" ]] &&
   dependencies_installed; then

    log "External dependencies are already up to date"
    exit 0
fi

rm -f "$STAMP"

# --------------------------------------------------
# Build external dependencies
# --------------------------------------------------

for name in "${ORDER[@]}"; do
    build_dependency \
        "$name" \
        "${URLS[$name]}" \
        "${CHECKSUMS[$name]}"
done

printf '%s\n' "$FINGERPRINT" >"$STAMP"

log "All external dependencies built successfully"
