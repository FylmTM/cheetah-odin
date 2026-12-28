#+feature dynamic-literals
// Writing into a running match with `poke`, as a debugger does: whole values, all of one or nothing, and what is refused.
package tests

import other "../other_sources"
import "cheetah:animator"
import "cheetah:match"
import "cheetah:sim"
import "core:fmt"
import "core:mem"
import "core:strings"
import "core:testing"
import game "game:sim"
import "gen:commands"

@(test)
writes_whole_values :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer match.stop(&m)
	h := game.Heard {
		calls = 5,
		last  = "wrıtten",
		small = -4,
		suit  = .Hearts,
		part  = {1, 2.5, "a part"},
		move  = {3, 4},
	}
	append(&h.list, 7, 8, 9)
	defer delete(h.list)
	testing.expect(t, match.poke(&m, h))
	match.run_ticks(&m, 3)
	now := match.singleton(&m, game.Heard)
	testing.expect_value(t, now.calls, 5)
	testing.expect_value(t, now.last, h.last)
	testing.expect_value(t, now.suit, h.suit)
	testing.expect_value(t, now.part, h.part)
	testing.expect_value(t, len(now.list), 3)
	testing.expect_value(t, now.list[2], 9)
	row := match.rows(&m, game.Everything)[0]
	e := row.component
	e.text, e.maybe, e.shape = "other", 12, game.Shape(game.Part{3, 3.5, "poked"})
	e.map_ = {
		4 = {4, 4.5, "four"},
	}
	defer delete(e.map_)
	testing.expect(t, match.poke(&m, e, row.entity))
	match.run_ticks(&m, 3)
	f, _ := match.get(&m, row.entity, game.Everything)
	testing.expect_value(t, f.text, "other")
	testing.expect_value(t, f.maybe, 12)
	testing.expect_value(t, f.shape, e.shape)
	testing.expect_value(t, len(f.map_), 1)
	testing.expect_value(t, f.map_[4].name, "four")
	// What it was read with is written back
	testing.expect_value(t, len(f.names), 3)
	testing.expect_value(t, f.names[2], "ccc")
	testing.expect_value(t, m.problems, 0)
	m.quiet = true
	// A grid
	testing.expect(t, !match.poke(&m, match.rows(&m, game.More)[0].component, match.rows(&m, game.More)[0].entity))
	testing.expect(t, !match.poke(&m, game.Counter{1}, row.entity)) // It has none
	testing.expect_value(t, m.problems, 2)
}

// A write that's refused leaves nothing of itself, and one after another counts from the one before
@(test)
writes_all_or_nothing :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer match.stop(&m)
	counter := match.rows(&m, game.Counter)[0]
	n := counter.n
	testing.expect(
		t,
		match.poke(&m, game.Counter{n + 10}, counter.entity) && match.poke(&m, game.Counter{n}, counter.entity),
	)
	match.run_ticks(&m, 1)
	now, _ := match.get(&m, counter.entity, game.Counter)
	testing.expectf(t, now.n < n + 10, "%d was written, and it's %d", n, now.n)
	testing.expect_value(t, m.problems, 0)
	m.quiet = true
	tag := match.rows(&m, game.Seen)[0]
	v := tag.component
	v.score, v.text, v.last = 50, "changed", 60
	testing.expect(t, match.poke(&m, v, tag.entity)) // All but the audience can be
	v.score, v.text, v.last = 70, "not this", 80
	v.seen = transmute(sim.Audience)i32(5)
	testing.expect(t, !match.poke(&m, v, tag.entity))
	testing.expect_value(t, m.problems, 1)
	match.run_ticks(&m, 2)
	after, has := match.get(&m, tag.entity, game.Seen)
	testing.expect(t, has)
	testing.expect_value(t, after.score, 50)
	testing.expect_value(t, after.text, "changed")
	testing.expect_value(t, after.last, 60)
}

