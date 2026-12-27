#!/usr/bin/env bash
# Several programs in one match over a poor network, all on this machine: each player walks as a script says, the others guess
# what they will do, and find out that they were wrong. What each of them recorded has to be the same match, tick by tick, and
# to come out the same when it's played again. No relay is asked for anything. Then tests/games/net, as a packaged game: who is
# told what, what is heard twice, and who comes late or leaves early.
cd "$(dirname "$0")/.." || exit 1
cheetah=$PWD/.build/cheetah.exe; out=$PWD/.build/net-test; mkdir -p "$out"
rm -rf .build/net-test/*.match .build/net-test/*.txt .build/net-test/net # A program that was killed leaves files in it that no package has
here=$PWD
cd ../game-raylib || exit 1
walk=(--do "30 hold D 40" --do "90 hold S 25" --do "130 hold A 60" --do "210 hold W 30" --do "260 hold D 20" --do "300 hold S 50" --do "380 hold W 45" --do "440 hold A 30" --do "500 hold D 80" --do "600 hold W 20")
timeout 100 "$cheetah" run --hidden --together 3 --latency 75 --jitter 18 --loss 5 --desync-check --frames 1500 --status "${walk[@]}" --record "$out/n.match" > "$out/net.txt" 2>&1 || { cat "$out/net.txt"; exit 1; }
failed=0
say() { if [ "$1" = 0 ]; then echo "  fine  $2"; else echo "  WRONG $2"; failed=1; fi; }
"$cheetah" replay "$out/n.match" "$out/n-2.match" "$out/n-3.match" > "$out/same.txt" 2>&1; say $? "three recordings of one match: $(grep -o 'MATCH: [0-9]* ticks' "$out/same.txt" | tr '\n' ' ')"
for n in 2 3; do "$cheetah" replay "$out/n-$n.match" > "$out/replay-$n.txt" 2>&1; say $? "program $n's own comes out the same again: $(grep -o 'SAME: [0-9]* ticks' "$out/replay-$n.txt")"; done
for n in 1 2; do "$cheetah" run --hidden --fast --steady --desync-check --frames 200 --seed $n --record "$out/alone-$n.match" > "$out/alone-$n.txt" 2>&1 || { cat "$out/alone-$n.txt"; exit 1; }; done
! "$cheetah" replay "$out/alone-1.match" "$out/alone-2.match" > "$out/other.txt" 2>&1 && grep -q "ANOTHER MATCH" "$out/other.txt"; say $? "two that aren't of one match are told apart"
lines=$(grep '^{' "$out/net.txt")
[ "$(wc -l <<< "$lines")" = 3 ]; say $? "each says how it was"
[ "$(grep '"server":false' <<< "$lines" | grep -c '"ran_again":[1-9][0-9][0-9]')" = 2 ]; say $? "both guests guessed wrong and ran ticks again: $(grep '"server":false' <<< "$lines" | grep -o '"ran_again":[0-9]*' | tr '\n' ' ')"
! grep -v '"resyncs":0,"world_resends":0,"repairs":0,"disconnects":0' <<< "$lines"; say $? "no world came out otherwise than the server's"
! grep -i 'relay\|a room' "$out/net.txt"; say $? "no relay was asked"
cd "$here" || exit 1
number() { grep '^NET' "$out/$1.txt" | grep -o "\"$2\": [0-9]*" | grep -o '[0-9]*$'; } # Of a program's own account
player() { grep "^PLAYER Player_Id{_ = $2}" "$out/$1.txt" | cut -d' ' -f5-; }
keys=(--do "30 hold D 40" --do "90 hold D 25" --do "130 key Space" --do "210 hold D 30" --do "300 hold D 50")
poor=(--hidden --latency 75 --jitter 18 --loss 5 --status "${keys[@]}")
# The same game with no secrets: everyone's input goes to everyone, and all can record
rm -rf "$out/open"; mkdir -p "$out/open"; cp -r tests/games/net/{sim,view,cheetah.json} "$out/open/"
sed -i 's/, seen) \/\/ SECRET/)/; s/, sim.Visibility{sim.create_group(mine)}) \/\/ SECRET/)/; /sim.restrict(/d; /seen: sim.Visibility/d; /mine := /d' "$out/open/sim/net.odin"
"$cheetah" build "$out/open" > "$out/open.txt" 2>&1 & built=$!
"$cheetah" package tests/games/net -o "$out/net" > "$out/package.txt" 2>&1; packaged=$?
wait $built; say $? "the game without secrets builds"
[ $packaged = 0 ]; say $? "the packaged game"
unset PURR_HIDDEN PURR_RELAY # As a player has it: --hidden alone has to keep it here
game=$out/net/net.exe
timeout 100 "$cheetah" run "$out/open" --together 2 "${poor[@]}" --frames 1000 --record "$out/o.match" > "$out/o.txt" 2>&1 & open=$!
for try in 1 2; do # A guest that keeps losing pieces of the world may never run ahead, and then nothing is guessed: that's no fault, but tests nothing
port=$((20000 + RANDOM % 20000))
timeout 100 "$game" "${poor[@]}" --host $port --frames 3400 > "$out/h.txt" 2>&1 & host=$!
timeout 100 "$game" "${poor[@]}" --connect 127.0.0.1:$port --frames 2200 > "$out/a.txt" 2>&1 & a=$!
timeout 100 "$game" "${poor[@]}" --connect 127.0.0.1:$port --frames 1000 > "$out/b.txt" 2>&1 & b=$!
wait $b; left=$?
timeout 100 "$game" "${poor[@]}" --connect 127.0.0.1:$port --frames 1000 --record "$out/c.match" > "$out/c.txt" 2>&1; late=$?
wait $a; stayed=$?
wait $host; hosted=$?
[ "$(number a guesses)" -gt 0 ] && break
done
[ $stayed = 0 ] && [ $left = 0 ]; say $? "two guests play and leave before the end"
say $hosted "and the host goes on without them"
[ $late = 1 ] && grep -q "record it where it's hosted" "$out/c.txt" && grep -q '"disconnects":0' "$out/c.txt"; say $? "one comes later, and is told why a guest can't record a match with secrets"
for n in a b c; do
	[ "$(number $n hands),$(number $n purses),$(number $n strangers)" = 1,1,0 ]; say $? "guest $n is told its own hand and purse, and nobody else's"
	# One that the world is still sent to again, piece by lost piece, doesn't run ahead yet
	if [ "$(number $n guesses)" -gt 0 ]; then say 0 "it guessed another's input with @(extrapolate), for $(number $n guesses) ticks"
	else [ $n != a ] && grep -q '"ran_again":0,' "$out/$n.txt"; say $? "it never ran ahead this time, so it had nothing to guess"; fi
	# In a match with secrets the server repairs what a guest guessed of them, and Cheetah can tell a shown event again after that
	[ "$(number $n shown_twice)" -le $(($(number $n repairs) > 0 ? 8 : 0)) ] && [ "$(number $n shown)" -gt 5 ]; say $? "a shown event is heard once ($(number $n shown) of them, $(number $n shown_twice) again, $(number $n repairs) repairs)"
	[ "$(number $n verified_twice)" = 0 ] && [ "$(number $n verified)" -gt 5 ] && [ "$(number $n plain_verified)" -gt 5 ]; say $? "and so is every verified one of both kinds ($(number $n verified) and $(number $n plain_verified))"
	[ "$(number $n sure)" = 0 ] && { [ "$(number $n behind)" -gt 100 ] || grep -q '"ran_again":0,' "$out/$n.txt"; }; say $? "the world the server has confirmed has no guess in it, and is behind ($(number $n behind) frames)"
	[ "$(number $n missed)" -le 1 ]; say $? "neither is heard without the other" # The last can come in halves as it ends
done
[ $(($(number a plain_twice) + $(number b plain_twice) + $(number c plain_twice))) -gt 0 ]; say $? "a plain event is heard again when it comes out otherwise"
most=$(number h present) # Three, or four when one that left was still there as the next came
[ "$most" -ge 3 ] && [ "$(number h hands),$(number h purses),$(number h guesses)" = "$most,$most,0" ]; say $? "the host has them all, and never guessed"
[ "$(grep -c ^PLAYER "$out/h.txt")" = 1 ]; say $? "who left is gone"
[ "$(sed -n 's/.*told=//p' <<< "$(player h 1)")" -gt 0 ]; say $? "@(on, each) came to a player from an event for all"
wait $open; say $? "with no secrets"
[ "$(grep '^NET {"server": false' "$out/o.txt" | grep -c '"shown_twice": 0, .*"verified_twice": 0,')" = 1 ]; say $? "where a shown event is heard once, whatever was guessed"
"$cheetah" replay "$out/open" "$out/o.match" "$out/o-2.match" > "$out/o-same.txt" 2>&1; say $? "both programs record one match: $(grep -o 'MATCH: [0-9]* ticks' "$out/o-same.txt" | tr '\n' ' ')"
grep -A3 '"server": false' "$out/o.txt" | grep -q '^PLAYER Player_Id{_ = 1}.*guessed=[1-9].*aim=7 names=321'; say $? "an absolute field stays while its player is guessed"
grep '"server": true' "$out/o.txt" | grep -q '"screens": [1-9].*"present": 2'; say $? "and the host knows when a guest saw what they saw"
! grep -i 'relay\|a room' "$out"/{h,a,b,c,o}.txt; say $? "none of all these asked a relay"
exit $failed
