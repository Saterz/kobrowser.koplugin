#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOCKFILE="$ROOT/netsurf.lock"

source "$ROOT/scripts/lib/common.sh"

while read -r name url revision extra || [[ -n "$name" ]]; do
    [[ -z "$name" || "$name" == \#* ]] && continue

    if [[ ! "$name" =~ ^[a-zA-Z0-9][a-zA-Z0-9._]*$ || "$url" != https://* || ! "$revision" =~ ^[0-9a-f]{40}$ || -n "$extra" ]]; then
        printf 'Invalid entry in %s for %s (expected name URL commit-SHA)\n' "$LOCKFILE" "$name" >&2
        exit 1
    fi

    source_dir="$ROOT/build/sources/$name"

    printf 'Retrieving %s into %s\n' "$name" "$source_dir"

    git init --quiet "$source_dir"
    git -C "$source_dir" fetch --depth=1 "$url" "$revision"

    [[ -z "$(git -C "$source_dir" status --porcelain)" ]] ||
        fail "Uncommitted changes in $name"

    git -C "$source_dir" checkout --detach "$revision"

    if [[ "$name" == "netsurf" ]]; then
        source "$ROOT/scripts/dev-env.sh"
        kb push -a
    fi
done <"$LOCKFILE"
