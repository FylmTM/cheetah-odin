#!/bin/bash
# Loops that change what they go through (games/loops): each case by itself in a match, which gives what native Odin gives, or
# stops at the case's own line where the case says so.
cd "$(dirname "$0")/games/loops" && bash ../../native.sh loops &&
.build/native.exe $(grep -E '^(back|map)_[a-z_]+ :: proc' sim/loops.odin | grep -n . | grep -v "// stops" | cut -d: -f1) > .build/native.txt && ../../../.build/cheetah.exe build . > .build/build.txt 2>&1 || { cat .build/build.txt; exit 1; }
failed=0 n=0
while read -r line; do
	n=$((n + 1))
	echo "5 mouse $n 0" > .build/case.txt
	../../../.build/cheetah.exe rules . --frames 20 --script .build/case.txt > .build/said.txt 2>&1
	if [[ "$line" == *"// stops"* ]]; then
		grep -q "loops.odin:${line%%:*}: Debug.Assert.*\(#reverse\|over a map\)" .build/said.txt || { echo "FAILED: ${line%% ::*} didn't stop there"; head -5 .build/said.txt; failed=1; }
	else
		want=$(tr -d '\r' < .build/native.txt | grep "^$n = ")
		[ "$(tr -d '\r' < .build/said.txt | grep "^$n = ")" = "$want" ] || { echo "FAILED: ${line%% ::*}: natively $want"; head -5 .build/said.txt; failed=1; }
	fi
done < <(grep -nE '^(back|map)_[a-z_]+ :: proc' sim/loops.odin)
[ $failed = 0 ] && echo "loops: $n loops do the same, or stop where they would not"
exit $failed
