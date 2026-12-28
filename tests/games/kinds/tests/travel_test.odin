#+feature dynamic-literals
// Time travel and checkpoints: a match that goes back and on comes out the same.
package tests

import "cheetah:match"
import "cheetah:sim"
import "core:fmt"
import "core:os"
import "core:testing"
import game "game:sim"

// The world a paused match shows at its last tick, once that's `tick`
@(private)
hash_at :: proc(t: ^testing.T, m: ^match.Match, tick: int, input: ^match.Input, loc := #caller_location) -> u64 {
	for _ in 0 ..< 60 {
		if int(match.travel(m).last) < tick do match.run_ticks(m, 1, input)
	}
	testing.expect(t, match.pause(m), loc = loc)
	match.run_ticks(m, 1)
	testing.expect_value(t, int(match.travel(m).last), tick, loc = loc)
	testing.expect(t, match.show(m, tick), loc = loc)
	match.run_ticks(m, 1)
	at := match.travel(m)
	testing.expect_value(t, int(at.shown), tick, loc = loc)
	testing.expect(t, at.hash != 0, loc = loc)
	return at.hash
}

@(private)
go_back :: proc(t: ^testing.T, m: ^match.Match, tick: int, loc := #caller_location) {
	testing.expect(t, match.show(m, tick), loc = loc)
	match.run_ticks(m, 1)
	testing.expect(t, match.continue_from_here(m), loc = loc)
	match.pause(m, false)
}

// The same ticks again, after they went otherwise in between, come out the same
@(test)
goes_back_and_on :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m, {"--seed", "7"}) do return
	defer done(t, &m)
	match.keep(&m, 10)
	right, left: match.Input
	match.key_set(&right, .D, true)
	match.key_set(&left, .A, true)
	match.run_ticks(&m, 30, &right)
	tick := int(match.travel(&m).last) + 20
	good := hash_at(t, &m, tick, &right)
	aim := match.singleton(&m, game.Heard).move
	go_back(t, &m, tick - 15)
	testing.expect(t, hash_at(t, &m, tick, &left) != good)
	testing.expect(t, match.singleton(&m, game.Heard).move.x < aim.x)
	go_back(t, &m, tick - 15)
	testing.expect_value(t, hash_at(t, &m, tick, &right), good)
	testing.expect_value(t, match.singleton(&m, game.Heard).move, aim)
}

// A checkpoint in a file is the whole match at its tick: another one goes on from it, with the same player, and comes
// to the same
@(test)
keeps_checkpoints :: proc(t: ^testing.T) {
	folder := fmt.tprintf("%s/checkpoints", match.FOLDER)
	os.make_directory(folder)
	right: match.Input
	match.key_set(&right, .D, true)
	// Copied, for a match's own values are gone after it
	told :: proc(m: ^match.Match) -> string {
		rows := match.rows(m, game.More)
		more := rows[0].component if len(rows) == 1 else game.More{}
		open := fmt.tprint(sim.cell(more.open, {-300, 5}), sim.cell(more.open, {4000, 0}), len(more.open.open))
		more.open.open, more.half.open, more.tall.open = nil, nil, nil // A map is written in any order
		return fmt.aprint(
			match.singleton(m, game.Heard),
			match.singleton(m, game.Odd),
			more,
			open,
			len(match.rows(m, game.Everything)),
		)
	}
	good: string
	counters: int
	{
		m: match.Match
		if !begin(t, &m, {"--seed", "7"}) do return
		defer done(t, &m)
		match.keep(&m, 10)
		match.run_ticks(&m, 30, &right)
		said, ok := match.save_checkpoint(&m, folder, "here")
		testing.expectf(t, ok, "it wasn't saved: %s", said)
		_, over := match.save_checkpoint(&m, folder, "here\x00too")
		testing.expect(t, !over)
		_, other := match.load_checkpoint(&m, folder, "here\x00not")
		testing.expect(t, !other)
		hash_at(t, &m, int(match.travel(&m).last) + 20, &right)
		good, counters = told(&m), len(match.rows(&m, game.Counter))
		testing.expect(t, match.singleton(&m, game.Heard).move.x >= 50)
	}
	defer delete(good)
	m: match.Match
	if !begin(t, &m, {"--seed", "99"}) do return
	defer done(t, &m)
	match.keep(&m, 10)
	match.run_ticks(&m, 5)
	_, none := match.load_checkpoint(&m, folder, "nowhere")
	testing.expect(t, !none)
	said, ok := match.load_checkpoint(&m, folder, "here")
	testing.expectf(t, ok, "it wasn't loaded: %s", said)
	testing.expect(t, m.moved)
	hash_at(t, &m, 20, &right) // Its history begins anew, at 0
	same := told(&m)
	defer delete(same)
	testing.expect_value(t, same, good)
	testing.expect_value(t, len(match.rows(&m, game.Counter)), counters)
	testing.expect_value(t, match.players(&m), 1)
}

