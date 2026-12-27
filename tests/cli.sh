#!/bin/bash
# The command itself: what the README promises a newcomer, names in other letters, and what it says of wrong arguments.
cd "$(dirname "$0")/.." || exit 1
cheetah=$PWD/.build/cheetah.exe; source tests/sdk.sh
rm -rf "$PWD/.build/cli-test"; mkdir -p .build/cli-test && cd .build/cli-test || exit 1
failed=0
fine() { echo "  fine  $1"; }
wrong() { echo "FAILED: $1"; failed=1; }
check() { if "${@:2}" > /dev/null 2>&1; then fine "$1"; else wrong "$1"; fi; }
says() { grep -qF -- "$2" "$1" || { cat "$1"; return 1; }; }
refused() { # what for, words it has to say, arguments
	said=said-$BASHPID.txt # Its own for each job: they run at the same time
	"$cheetah" "${@:3}" > $said 2>&1 && { wrong "$1: it went on"; return; }
	if grep -qF -- "$2" $said; then fine "$1"; else wrong "$1"; cat $said; fi
}
export PURR_HIDDEN=1

# The first lines of the README, in a folder and with a title of other letters
"$cheetah" new "Rīga 空" 'The "best" \ coins' > new.txt || wrong "new with a title"
check "a title as it was written" grep -qF '"title": "The \"best\" \\ coins"' "Rīga 空/cheetah.json"
check "its folder in quotes in what to do next" grep -qF 'cheetah dev "Rīga 空"' new.txt
check "a new game with letters of its own is fine" "$cheetah" check "Rīga 空"
refused "a flag that new doesn't have" "new doesn't take --unknown" new --unknown
check "nothing was made for it" test ! -e ./--unknown
"$cheetah" new plain > /dev/null || wrong "new"
sdks="$PWD/other sdks"; mkdir -p "$sdks/PurrNet/Cheetah/purr/$version-dev-772470feb6ce/include/purr"; echo $version-dev > "$sdks/PurrNet/Cheetah/purr/$version-dev-772470feb6ce/VERSION"; : > "$sdks/PurrNet/Cheetah/purr/$version-dev-772470feb6ce/include/purr/embed.h"
CHEETAH_SDK= LOCALAPPDATA=$(cygpath -w "$sdks") refused "a version of Cheetah in the making isn't taken for the one that's asked for" "Cheetah $version isn't installed here" check plain
"$cheetah" new painted > /dev/null; sed -i 's/"raylib"/"opengl"/' painted/cheetah.json
refused "...nor for a new game" '--graphics is "raylib" or "sdl3"' new other --graphics opengl
"$cheetah" new carded "With SDL3" --graphics sdl3 > /dev/null && grep -q '"title": "With SDL3", "graphics": "sdl3"' carded/cheetah.json && "$cheetah" check carded > carded.txt 2>&1 && fine "a new game with SDL3" || { cat carded.txt; wrong "a new game with SDL3"; }
# Its rules in a folder of another name, and an engine of its own under another name
"$cheetah" new own/game "Own" > /dev/null; mv own/game/sim own/game/simulation; cp -r ../../engine own/engine
grep -rl --include=*.odin '"engine:' own | xargs sed -i 's/"engine:/"mine:/'; grep -rl --include=*.odin '"game:sim"' own/game | xargs sed -i 's/"game:sim"/"game:simulation"/'
sed -i 's/^{/{"simulation_folder": "simulation", "engine_folder": "..\/engine", "engine_name": "mine", /' own/game/cheetah.json
{ "$cheetah" check own/game && "$cheetah" test own/game && "$cheetah" run own/game --hidden --steady --frames 30; } > own.txt 2>&1 && fine "folders of other names, and an engine of its own" || { cat own.txt; wrong "folders of other names, and an engine of its own"; }
sed 's/"mine"/"core"/' own/game/cheetah.json > own/taken.json; mkdir own/taken own/without; mv own/taken.json own/taken/cheetah.json; echo '{"engine_folder": "../game"}' > own/without/cheetah.json; echo '{"simulation_folder": "view"}' > own/cheetah.json
refused "an engine with a name that's taken" '"engine_name" is what' check own/taken
refused "an engine that isn't there" '"engine_folder" has no engine' check own/without
refused "rules in the view's folder" '"simulation_folder" is the name' check own
refused "a graphics library that there isn't" '"graphics" is "raylib" or "sdl3", and not "opengl"' check painted