// Nor of the ticks after the one shown: a refused write keeps them, and one of a value read from another tick is
// refused
@(test)
writes_to_the_tick_shown :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer match.stop(&m)
	m.quiet = true
	match.keep(&m, 10)
	match.run_ticks(&m, 40)
	testing.expect(t, match.pause(&m))
	match.run_ticks(&m, 1)
	last := int(match.travel(&m).last)
	counter := match.rows(&m, game.Counter)[0]
	testing.expect(t, match.show(&m, last - 20))
	testing.expect(t, !match.poke(&m, counter.component, counter.entity)) // It's of the last tick
	testing.expect_value(t, m.problems, 1)
	match.run_ticks(&m, 1)
	then, there := match.get(&m, counter.entity, game.Counter)
	testing.expect(t, there)
	testing.expect(t, then.n < counter.n)
	seen := match.rows(&m, game.Seen)[0]
	v := seen.component
	v.score, v.text, v.last, v.seen = 50, "changed", 60, transmute(sim.Audience)i32(5)
	testing.expect(t, !match.poke(&m, v, seen.entity))
	testing.expect_value(t, m.problems, 2)
	testing.expect(t, strings.contains(m.messages[len(m.messages) - 1], "Seen.seen is Cheetah's own"))
	testing.expect_value(t, int(match.travel(&m).last), last)
	testing.expect(t, match.poke(&m, then, counter.entity)) // Nothing differs
	testing.expect_value(t, int(match.travel(&m).last), last)
	testing.expect(t, match.poke(&m, counter.component, counter.entity))
	testing.expect_value(t, int(match.travel(&m).last), last - 20) // From here on it's another match
	match.run_ticks(&m, 1)
	now, has := match.get(&m, counter.entity, game.Counter)
	testing.expect(t, has)
	testing.expect_value(t, now.n, counter.n)
	testing.expect_value(t, m.problems, 2)
}

// Two maps with the same in them are the same, in whatever order they were filled; and a set can have any number of
// values
@(test)
writes_maps_and_sets :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	match.keep(&m, 10)
	match.run_ticks(&m, 40)
	testing.expect(t, match.pause(&m))
	match.run_ticks(&m, 1)
	last := int(match.travel(&m).last)
	testing.expect(t, match.show(&m, last - 20))
	match.run_ticks(&m, 1)
	who := match.rows(&m, game.Everything)[0].entity
	for _ in 0 ..< 20 {
		e, _ := match.get(&m, who, game.Everything)
		testing.expect(t, match.poke(&m, e, who))
		match.run_ticks(&m, 1)
	}
	testing.expect_value(t, int(match.travel(&m).last), last) // Nothing was changed
	for n in 1 ..= 4 {
		e, _ := match.get(&m, who, game.Everything)
		sim.set_add(&e.set, i32(100 + n))
		e.i32_ = i32(n)
		testing.expect(t, match.poke(&m, e, who))
		match.run_ticks(&m, 1)
		now, _ := match.get(&m, who, game.Everything)
		testing.expect_value(t, len(now.set.items), 2 + n)
		testing.expect(t, sim.set_has(now.set, i32(100 + n)) && sim.set_has(now.set, 3))
		testing.expect_value(t, now.i32_, i32(n))
	}
}

// Nothing is sent or written as something else than it was
@(test)
refuses_what_does_not_fit :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer match.stop(&m)
	said :: proc(t: ^testing.T, m: ^match.Match, text: string, loc := #caller_location) {
		testing.expectf(
			t,
			len(m.messages) > 0 && strings.contains(m.messages[len(m.messages) - 1], text),
			"it doesn't say %q: %v",
			text,
			m.messages[:],
			loc = loc,
		)
	}
	testing.expect(t, commands.set_wide(&m, .Most) && commands.give(&m, 10))
	match.run_ticks(&m, 3)
	odd := match.singleton(&m, game.Odd)
	testing.expect_value(t, odd.wide, game.Wide.Most)
	testing.expect_value(t, odd.count, 11)
	m.quiet = true
	big := i64(4294967297)
	testing.expect(t, !commands.set_wide(&m, game.Wide(big)))
	said(t, &m, "wide is 4294967297")
	odd.wide = game.Wide(big)
	odd.count = 50
	testing.expect(t, !match.poke(&m, odd))
	said(t, &m, "Odd.wide is 4294967297")
	animated := match.rows(&m, animator.Animated)[0]
	clip := animated.component
	clip.speed = 7
	clip.controller.parameter_names = {"walk"}
	testing.expect(t, !match.poke(&m, clip, animated.entity))
	said(t, &m, "controller is one of the simulation's constants")
	match.run_ticks(&m, 3)
	testing.expect_value(t, match.singleton(&m, game.Odd).count, 11)
	testing.expect_value(t, match.rows(&m, animator.Animated)[0].speed, 2)
	clip.controller = {}
	testing.expect(t, match.poke(&m, clip, animated.entity))
	match.run_ticks(&m, 3)
	testing.expect_value(t, match.rows(&m, animator.Animated)[0].speed, 7)
	// One of another build that calls a field as the match does
	match.forget_types(&m)
	m.layout.names.by_odin["other.Odd"] = m.layout.names.by_purr["Odd"]
	_, there := match.singleton(&m, other.Odd)
	testing.expect(t, !there)
	found := false
	for line in m.messages do found |= strings.contains(line, "the match has no Odd.input_")
	testing.expect(t, found)
}

