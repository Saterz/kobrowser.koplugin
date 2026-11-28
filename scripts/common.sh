#!/usr/bin/env bash

log() {
    printf '[%s] %s\n' "$LOG_PREFIX" "$*" >&2
}

fail() {
    log "ERROR: $*"
    exit 1
}
