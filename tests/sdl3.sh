#!/bin/bash
# `cheetah dev` with a game that draws with SDL3: its view, its State, its rules, its sprites and its shaders change while it runs,
# and what the graphics card holds for the view goes on from one build to the next. Then the example in engine/sdl3/sdl3.odin, and the same
# frame with both drivers.
cd "$(dirname "$0")/.." || exit 1
C="$PWD/.build/cheetah.exe"; T="$PWD/.build/sdl3-test"; G="$T/game"; L="$T/log.txt"; seen=$(cygpath -m "$T")
rm -rf "$PWD/.build/sdl3-test"; mkdir -p "$G"
cp -r game-sdl3/{sim,view,assets,cheetah.json} "$G/"
cat > "$G/view/watch.odin" <<'O'
package view
import "core:fmt"
WORD :: "one"
Watch :: struct { frames: int, atlas, screen, buffer: rawptr }
watch :: proc(w: ^Watch) {
	w.frames += 1
	if w.frames == 5 do fmt.eprintln("WATCH begun")
	if w.frames < 5 do return
	if a.reloaded do fmt.eprintfln("WATCH view %s on=%v kept=%v", WORD, w.frames > 5, w.atlas == s.art.atlas.handle && w.screen == s.scene.screen && w.buffer == s.scene.stream.buffer)
	if a.assets_changed do fmt.eprintfln("WATCH assets new=%v", w.screen != s.scene.screen)
	w.atlas, w.screen, w.buffer = s.art.atlas.handle, s.scene.screen, s.scene.stream.buffer
}
O
sed -i 's/^State :: struct {$/&\n\twatch: Watch,/; s/^\tscene_draw(&s.scene)$/&\n\twatch(\&s.watch)/' "$G/view/view.odin"
"$C" dev "$G" --hidden --mute --auto --crowd 100 2>"$L" >"$L.out" & D=$!
trap 'kill $D 2>/dev/null' EXIT
failed=0; SEEN=0
expect() { # what the log has to say, what this step is
	for _ in $(seq ${3:-600}); do
		if tail -c +$((SEEN + 1)) "$L" | grep -q "$1"; then echo "fine: $2"; SEEN=$(stat -c %s "$L"); return; fi
		sleep 0.02
	done
	echo "FAILED: $2: nothing says '$1'"; tail -c +$((SEEN + 1)) "$L" | head -20; failed=1; SEEN=$(stat -c %s "$L")
	[ "$2" = "the game begins" ] && exit 1
}
change() { local n; for n in $(seq 100); do sed -i "$@" 2>/dev/null && return; sleep 0.02; done; sed -i "$@"; } # The compiler may be reading it
expect "WATCH begun" "the game begins" 1800
change 's/WORD :: "one"/WORD :: "two"/' "$G/view/watch.odin";           expect "WATCH view two on=true kept=true" "the view changes, and keeps its textures, buffers and shaders"
change 's/^\twatch: Watch,/\tmore: [5]f32,\n&/; s/^\tclock: .*/&\n\textra: map[int]int,/' "$G/view/view.odin"
                                                                        expect "WATCH view two on=true kept=true" "its State gets fields"
change 's/player_speed = [0-9.]*/player_speed = 9/' "$G/sim/arena.odin"; change 's/^@(component) Pos .*/&\n@(component) Unused :: struct { x: f32 }/' "$G/sim/arena.odin"
change 's/"two"/"three"/' "$G/view/watch.odin";                         expect "WATCH view three on=true" "the rules and the view change together"
touch "$G/assets/shaders/screen.fragment.dxil" "$G/assets/shaders/screen.fragment.spv"
                                                                        expect "WATCH assets new=true" "a shader is loaded again"
printf broken > "$G/assets/shaders/screen.fragment.dxil";               expect "a fragment shader isn't right\|pipeline can't be made" "a broken one is said"
cp game-sdl3/assets/shaders/screen.fragment.dxil "$G/assets/shaders/"; expect "WATCH assets new=true" "...and put right"
change 's/"three"/nope/' "$G/view/watch.odin";                          expect "watch.odin(.*Error" "a mistake in the view is said"
change 's/nope/"four"/' "$G/view/watch.odin";                           expect "WATCH view four on=true kept=true" "it's put right, and nothing was lost"
kill -0 $D 2>/dev/null || { echo "FAILED: it ended"; failed=1; }
grep -i "anew\|can't be carried\|stopped" "$L" && { echo "FAILED: the State wasn't kept"; failed=1; }
kill $D; wait $D 2>/dev/null

# A new game, and then the view that engine/sdl3/sdl3.odin shows in its place
"$C" new "$T/shown" --graphics sdl3 > /dev/null; 
timeout 60 "$C" run "$T/shown" --hidden --mute --steady --seed 3 --frames 200 --do "5 hold D 80" --do "150 shot $seen/new.png" > "$T/new.txt" 2>&1 && [ -s "$T/new.png" ] && echo "fine: a new game with SDL3 runs" || { echo "FAILED: a new game with SDL3"; cat "$T/new.txt"; failed=1; }
mkdir -p "$T/shown/assets"; cp game-sdl3/assets/atlas.png "$T/shown/assets/"
sed -n '/^\/\/\tpackage view/,/^\/\/\tstop ::/ s/^\/\/\t\{0,1\}//p' engine/sdl3/sdl3.odin > "$T/shown/view/view.odin"
timeout 60 "$C" run "$T/shown" --hidden --mute --frames 5 > "$T/shown.txt" 2>&1 && echo "fine: the example in engine/sdl3/sdl3.odin runs" || { echo "FAILED: the example in engine/sdl3/sdl3.odin"; cat "$T/shown.txt"; failed=1; }

cd game-sdl3 || exit 1
for driver in direct3d12 vulkan; do
	SDL_GPU_DRIVER=$driver timeout 60 "$C" run --hidden --mute --steady --seed 7 --frames 200 --shot "$seen/$driver.png" > "$T/$driver.txt" 2>&1 || { echo "FAILED: with $driver"; cat "$T/$driver.txt"; failed=1; }
done
cmp -s "$T/direct3d12.png" "$T/vulkan.png" && echo "fine: Direct3D 12 and Vulkan draw the same picture" || { echo "FAILED: Direct3D 12 and Vulkan differ"; failed=1; }
diff -rq sim ../game-raylib/sim && diff -q tests/arena_test.odin ../game-raylib/tests/arena_test.odin && echo "fine: both arenas have the same rules and tests" || { echo "FAILED: the two arenas' rules or tests differ"; failed=1; }
[ $failed = 0 ] && echo "sdl3: every change arrived, and both drivers draw the same"
exit $failed