// Whatever has another tick shown: what the frame has isn't of that one, and nothing of it can be written until the
// next frame
@(test)
knows_when_it_moved :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer match.stop(&m)
	refuses :: proc(t: ^testing.T, m: ^match.Match, what: string, loc := #caller_location) {
		m.quiet = true
		before := m.problems
		testing.expectf(t, m.moved, "%s didn't move it", what, loc = loc)
		row := match.rows(m, game.Counter)[0]
		type := match.type_of(m, game.Counter)
		value: i32 = 1234
		testing.expect(t, !match.poke(m, game.Counter{1234}, row.entity), loc = loc)
		testing.expect(t, !match.poke_field(m, type, m.layout.types[type].fields[0], row.entity, &value), loc = loc)
		testing.expect_value(t, m.problems, before + 2, loc = loc)
		match.run_ticks(m, 1)
		testing.expect(t, !m.moved, loc = loc)
	}
	match.keep(&m, 10)
	match.run_ticks(&m, 40)
	recorded := match.recording(&m, context.temp_allocator)
	testing.expect(t, match.pause(&m))
	match.run_ticks(&m, 1)
	testing.expect(t, match.show(&m, int(match.travel(&m).last) - 5))
	refuses(t, &m, "show")
	testing.expect(t, match.step(&m))
	refuses(t, &m, "step")
	why, shows := match.replay(&m, recorded)
	testing.expect(t, shows, why)
	refuses(t, &m, "replay")
	match.replay_end(&m)
	refuses(t, &m, "replay_end")
}

// Which ticks can be shown: those that are kept, with the match's first
@(test)
shows_the_ticks_it_keeps :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	match.keep(&m, 10)
	match.run_ticks(&m, 20)
	testing.expect(t, match.pause(&m))
	match.run_ticks(&m, 1)
	at := match.travel(&m)
	testing.expect(t, at.last > at.first)
	for tick in ([]int{int(at.first), 0, int(at.last), int(at.first) + 3, -1, int(at.last) + 1, 1 << 40}) {
		shows := match.show(&m, tick)
		match.run_ticks(&m, 1)
		is := tick >= int(at.first) && tick <= int(at.last)
		testing.expectf(t, shows == is, "tick %d of %d to %d: %v", tick, at.first, at.last, shows)
		if shows do testing.expect_value(t, int(match.travel(&m).shown), tick)
	}
}

// A checkpoint that isn't there or can't be one is refused, and the match goes on as it was
@(test)
refuses_a_checkpoint :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	before := m.packet.tick
	for name in ([]string{"never saved", "zero\x00inside", ""}) {
		said, ok := match.load_checkpoint(&m, match.FOLDER, name)
		testing.expectf(t, !ok && said != "", "%q: %s", name, said)
	}
	match.run_ticks(&m, 3)
	testing.expect_value(t, m.packet.tick, before + 3)
	testing.expect_value(t, len(match.rows(&m, game.Counter)), 2)
}
