#!/bin/bash
# Every role of a simulation: what the test game prints is what was worked out by hand (games/roles/expected.txt). Systems
# that don't touch the same things run at the same time, so the lines are compared in sorted order.
cd "$(dirname "$0")/games/roles" || exit 1
kept=$(cygpath -m "$(mktemp -d)") # What it stores
trap 'rm -r "$kept"' EXIT
set -o pipefail
../../../.build/cheetah.exe rules . --frames 16 "${1:--O0}" --data-dir "$kept" | tr -d '\r' | LC_ALL=C sort | diff - expected.txt && echo "roles: $(wc -l < expected.txt) lines as expected"
