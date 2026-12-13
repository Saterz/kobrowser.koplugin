#!/usr/bin/env bash

set -euo pipefail

PLATFORM="${1:?Usage: build.sh <linux|kindlehf>}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

bash "$SCRIPT_DIR/lib/build/third-party.sh" "$PLATFORM"
bash "$SCRIPT_DIR/lib/build/internal.sh" "$PLATFORM"
bash "$SCRIPT_DIR/lib/build/netsurf.sh" "$PLATFORM"
