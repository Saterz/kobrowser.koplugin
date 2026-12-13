#!/usr/bin/env bash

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
