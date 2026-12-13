#!/usr/bin/env bash

export ROOT
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

log() {
    printf '[%s] %s\n' "$LOG_PREFIX" "$*" >&2
}

fail() {
    log "ERROR: $*"
    exit 1
}
