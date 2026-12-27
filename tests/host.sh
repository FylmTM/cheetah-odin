#!/bin/bash
# What `cheetah` does around a game: it writes over nothing of others, keeps the last build that worked, refuses what it can't
# do, and says so with its exit code. The cases don't share anything, and run at the same time.
cd "$(dirname "$0")/.." || exit 1
F=$(pwd); C="$F/.build/cheetah.exe"; T="$F/.build/host-test"
rm -rf "$F/.build/host-test"; mkdir -p "$T"

# expect <code> <text it says, or -> <what this is> <command...>
expect() {
	local code=$1 text=$2 what=$3; shift 3
	local said; said=$("$@" 2>&1 </dev/null); local got=$?
	if [ $got != "$code" ]; then echo "FAILED: $what: it ended with $got, not $code"; echo "$said" | head -12; return 1; fi
	if [ "$text" != - ] && ! grep -q -- "$text" <<<"$said"; then echo "FAILED: $what: nothing says '$text'"; echo "$said" | head -12; return 1; fi
	echo "ok  $what"
}
is() { if [ "$1" == "$2" ]; then echo "ok  $3"; else echo "FAILED: $3: it's '$1', not '$2'"; fi; }
fresh() { "$C" new "$T/$1/game" >/dev/null || echo "FAILED: no new game for $1"; cd "$T/$1" || exit 1; }
break_rules() { echo 'broken :: proc() { nope }' >> game/sim/game.odin; }

