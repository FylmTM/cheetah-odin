// Time travel, recordings and checkpoints: going back in a match that runs, keeping one to show it again, and saving one
// to go on from later.
package match

import "core:fmt"
import "core:os"
import "core:slice"
import "core:strings"

// Keeps the worlds of the last seconds and records the match, so it can be paused, stepped and taken back.
keep :: proc(m: ^Match, seconds: f32) {
	if runs(m) do m.api.travel_keep(m.handle, seconds)
}

pause :: proc(m: ^Match, paused := true) -> bool {
	if !runs(m) || !m.api.pause(m.handle, paused) do return false
	if !paused do m.stepped = 0 // Pausing what's paused leaves a step that's on its way
	return true
}

// The next frame shows it: what's read before that is still of the tick shown until then.
step :: proc(m: ^Match) -> bool {
	if !runs(m) do return false
	from := int(travel(m).shown) + 1
	if !moves(m, m.api.step(m.handle)) do return false
	m.stepped = from
	return true
}

show :: proc(m: ^Match, tick: int) -> bool {
	if !runs(m) || tick < 0 || tick > int(max(u32)) || !m.api.show(m.handle, u32(tick)) do return false
	m.stepped = 0
	return moves(m, true)
}

@(private)
moves :: proc(m: ^Match, ok: bool) -> bool {
	m.moved |= ok
	return ok
}

// Goes on from the tick shown: those after it are let go.
continue_from_here :: proc(m: ^Match) -> bool {
	if !runs(m) || !m.api.continue_(m.handle) do return false
	m.stepped = 0
	return true
}

// ---------------------------------------------------------------------------------------------------------- recordings

// Everything that went into the match, for `replay` on this machine or another.
recording :: proc(m: ^Match, allocator := context.allocator) -> []u8 {
	if !runs(m) do return nil
	size: u32
	data := m.api.recording(m.handle, &size)
	if data == nil do return nil
	return slice.clone(data[:size], allocator)
}

save_recording :: proc(m: ^Match, path: string) -> bool {
	data := recording(m, context.temp_allocator)
	return data != nil && os.write_entire_file(path, data) == nil
}

// The ticks of a recording, each as the match kept it: what went in and what came of it. Two programs that were in one
// match have the same ones, but for those from before one of them came.
recorded_ticks :: proc(data: []u8, allocator := context.temp_allocator) -> (ticks: map[u32][]u8, ok: bool) {
	next :: proc(data: []u8, at: ^int) -> (n: u32, ok: bool) {
		if at^ < 0 || at^ + 4 > len(data) do return
		n = u32(data[at^]) | u32(data[at^ + 1]) << 8 | u32(data[at^ + 2]) << 16 | u32(data[at^ + 3]) << 24
		at^ += 4
		return n, true
	}
	HEAD :: 68 // Whose match it is. Then come its layout and its first world, packed and raw, each behind its size
	if len(data) < HEAD + 4 || string(data[:8]) != "PURRTIME" || data[8] != 2 && data[8] != 3 do return
	at := HEAD
	for _ in 0 ..< 3 {
		at += int(next(data, &at) or_return)
		if at > len(data) do return
	}
	streamed := data[8] == 3 // Written as the match ran, to a size of 0, or as far as it came
	count := max(u32) if streamed else next(data, &at) or_return
	ticks = make(map[u32][]u8, allocator)
	for _ in 0 ..< count {
		size, there := next(data, &at)
		if streamed && (!there || size == 0 || at + int(size) > len(data)) do break
		if !there do return
		from := at
		tick := next(data, &at) or_return
		at = from + int(size)
		if size < 16 || at > len(data) do return
		ticks[tick] = data[from:at]
	}
	return ticks, true
}

// Shows a recording, paused at its first tick. Each tick is made again and its world checked: travel().differs says the
// first that came out otherwise.
replay :: proc(m: ^Match, data: []u8) -> (why: string, ok: bool) {
	if !runs(m) do return NOT_STARTED, false
	if m.api.replay(m.handle, raw_data(data), u32(len(data))) do return "", moves(m, true)
	t := travel(m)
	return fmt.tprint(text_of(t.refused[:])), false
}

// The same for a match that has only just started, and it plays
watch :: proc(m: ^Match, data: []u8) -> (why: string, ok: bool) {
	keep(m, 1)
	frame(m, 1.0 / 60, &Input{}, {1, 1}) // There's no match to leave for a recording before its first frame
	if refusal, shows := replay(m, data); !shows do return refusal, false
	pause(m, false)
	return "", true
}

// Plays a recording to its end at once and compares every tick's world with the recorded one
check_recording :: proc(m: ^Match, data: []u8) -> (t: Travel, why: string, ok: bool) {
	if refusal, shows := watch(m, data); !shows do return travel(m), refusal, false
	t = travel(m)
	show(m, int(t.last))
	return travel(m), "", true
}

replay_end :: proc(m: ^Match) {
	if !runs(m) do return
	m.api.replay_end(m.handle)
	m.moved = true
}

// --------------------------------------------------------------------------------------------------------- checkpoints

// `said` is what came of it, in words
save_checkpoint :: proc(m: ^Match, folder, name: string) -> (said: string, ok: bool) {
	return checkpoint(m, m.api.checkpoint_save, folder, name)
}

// The match goes on from there, also in a later run and, as far as the types still fit, in a newer build
load_checkpoint :: proc(m: ^Match, folder, name: string) -> (said: string, ok: bool) {
	said, ok = checkpoint(m, m.api.checkpoint_go, folder, name)
	return said, moves(m, ok)
}

@(private)
checkpoint :: proc(
	m: ^Match,
	call: proc "c" (e: Handle, folder, name: cstring, out: ^Checkpoint) -> bool,
	folder, name: string,
) -> (
	said: string,
	ok: bool,
) {
	if !runs(m) do return NOT_STARTED, false
	if strings.contains_rune(folder, 0) || strings.contains_rune(name, 0) {
		return "a checkpoint's name can't have a zero character in it", false
	}
	out: Checkpoint
	ok = call(
		m.handle,
		strings.clone_to_cstring(folder, context.temp_allocator),
		strings.clone_to_cstring(name, context.temp_allocator),
		&out,
	)
	return fmt.tprint(text_of(out.said[:])), ok
}
