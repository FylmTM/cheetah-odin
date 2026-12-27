#!/bin/bash
# Cheetah's own packages through the bindings of `cheetah bind`: what the test game prints is what is known of them
# (games/packages/expected.txt), at both ends of the optimizer, and native code reads their components.
set -o pipefail
cheetah=$PWD/.build/cheetah.exe
cd "$(dirname "$0")/games/packages" || exit 1
for level in -O0 -O2; do
	"$cheetah" rules . --frames 200 $level | tr -d '\r' | LC_ALL=C sort | diff - expected.txt || { echo "FAILED at $level"; exit 1; }
done
"$cheetah" test . || exit 1
lines=$(wc -l < expected.txt)
# Games in Purr and the same in Odin: every number that both say, in sorted lines, as systems run at the same time. Cheetah's own
# test of its vehicles, for each of the things a car does there; someone who walks, jabs and falls out of step; scenes that
# take each other's place, and what else goes by the entity or the clock; and Cheetah's own test of a world in regions
sdk=${CHEETAH_SDK:-$(ls -d "$LOCALAPPDATA"/PurrNet/Cheetah/purr/0.52.0-???????????? | tail -1)}
same() { # game, frames, fewest lines, seeds... MORE: other arguments
	cd "../$1" || return 1
	local frames=$2 fewest=$3 game=$1; shift 3
	mkdir -p .build; rm -rf .build/original; cp -r original .build/original; [ ! -d sim/clips ] || cp -r sim/clips .build/original/
	for seed in "$@"; do
		"$(cygpath -m "$sdk")/bin/purr.exe" run .build/original --frames $frames --seed $seed $MORE 2>&1 | tr -d '\r' | grep '^[0-9]' | LC_ALL=C sort > .build/original.txt || { echo "FAILED: $game in Purr with seed $seed"; return 1; }
		"$cheetah" rules . --frames $frames --seed $seed $MORE 2>&1 | tr -d '\r' | LC_ALL=C sort > .build/ours-$seed.txt || { echo "FAILED: $game with seed $seed"; return 1; }
		[ "$(wc -l < .build/original.txt)" -ge $fewest ] && diff .build/original.txt .build/ours-$seed.txt || { echo "FAILED: $game with seed $seed"; return 1; }
	done
}
same cars 480 120 0 1 2 3 4 5 || exit 1
grep -q "stands true" .build/ours-4.txt || { echo "FAILED: no wheel stood on the floor"; exit 1; }
same animated 400 75 0 || exit 1
"$cheetah" test . > .build/test.txt 2>&1 || { cat .build/test.txt; exit 1; }
same scenes 110 29 0 || exit 1
grep -q "2 again false true" .build/ours-0.txt && grep -q "5 tick 6 tasks 3 burns 2" .build/ours-0.txt || { echo "FAILED: the scenes test lost what it's about"; exit 1; }
for regions in 1 2 4; do MORE="--shards $regions --shard-width 20" same shards 800 100 0 || exit 1; cp .build/ours-0.txt .build/regions-$regions.txt; done
cmp -s .build/regions-1.txt .build/regions-4.txt && { echo "FAILED: the world was never in regions"; exit 1; }
echo "packages: $lines lines as expected, the native tests pass, and the cars, animators, scenes and regions do what the originals do"