(
	failed=0
	# Two players' own recordings of one match, under names that Cheetah's runner can't write
	"$cheetah" rules "Rīga 空" --players 2 --latency 100 --loss 5 --frames 900 --record-match "again ī.rec" > rec.txt 2>&1 || { cat rec.txt; wrong "a match of two that's recorded"; }
	check "recordings under the names asked for" test -s "again ī-1.rec" -a -s "again ī-2.rec" -a ! -e "again i-1.rec"
	"$cheetah" replay "Rīga 空" "again ī-1.rec" "again ī-2.rec" > replay.txt 2>&1 && says replay.txt "THE SAME MATCH" && fine "both were in one match" || { cat replay.txt; wrong "both were in one match"; }
	"$cheetah" rules "Rīga 空" --seed 5 --frames 60 --record-match other.rec > /dev/null 2>&1
	refused "another match isn't the same" "ANOTHER MATCH" replay "Rīga 空" "again ī-1.rec" other.rec
	echo "0 press d" > "wīth.txt"
	"$cheetah" profile "Rīga 空" --frames 200 --json "mēasured.json" > profile.txt 2>&1 && says profile.txt "ms each" && test -s "mēasured.json" && fine "a profile with such a name" || { cat profile.txt; wrong "a profile with such a name"; }
	# What goes to one name goes to no other: made-1 and made-11
	printf unrelated > "sīde1.rec"
	"$cheetah" profile "Rīga 空" --record-match "sīde.rec" --frames 100 --seed 5 --latency 0 --loss 0 --json side.json > side.txt 2>&1 || { cat side.txt; wrong "a profile that's recorded"; }
	check "a file with nearly its name is left alone" test "$(cat "sīde1.rec")" = unrelated -a -s "sīde.rec" -a -s side.json
	refused "a recording that can't be put where it's to go" "It's kept as" rules "Rīga 空" --frames 60 --record-match "nowhere/雪.rec"
	kept=$(tr -d '\r' < $said | sed -n "s/.*It's kept as //p" | head -1)
	check "...and it's kept" test -s "$kept"
	case "$kept" in */.build/cheetah-*/paths/*) rm -f "$kept" "$kept.side" && rmdir "$(dirname "$kept")";; esac
	echo nonsense > "bād.txt"
	# What the rules load, and a package of somebody else, both in that folder
	mkdir "Rīga 空/tiny"; printf 'package Tiny\n' > "Rīga 空/tiny/purr.packages"; printf 'namespace Tiny;\nint twice(int n) { return n * 2; }\n' > "Rīga 空/tiny/tiny.purr"
	(cd "Rīga 空" && "$cheetah" bind ./tiny) > bound-ī.txt 2>&1 || { cat bound-ī.txt; wrong "a package in such a folder"; }
	printf 'as it was written' > "Rīga 空/sim/lēvel.txt"
	cat > "Rīga 空/sim/loads.odin" <<'T'
package game
import "cheetah:sim"
import "../tiny"
LEVEL := #load("lēvel.txt", string)
@(system) loads :: proc(time: sim.Time) { if time.tick == 5 do sim.print(sim.format("%d: %s", tiny.twice(21), #load("lēvel.txt", string))) }
T
	sed -i '/^LEVEL/d' "Rīga 空/sim/loads.odin"
	"$cheetah" rules "Rīga 空" --frames 10 > loads.txt 2>&1; says loads.txt "42: as it was written" && fine "what the rules load and bind in such a folder" || wrong "what the rules load and bind in such a folder"
	refused "what's wrong in a script, by its own name" "bād.txt" rules "Rīga 空" --frames 35 --script "bād.txt"
	"$cheetah" profile "Rīga 空" --frames 30 > short.txt 2>&1; says short.txt "nothing was measured" && fine "a profile too short to measure says so" || wrong "a profile too short to measure says so"
	exit $failed
) & names=$!

(
	failed=0
	refused "an argument that rules doesn't know" "bogus" rules plain --bogus --frames 3
	refused "one without its value" "frames" rules plain --frames
	refused "a seed that's no number" "seed" rules plain --frames 30 --seed bad
	refused "--json without a file" "--json needs a file" profile plain --json
	# What the view reads of the match has to be what it's read as
	"$cheetah" new reading > /dev/null
	sed -i 's|^\(\s*\)rl.ClearBackground|\1_ = match.rows(a.m, game.Match)\n&|' reading/view/view.odin
	refused "a singleton isn't a component" "match.rows reads a component, and Match is a singleton" check reading
	reads() { sed -i "s|^\(\s*\)_ = match.rows(a.m, .*|\1_ = match.rows(a.m, game.Match)|; s|^\(\s*\)_ = match.rows(a.m, game.Match)|\1$1|" reading/view/view.odin; }
	cp reading/view/view.odin reads.odin
	reads 'Other :: game.Match; _ = match.rows(a.m, Other)'; refused "nor is it by another name" "and Other is a singleton" check reading; cp reads.odin reading/view/view.odin
	reads 'Match :: struct { round: i32 }; _ = match.singleton(a.m, Match)'; refused "nor is a struct of the view's one of the match" "and Match is nothing that a match has" check reading; cp reads.odin reading/view/view.odin
	reads 'other: game.Match; match.set_input(a.m, other)'; refused "nor is a singleton an input" "match.set_input reads the input, and Match is a singleton" check reading; cp reads.odin reading/view/view.odin
	reads 'Own :: sim.Owner; _ = match.singleton(a.m, Own)'; sed -i 's|^import "cheetah:match"|&\nimport "cheetah:sim"|' reading/view/view.odin; refused "what every game has is known too" "and Own is a component" check reading; cp reads.odin reading/view/view.odin
	reads '_ = match.rows(a.m, type_of(game.Match{}))'; refused "nor is what type_of gives" "match.rows reads a component" check reading; cp reads.odin reading/view/view.odin
	reads 'Mark :: game.Mark; _ = match.singleton(a.m, Mark); _ = match.rows(a.m, game.Coin); Coin :: struct { at: [2]f32 }'; cp reading/sim/game.odin sim.odin; printf '@(singleton) Mark :: struct { at: [2]f32 }\n' >> reading/sim/game.odin
	check "two of the same fields aren't taken for each other" "$cheetah" check reading; cp sim.odin reading/sim/game.odin; cp reads.odin reading/view/view.odin
	reads 'look(a.m)'; printf 'package view\nimport game "game:sim"\nlook :: proc(m: ^Shown) { _ = every(m, game.Match) }\n' > reading/view/look.odin; printf 'Shown :: match.Match\nevery :: match.rows\n' >> reading/view/view.odin
	refused "a file that never names the package is looked at" "look.odin(3" check reading; rm reading/view/look.odin; cp reads.odin reading/view/view.odin
	reads '_ = match.rows(a.m, [2]f32)'; refused "nor is a type without a name" "match.rows reads a component" check reading; cp reads.odin reading/view/view.odin
	reads '_ = match.set_input(a.m, made())'; printf 'made :: proc() -> game.Match { return {} }\n' >> reading/view/view.odin; refused "nor is what a procedure gives an input" "match.set_input reads the input, and Match is a singleton" check reading; cp reads.odin reading/view/view.odin
	# Nothing out here can call what runs only in a match
	reads 'sim.destroy(sim.NONE)'; sed -i 's|^import "cheetah:match"|&\nimport "cheetah:sim"|' reading/view/view.odin; refused "the match's own calls aren't the view's" "sim.destroy runs only in a match" check reading; cp reads.odin reading/view/view.odin
	reads 'game.end_it()'; printf 'end_it :: proc() { inside() }\ninside :: proc() { sim.destroy(sim.NONE) }\n' >> reading/sim/game.odin; refused "nor what calls one" "game.end_it runs only in a match: it calls sim.destroy" check reading; cp sim.odin reading/sim/game.odin; cp reads.odin reading/view/view.odin
	reads 'kill := sim.destroy; kill(sim.NONE)'; sed -i 's|^import "cheetah:match"|&\nimport "cheetah:sim"|' reading/view/view.odin; refused "nor one that's kept for later" "sim.destroy runs only in a match" check reading; cp reads.odin reading/view/view.odin
	reads 'car: vehicles.Vehicle; vehicles.set_engine_force(\&car, 4)'; sed -i 's|^import "cheetah:match"|&\nimport "cheetah:vehicles"|' reading/view/view.odin; refused "nor a package's that the rules don't use" "vehicles.set_engine_force runs only in a match" check reading; cp reads.odin reading/view/view.odin
	reads 'game.end_it()'; printf 'end_it :: proc() { inside :: proc() { sim.destroy(sim.NONE) }; _ = inside }\n' >> reading/sim/game.odin; check "one that's only declared runs nothing" "$cheetah" check reading; sed -i 's/_ = inside/inside()/' reading/sim/game.odin; refused "...and does when it's called" "game.end_it runs only in a match" check reading; cp sim.odin reading/sim/game.odin; cp reads.odin reading/view/view.odin
	reads '_ = match.set_input(a.m, made())'; printf 'made :: proc() -> (game.Player, bool) #optional_ok { return {}, true }\n' >> reading/view/view.odin; refused "nor is the first of what one gives" "and Player is a component" check reading; cp reads.odin reading/view/view.odin
	reads '_ = match.set_input(a.m, i32(1))'; refused "nor is a number an input" "and i32 is nothing that a match has" check reading; cp reads.odin reading/view/view.odin
	reads '_ = match.rows(a.m, ^game.Player)'; refused "nor is a pointer a component" "is nothing that a match has" check reading; cp reads.odin reading/view/view.odin
	reads 'p := \&a.size; _ = match.set_input(a.m, \&game.Player{}); _ = match.set_input(a.m, p)'; refused "nor is a value's place" "&a.size is nothing that a match has" check reading; cp reads.odin reading/view/view.odin
	reads '_ = game.made_there().at'; printf 'made_there :: proc() -> Player { sim.destroy(sim.NONE); return {} }\n' >> reading/sim/game.odin; refused "a part of what a match-only procedure gives" "game.made_there runs only in a match" check reading; cp sim.odin reading/sim/game.odin; cp reads.odin reading/view/view.odin
	refused "a match is hosted or joined, not both" "don't go together" run plain --hidden --frames 3 --host 7777 --connect 127.0.0.1:1
	# As many files as a large game has: more than one command line takes
	mkdir reading/notused; for n in $(seq 1000 1230); do echo 'package notused' > reading/notused/notes_that_nothing_uses_$n.odin; done
	for n in $(seq 1000 1330); do echo 'package game' > reading/sim/rules_that_are_not_there_yet_$n.odin; done
	reads '_ = match.rows(a.m, game.Match)'; refused "a wrong read is found among many files" "match.rows reads a component, and Match is a singleton" check reading; rm -r reading/notused
	reads '_ = match.singleton(a.m, game.Match)'; check "and many files are fine" "$cheetah" check reading; rm reading/sim/rules_that_are_not_there_yet_*.odin; cp reads.odin reading/view/view.odin
	reads 'when false { _ = match.rows(a.m, game.Match) }'; mkdir reading/notes; printf 'package notes\nimport "cheetah:match"\nimport game "game:sim"\nold :: proc(m: ^match.Match) { _ = match.rows(m, game.Match) }\n' > reading/notes/old.odin
	check "what no program has isn't in the way" "$cheetah" check reading
	exit $failed
) & arguments=$!

(
	failed=0
	# Hand-written Odin is never written over
	"$cheetah" new writer > /dev/null; mkdir -p writer/pack
	printf 'package Tiny\n' > writer/pack/purr.packages; printf 'struct Point { int x; }\n' > writer/pack/tiny.purr
	printf 'package pack\nMY_WORK :: 42\n' > writer/pack/pack.odin
	cd writer || exit 1
	refused "a folder of this name is here" "./pack" bind pack
	refused "bind leaves what it didn't write" "didn't write it" bind ./pack
	check "...as it was" grep -q MY_WORK pack/pack.odin
	rm pack/pack.odin
	"$cheetah" bind ./pack > /dev/null && "$cheetah" bind ./pack > /dev/null && fine "and writes its own again" || wrong "and writes its own again"
	mkdir -p broken 'pack[1]' 123
	printf 'package Tiny\nNoSuchPackage\n' > broken/purr.packages; cp pack/tiny.purr broken; cp pack/purr.packages pack/tiny.purr 'pack[1]'; cp pack/purr.packages pack/tiny.purr 123
	refused "a package that needs one that isn't there" "needs the package NoSuchPackage" bind ./broken -o broken/out
	check "...isn't written" test ! -e broken/out
	refused "nothing is written of a folder that isn't there" "no package" bind ./nowhere
	"$cheetah" bind './pack[1]' -o one > one.txt 2>&1; says one.txt "1 types" && fine "a folder's name is no pattern" || wrong "a folder's name is no pattern"
	"$cheetah" bind ./123 -o digits > digits.txt 2>&1 && odin check digits -no-entry-point -ignore-unknown-attributes > digits.txt 2>&1 && fine "a name that begins with a digit" || { cat digits.txt; wrong "a name that begins with a digit"; }
	"$cheetah" new GAME_TITLE 'My "Game"' > /dev/null
	check "a game called like the template's own words" "$cheetah" lower GAME_TITLE
	exit $failed
) & binding=$!

(
	failed=0
	# A package after a release of other rules has the match that it was made with
	"$cheetah" new packed > /dev/null
	"$cheetah" build packed --release > built.txt 2>&1 || { cat built.txt; wrong "a release"; }
	sed -i 's/^SPEED :: 6/SPEED :: 9/' packed/sim/game.odin
	# ...and the licenses of what a package of somebody else needs, of that one, and of what the game adds itself
	mkdir packed/tiny packed/licenses; echo "a font's license" > packed/licenses/font.txt; echo "Tiny's license" > packed/tiny/LICENSE
	printf 'package Tiny\nbox2d\n' > packed/tiny/purr.packages; printf 'namespace Tiny;\nint twice(int n) { return n * 2; }\n' > packed/tiny/tiny.purr
	(cd packed && "$cheetah" bind ./tiny) > bound-packed.txt 2>&1 || { cat bound-packed.txt; wrong "a package that needs Box2D is bound"; }
	sed -i '0,/^import "cheetah:sim"/s//&\nimport "..\/tiny"/' packed/sim/game.odin; printf '\n@(system) twice_the_tick :: proc(match: ^Match, time: sim.Time) { if tiny.twice(i32(time.tick)) < 0 do match^ = {} }\n' >> packed/sim/game.odin
	"$cheetah" package packed > package.txt 2>&1 || { cat package.txt; wrong "a package"; }
	packed/.build/package/packed/packed.exe --hidden --mute --frames 10 > ran.txt 2>&1 && fine "a package after a release starts" || { cat ran.txt; wrong "a package after a release starts"; }
	cd packed/.build/package/packed/licenses && grep -q "Erin Catto" box2d.txt && grep -q "Tiny" tiny.txt && grep -q font game/font.txt && fine "...with the licenses of all that's in it" || { ls; wrong "the licenses of a package"; }
	exit $failed
) & packing=$!

(
	failed=0
	# One coin that two players are at is one player's
	"$cheetah" new double > /dev/null
	sed -i 's/0 ..< 5 do sim.spawn(Coin{at = anywhere(&match.random)})/0 ..< 1 do sim.spawn(Coin{at = {0, 0}})/; s/{ sim.spawn(Player{}/{ for _ in 0 ..< 2 do sim.spawn(Player{}/' double/sim/game.odin
	cat > double/tests/game_test.odin <<'T'
package tests
import "core:testing"
import "cheetah:match"
import game "game:sim"
@(test)
one_coin_for_two :: proc(t: ^testing.T) {
	m: match.Match
	if why, ok := match.start(&m, match.FOLDER, {"--seed", "1"}); !ok do testing.fail_now(t, why)
	defer match.stop(&m)
	match.run_ticks(&m, 10)
	taken: i32
	for p in match.rows(&m, game.Player) do taken += p.coins
	testing.expect_value(t, len(match.rows(&m, game.Player)), 2)
	testing.expect_value(t, taken, 1)
	testing.expect_value(t, len(match.rows(&m, game.Coin)), 1)
}
T
	"$cheetah" test double > double.txt 2>&1 && fine "one coin is one player's" || { cat double.txt; wrong "one coin is one player's"; }
	exit $failed
) & template=$!

(
	failed=0
	# A package of somebody else: bound from nothing, and what it says used in a match
	"$cheetah" new user > /dev/null; mkdir -p user/tiny
	printf 'package Tiny\n' > user/tiny/purr.packages
	cat > user/tiny/tiny.purr <<'T'
namespace Tiny;
struct Pair { int a; int b = 5; }
enum Way { Up, Down = 4 }
struct Tally { int total; }
int sum(Pair pair, int more = 2) { return pair.a + pair.b + more; }
void add(mut Tally tally, int by) { tally.total += by; }
Way turn(Way way) { return way == Way.Up ? Way.Down : Way.Up; }
T
	(cd user && "$cheetah" bind ./tiny > ../bound.txt 2>&1); says bound.txt "3 types and 3 functions of Tiny, 0 left out" && fine "a package of somebody else is bound" || wrong "a package of somebody else is bound"
	cat > user/sim/uses.odin <<'T'
package game
import "cheetah:sim"
import "../tiny"
@(singleton) Tiny_Log :: struct { sum, few: i32, way: tiny.Way, pair: tiny.Pair, tally: tiny.Tally }
@(system)
use_tiny :: proc(log: ^Tiny_Log) {
	pair := tiny.PAIR
	pair.a = 3
	log.pair = pair
	log.sum = tiny.sum(pair)
	log.few = tiny.sum({a = 1}, 1)
	log.way = tiny.turn(.Up)
	log.tally = {}
	for i in 1 ..= i32(4) do tiny.add(&log.tally, i)
}
T
	cat > user/tests/game_test.odin <<'T'
package tests
import "core:testing"
import "cheetah:match"
import game "game:sim"
@(test)
uses_the_package :: proc(t: ^testing.T) {
	m: match.Match
	if why, ok := match.start(&m, match.FOLDER); !ok do testing.fail_now(t, why)
	defer match.stop(&m)
	match.run_ticks(&m, 10)
	testing.expect_value(t, match.singleton(&m, game.Tiny_Log), game.Tiny_Log{sum = 10, few = 2, way = .Down, pair = {3, 5}, tally = {10}})
}
T
	"$cheetah" test user > user.txt 2>&1 && says user.txt "1 test" && fine "and a game that uses it gets its numbers" || { cat user.txt; wrong "and a game that uses it gets its numbers"; }
	exit $failed
) & bound=$!

(
	failed=0
	# Every setting reaches Cheetah, and what it has against one is said at the setting
	"$cheetah" new sets > /dev/null
	settings() { sed -i "s/^@(settings).*/@(settings) SETTINGS :: sim.Settings{$1}/" sets/sim/game.odin; }
	given() { # what it's to say of each, and nothing else
		"$cheetah" check sets > sets.txt 2>&1 || { cat sets.txt; wrong "settings: $1"; return; }
		sed -n '/^settings/,/^}/s/^ *\(.*\);.*$/\1/p' sets/.build/purr/game.purr | tr -d '\r' | sort > got.txt
		for s in "${@:2}"; do echo "$s"; done | sort | diff - got.txt && fine "settings: $1" || wrong "settings: $1"
	}
	settings 'title = "Sets", tick_rate = 30, max_players = 3, timeout = 9, app_id = "com.sets.game", version = "1.2", host_migration = true, prediction_range = 12.5, max_rewind = 0.25, z_up = true, meter = 2, ticks_alongside_views = true'
	given "each one there is" 'title = "Sets"' 'tickRate = 30' 'maxPlayers = 3' 'timeout = 9' 'appId = "com.sets.game"' 'version = "1.2"' 'hostMigration = true' 'predictionRange = 12.5' 'maxRewind = 0.25' 'zUp = true' 'meter = 2.0' 'ticksAlongsideViews = true'
	settings 'prediction = .Delay';          given "waiting for the others" 'prediction = Prediction.Delay'
	settings 'prediction = .Owned';          given "its own alone" 'prediction = Prediction.Owned'
	settings 'shards = true, reach = 8';     given "regions" 'shards = true' 'reach = 8.0'
	settings 'title = "", tick_rate = 0';    given "zeros are Cheetah's own" # Nothing
	settings 'app_id = "a-b"'
	refused "a setting that Cheetah won't have, at its place" "game.odin(6:" check sets
	exit $failed
) & sets=$!

