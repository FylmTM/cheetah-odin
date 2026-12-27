#!/bin/bash
# native.sh <game>: runs a test game's native/ as an ordinary program. What it prints goes to .build/native.txt.
cd "$(dirname "$0")/games/$1" && mkdir -p .build && ../../../.build/cheetah.exe native . || exit 1
CA=$(sed -n 's/^ATTRIBUTES :: "\(.*\)"$/\1/p' ../../../tool/cli/check.odin)
odin build native -collection:cheetah=../../../frontend/cheetah -custom-attribute:$CA -out:.build/native.exe -max-error-count:100 -integer-division-by-zero:zero "${@:2}" && ./.build/native.exe > .build/native.txt
