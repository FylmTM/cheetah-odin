#!/bin/bash
# `cheetah new` and `cheetah dev`: a game is made, runs with no window to be seen, and is changed while it runs.
# Says what each change took, from the file's save to the running game having it.
cd "$(dirname "$0")/.." || exit 1
F=$(pwd); C="$F/.build/cheetah.exe"; G="$F/.build/dev-test/game"; L="$F/.build/dev-test/log.txt"
rm -rf "$F/.build/dev-test"; mkdir -p "$F/.build/dev-test"
"$C" new "$G" || exit 1
cat > "$G/view/watch.odin" <<'O'
package view
import "core:fmt"
import "core:os"
import "core:time"
import "engine:app"
import "cheetah:match"
import game "game:sim"
Mood :: enum { Sad, Glad }
Kept :: struct { frames: int, seen: f32, me: ^Kept, name: string, letters: [4]u8, either: union { f32, ^int }, by: map[string]^int, mood: Mood }
WORD :: "one"
LOADED :: #load("loaded.txt", string)
NAME :: "join"
JOINED :: #load(NAME + "ed.txt", string) // No text here is the file's name
DEEP :: #load(DEEP_NAME, string) // That another file has
ended :: proc() { fmt.eprintln("WATCH the old view ends") }
watch :: proc(k: ^Kept, a: ^app.App) {
	for os.exists(#directory + "/stall") do time.sleep(10 * time.Millisecond)
	k.frames += 1
	if k.frames == 1 { k.me = k; k.letters = {'k', 'e', 'p', 't'}; k.name = string(k.letters[:]); k.either = &k.frames; k.by["frames"] = &k.frames; k.mood = .Glad }
	if k.me != k || raw_data(k.name) != &k.letters[0] || k.name != "kept" || k.either != &k.frames || k.by["frames"] != &k.frames || k.mood != .Glad do fmt.eprintln("WATCH LOST what pointed into the state")
	row: game.Player; for r in match.rows(a.m, game.Player) do row = r.component
	if a.reloaded do fmt.eprintfln("WATCH view %s frames=%v ticks=%v loaded=%s joined=%s deep=%s", WORD, k.frames > 1, match.tick(a.m) > 1, LOADED, JOINED, DEEP)
	if row.speed != k.seen { k.seen = row.speed; fmt.eprintfln("WATCH speed %v", row.speed) }
	if k.frames == 5 do fmt.eprintln("WATCH begun")
}
O
printf first > "$G/view/loaded.txt"; printf one > "$G/view/joined.txt"; mkdir -p "$G/view/data/en"; printf one > "$G/view/data/en/deep.txt"
printf 'package view\nDEEP_NAME :: "data/" + "en/" + "deep.txt"\n' > "$G/view/names.odin"
sed -i 's/State :: struct { /State :: struct { kept: Kept, /; s/^\(frame :: proc.*{\)$/\1\n\twatch(\&s.kept, a)/' "$G/view/view.odin"
sed -i 's/^stop :: proc.*{/&\n\tended();/' "$G/view/view.odin"
sed -i 's/^\(@(component) Player :: struct {\)/\1 speed: f32, /' "$G/sim/game.odin"
sed -i 's/^\(\tplayer.at = .*\)$/\1\n\tplayer.speed = SPEED/' "$G/sim/game.odin"
"$C" dev "$G" --hidden --mute 2>"$L" >"$L.out" & D=$!
trap 'kill $D 2>/dev/null' EXIT
failed=0
# expect <what the log has to say> <what this step is>
expect() {
	local began=$(date +%s%3N)
	for _ in $(seq ${3:-300}); do
		if tail -c +$((SEEN + 1)) "$L" | grep -q "$1"; then echo "$(( $(date +%s%3N) - began )) ms  $2"; SEEN=$(stat -c %s "$L"); return; fi
		sleep 0.01
	done
	echo "FAILED: $2: nothing says '$1'"; tail -c +$((SEEN + 1)) "$L" | head -20; failed=1; SEEN=$(stat -c %s "$L")
	[ "$2" = "the game begins" ] && exit 1 # Nothing after it can arrive
}
# A file can't be replaced while the compiler reads it: then again, a moment later
sed() { local n; for n in $(seq 100); do command sed "$@" 2>/dev/null && return; sleep 0.02; done; command sed "$@"; }
SEEN=0
expect "WATCH begun" "the game begins" 900
sed -i 's/^SPEED :: 6/SPEED :: 7/' "$G/sim/game.odin";              expect "WATCH speed 7" "a rule changes, and the match goes on"
# As in a debugger: no frame is drawn while several builds finish
newest() { ls "$G/.build/match" | command sed -n 's/^game-\([0-9]*\)\..*/\1/p' | sort -n | tail -1; }
touch "$G/view/stall"
for v in 71 72 73 74; do
	was=$(newest); sed -i "s/^SPEED :: 7[0-9]*/SPEED :: $v/" "$G/sim/game.odin"
	for _ in $(seq 300); do [ "$(newest)" != "$was" ] && break; sleep 0.05; done
done
rm "$G/view/stall";                                                 expect "WATCH speed 74" "a game that stood still for four builds takes the last"
sed -i 's/^SPEED :: 74/SPEED :: 7/' "$G/sim/game.odin";             expect "WATCH speed 7$" "and the next"
sed -i 's/WORD :: "one"/WORD :: "two"/' "$G/view/watch.odin";       expect "WATCH view two frames=true ticks=true" "the view changes, and keeps its state"
printf second > "$G/view/loaded.txt";                             expect "WATCH view two frames=true ticks=true loaded=second" "a file that the view has in it changes"
printf two > "$G/view/joined.txt";                                expect "WATCH view two frames=true ticks=true loaded=second joined=two" "and one whose name is put together"
printf two > "$G/view/data/en/deep.txt";                          expect "joined=two deep=two" "and one deeper, whose name another file has"
sed -i 's/{ frames: int/{ extra: [3]f32, frames: int/; s/{ Sad, Glad }/{ Glad, Calm, Sad }/; s/"two"/"three"/' "$G/view/watch.odin"
                                                                    expect "WATCH view three frames=true" "the view's state gets a field, and keeps the others"
sed -i 's/^SPEED :: 7/SPEED :: 7 +/' "$G/sim/game.odin";            expect "game.odin(.*Error" "a mistake in the rules is said"
[ -s "$G/.build/errors.txt" ] || { echo "FAILED: the window has no errors to show"; failed=1; }
echo '// Nothing changed' >> "$G/view/watch.odin";                 expect "game.odin(.*Error" "a save of the view doesn't hide it"
grep -q "game.odin(.*Error" "$G/.build/errors.txt" || { echo "FAILED: the window shows no mistake in the rules"; failed=1; }
sed -i 's/^SPEED :: 7 +/SPEED :: 8/' "$G/sim/game.odin";            expect "WATCH speed 8" "it's put right, and the game goes on"
[ -e "$G/.build/errors.txt" ] && { echo "FAILED: the window still shows errors"; failed=1; }
sed -i 's/"three"/nope/' "$G/view/watch.odin";                      expect "watch.odin(.*Error" "a mistake in the view is said"
sed -i 's/nope/"four"/' "$G/view/watch.odin";                       expect "WATCH view four frames=true" "it's put right, and the state is still there"
sed -i 's/^\(@(component) Player :: struct {\)/\1 stamina: f32, /' "$G/sim/game.odin"
                                                                    expect "WATCH view four" "a component gets a field"
sed -i 's/"four"/"five"/; s/k.frames += 1/k.frames += 1; if match.tick(a.m) > 1 do panic("fault")/' "$G/view/watch.odin"
                                                                    expect "the game stopped with" "a fault in the view ends the game"
sed -i 's/; if match.tick(a.m) > 1 do panic("fault")//' "$G/view/watch.odin"
                                                                    expect "WATCH begun" "it's put right, and the game begins again"
sed -i 's/k.frames += 1$/k.frames += 1; @(static) n: int; n += 1; if n == 30 { fmt.eprintln("WATCH stopping"); panic("fault") }/; s/"five"/"six"/' "$G/view/watch.odin"
                                                                    expect "WATCH stopping" "a view that stops after a while"
sed -i 's/^SPEED :: 8/SPEED :: 9/; s/$/ /' "$G/sim/game.odin"; sed -i 's/@(static) n.*$//; s/"six"/"seven"/' "$G/view/watch.odin"
                                                                    expect "WATCH speed 9" "it's put right while it stops, and goes on"
sed -i 's/by: map/told: any, by: map/; s/"seven"/"eight"/' "$G/view/watch.odin"
                                                                    expect "WATCH view eight frames=true" "the state gets an any, whose type only a number tells"
sed -i 's/"eight"/"nine"/' "$G/view/watch.odin";                    expect "WATCH begun" "so the next view begins anew"
tr '\n' ' ' < "$L" | grep -q "the view begins anew: its State.kept.told can't be carried over.*WATCH the old view ends.*WATCH begun" || { echo "FAILED: the old view didn't end, or nothing says why"; failed=1; }
grep -q "different sources\|WATCH LOST" "$L" && { echo "FAILED: a view met rules that it wasn't built with, or lost its state"; grep "different sources\|WATCH LOST" "$L" | sort | uniq -c | head -5; failed=1; }
[ $failed = 0 ] && echo "dev: every change arrived"
exit $failed