(
	failed=0
	# What the reports say
	"$cheetah" new told > /dev/null
	"$cheetah" schedule told > schedule.txt 2>&1 || wrong "schedule"
	says schedule.txt "2 systems each tick, 2 stages deep" && says schedule.txt "stage 1  move" && says schedule.txt "after move: both write Player.at" && fine "a schedule, and why a system waits" || wrong "a schedule, and why a system waits"
	"$cheetah" profile told --frames 200 --json told.json > profile-told.txt 2>&1 || wrong "a profile"
	python - told.json <<'P' && fine "a profile of the frames after its first 60, with times" || wrong "a profile of the frames after its first 60, with times"
import json, sys
p = json.load(open(sys.argv[1]))
assert p["frames"]["total"] == 200 and p["frames"]["measured"] == 140, p["frames"]
assert p["cpu_phases"]["match"]["total_ms"] > 0 and p["metadata"]["optimized"], p["metadata"]
P
	says profile-told.txt "   collect   " && says profile-told.txt "sim/game.odin(" && fine "each system's time, by its line in the Odin source" || wrong "each system's time, by its line in the Odin source"
	exit $failed
) & reports=$!

(
	failed=0
	# A dedicated server, on which nobody plays: its first player has the rights of a host, the next one hasn't
	"$cheetah" new served > /dev/null
	cat >> served/sim/game.odin <<'T'

@(command)
more :: proc(sender: sim.Sender) { if sender == sim.player(0) do sim.spawn(Player{coins = 100}) }
T
	sed -i 's|^import game "game:sim"|&\nimport "core:fmt"\nimport "gen:commands"|; s|^\(\s*\)rl.ClearBackground.*|&\n\1if a.frame == 60 do commands.more(a.m)\n\1if a.frame == 180 do fmt.println("PLAYERS", len(match.rows(a.m, game.Player)))|' served/view/view.odin
	"$cheetah" build served > served.txt 2>&1 || { cat served.txt; wrong "the game that's served"; }
	port=$((20000 + $$ % 20000))
	(timeout 60 "$cheetah" server served --run --port $port --udp-only > server.txt 2>&1) & server=$!
	for _ in $(seq 300); do grep -q "listening on port" server.txt && break; sleep 0.1; done
	join() { timeout 40 "$cheetah" run served --hidden --mute --players 2 --frames 240 --status --connect "$@"; }
	join 127.0.0.1:$port/0 --stay > first.txt 2>&1 & first=$!
	for _ in $(seq 200); do grep -q "others join this match" first.txt && break; sleep 0.1; done
	room=$(tr -d '\r' < first.txt | sed -n 's/.*others join this match with --connect //p')
	[ -n "$room" ] && fine "a server makes a match, and its first player hears how others get into it" || { cat server.txt first.txt; wrong "a server makes a match"; }
	join "$room" > second.txt 2>&1 || { cat second.txt; wrong "the second player on a server"; }
	wait $first || { cat first.txt; wrong "the first player on a server"; }
	says first.txt '"player":1,"server":false' && says second.txt '"player":2,"server":false' && fine "two are in it, and neither runs it" || wrong "two are in it, and neither runs it"
	says first.txt "PLAYERS 3" && says second.txt "PLAYERS 3" && fine "the first may do what a host may, the second may not" || wrong "the first may do what a host may, the second may not"
	kill $server 2> /dev/null; wait $server 2> /dev/null
	exit $failed
) & serving=$!

for job in $names $arguments $binding $packing $template $bound $sets $reports $serving; do wait $job || failed=1; done
[ $failed = 0 ] && echo "cli: everything as promised"
exit $failed
