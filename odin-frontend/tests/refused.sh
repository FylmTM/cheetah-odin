#!/bin/bash
# What Odin takes and a simulation can't have: each line marked `//! text` has to be refused there with that text, and no other.
# `refused` by the frontend itself, and the others by Cheetah's compiler, whose places are those of the Odin all the same.
cd "$(dirname "$0")/.." || exit 1
failed=0
for game in refused rejected rejected_order; do
.build/cheetah.exe check tests/games/$game > .build/errors-$game.txt 2>&1
awk -v game=$game '
	FNR == 1 { file = FILENAME }
	FILENAME !~ /errors/ { at = index($0, "//! "); if (at) { want[substr(FILENAME, length("tests/games/" game "/") + 1) ":" FNR] = substr($0, at + 4) }; next }
	{ at = index($0, "tests/games/" game "/sim/"); if (at) $0 = substr($0, at + length("tests/games/" game "/")) }
	match($0, /^sim\/[a-z_]+\.odin\([0-9]+:[0-9]+\) Error: /) {
		place = substr($0, RSTART, RLENGTH); text = substr($0, RSTART + RLENGTH)
		split(place, p, /[(:]/); key = p[1] ":" p[2]
		found[key] = found[key] text "\n"
	}
	END {
		n = 0; bad = 0
		for (k in want) { n++; if (index(found[k], want[k]) == 0) { bad++; print k ": wanted `" want[k] "`, got: " (found[k] == "" ? "nothing" : found[k]) } }
		for (k in found) if (!(k in want)) { bad++; print k ": not wanted: " found[k] }
		if (bad) exit 1
		print game ": " n " mistakes are each refused where they are"
	}' tests/games/$game/sim/*.odin .build/errors-$game.txt || failed=1
done
exit $failed
