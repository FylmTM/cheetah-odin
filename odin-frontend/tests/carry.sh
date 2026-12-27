#!/bin/bash
# What becomes of a view's state when its types change, in one program and between two libraries
cd "$(dirname "$0")/.." && mkdir -p .build/carry || exit 1
for n in old new; do odin build tests/carry/library_$n -build-mode:shared -out:.build/carry/$n.dll & done; wait %1 && wait %2 || exit 1
odin test tests/carry -collection:cheetah=cheetah -out:.build/carry-test.exe -define:CARRY_LIBRARIES="$(cygpath -m "$PWD")/.build/carry" -define:ODIN_TEST_THREADS=1 -define:ODIN_TEST_FANCY=false
