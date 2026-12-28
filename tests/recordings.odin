// What `match.recorded_ticks` makes of a recording's bytes, whole, cut off or no recording at all. No match runs here:
// the bytes are written by hand, as Cheetah lays them out (purr/recording.h).
package tests

import "base:runtime"
import "cheetah:match"
import "core:testing"

@(private = "file")
put :: proc(to: ^[dynamic]u8, n: u32) {append(to, u8(n), u8(n >> 8), u8(n >> 16), u8(n >> 24))}

// Three sections of 5, 0 and 9 bytes and the ticks 7 and 8. `version` 3 is written as a match runs, and has no count
@(private = "file")
recording_of :: proc(version: u8) -> []u8 {
	all := make([dynamic]u8)
	append(&all, "PURRTIME")
	append(&all, version)
	for len(all) < 68 do append(&all, 0)
	for size in ([]u32{5, 0, 9}) {
		put(&all, size)
		for _ in 0 ..< size do append(&all, 0xEE)
	}
	if version == 2 do put(&all, 2)
	for tick in ([]u32{7, 8}) {
		put(&all, 20)
		put(&all, tick)
		for _ in 0 ..< 16 do append(&all, u8(tick))
	}
	return all[:]
}

@(test)
recordings :: proc(t: ^testing.T) {
	context.allocator = kept()
	for version in ([]u8{2, 3}) {
		data := recording_of(version)
		ticks, ok := match.recorded_ticks(data, context.allocator)
		testing.expect(t, ok && len(ticks) == 2)
		testing.expect(t, len(ticks[7]) == 20 && ticks[7][4] == 7 && len(ticks[8]) == 20 && ticks[8][19] == 8)
	}
	// One that was cut off is none, wherever that is. One that a match was still writing has the ticks until there
	whole, streamed := recording_of(2), recording_of(3)
	HEAD :: 68 + 3 * 4 + 5 + 0 + 9
	TICK :: 4 + 20
	for size in 0 ..< len(whole) {
		_, ok := match.recorded_ticks(whole[:size], context.allocator)
		testing.expectf(t, !ok, "the first %d bytes are taken for a recording", size)
	}
	for size in 0 ..< len(streamed) {
		ticks, ok := match.recorded_ticks(streamed[:size], context.allocator)
		testing.expectf(t, ok == (size >= HEAD), "the first %d bytes of one that's written: %v", size, ok)
		testing.expectf(t, !ok || len(ticks) == (size - HEAD) / TICK, "%d ticks in %d bytes", len(ticks), size)
	}
	other := recording_of(2)
	other[0] = 'p'
	_, ok := match.recorded_ticks(other, context.allocator)
	testing.expect(t, !ok)
	_, ok = match.recorded_ticks(recording_of(4), context.allocator)
	testing.expect(t, !ok)
	// A size that says more than there is
	huge := recording_of(2)
	runtime.mem_copy(&huge[68], &[4]u8{0xFF, 0xFF, 0xFF, 0xFF}, 4)
	_, ok = match.recorded_ticks(huge, context.allocator)
	testing.expect(t, !ok)
}
