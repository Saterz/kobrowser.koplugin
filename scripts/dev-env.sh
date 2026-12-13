#!/usr/bin/env bash

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

kb() (
    SOURCE="$ROOT/build/sources/netsurf"

    if ! cd "$SOURCE"; then
        echo "Run 'scripts/setup.sh'" >&2
        exit 1
    fi

    export QUILT_PATCHES="$ROOT/patches"
    export QUILT_SERIES="$ROOT/patches/series"

    export QUILT_DIFF_OPTS="--show-c-function -U5"
    export QUILT_PATCH_OPTS="--reject-format=unified"
    export QUILT_COLORS="diff_hdr=1;34;43:patch_fail=41"
    export QUILT_PAGER=""
    export QUILT_NO_DIFF_TIMESTAMPS=1
    export QUILT_PATCHES_PREFIX=1

    export QUILT_PUSH_ARGS="--color=auto --fuzz=0"
    export QUILT_POP_ARGS="-q"
    export QUILT_REFRESH_ARGS="--no-timestamps --diffstat --sort"
    export QUILT_DIFF_ARGS="--no-timestamps --color=auto"
    export QUILT_SERIES_ARGS="--color=auto -v"
    export QUILT_PATCHES_ARGS="--color=auto"
    export QUILT_DIFFSTAT_OPTS="-f0"

    quilt --quiltrc - "$@"
)
