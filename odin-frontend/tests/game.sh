#!/usr/bin/env bash
# `game.sh raylib` or `game.sh sdl3`: that arena (../game-raylib, ../game-sdl3) as its players and makers have it, in a copy: its own tests, the editor's round trip to
# the level's source, two programs in one match over a bad network, and the package, run elsewhere. Pictures for a look are
# left in .build/game-raylib-test or .build/game-sdl3-test.
cd "$(dirname "$0")/.." || exit 1
cheetah=$PWD/.build/cheetah.exe
here=$PWD; library=${1:-raylib}; from=$here/../game-$library; odin build tests/pictures -out:.build/pictures-$library.exe || exit 1
case $library in raylib) name=arena; parts=("raylib|Ramon Santamaria" "raylib-parts|Dominic Szablewski") ;; sdl3) name=arena-sdl3; parts=("sdl3|Sam Lantinga") ;; *) echo "raylib or sdl3?"; exit 2 ;; esac
out=$PWD/.build/game-$library-test; seen=$(cygpath -m "$out")
rm -rf "$out"
mkdir -p "$out/arena/sim" "$out/elsewhere"
cp -r "$from"/{sim,view,tests,assets,cheetah.json} "$out/arena/"
cd "$out/arena" || exit 1
"$cheetah" build > "$out/build.txt" 2>&1 || { cat "$out/build.txt"; exit 1; }
game=.build/$name.exe
failed=0
say() { if [ "$1" = 0 ]; then echo "  fine  $2"; else echo "  WRONG $2"; failed=1; fi; }

"$cheetah" test > "$out/tests.txt" 2>&1 & tests=$!
timeout 60 "$cheetah" run --hidden --auto --together 2 --latency 60 --jitter 10 --loss 3 --frames 900 --do "20 key F3" --do "880 shot $seen/together.png" > "$out/together.txt" 2>&1; together=$?
wait $tests; tests=$?
( timeout 60 $game --hidden --fast --steady --seed 3 --frames 9000 --do "20 key B" --do "20 key F3" --do "6000 shot $seen/cards.png" --do "8990 shot $seen/over.png" > "$out/play.txt" 2>&1 ) & play=$!
# Placing, choosing, removing; then saving, going back in time, a number typed, a switch, and on from there
timeout 60 $game --hidden --fast --steady --seed 7 --editor --frames 420 \
    --do "60 click 1018 171" --do "80 click 640 400" --do "85 click 500 300" --do "95 click 1190 171" --do "110 click 500 300" \
    --do "120 click 1190 119" --do "130 click 700 480" --do "150 click 1018 93" --do "160 click 640 330" --do "190 shot $seen/placed.png" \
    --do "200 click 1190 223" --do "230 click 40 93" --do "240 drag 330 119 150 119" --do "270 shot $seen/back.png" --do "280 click 290 93" \
    --do "300 click 280 395" --do "306 type 9" --do "310 key Enter" --do "330 click 280 473" --do "400 shot $seen/tuned.png" > "$out/editor.txt" 2>&1; editor=$?
