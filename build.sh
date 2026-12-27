#!/bin/bash
# Builds the cheetah command from its sources, as cheetah.cmd does the first time. A copy that is running keeps its own file.
cd "$(dirname "$0")" && mkdir -p .build && read -r flags < tool/flags.txt || exit 1
case $(uname) in MINGW* | MSYS*) ;; *) flags=${flags% -resource:*} ;; esac # That's for Windows' programs
odin build tool/cli -out:.build/cheetah-new.exe -vet $flags "$@" || exit 1
[ -f .build/cheetah.exe ] && mv -f .build/cheetah.exe ".build/cheetah-old-$$.exe"
mv .build/cheetah-new.exe .build/cheetah.exe
rm -f .build/cheetah-old-*.exe 2>/dev/null
exit 0