case_package() {
	fresh package
	mkdir -p other/match; echo mine > other/match/schema.json; echo mine > other/notes.txt
	expect 1 "has other files in it already" "a package refuses a folder with something else in it" "$C" package game -o other
	is "$(cat other/notes.txt other/match/schema.json | tr '\n' ' ')" "mine mine " "and leaves it alone"
	expect 0 "files" "a package is made" "$C" package game -o "оut put"
	expect 0 "files" "and made again in its place" "$C" package game -o "оut put"
	is "$(ls | tr '\n' ' ')" "game other оut put " "with nothing left beside it"
	expect 0 - "it runs from a folder with other letters in its name" "оut put/game.exe" --hidden --mute --frames 30 --shot picture.png
	is "$([ -s picture.png ] && echo there)" there "and its picture is in the caller's folder"
	echo mine > "оut put/save.txt"
	expect 1 "save.txt, which no package put there" "a file that isn't the package's stops the next" "$C" package game -o "оut put"
	rm "оut put/save.txt"
	break_rules
	expect 1 Error "rules that don't build make no package" "$C" package game -o "оut put"
	expect 0 - "and the last one still runs" "оut put/game.exe" --hidden --mute --frames 5
}
case_names() {
	fresh names
	sed -i 's/"name": *"[^"]*"/"name": "..\/outside"/' game/cheetah.json
	expect 1 "letters, digits" "a name that leaves the game's folder is refused" "$C" build game
	sed -i 's/"name": *"[^"]*"/"name": "fine", "view": "..\/names"/' game/cheetah.json
	expect 1 'no setting "view", only name, title, graphics, window' "so is a setting that there isn't" "$C" build game
	echo '{}' > game/cheetah.json
	expect 0 "^game is fine" "one that says nothing is called as its folder" "$C" check game
	mkdir taken taken/sim; echo mine > taken/sim/game.odin
	expect 1 "would write over" "a new game writes over nothing" "$C" new taken
	is "$(cat taken/sim/game.odin; ls taken)" "mine
sim" "and leaves nothing of its own then"
}
case_failures() {
	fresh failures
	expect 0 - "a game builds" "$C" build game
	local before; before=$(cat game/.build/live.json; ls game/.build/match/game-*)
	echo 'broken :: proc() { nope }' >> game/view/view.odin
	sed -i 's/^\(@(component) Player :: struct {\)/\1 extra: f32, /' game/sim/game.odin
	expect 1 Error "new rules with a view that doesn't build are refused" "$C" build game
	is "$(cat game/.build/live.json; ls game/.build/match/game-*)" "$before" "and the pair that worked stays"
	sed -i '/^broken ::/d' game/view/view.odin
	expect 0 - "both build again" "$C" build game
	is "$([ "$(cat game/.build/live.json; ls game/.build/match/game-*)" != "$before" ] && echo new)" new "and are both new"
	sed -i '/^@(export)$/d' game/view/view.odin
	expect 1 "isn't exported" "check says that the view isn't exported" "$C" check game
	expect 1 "isn't exported" "and so does build" "$C" build game
	sed -i 's/^cheetah_view/@(export) cheetah_view/' game/view/view.odin
	expect 0 - "it's fine again" "$C" check game
	echo mine > profile.json; break_rules
	expect 1 Error "a profile of broken rules fails" "$C" profile game --json profile.json --frames 60
	is "$(cat profile.json)" mine "and keeps the file"
	expect 1 "has no test NOTEST" "a test that isn't there fails" "$C" test game NOTEST
}
case_arguments() {
	fresh arguments
	expect 0 - "a game runs" "$C" run game --hidden --mute --frames 20 --shot "a.png" --record a.match
	is "$([ -s a.png ] && [ -s a.match ] && echo there)" there "its files are in the caller's folder"
	expect 0 SAME "and replay finds the match there" "$C" replay game a.match
	expect 2 "a port from 1 to 65535" "--host takes a port" "$C" run game --hidden --host junk --frames 5
	expect 2 "after the last of" "no picture after the end" "$C" run game --hidden --frames 5 --shot a.png --shot-at 6
	expect 2 "after the last of" "no input after the end" "$C" run game --hidden --frames 5 --do "9 key Space"
	expect 2 "takes a port" "nor one beyond the last" "$C" run game --hidden --host 70000 --frames 5
	expect 2 "takes 1280x720" "a window has a size that there is" "$C" run game --hidden --size 4294967396x64 --frames 5
	local bad; for bad in "0 key A D" "0 click 21 9 10" "0 hold D 3 ignored" "0 move NaN 12" "0 move 1 1e39" "0 drag 1 2 3" "x key A"; do
		expect 2 "doesn't know" "--do knows no '$bad'" "$C" run game --hidden --frames 5 --do "$bad"
	done
	# A port that somebody has
	powershell -NoProfile -Command '$s=[Net.Sockets.UdpClient]::new(); $s.ExclusiveAddressUse=$true; $s.Client.Bind([Net.IPEndPoint]::new([Net.IPAddress]::Loopback,0)); Set-Content port $s.Client.LocalEndPoint.Port; while(!(Test-Path let-go)){Start-Sleep -Milliseconds 20}; $s.Dispose()' &
	local held=$!
	for _ in {1..300}; do [ -s port ] && break; sleep 0.05; done
	expect 1 "never open to others" "a host that can't open says so and fails" "$C" run game --hidden --frames 60 --host "$(tr -d '\r\n' < port)" --status
	touch let-go; wait $held
	expect 2 "keep to the clock" "--together is in real time" "$C" run game --together 2 --hidden --fast --frames 5
	expect 0 - "two programs play one match" "$C" run game --together 2 --hidden --mute --frames 90 --shot t.png --record t.match
	is "$([ -s t.png ] && [ -s t-2.png ] && echo there)" there "with a picture each"
	expect 0 "SAME: .* ticks (0 to" "the first one's recording begins with the match" "$C" replay game t.match
	expect 0 "SAME: .* ticks ([1-9][0-9]* to" "that of who joined later begins later" "$C" replay game t-2.match
	expect 2 "can't run a release" "dev refuses --release" "$C" dev game --release
	sed -i 's/"title": *"[^"]*"/"title": "Another"/' game/cheetah.json
	expect 0 "^program " "another title makes another program" "$C" build game
	"$C" build game >b1.txt 2>&1 & local one=$!
	"$C" build game -O1 >b2.txt 2>&1 & local two=$!
	"$C" test game >b3.txt 2>&1 & local three=$!
	wait $one; local a=$?; wait $two; local b=$?; wait $three; local c=$?
	is "$a $b $c" "0 0 0" "three builds at once all work"
}
# A build that something is in the way of, or that ends halfway
case_obstacles() {
	fresh obstacles
	sed -i 's/^\(frame :: proc.*{\)$/\1 nope/' game/view/view.odin
	expect 1 Error "a first build whose view is broken fails" "$C" build game
	sed -i 's/^\(frame :: proc.*{\) nope$/\1/' game/view/view.odin
	expect 0 - "and puts both in place once it's put right" "$C" run game --hidden --mute --frames 5
	echo mine > game/.build/views/1.txt
	mkdir -p "game/.build/match/game-2.dll/in-the-way"
	sed -i 's/^\(@(component) Player :: struct {\)/\1 extra: f32, /' game/sim/game.odin
	expect 0 - "a library whose name is taken gets another" "$C" run game --hidden --mute --frames 5
	rmdir game/.build/match/game-2.dll/in-the-way game/.build/match/game-2.dll
	cp -r game/.build/match match-before
	sed -i 's/ extra: f32, / extra, more: f32, /' game/sim/game.odin
	expect 0 - "another change builds" "$C" build game
	rm -r game/.build/match; mv match-before game/.build/match # As if the build had ended before the library was there
	cat > start.py <<-'P'
	import os, subprocess, sys
	at = os.path.abspath('game')
	program = os.path.join(at, '.build', [n for n in os.listdir(os.path.join(at, '.build')) if n.endswith('.exe')][0])
	r = subprocess.run([program, '--hidden', '--mute', '--frames', '5'], cwd=at, capture_output=True, text=True, timeout=30)
	print(r.stdout, r.stderr); sys.exit(r.returncode)
	P
	expect 0 - "a game that begins between a build's two halves has the pair before" python start.py
	expect 0 - "and the next build is whole" "$C" run game --hidden --mute --frames 5
	is "$(cat game/.build/views/1.txt)" mine "a file that no build made stays among the views"
	mv game/.build/build.lock lock-before 2>/dev/null; mkdir game/.build/build.lock
	expect 1 "can't be opened" "a lock that can't be had is said at once" timeout 10 "$C" build game
	rmdir game/.build/build.lock
	expect 0 - "and it builds again" "$C" build game
	local main before; main=$(find game/.build/gen -name '*.odin' -path '*main*' | head -1); echo "// other" >> "$main"; attrib +R "$(cygpath -w "$main")"
	before=$(state game)
	sed -i 's/ extra, more: f32, / extra, more, most: f32, /' game/sim/game.odin
	sed -i 's/"title": *"[^"]*"/"title": "Another"/' game/cheetah.json
	expect 1 "write-protected" "a file that can't be written is an error" "$C" build game
	is "$(state game)" "$before" "and nothing of that build is in place"
	attrib -R "$(cygpath -w "$main")"
	expect 0 - "and isn't once it can" "$C" run game --hidden --mute --frames 5
	is "$([ "$(state game)" != "$before" ] && echo new)" new "all of it is new then"
}
# What's in place of a build: which pair, and everything in the match's folder but what a run leaves there
state() { (cd "$1/.build" && cat live.json && find match views -type f | sort | xargs sha1sum); }
newest() { ls "$1"/.build/match/game-*.dll | sort -V | tail -1; }
# A build that ends before its library is in place, looks as if that had never been: the pair before it runs, and each
# program knows its own types, though the match's compiler describes both alike
case_pairs() {
	fresh pairs
	sed -i 's/^\tfor player in match.rows.*/&\n\t\tif a.frame == 6 do fmt.println("coins", player.coins)/; s/^import "engine:app"/import "core:fmt"\n&/' game/view/view.odin
	sed -i 's/sim.spawn(Player{}/sim.spawn(Player{coins = 70000}/' game/sim/game.odin
	expect 0 "coins 70000" "a game says what a player has" "$C" run game --hidden --mute --frames 12
	sed -i 's/coins: i32/coins: i16/; s/70000/33/' game/sim/game.odin
	expect 0 "coins 33" "and in a narrower number, laid out the same" "$C" run game --hidden --mute --frames 12
	mv "$(newest game)" away.dll
	local exe; exe=$(ls game/.build/*.exe | head -1)
	expect 0 "coins 70000" "without the newest library the pair before runs, read as it was" "$exe" --hidden --mute --frames 12
	sed -i 's/coins: i16/coins: i16, more: f32/; s/33/44/' game/sim/game.odin
	expect 0 - "another build" "$C" build game
	mv "$(newest game)" away-2.dll
	expect 0 "coins 70000" "is taken back the same way" "$exe" --hidden --mute --frames 12
	expect 0 "coins 44" "and the next is whole" "$C" run game --hidden --mute --frames 12
	expect 0 "coins 44" "a release" "$C" run game --release --hidden --mute --frames 12
	cp -r game/.build/release/match before
	sed -i 's/44/55/; s/more: f32/more, most: f32/' game/sim/game.odin
	expect 0 "coins 55" "and another" "$C" run game --release --hidden --mute --frames 12
	rm -r game/.build/release/match; mv before game/.build/release/match
	expect 1 "of another build" "doesn't run with the match of the one before" "$(ls game/.build/release/*.exe | head -1)" --hidden --mute --frames 12
}
# Sources that change while they're built
case_races() {
	fresh races
	sed -i 's/^\tfor player in match.rows.*/&\n\t\tif a.frame == 6 do fmt.println("coins", player.coins)/; s/^import "engine:app"/import "core:fmt"\n&/' game/view/view.odin
	sed -i 's/sim.spawn(Player{}/sim.spawn(Player{coins = 1}/' game/sim/game.odin
	(for n in 2 3 4; do sleep 0.7; sed -i "s/^\t\(.*\)coins: i32,/\t\1x$n: f64, coins: i32,/; s/coins = [0-9]*/coins = $n/" game/sim/game.odin; done) &
	expect 0 - "a release is built while its rules change three times" "$C" build game --release
	wait
	local said; said=$("$(ls game/.build/release/*.exe | head -1)" --hidden --mute --frames 12 2>&1); local code=$?
	is "$code $(grep -c "^coins [1-4]" <<<"$said") $(grep -c "different sources" <<<"$said")" "0 1 0" "its program and its match are of one moment"
	expect 0 "coins 4" "and the next has the last change" "$C" run game --release --hidden --mute --frames 12
	rm -r game/view game/tests; printf 'package game\n' > game/sim/more.odin # And without a view
	(for n in 1 2 3 4; do sleep 0.15; printf '' > game/sim/more.odin; sleep 0.01; printf 'package game\nMORE :: %s\n' $n > game/sim/more.odin; sed -i "s/coins = [0-9]*/coins = 5$n/" game/sim/game.odin; done) &
	expect 0 - "a simulation alone is built while its rules change" "$C" build game
	is "$(grep -c "coins = 54" game/.build/purr/game.purr)" 1 "and is of the last of them"
	wait
}
# The files of others beside a build's, and views that the program couldn't load
case_strangers() {
	fresh strangers
	expect 0 - "a game builds" "$C" build game
	local exe; exe=$(ls game/.build/*.exe | head -1)
	echo mine > "$exe.old"; echo mine > game/.build/match/purr_embed.dll-not-mine.old
	sed -i 's/"title": *"[^"]*"/"title": "Another"/' game/cheetah.json
	sed -i 's/^SPEED :: 6/SPEED :: 7/' game/sim/game.odin
	expect 0 - "and builds again" "$C" build game
	is "$(cat "$exe.old" game/.build/match/purr_embed.dll-not-mine.old | tr '\n' ' ')" "mine mine " "files that look like its old ones stay"
	mkdir other; echo '{"mine": true}' > other/cheetah-package.json
	expect 1 "other" "a folder with someone else's cheetah-package.json gets no package" "$C" package game -o other
	is "$(cat other/*)" '{"mine": true}' "and keeps it"
	sed -i 's/^@(export)$/@(export, link_name="other_view")/' game/view/view.odin
	expect 1 "cheetah_view" "a view exported by another name isn't built" "$C" build game
	expect 1 "cheetah_view" "and check says so" "$C" check game
	sed -i 's/^@(export, .*/@(export)/; s/^cheetah_view :: proc()/cheetah_view :: proc(more: int)/' game/view/view.odin
	expect 1 "cheetah_view" "nor is one that takes something" "$C" build game
	expect 1 "cheetah_view" "and check says so" "$C" check game
	sed -i 's/^cheetah_view :: proc(more: int)/cheetah_view :: proc()/' game/view/view.odin
	expect 0 - "it's fine again" "$C" run game --hidden --mute --frames 5
	mv game/view view-away
	expect 1 "no view" "a game without a view makes no package" "$C" package game -o whole
	is "$([ -e whole ] || echo none)" none "not even a folder"
	rm -f game/.build/*.dll; sed -i 's/^SPEED :: 7/SPEED :: 6/' game/sim/game.odin # As its test expects
	expect 0 "walking_right\|Finished" "but its rules are tested" "$C" test game
	is "$(ls game/.build/*.dll 2>/dev/null)" "" "without a library to draw with"
}
# Runs and tests that don't do what they were asked for
case_unasked() {
	fresh unasked
	cat >> game/tests/game_test.odin <<-'O'
	when false { @(test) left_out :: proc(t: ^testing.T) {} }
	O
	expect 1 "leaves it out: left_out" "a test that a when leaves out isn't one that's fine" "$C" test game left_out
	expect 0 "leaves it out: left_out" "with the others it's only said" "$C" test game
	expect 2 "doesn't go with" "nor one that nobody could see run" "$C" test game left_out -define:ODIN_TEST_LOG_STATE_CHANGES=false
	expect 2 "doesn't go with" "in either way" "$C" test game left_out -define:ODIN_TEST_LOG_LEVEL=warning
	expect 2 "written twice" "a picture and a recording can't be one file" "$C" run game --hidden --mute --frames 10 --shot both --record ./both
	expect 2 "written twice" "nor two pictures" "$C" run game --hidden --mute --frames 10 --shot a.png --do "2 shot a.png"
	expect 2 "one picture" "nor can one be asked for twice" "$C" run game --hidden --mute --frames 10 --shot a.png --shot b.png
	expect 1 "can't be written" "a picture that can't be written is an error" "$C" run game --hidden --mute --frames 10 --shot nowhere/a.png
	expect 1 "can't be written" "and so is one of a script" "$C" run game --hidden --mute --frames 10 --do "2 shot nowhere/a.png"
	expect 0 - "a match is recorded" "$C" run game --hidden --mute --frames 20 --record a.match
	expect 2 "not --wibble" "replay refuses what it doesn't know" "$C" replay game a.match --wibble
	expect 2 "not --wibble" "wherever it is" "$C" replay game --wibble a.match
	expect 1 "nothing here takes --wibble" "so does a scripted run" "$C" run game --hidden --mute --frames 20 --wibble
	expect 0 - "several pictures of one frame" "$C" run game --hidden --mute --frames 10 --do "5 shot a.png" --do "5 shot b.png" --shot c.png --shot-at 6
	is "$([ -s a.png ] && [ -s b.png ] && [ -s c.png ] && echo there)" there "are all saved"
	expect 2 "doesn't know" "none can be of a frame before the first" "$C" run game --hidden --mute --frames 10 --do "-5 shot a.png"
	expect 1 "before .9 click. was done" "a click that comes too late is told" "$C" run game --hidden --mute --frames 10 --do "9 click 5 5"
	expect 2 "doesn't know" "nor is a key held for no time" "$C" run game --hidden --mute --frames 10 --do "5 hold D 0"
	expect 2 "leaves the first" "a bench needs frames to time" "$C" run game --hidden --mute --bench --frames 100
	expect 0 '"median":[0-9.]*[1-9]' "and times them then" "$C" run game --hidden --mute --bench --frames 200
	echo "20 shot script.png" > script.txt
	expect 0 - "two programs do the same" "$C" run game --together 2 --hidden --mute --frames 60 --script script.txt --do "30 shot deed.png" --record r.match
	is "$(LC_ALL=C ls script.png script-2.png deed.png deed-2.png r.match r-2.match 2>&1 | tr '\n' ' ')" "deed-2.png deed.png r-2.match r.match script-2.png script.png " "and each has its own files"
}
# Values of a command that are called as what the generated code needs
case_commands() {
	fresh commands
	cat >> game/sim/game.odin <<-'O'
	Prize :: enum { None, Coin }
	@(command) award :: proc(match: i32, game: i32, Values: Prize, player: ^Player, _: sim.Owned) { if Values == .Coin do player.coins += match * 10 + game }
	@(command) match_2 :: proc(_: sim.Sender, sim: i32) {}
	O
	expect 0 - "their names are free" "$C" check game
	sed -i 's/^\tfor player in match.rows.*/&\n\t\tif a.frame == 6 do commands.award(a.m, player.entity, 4, 2, .Coin)\n\t\tif a.frame == 30 do fmt.println("coins", player.coins)/; s/^import "engine:app"/import "core:fmt"\nimport "gen:commands"\n&/' game/view/view.odin
	expect 0 "coins 42" "and they arrive" "$C" run game --hidden --mute --frames 40
}
case_release() {
	fresh release
	expect 0 - "a release runs" "$C" run game --release --hidden --mute --frames 5
	local before; before=$(cd game/.build/release; find . -type f | sort | xargs sha1sum)
	sed -i 's/^\(@(component) Player :: struct {\)/\1 extra: f32, /; ' game/sim/game.odin
	echo 'broken :: proc() { nope }' >> game/view/view.odin
	expect 1 Error "a release whose view is broken fails" "$C" build game --release
	is "$(cd game/.build/release; find . -type f | sort | xargs sha1sum)" "$before" "and the one before stays whole"
}
case_reports() {
	fresh reports
	echo mine > mine.json.new
	expect 0 - "a profile is written" "$C" profile game --json mine.json --frames 60
	is "$(cat mine.json.new; [ -s mine.json ] && echo there)" "mine
there" "and nothing beside it is touched"
	expect 0 - "a match is recorded" "$C" run game --hidden --mute --frames 200 --fast --record a.match
	sed -i 's/^SPEED :: 6/SPEED :: 7/' game/sim/game.odin
	expect 0 SAME "with other rules that do the same it comes out the same" "$C" replay game a.match
	expect 0 - "a match with input is recorded" "$C" run game --hidden --mute --frames 200 --fast --record b.match --do "20 hold D 100"
	sed -i 's/^SPEED :: 7/SPEED :: 8/' game/sim/game.odin
	expect 1 DIFFERENT "and with rules that do something else it doesn't" "$C" replay game b.match
	expect 1 "bogus" "a test in a package that isn't there fails" "$C" test game bogus.name
}
case_refused() {
	fresh refused
	for a in "--frames 0" "--frames -1" "--players -2" "--shot a.png --shot-at -1"; do expect 2 - "run refuses $a" "$C" run game --hidden --mute $a; done
	expect 2 "doesn't take --wibble" "build refuses what it doesn't know" "$C" build game --wibble
	expect 2 - "check does too" "$C" check game --wibble
	expect 2 - "--together and --stay don't go together" "$C" run game --together 2 --hidden --stay --frames 5
}
# Runs that end in another way than they were asked to, and options that say something else than they seem to
case_endings() {
	fresh endings
	sed -i 's/^import "engine:app"/import "core:fmt"\n&/; s/^frame :: proc.*/&\n\tif app.flag(a, "--tell") do fmt.println("frame", a.frame, a.input.mouse, a.input.text[:a.input.text_count])/' game/view/view.odin
	expect 0 - "a match is recorded" "$C" run game --hidden --mute --fast --steady --frames 60 --record a.match --do "5 hold D 40"
	cp a.match kept.match
	expect 2 "takes one of the two" "nothing is recorded of a replay" "$C" run game --hidden --frames 60 --replay a.match --record b.match
	local option; for option in --region --connect --data-dir --seed; do expect 2 "$option needs a value, and --replay is another option" "$option doesn't take the next option for its value" "$C" run game --hidden --frames 5 $option --replay a.match --record a.match; done
	expect 1 "no tick yet to save" "a recording of nothing isn't saved" "$C" run game --hidden --mute --frames 1 --record none.match
	expect 2 "would be written over" "no picture goes where the replay is read from" "$C" run game --hidden --frames 60 --replay a.match --shot ./a.match
	echo "2 key D" > script.txt
	expect 2 "would be written over" "nor where a script is" "$C" run game --hidden --frames 60 --script script.txt --shot script.txt
	expect 2 "needs a file's name" "an option isn't a file's name" "$C" run game --hidden --frames 5 --record --status
	local option; for option in --shot --record --replay --match --script; do expect 2 "argument is empty" "nor is nothing for $option" "$C" run game --hidden --frames 5 $option ""; done
	is "$(cmp a.match kept.match && ls | tr '\n' ' ')" "a.match game kept.match script.txt " "and none of them wrote anything"
	expect 0 - "a replay whose worlds come out the same" "$C" run game --hidden --mute --fast --steady --frames 50 --replay a.match --desync-check
	expect 0 '"ticks":' "one player is waited for too" "$C" run game --hidden --mute --players 1 --frames 1 --status
	local said; said=$("$C" run game --hidden --mute --frames 5 --tell --do "1 type B" --do "0 type AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAZ" --do "2 move 100 100" --do "0 move 1 1" 2>&1 | tr -d '\r')
	is "$(grep -c "^frame 1 .*\[90, 66\]" <<<"$said")" 1 "a text that's begun is ended before the next"
	is "$(grep "^frame [1-4]" <<<"$said" | cut -d'[' -f2 | cut -d']' -f1 | tr '\n' ' ')" "1, 1 100, 100 100, 100 100, 100 " "and the mouse stays where it was moved to last"
	sed -i 's/^SPEED :: 6/SPEED :: 8/' game/sim/game.odin
	expect 1 "DIFFERENT at tick" "a replay whose worlds come out otherwise has failed" "$C" run game --hidden --mute --fast --steady --frames 50 --replay a.match --desync-check
	ln a.match hard.png; mkdir -p real; cp script.txt real/; powershell -NoProfile -Command 'New-Item -ItemType Junction -Path way -Target real | Out-Null'
	expect 2 "would be written over" "nor under another name of its file" "$C" run game --hidden --frames 60 --replay a.match --shot hard.png
	expect 2 "would be written over" "nor through a folder that leads there" "$C" run game --hidden --frames 60 --script real/script.txt --record way/script.txt
	expect 2 "written twice" "and one that isn't there yet has two names too" "$C" run game --hidden --frames 60 --record real/new --shot way/NEW
	is "$(cmp a.match kept.match && ls real)" "script.txt" "and none of those wrote anything"
	# Rules that end the match, in a game that hides things from its players: Cheetah has the recording for one more frame
	printf '\n@(system) end_now :: proc(time: sim.Time) { if time.tick == 8 do sim.finish_match() }\n' >> game/sim/game.odin
	sed -i 's/sim.Owner{joined.player}/&, sim.Visibility{}/' game/sim/game.odin
	expect 0 "had come to its end" "a match that ends is recorded to its end" "$C" run game --hidden --mute --fast --steady --frames 40 --record ended.match
	expect 0 "9 ticks" "with every tick of it" "$C" replay game ended.match
	expect 0 - "and it's shown to its end" "$C" run game --hidden --mute --fast --steady --frames 40 --replay ended.match --desync-check
	echo nonsense > bad.match
	expect 1 "can't be shown: it isn't a match recording" "and says why it can't show something" "$C" run game --hidden --mute --frames 5 --replay bad.match
}
# A build that's killed while it puts its files in place, after each of them: the game runs then as well, with a view and rules
# that go together, and the next build has the whole. The rules' names stay the same, so nothing but their number tells them apart
case_killed() {
	fresh killed
	sed -i 's/^\tfor player in match.rows.*/&\n\t\tif a.frame == 6 do fmt.println("view 1 coins", player.coins)/; s/^import "engine:app"/import "core:fmt"\n&/' game/view/view.odin
	sed -i 's/sim.spawn(Player{}/sim.spawn(Player{coins = 1}/' game/sim/game.odin
	expect 0 "view 1 coins 1" "a game says which it is" "$C" run game --hidden --mute --frames 12
	local exe n was=1; exe=$(ls game/.build/*.exe | head -1)
	for n in 2 3 4 5 6 7 8; do
		sed -i "s/view [0-9]* coins/view $n coins/" game/view/view.odin; sed -i "s/coins = [0-9]*/coins = $n/" game/sim/game.odin
		[ $n -gt 4 ] && sed -i "s/\"title\": *\"[^\"]*\"/\"title\": \"Title $n\"/" game/cheetah.json # Its program is another too
		CHEETAH_CUT_AFTER=$((n > 4 ? n - 4 : n - 1)) "$C" build game >cut.txt 2>&1; local code=$?
		[ $code = 9 ] || { [ $code = 0 ] || { echo "FAILED: a build to be killed ended with $code"; cat cut.txt; }; is $((n > 3)) 1 "build $n was done before it was killed"; was=$n; continue; }
		local said; said=$("$exe" --hidden --mute --frames 12 2>&1 | grep "^view")
		is "$([ "$said" = "view $was coins $was" ] || [ "$said" = "view $n coins $n" ] && echo one)" one "a game after build $n was killed is of one build: $said"
		"$C" lower game >/dev/null # Any command finishes it
		is "$("$exe" --hidden --mute --frames 12 2>&1 | grep "^view")" "view $n coins $n" "and the next command puts the rest in place"
		is "$(ls game/.build | grep -c "staging\|publishing\|left-open\|\.old$")" 0 "with nothing left over"
		was=$n
	done
	expect 0 "view 8 coins 8" "a release" "$C" run game --release --hidden --mute --frames 12
	exe=$(ls game/.build/release/*.exe | head -1)
	sed -i "s/view [0-9]* coins/view 9 coins/" game/view/view.odin; sed -i "s/coins = [0-9]*/coins = 9/; s/coins: i32/coins: i16/" game/sim/game.odin
	CHEETAH_CUT_AFTER=1 "$C" build game --release >cut.txt 2>&1; is $? 9 "whose next build is killed"
	expect 1 "another build" "doesn't run with half of it" "$exe" --hidden --mute --frames 12
	# A journal that can't be read says nothing of what goes where: what waits there is kept
	powershell -NoProfile -Command '$f=[IO.File]::Open((Resolve-Path game/.build/publishing.json).Path,"Open","Read","None"); New-Item held -ItemType File | Out-Null; while(!(Test-Path let-go)){Start-Sleep -Milliseconds 20}; $f.Dispose()' &
	for _ in {1..300}; do [ -e held ] && break; sleep 0.05; done
	expect 1 "can't be read" "a command can't go on while its journal is locked" "$C" lower game
	touch let-go; wait $!
	"$C" lower game >/dev/null
	expect 0 "view 9 coins 9" "is whole after the next command" "$exe" --hidden --mute --frames 12
}
# What the tools start is reached from this machine alone, with nothing in the environment to say so: a port that's open to the
# network has Windows' firewall ask whoever sits there
case_near() {
	fresh near
	unset PURR_HIDDEN
	"$C" build game >/dev/null || echo "FAILED: it didn't build"
	local listens; listens() { powershell -NoProfile -Command '$ids=(Get-Process '$1').Id; (Get-NetUDPEndpoint | Where-Object { $ids -contains $_.OwningProcess }).LocalAddress; (Get-NetTCPConnection -State Listen | Where-Object { $ids -contains $_.OwningProcess }).LocalAddress' 2>/dev/null | tr -d '\r' | sort -u | tr '\n' ' '; }
	# Where a port is listened at, as soon as it is
	at_port() { powershell -NoProfile -Command 'foreach ($i in 1..100) { $at = @(Get-NetUDPEndpoint -LocalPort '$1' -ErrorAction SilentlyContinue) + @(Get-NetTCPConnection -State Listen -LocalPort '$1' -ErrorAction SilentlyContinue); if ($at) { break }; Start-Sleep -Milliseconds 100 }; $at.LocalAddress' 2>/dev/null | tr -d '\r' | sort -u | tr '\n' ' '; }
	cp -r game nearby; sed -i 's/"name": *"[^"]*"/"name": "nearby"/' nearby/cheetah.json
	local port=$((20000 + RANDOM % 20000))
	"$C" run nearby --mute --hidden --host $port --frames 3000 >run.txt 2>&1 & local id=$!
	local said="" i; for i in {1..40}; do said=$(listens nearby); [ -n "$said" ] && break; sleep 0.2; done
	is "$said" "127.0.0.1 " "a game that hosts listens to this machine alone"
	wait $id; is $? 0 "and plays"
	timeout 20 "$C" server game --run --port $((port + 1)) >server.txt 2>&1 & id=$!
	for i in {1..100}; do grep -q "listening on port" server.txt && break; sleep 0.1; done
	is "$(powershell -NoProfile -Command "(Get-NetUDPEndpoint -LocalPort $((port + 1))).LocalAddress" 2>/dev/null | tr -d '\r\n')" "127.0.0.1" "and so does a server"
	kill $id; wait $id 2>/dev/null
	"$C" rules nearby --host $((port + 2)) --frames 100000000 >rules.txt 2>&1 & id=$!
	is "$(at_port $((port + 2)))" "127.0.0.1 " "so do the rules alone"
	powershell -NoProfile -Command "Stop-Process -Force -Id (Get-NetUDPEndpoint -LocalPort $((port + 2))).OwningProcess" 2>/dev/null; wait $id # The command would leave the match behind
	# The game's own program, without the command and without --hidden. With a window that's none, so that nobody sees one
	printf 'package view\nimport "engine:app"\nState :: struct {}\n@(export) cheetah_view :: proc() -> app.View { return app.view(State, still, still, still) }\nstill :: proc(s: ^State, a: ^app.App) {}\n' > nearby/view/view.odin
	mkdir silent; cat > silent/main.odin <<'O'
package main
import "core:os"
import "core:time"
import "engine:app"
import "cheetah:match"
nothing :: proc() {}
main :: proc() {
	os.exit(app.run({name = "nearby", title = "Nearby", window = {
		open = proc(o: app.Opening) -> bool { return true }, close = nothing, devices = proc() -> (match.Input, bool) { return {}, true },
		size = proc() -> [2]f32 { return {640, 360} }, native = proc() -> rawptr { return nil }, fullscreen = proc(on: bool) {},
		begin = proc(picture: bool) {}, finish = nothing, save = proc(path: string) -> bool { return false }, show = proc() { time.sleep(10 * time.Millisecond) },
		rectangle = proc(at, size: [2]f32, color: app.Color) {}, text = proc(text: string, at: [2]f32, color: app.Color) {}, text_width = proc(text: string) -> f32 { return 0 },
	}}))
}
O
	"$C" build nearby >built.txt 2>&1 && odin build silent -out:nearby/.build/silent.exe -collection:cheetah="$F/frontend/cheetah" -collection:engine="$F/engine" -ignore-unknown-attributes >>built.txt 2>&1 || { echo "FAILED: a program with a window that's none"; cat built.txt; }
	nearby/.build/silent.exe --host $((port + 3)) --frames 100000 >silent.txt 2>&1 & id=$!
	is "$(at_port $((port + 3)))" "127.0.0.1 " "so does a program that's started by itself"
	kill $id; wait $id 2>/dev/null
	# A test, without the command
	cat > nearby/tests/game_test.odin <<O
package tests
import "core:testing"
import "core:time"
import "cheetah:match"
@(test)
hosts :: proc(t: ^testing.T) {
	m: match.Match
	if why, ok := match.start(&m, match.FOLDER, {"--host", "$((port + 4))"}); !ok do testing.fail_now(t, why)
	defer match.stop(&m)
	for _ in 0 ..< 60 { match.run_ticks(&m, 1); time.sleep(50 * time.Millisecond) }
}
O
	(cd nearby && odin test tests -out:.build/alone.exe -collection:cheetah="$F/frontend/cheetah" -collection:game=. -ignore-unknown-attributes) >tests.txt 2>&1 & id=$!
	is "$(at_port $((port + 4)))" "127.0.0.1 " "and so does a test that the command didn't start"
	wait $id; is $? 0 "which passes"
}
# A view that can't be loaded at once: something that guards the computer reads each new file first
case_late() {
	fresh late
	sed -i 's/^import "engine:app"/import "core:fmt"\nimport "core:os"\nimport "core:time"\n&/; s/^frame :: proc.*/&\n\tlate(a)/' game/view/view.odin
	cat >> game/view/view.odin <<-'O'
	late :: proc(a: ^app.App) {
		if a.frame == 10 { _ = os.write_entire_file("ready", "go"); for _ in 0 ..< 1200 { if os.exists("resume") do break; time.sleep(50 * time.Millisecond) } }
		if a.frame % 10 == 0 do fmt.println("view A", len(match.rows(a.m, game.Player)))
		if a.reloaded { fmt.println("carried", a.frame > 10); a.quit = true }
		if a.frame > 10 do time.sleep(9 * time.Millisecond)
	}
	O
	"$C" build game >/dev/null || echo "FAILED: it didn't build"
	game/.build/game.exe --hidden --fast --mute --frames 2000 > run.txt 2>&1 & local id=$!
	for _ in {1..600}; do [ -f ready ] && break; sleep 0.05; done
	sed -i 's/view A/view B/' game/view/view.odin; sed -i 's/coins: i32/coins: i16/' game/sim/game.odin
	"$C" build game >/dev/null || echo "FAILED: it didn't build again"
	mv game/.build/views/2.dll game/.build/views/reserved; touch resume
	for _ in {1..200}; do grep -q "can't be loaded" run.txt && break; sleep 0.05; done
	sleep 0.3 # A few frames without it
	mv game/.build/views/reserved game/.build/views/2.dll
	wait $id; is $? 1 "a scripted run whose view ends it early has failed"
	is "$(grep -c "it ended at frame .* of 2000: the view set .quit." run.txt)" 1 "and says so"
	is "$(grep -c "different sources\|[0-9] problems" run.txt)" 0 "and none of its frames read the match with the old one's types"
	is "$(grep -c "can't be loaded" run.txt)" 1 "a view that can't be loaded is told once"
	is "$(grep "^carried\|^view B 1" run.txt | sort -u | tr -d '\r' | head -1)" "carried true" "and it's loaded as soon as it can be"
}
# What's in .build that no build of this game made, and names that aren't as they were written
case_foreign() {
	fresh foreign
	mkdir -p game/.build/views; echo mine > game/.build/build.lock; echo mine > game/.build/views/1.pdb
	expect 0 - "a game builds" "$C" build game
	is "$(cat game/.build/build.lock game/.build/views/1.pdb | tr '\n' ' ')" "mine mine " "beside files called as its own, which stay"
	echo mine > game/.build/other.exe; echo mine > game/.build/x.cheetah-42-0.old
	sed -i 's/"name": *"[^"]*"/"name": "other"/' game/cheetah.json
	expect 1 "didn't make it" "a program of others is in the way" "$C" build game
	is "$(cat game/.build/other.exe game/.build/x.cheetah-42-0.old | tr '\n' ' ')" "mine mine " "and stays"
	rm game/.build/other.exe
	expect 0 - "another name is fine without it" "$C" build game
	mkdir faux; echo '{"name": "other", "files": {"readme.txt": "mine"}}' > faux/cheetah-package.json
	expect 1 "other files in it" "a list of files that aren't there makes no package of a folder" "$C" package game -o faux
	local names; names=$(ls game/.build/match/names-*.json | head -1)
	sed -i 's/"coins"/"mine"/' "$names"
	expect 1 "isn't as it was written" "names that were changed are found out" game/.build/other.exe --hidden --mute --frames 5
	expect 0 - "and written anew by a build" "$C" run game --hidden --mute --frames 5
	local views; views=$(ls game/.build/views)
	sed -i 's/^cheetah_view :: proc()/cheetah_view :: proc(more: int = 42)/' game/view/view.odin
	expect 1 "cheetah_view" "a view that could take something isn't one" "$C" build game
	is "$(ls game/.build/views)" "$views" "and leaves nothing of itself"
	rm -r game/view
	expect 0 - "a game that lost its view builds" "$C" build game
	is "$(ls game/.build/other.exe game/.build/live.json 2>/dev/null)" "" "and has no program then that would miss it"
}
# The packages that games import, from another folder: a program is made again when they change, and when Odin does
case_engine() {
	fresh engine
	mkdir home; cp -r "$F"/{frontend,engine} home/
	export CHEETAH_ODIN; CHEETAH_ODIN=$(cygpath -m "$PWD/home")
	expect 0 "^program" "a game builds with the packages of the folder it's told" "$C" build game
	is "$("$C" build game | grep -c "^program")" 0 "and keeps its program while nothing changes"
	is "$(grep -cF "$(odin version | tr -d '\r' | grep -o 'version .*')" game/.build/game.exe.made-of)" 1 "that's of this Odin"
	echo '// Another' >> home/engine/app/window.odin
	expect 0 "^program" "a change in the engine makes another" "$C" build game
	echo '// Another' >> home/frontend/cheetah/match/match.odin
	expect 0 "^program" "and so does one in the frontend" "$C" build game
}
CASES="${*:-engine package names failures arguments obstacles release reports refused pairs races strangers unasked commands killed late foreign endings near}" # Or those that are named
for c in $CASES; do ( "case_$c" > "$T/$c.txt" 2>&1; echo "end $c" >> "$T/$c.txt" ) & done
wait
for c in $CASES; do # A case that ended halfway, or that checked nothing
	grep -q "^end $c$" "$T/$c.txt" || echo "FAILED: $c didn't get to its end" >> "$T/$c.txt"
	grep -q "^ok" "$T/$c.txt" || echo "FAILED: $c checked nothing" >> "$T/$c.txt"
	sed -i '/^end /d' "$T/$c.txt"
done
for c in $CASES; do cat "$T/$c.txt"; done
if grep -q "^FAILED" "$T"/*.txt; then exit 1; fi
[ -n "$1" ] || echo "host: all $(cat "$T"/*.txt | grep -c '^ok') as expected"
