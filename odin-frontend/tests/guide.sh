#!/bin/bash
# The game in docs/guide.md, taken out of it: it has to build, and its tests to pass. And the docs' links and counts.
cd "$(dirname "$0")/.." || exit 1
python tests/docs.py || exit 1
to=.build/tests/guide
mkdir -p $to/sim $to/view $to/tests
echo '{"name": "guide", "title": "Guide"}' > $to/cheetah.json
part() { tr -d '\r' < docs/guide.md | awk -v start="\`\`\`odin $1" '$0 == start {on = 1; next} /^```/ {on = 0} on {print}'; }
part sim > $to/sim/game.odin; part view > $to/view/view.odin; part test > $to/tests/game_test.odin
"${CHEETAH:-.build/cheetah.exe}" check $to && "${CHEETAH:-.build/cheetah.exe}" test $to
