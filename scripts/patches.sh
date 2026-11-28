#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_PREFIX="patches"
source "$ROOT/scripts/common.sh"
SOURCE="$ROOT/build/sources/netsurf"
PATCHES="$ROOT/patches/netsurf"
BRANCH=kobrowser
BASE="$(awk '$1 == "netsurf" {print $3}' "$ROOT/netsurf.lock")"

usage() {
    cat <<'HELP'
Usage: patches.sh COMMAND [ARG]
  apply [--replace]  Apply exported patches; preserve existing work
  export            Export downstream commits
  help              Show this help
HELP
}

g() {
    git -C "$SOURCE" "$@"
}

clean() {
    [[ -z "$(g status --porcelain)" ]] || fail 'NetSurf has uncommitted changes'
}

check_stack() {
    [[ "$(g branch --show-current)" == "$BRANCH" ]] || fail "Switch to $BRANCH first"
    g merge-base --is-ancestor "$BASE" HEAD || fail 'Branch is not based on netsurf.lock'
    [[ -z "$(g rev-list --merges "$BASE..HEAD")" ]] || fail 'Patch stack must be linear'
}

apply_patches() {
    local replace="${1:-}" backup
    [[ -z "$replace" || "$replace" == --replace ]] || fail 'Usage: apply [--replace]'
    clean
    shopt -s nullglob
    local -a files=("$PATCHES/"*.patch)
    if g show-ref --verify --quiet "refs/heads/$BRANCH"; then
        if [[ "$replace" != --replace ]]; then
            # Preserve existing development branches, even when clean.
            g switch "$BRANCH"
            check_stack
            log 'Existing patch branch preserved; use apply --replace to reconstruct from disk'
            return
        fi
        backup="$BRANCH-backup-$(date +%s)-$$"
        g branch "$backup" "$BRANCH"
        log "Saved previous patch branch as $backup"
    fi
    g switch -C "$BRANCH" "$BASE"
    if ((${#files[@]})); then
        # One am session makes --abort undo the whole series.
        g -c user.name='KOBrowser patch replay' -c user.email='patch-replay@kobrowser.invalid' am -- "${files[@]}"
    fi
    log 'Patch stack applied'
}

export_patches() (
    clean
    check_stack
    [[ -z "$(g log --format=%s "$BASE..HEAD" | grep -E '^(fixup!|squash!|amend!)' || true)" ]] || fail 'Run squash before exporting fixup commits'
    local temp patch
    temp="$(mktemp -d)"
    trap 'rm -rf "$temp"' EXIT
    g format-patch --no-signature --zero-commit --no-cover-letter --output-directory "$temp" "$BASE..HEAD"
    mkdir -p "$PATCHES"
    shopt -s nullglob
    # Only generated numbered files belong in this directory.
    local -a old=("$PATCHES/"*.patch)
    for patch in "${old[@]}"; do
        [[ "${patch##*/}" =~ ^[0-9]{4,}-.*\.patch$ ]] || fail "Unexpected patch: $patch"
    done
    for patch in "${old[@]}"; do rm -- "$patch"; done
    local -a generated=("$temp/"*.patch)
    for patch in "${generated[@]}"; do cp -- "$patch" "$PATCHES/"; done
    log "Exported ${#generated[@]} patches"
)

cmd="${1:-help}"

if (($#)); then
    shift
fi

if [[ "$cmd" == help || "$cmd" == --help ]]; then
    usage
    exit 0
fi

[[ "$BASE" =~ ^[0-9a-f]{40}$ ]] || fail 'Invalid NetSurf base in lockfile'

[[ -d "$SOURCE/.git" ]] || fail 'Run devsetup.sh first'

g cat-file -e "$BASE^{commit}" || fail 'Pinned revision missing; run devsetup.sh'

case "$cmd" in
apply)
    (($# <= 1)) || fail 'Too many arguments'
    apply_patches "$@"
    ;;
export) export_patches ;;
*)
    usage >&2
    exit 1
    ;;
esac