@(test)
singletons_as_a_whole :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	said :: proc(t: ^testing.T, m: ^match.Match, stage: i32, from: int, want: []i32, loc := #caller_location) {
		testing.expect(t, commands.whole(m, stage), loc = loc)
		match.run_ticks(m, 3)
		notes := match.singleton(m, game.Told).notes
		testing.expect_value(t, len(notes), from + len(want), loc)
		for n, i in want {
			if from + i < len(notes) {
				testing.expectf(t, notes[from + i] == n, "note %d is %d, not %d", i, notes[from + i], n, loc = loc)
			}
		}
	}
	said(t, &m, 1, 0, {12, 7, 9, 21, 12, 12, 23, 0, 1, 1, 1123, 1123, 23, 50, 4, 23, 0, 1, 12})
	said(t, &m, 2, 19, {3, 4, 4, 8, 3, 8})
	round := match.singleton(&m, game.Round)
	testing.expect(
		t,
		round.a == 7 &&
		round.name == "second" &&
		round.two[1] == {4, 0.5, "x"} &&
		round.shape == game.Shape(f32(2)) &&
		round.work != {},
	)
	said(t, &m, 3, 25, {})
	round = match.singleton(&m, game.Round)
	testing.expect(
		t,
		round.a == 0 &&
		round.b == 3 &&
		round.name == "" &&
		len(round.list) == 0 &&
		round.two[1] == {} &&
		round.shape == nil &&
		round.work == {} &&
		round.counts == {},
	)
	said(t, &m, 5, 25, {})
	match.run_ticks(&m, 3)
	plain := match.singleton(&m, game.Plain)
	testing.expect(t, plain.a == 1001 && plain.b == 2)
	testing.expect(t, commands.whole(&m, 4))
	match.run_ticks(&m, 3)
	testing.expect_value(t, match.singleton(&m, game.Round).b, 0)
	testing.expect(t, commands.whole(&m, 6))
	match.run_ticks(&m, 3)
	round = match.singleton(&m, game.Round)
	testing.expect(t, round.a == 7 && round.b == 9 && round.name == "first" && len(round.list) == 0)
}

@(test)
singletons_as_in_odin :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	arena: mem.Dynamic_Arena
	mem.dynamic_arena_init(&arena)
	defer mem.dynamic_arena_destroy(&arena)
	ours: game.Written
	{
		context.allocator = mem.dynamic_arena_allocator(&arena)
		board: game.Board
		score: game.Score
		gaps := game.GAPS
		chosen := game.MC_KEPT
		game.write_them(&board, &score, &gaps, &chosen, &ours, {})
	}
	theirs := match.singleton(&m, game.Written)
	testing.expect_value(t, len(ours.out), 214)
	kept := match.singleton(&m, game.Mb_Kept)
	testing.expect(t, kept.h.a != nil && kept.h.b == nil && kept.b != nil && kept.h.e == nil)
	testing.expect_value(t, fmt.tprint(theirs.out[:]), fmt.tprint(ours.out[:]))
}
