#!/bin/bash
# Builds the cheetah command from its sources. A copy that is running keeps its own file.
cd "$(dirname "$0")" && mkdir -p .build && odin build cli -out:.build/cheetah-new.exe -debug -vet -collection:cheetah=cheetah -ignore-unknown-attributes -resource:native/utf8.res "$@" || exit 1
[ -f .build/cheetah.exe ] && mv -f .build/cheetah.exe ".build/cheetah-old-$$.exe"
mv .build/cheetah-new.exe .build/cheetah.exe
rm -f .build/cheetah-old-*.exe 2>/dev/null
exit 0
