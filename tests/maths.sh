#!/bin/bash
# Every function of Cheetah's math, natively and in a match: the bits of what they give have to be the same.
cd "$(dirname "$0")/games/maths" && bash ../../native.sh maths || exit 1
for level in -O0 -O2; do ../../../.build/cheetah.exe rules . --frames 2 $level > .build/match.txt && diff --strip-trailing-cr .build/native.txt .build/match.txt || { echo "FAILED at $level"; exit 1; }; done
sed 's/ = .*//' .build/match.txt | diff functions.txt - || { echo "FAILED: other functions than functions.txt says"; exit 1; } # A list of its own: what's in neither run is missed there
echo "maths: $(wc -l < .build/match.txt) functions give the same bits, 60 times each"