wait $play; play=$?
say $tests "$(grep -o 'Finished [0-9]* tests' "$out/tests.txt" || echo "the game's own tests")"
say $together "two in one match, 60 ms away, losing 3%"
[ -s "$out/together.png" ] && [ -s "$out/together-2.png" ]; say $? "...with a picture each"
! grep -i 'relay\|a room' "$out/together.txt"; say $? "...and no relay was asked for a room"
say $play "a round of 9000 frames"
say $editor "the editor's session"
pillars() { grep -o '{[-0-9.]*, [-0-9.]*}' "$1" | sort; }
diff <({ pillars "$from/sim/level.odin"; echo '{20.5, 23}'; } | sort) <(pillars sim/level.odin); say $? "the level it saved has its pillar beside all the others, where they were"
"$here/.build/pictures-$library.exe" "$from/tests/pictures" "$seen" > "$out/pictures.txt"; say $? "each picture shows what it did: $(tr '\n' ' ' < "$out/pictures.txt")"
mkdir -p "$out/swapped"; cp "$out"/{placed,back,tuned,over}.png "$out/swapped/"; cp "$out/over.png" "$out/swapped/cards.png"
! "$here/.build/pictures-$library.exe" "$from/tests/pictures" "$seen/swapped" > "$out/swapped.txt" && [ "$(grep -c 'another picture' "$out/swapped.txt")" = 1 ]; say $? "...and another one would be noticed"
# A number that's none, typed as a pillar's place; and another match's level, which goes to where that match is from
cp -r "$out/arena" "$out/other"; cp sim/level.odin "$out/before.odin"
timeout 60 $game --hidden --fast --steady --seed 7 --editor --frames 200 --do "60 click 1018 171" --do "80 click 540 300" --do "90 click 1018 93" --do "100 click 540 290" \
    --do "110 click 1110 316" --do "116 type 1e50" --do "122 key Enter" --do "140 click 1190 223" --do "190 shot $seen/typed.png" > "$out/typed.txt" 2>&1; typed=$?
[ $typed = 0 ] && grep -q "1e50 isn't a number for this" "$out/typed.txt" && grep -q "Saved 9 pillars" "$out/typed.txt" && ! grep -qi 'nan\|inf' sim/level.odin; say $? "a number too large is told, and no level is broken by it"
cp "$out/before.odin" sim/level.odin
timeout 60 $game --match "$seen/other/.build/match" --hidden --fast --steady --seed 7 --editor --frames 200 --do "60 click 1018 171" --do "80 click 540 300" --do "140 click 1190 223" > "$out/other.txt" 2>&1; say $? "another match beside this program"
cmp -s "$out/before.odin" sim/level.odin && ! cmp -s "$out/before.odin" "$out/other/sim/level.odin"; say $? "...whose level is saved where that one's from"
"$cheetah" test the_level_is_as_the_editor_writes_it a_match_begins_with_its_level > "$out/again.txt" 2>&1; say $? "and the next match begins with it"

"$cheetah" package -o "$seen/package" > "$out/package.txt" 2>&1; say $? "the package"
(cd "$out/elsewhere" && timeout 60 ../package/$name.exe --hidden --bench --crowd 600 --auto --frames 1200 --seed 7 --shot crowd.png --shot-at 1100 > ../bench.txt 2>&1); say $? "...runs in another folder: $(cat "$out/bench.txt")"
[ -z "$(find "$out/package" -name '*.odin' -o -name '*.purr' -o -name '*.pdb')" ]; say $? "...and has no sources in it"
licensed() { local of; for of in "cheetah|Romer Intelligence" "musl|Rich Felker" "litenetlib|Ruslan Pyrch" "mingw-w64|mingw-w64 project" "${parts[@]}" "odin|Ginger Bill" "microui|rxi" "cheetah-odin|Dmitry Vrublevsky" "musl|David Schultz" "musl|Sun Microsystems"; do grep -q "${of#*|}" "$out/package/licenses/${of%|*}.txt" || return 1; done; }
licensed; say $? "...and the licenses of what's in it"
python - "$out/package" "${out%/odin-frontend/*}" "$(odin root)" "$USERNAME" <<'P'; say $? "...and nothing of this machine's folders"
import sys, pathlib
files = [f for f in pathlib.Path(sys.argv[1]).rglob('*') if f.suffix in ('.exe', '.dll')]
words = [w.lower().encode() for a in sys.argv[2:] for w in {a.rstrip('/\\'), a.rstrip('/\\').replace('\\', '/'), a.rstrip('/\\').replace('/', '\\')} if len(w) > 3]
said = [(f.name, w) for f in files for w in words if w in f.read_bytes().lower()]
if said: print(said)
sys.exit(bool(said) or len(files) < 2)
P
[ $failed = 0 ] || tail -n 5 "$out"/*.txt
exit $failed
