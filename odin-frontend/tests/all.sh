#!/bin/bash
# Every test of the frontend and of the games, those at the same time that don't disturb each other. --long: the arena's rules
# for 10000 ticks without optimization too. The logs are in .build/logs.
cd "$(dirname "$0")/.." || exit 1
bash dev-build.sh || exit 1
mkdir -p .build/logs
export CHEETAH=$PWD/.build/cheetah.exe
names=()
run() { # name, command...: beside the others
	local name=$1; shift; names+=("$name")
	{ local since=$(date +%s); "$@" > ".build/logs/$name.txt" 2>&1; echo "$? $(( $(date +%s) - since ))" > ".build/logs/$name.code"; } &
}
rm -f .build/logs/*.code
# These two use one folder for both levels, so the second comes after the first
levels() { bash "tests/$1.sh" -O0 && bash "tests/$1.sh" -O2; }
run language levels language
run roles    levels roles
run maths    bash tests/maths.sh
run refused  bash tests/refused.sh
run loops    bash tests/loops.sh
run carry    bash tests/carry.sh
run kinds    "$CHEETAH" test tests/games/kinds
both() { "$CHEETAH" test "$1" && "$CHEETAH" test "$1" --release; }
run more     both tests/games/more
run packages bash tests/packages.sh
run guide    bash tests/guide.sh
run small    "$CHEETAH" rules tests/games/small --frames 60
run cli      bash tests/cli.sh
wait
run host     bash tests/host.sh
run arena    env TICKS=10000 bash tests/arena.sh
sdl3() { bash tests/sdl3.sh && bash tests/game.sh sdl3; }
wait
run dev      bash tests/dev.sh # It measures, so it's not beside the ones that take all of the machine
run raylib   bash tests/game.sh raylib
run sdl3     sdl3
run net      bash tests/net.sh
wait
if [ "$1" = --long ]; then run arena-O0 env TICKS=10000 LEVEL=-O0 bash tests/arena.sh; wait; fi
bad=0
for name in "${names[@]}"; do
	read -r code took < ".build/logs/$name.code"
	last=$(grep -v '^\s*$' ".build/logs/$name.txt" | tail -1)
	if [ "$code" = 0 ]; then printf 'ok      %-9s %3s s  %s\n' "$name" "$took" "$last"
	else bad=1; printf 'FAILED  %-9s %3s s  .build/logs/%s.txt\n' "$name" "$took" "$name"; grep -m5 "FAILED\|rror" ".build/logs/$name.txt"; fi
done
exit $bad
