#!/bin/bash
# The same Odin natively and in a match: every line has to be the same.
cd "$(dirname "$0")/games/language" && bash ../../native.sh language &&
../../../.build/cheetah.exe rules . --frames 2 "${1:--O0}" > .build/match.txt && diff --strip-trailing-cr .build/native.txt .build/match.txt &&
# Both run the same list, so what's no longer in it is missed on both sides: how many of each part there are is written down
{ sed 's/\..*//' .build/match.txt | uniq -c | sed 's/^ *//' > .build/parts.txt; diff parts.txt .build/parts.txt || { echo "FAILED: other results than parts.txt says. Is that meant? cp .build/parts.txt parts.txt"; exit 1; }; } && echo "language: $(wc -l < .build/match.txt) results are the same"
