#!/usr/bin/env bash
# What differs after a tick, once arena.sh has built both: tests/arena/show.sh <seed> <mode> <tick>
cd "$(dirname "$0")/../.." || exit 1
out=.build/arena; sdk=$(cygpath -m "${CHEETAH_SDK:-$(ls -d "$LOCALAPPDATA"/PurrNet/Cheetah/purr/0.54.0-???????????? | tail -1)}")
for b in original odin; do
    clang -std=c11 -O1 -w -D_CRT_SECURE_NO_WARNINGS -I"$sdk/include" -I$out/$b/gen -I$out/$b tests/arena/oracle.c -o $out/$b/show.exe
    SHOW=$3 $out/$b/show.exe "$(ls $out/$b/game-*.dll | sort -V | tail -1)" $3 $1 $2 0 $out/run/show | sort -V > $out/run/$b.show
done
diff $out/run/original.show $out/run/odin.show
