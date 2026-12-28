#+feature dynamic-literals
package tests

import other "../other_sources"
import "cheetah:animator"
import "cheetah:match"
import "cheetah:sim"
import "core:fmt"
import "core:math"
import "core:mem"
import "core:os"
import "core:strings"
import "core:testing"
import game "game:sim"
import "gen:commands"

begin :: proc(t: ^testing.T, m: ^match.Match, args: []string = nil) -> bool {
	why, ok := match.start(m, match.FOLDER, args)
	testing.expectf(t, ok, "it didn't start: %s", why)
	if ok {
		for _ in 0 ..< 60 {
			match.run_ticks(m, 1)
			if m.packet.in_match && m.packet.tick > 0 do break
		}
	}
	return ok
}

done :: proc(t: ^testing.T, m: ^match.Match) {
	testing.expect_value(t, m.problems, 0)
	match.stop(m)
}

@(test)
reads_everything :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	rows := match.rows(&m, game.Everything)
	if !testing.expect_value(t, len(rows), 1) do return
	e := rows[0].component
	// Written here again, natively
	w := game.Everything {
		yes   = true,
		i8_   = -5,
		small = 100,
		u8_   = 200,
		i16_  = -30000,
		u16_  = 60000,
		i32_  = -2000000000,
		u32_  = 4000000000,
	}
	testing.expect_value(t, e.yes, w.yes)
	testing.expect_value(t, e.i8_, w.i8_)
	testing.expect_value(t, e.small, w.small)
	testing.expect_value(t, e.u8_, w.u8_)
	testing.expect_value(t, e.i16_, w.i16_)
	testing.expect_value(t, e.u16_, w.u16_)
	testing.expect_value(t, e.i32_, w.i32_)
	testing.expect_value(t, e.u32_, w.u32_)
	testing.expect_value(t, e.i64_, -9000000000000000000)
	testing.expect_value(t, e.int_, 5000000000)
	testing.expect_value(t, e.f32_, 0.1)
	testing.expect_value(t, e.f64_, 0.1)
	testing.expect_value(t, e.letter, 'ж')
	testing.expect_value(t, e.text, "héllo")
	testing.expect_value(t, e.suit, game.Suit.Spades)
	testing.expect_value(t, e.tiny, game.Small.Two)
	testing.expect_value(t, e.flags, game.Flags{.Wet, .Lit})
	testing.expect_value(t, e.v2, [2]f32{1, 2})
	testing.expect_value(t, e.v3, [3]f32{3, 4, 5})
	testing.expect_value(t, e.i2, [2]i32{-6, 7})
	testing.expect_value(t, e.d4, [4]f64{1.5, 2.5, 3.5, 4.5})
	testing.expect_value(t, e.many, [5]i32{0, 1, 4, 9, 16})
	testing.expect_value(t, e.bytes, [3]u8{9, 8, 255})
	testing.expect_value(t, e.by_suit[.Two], 2.5)
	testing.expect_value(t, e.parts[1], game.Part{4, 0.25, "one"})
	testing.expect_value(t, len(e.list), 3)
	testing.expect_value(t, e.list[2], 30)
	testing.expect_value(t, len(e.names), 3)
	testing.expect_value(t, e.names[1], "")
	testing.expect_value(t, e.names[2], "ccc")
	testing.expect_value(t, len(e.part_list), 2)
	testing.expect_value(t, e.part_list[1], game.Part{2, 2.5, "yy"})
	testing.expect_value(t, len(e.lists), 1)
	testing.expect_value(t, e.lists[0][1], 8)
	testing.expect_value(t, len(e.map_), 2)
	testing.expect_value(t, e.map_[-1], game.Part{6, 6.5, "minus"})
	testing.expect_value(t, e.by_name["longer key"], 4)
	testing.expect_value(t, e.by_name["none"], 0)
	testing.expect_value(t, e.maybe, Maybe(i32)(0))
	testing.expect_value(t, e.no, nil)
	testing.expect_value(t, e.shape, game.Shape(game.Part{8, 8.5, "eight"}))
	testing.expect_value(t, e.shape2, game.Shape(f32(1.25)))
	testing.expect_value(t, e.shape3, game.Shape([2]f32{3, 4}))
	testing.expect(t, e.shape4 == nil)
	testing.expect(t, e.who != sim.NONE)
	testing.expect_value(t, e.maybe_who, Maybe(sim.Entity)(e.who))
	testing.expect_value(t, e.player, sim.player(2))
	testing.expect_value(t, e.turn, quaternion(w = 0.5, x = -0.5, y = 0.5, z = 0.5))
	testing.expect_value(t, e.mat, matrix[2, 2]f32{
		1, 2,
		3, 4,
	})
	testing.expect_value(t, len(e.set.items), 2)
	testing.expect(t, sim.set_has(e.set, 3))
	testing.expect_value(t, e.color, sim.Color{1, 0.5, 0.25, 0})
	testing.expect_value(t, e.input, 11)
	testing.expect_value(t, e.view, 12)
	testing.expect_value(t, e.anon.y, 2)

	owner, owned := match.get(&m, e.who, sim.Owner)
	testing.expect(t, owned)
	testing.expect_value(t, owner.player, sim.player(0))
	counter, has := match.get(&m, e.who, game.Counter)
	testing.expect(t, has)
	testing.expect(t, counter.n > 5)
	_, no := match.get(&m, rows[0].entity, game.Counter)
	testing.expect(t, !no)
	_, tagged := match.get(&m, e.who, game.Tag)
	testing.expect(t, tagged)
	mine := 0
	for row in match.rows(&m, game.Counter) {
		if row.mine do mine += 1
	}
	testing.expect_value(t, mine, 1)
}

@(test)
hears_events :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	heard := [match.Hearing]int{}
	last: [match.Hearing]int
	for _ in 0 ..< 100 {
		match.run_ticks(&m, 1)
		for hearing in match.Hearing {
			for ping in match.events(&m, game.Ping, hearing) {
				heard[hearing] += 1
				testing.expect_value(t, ping.n % 10, 3)
				testing.expect_value(t, ping.text, sim.format("ping %d", ping.n))
				testing.expect_value(t, len(ping.list), 1)
				testing.expect_value(t, ping.list[0], game.Part{ping.n, 0.5, "p"})
				testing.expect(t, ping.sent_to != sim.NONE)
				testing.expect(t, int(ping.n) > last[hearing])
				last[hearing] = int(ping.n)
			}
		}
	}
	testing.expect(t, heard[.Predicted] >= 9)
	testing.expect(t, heard[.Verified] >= 9)
}

@(test)
sends_commands :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	list: [dynamic]i32
	defer delete(list)
	append(&list, 3, 4, 5)
	testing.expect(t, commands.tell(&m, "hé, you", list, {7, 0.75, "part"}, .Spades, -3))
	match.run_ticks(&m, 5)
	heard := match.singleton(&m, game.Heard)
	testing.expect_value(t, heard.calls, 1)
	testing.expect_value(t, heard.last, "hé, you")
	testing.expect_value(t, heard.sender, match.player(&m))
	testing.expect_value(t, len(heard.list), 3)
	testing.expect_value(t, heard.list[2], 5)
	testing.expect_value(t, heard.part, game.Part{7, 0.75, "part"})
	testing.expect_value(t, heard.suit, game.Suit.Spades)
	mine, other: sim.Entity
	for row in match.rows(&m, game.Counter) {
		if row.mine {
			mine = row.entity
		} else {
			other = row.entity
		}
	}
	commands.bump(&m, mine, 2)
	commands.bump(&m, other, 3) // Not this player's: the match refuses it
	commands.bump_other(&m, other, 5)
	match.run_ticks(&m, 5)
	a, _ := match.get(&m, mine, game.Counter)
	b, _ := match.get(&m, other, game.Counter)
	testing.expect_value(t, a.n / 1000, 2)
	testing.expect_value(t, b.n, 5001)
}

@(test)
devices_and_input :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	before := match.singleton(&m, game.Heard)
	testing.expect_value(t, before.move, [2]f32{})
	input: match.Input
	match.key_set(&input, .D, true)
	match.key_set(&input, .Space, true, true)
	input.mouse_buttons = 1
	input.mouse = {320, 100}
	match.run_ticks(&m, 10, &input)
	// While the button is held: a sample begins anew each time
	testing.expect_value(t, match.singleton(&m, game.Heard).aim, 320)
	match.run_ticks(&m, 3)
	h := match.singleton(&m, game.Heard)
	testing.expect_value(t, h.move, [2]f32{f32(h.holds), 0})
	testing.expect_value(t, h.jumps, 1)
	testing.expect(t, h.holds >= 10 && h.holds <= 12)
	testing.expect_value(t, h.aim, 0)
	// Set whole instead: held to its bounds, and sanitized
	match.set_input(&m, game.Controls{move = {-7, 0.5}, level = 100})
	match.run_ticks(&m, 4)
	h2 := match.singleton(&m, game.Heard)
	testing.expect_value(t, h2.small, 5)
	testing.expect(t, h2.move.x <= h.move.x - 3)
	testing.expect(t, math.abs(h2.move.y - 0.5 * (h.move.x - h2.move.x)) < 0.01)
}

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

@(test)
reads_what_only_a_match_makes :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	rows := match.rows(&m, game.More)
	if !testing.expect_value(t, len(rows), 1) do return
	e := rows[0].component
	sure := match.rows(&m, game.More, .Verified) // Of a match without others the same, and beside it, not in its place
	testing.expect(
		t,
		len(sure) == 1 &&
		sure[0].entity == rows[0].entity &&
		sim.cell3(sure[0].deep, {2, 1, 1}) == 200 &&
		m.confirmed.entities[sure[0].place].entity == sure[0].entity,
	)
	testing.expect(
		t,
		match.exists(&m, rows[0].entity, .Verified) &&
		!match.exists(&m, sim.NONE, .Verified) &&
		match.rows(&m, game.More)[0].entity == rows[0].entity,
	)
	testing.expect_value(t, e.field.size, [2]i32{20, 9})
	testing.expect_value(t, len(e.field.cells), 180)
	for y in 0 ..< i32(9) {
		for x in 0 ..< i32(20) {
			testing.expect_value(t, sim.cell(e.field, {x, y}), x * 100 + y if (x + y) % 3 == 0 else 0)
		}
	}
	testing.expect_value(t, e.deep.size, [3]i32{3, 2, 2})
	testing.expect_value(t, sim.cell3(e.deep, {2, 1, 1}), 200)
	testing.expect_value(t, sim.cell3(e.deep, {0, 1, 0}), 7)
	testing.expect_value(t, sim.cell3(e.deep, {1, 1, 1}), 0)
	testing.expect_value(t, len(e.open.open), 2)
	testing.expect_value(t, sim.cell(e.open, {-300, 5}), game.Suit.Spades)
	testing.expect_value(t, sim.cell(e.open, {4000, 0}), game.Suit.Hearts)
	testing.expect_value(t, sim.cell(e.open, {0, 0}), game.Suit.Clubs)
	// Open along one axis
	testing.expect_value(t, len(e.half.open), 9)
	testing.expect_value(t, len(e.tall.open), 6)
	for x in ([3]i32{-500, 1, 70}) {
		for y in i32(-1) ..= 3 {
			testing.expect_value(t, sim.cell(e.half, {x, y}), x * 10 + y if y >= 0 && y < 3 else 0)
		}
	}
	for z in ([3]i32{-9, 0, 33}) {
		for x in i32(-1) ..= 2 {
			testing.expect_value(t, sim.cell3(e.tall, {x, 1, z}), z * 10 + x + 1 if x >= 0 && x < 2 else 0)
		}
	}
	testing.expect_value(t, e.random, sim.random_seeded(77))
	testing.expect(t, e.work != sim.Task{})
	testing.expect_value(t, e.box, sim.Rect{1, 2, 3, 4})
	testing.expect_value(t, e.level, 6)
	testing.expect_value(t, match.players(&m), 1)
}

// Nothing of a type that has the match's name but not its fields is read, and it's said which field that is
@(test)
other_sources_are_told :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer match.stop(&m)
	m.quiet = true
	said :: proc(t: ^testing.T, m: ^match.Match, text: string, loc := #caller_location) {
		found := false
		for line in m.messages {
			if strings.contains(line, text) do found = true
		}
		testing.expectf(t, found, "nothing says %q: %v", text, m.messages[:], loc = loc)
	}
	testing.expect_value(t, len(match.rows(&m, other.Counter)), 0)
	said(t, &m, "isn't of this match's simulation, though it has another Counter")
	match.forget_types(&m)
	// As a program of older sources would call them
	for name in ([]string{"Counter", "Tag", "Heard", "More", "Generic"}) {
		m.layout.names.by_odin[strings.concatenate({"other.", name}, context.temp_allocator)] =
			m.layout.names.by_purr[name]
	}
	testing.expect_value(t, len(match.rows(&m, other.Counter)), 0)
	said(t, &m, "Counter.n is i8 here and i32 in the match")
	testing.expect_value(t, len(match.rows(&m, other.Tag)), 0)
	said(t, &m, "the match has no Tag.n")
	_, there := match.singleton(&m, other.Heard)
	testing.expect(t, !there)
	said(
		t,
		&m,
		"Heard.suit is other.Suit:int{Clubs=0,Diamonds=1,Spades=7} here and kinds.Suit:int{Clubs=0,Hearts=1,Spades=7} in the match",
	)
	testing.expect_value(t, len(match.rows(&m, other.More)), 0)
	said(t, &m, "More.box is sim.Color here and sim.Rect in the match")
	testing.expect_value(t, len(match.rows(&m, other.Generic)), 0)
	said(t, &m, "Generic.field is sim.Grid2($T=i8)")
	said(t, &m, "Generic.set is sim.Set($T=i16)")
	said(t, &m, "Generic.pair is other.Couple($T=i8)")
	said(t, &m, "Generic.ref is sim.Ref($C=Tag)")
	said(t, &m, "this program has no Generic.purrfect")
	said(t, &m, "Generic.tiny is other.Small:i8{One=0,Two=1} here and kinds.Small:u8{One=0,Two=1} in the match")
	testing.expect_value(t, len(match.rows(&m, game.Counter)), 2) // The match's own is still read
}

@(test)
one_type_for_two_commands :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	By :: struct {
		by: i32,
	}
	mine: sim.Entity
	for row in match.rows(&m, game.Counter) {
		if row.mine do mine = row.entity
	}
	testing.expect(t, match.send_command(&m, "bump", By{2}, mine))
	testing.expect(t, match.send_command(&m, "bump_twice", By{3}, mine))
	match.run_ticks(&m, 5)
	a, _ := match.get(&m, mine, game.Counter)
	testing.expect_value(t, a.n / 1000, 8)
}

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

@(test)
tells_events_apart :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	pings := 0
	for _ in 0 ..< 60 {
		match.run_ticks(&m, 1)
		for ping in match.events(&m, game.Ping, .Predicted) {
			testing.expect_value(t, int(ping.sent_tick), int(ping.n))
			found := false
			for any_ in match.all_events(&m) {
				if any_.type == "Ping" &&
				   any_.hearing == .Predicted &&
				   any_.tick == int(ping.sent_tick) &&
				   any_.to == ping.sent_to {
					found = true
				}
			}
			testing.expect(t, found)
			pings += 1
		}
	}
	testing.expect(t, pings > 3)
}

@(test)
keys_and_requests :: proc(t: ^testing.T) {
	input: match.Input
	match.key_set(&input, .D, true)
	testing.expect(t, !match.key_pressed(&input, .D)) // Held, since earlier
	match.key_set(&input, .D, true, true)
	testing.expect(t, match.key_pressed(&input, .D))
	input.mouse_buttons = 1
	testing.expect(t, !match.mouse_pressed(&input, .Left))
	input.mouse_pressed = 1
	testing.expect(t, match.mouse_pressed(&input, .Left))
	m: match.Match
	if !begin(t, &m) do return
	defer match.stop(&m)
	why, ok := match.request(&m, .Connect, "127.0.0.1", 9) // Where nobody is
	testing.expect(t, ok, why)
	match.run_ticks(&m, 1)
	testing.expect_value(t, match.status(&m).state, match.Session_State.Connecting)
	why, ok = match.request(&m, .Leave)
	testing.expect(t, ok, why)
	for _ in 0 ..< 60 do match.run_ticks(&m, 1)
	testing.expect(t, match.status(&m).state != .Connecting)
}

// What's asked for as something it isn't is said, once, and which call it's for
@(test)
asks_for_the_right_thing :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer match.stop(&m)
	m.quiet = true
	says :: proc(t: ^testing.T, m: ^match.Match, text: string, loc := #caller_location) {
		testing.expect_value(t, m.problems, 1, loc = loc)
		// With the place that asks after it
		if len(m.messages) > 0 {
			said := m.messages[len(m.messages) - 1]
			testing.expectf(
				t,
				strings.has_prefix(said, text) && strings.contains(said[len(text):], "kinds_test.odin("),
				"it says %s",
				said,
				loc = loc,
			)
		}
		m.problems = 0
	}
	for _ in 0 ..< 3 do testing.expect_value(t, len(match.rows(&m, game.Heard)), 0) //! match.rows reads a component, and Heard is a singleton
	says(t, &m, "match.rows can't take Heard: it's a singleton of this match, which is for match.singleton")
	some, places := match.values(&m, game.Ping) //! match.values reads a component, and Ping is an event
	testing.expect(t, len(some) == 0 && len(places) == 0)
	says(t, &m, "match.values can't take Ping: it's an event of this match, which is for match.events")
	_, one := match.singleton(&m, game.Counter) //! match.singleton reads a singleton, and Counter is a component
	testing.expect(t, !one)
	says(
		t,
		&m,
		"match.singleton can't take Counter: it's a component of this match, which is for match.rows, values or get",
	)
	testing.expect_value(t, len(match.events(&m, game.Controls)), 0) //! match.events reads an event, and Controls is the input
	says(t, &m, "match.events can't take Controls: it's the input of this match, which is for match.set_input")
	_, got := match.get(&m, match.rows(&m, game.Counter)[0].entity, game.Controls) //! match.get reads a component, and Controls is the input
	testing.expect(t, !got)
	says(t, &m, "match.get can't take Controls: it's the input of this match, which is for match.set_input")
	testing.expect(t, !match.set_input(&m, game.Counter{1})) //! match.set_input reads the input, and Counter is a component
	says(
		t,
		&m,
		"match.set_input can't take Counter: it's a component of this match, which is for match.rows, values or get",
	)
	testing.expect(t, !match.poke(&m, game.Controls{}))
	says(t, &m, "match.poke can't take Controls: it's the input of this match, which is for match.set_input")
	testing.expect(t, !match.send_command(&m, "Counter", game.Counter{}))
	says(
		t,
		&m,
		"match.send_command can't take Counter: it's a component of this match, which is for match.rows, values or get",
	)
	testing.expect_value(t, len(match.rows(&m, game.Counter)), 2)
	testing.expect_value(t, m.problems, 0)
}

// Whatever stops it from starting, it can start afterwards
@(test)
starts_after_it_failed :: proc(t: ^testing.T) {
	m: match.Match
	for _ in 0 ..< 3 {
		why, ok := match.start(&m, "no/such/folder")
		testing.expect(t, !ok)
		testing.expect(t, strings.contains(why, "couldn't load"))
		testing.expect(t, m.library == nil && m.argv == nil && m.folder == "")
	}
	if begin(t, &m) {
		second: match.Match // One at a time: it says so and leaves the first alone
		why, ok := match.start(&second, match.FOLDER)
		testing.expect(t, !ok)
		testing.expect(t, strings.contains(why, "one at a time"))
		_, ok = match.start(&second, "no/such/folder")
		testing.expect(t, !ok)
		match.stop(&second) // It never had one
		_, ok = match.start(&second, match.FOLDER)
		testing.expect(t, !ok)
		why, ok = match.start(&m, match.FOLDER)
		testing.expect(t, !ok)
		testing.expect(t, strings.contains(why, "runs already"))
		match.run_ticks(&m, 3)
		testing.expect(t, m.packet.in_match)
	}
	done(t, &m)
	if begin(t, &m) do testing.expect(t, m.packet.in_match)
	done(t, &m)
	// One that another library of this program has begun, a view's
	os.set_env("CHEETAH_MATCH_RUNS_IN", fmt.tprint(os.get_pid()))
	why, ok := match.start(&m, match.FOLDER)
	testing.expect(t, !ok)
	testing.expect(t, strings.contains(why, "one at a time"))
	os.set_env("CHEETAH_MATCH_RUNS_IN", "1") // Of the program that started this one
	begin(t, &m)
	done(t, &m)
}

// What was asked of one match isn't of the next
@(test)
starts_anew :: proc(t: ^testing.T) {
	m: match.Match
	for n in 0 ..< 3 {
		if !begin(t, &m) do return
		match.run_ticks(&m, 5)
		data := match.recording(&m, context.temp_allocator)
		testing.expectf(t, len(data) == 0, "match %d recorded itself", n)
		if n == 1 {
			m.api.desync_check(m.handle, true)
			match.run_ticks(&m, 5)
			testing.expect(t, len(match.recording(&m, context.temp_allocator)) > 0)
		}
		done(t, &m)
	}
}

// Cheetah's threads begin when they get to it, which can be after a short match is over
@(test)
short_matches :: proc(t: ^testing.T) {
	for n in 0 ..< 30 {
		m: match.Match
		why, ok := match.start(&m, match.FOLDER)
		testing.expectf(t, ok, "match %d didn't start: %s", n, why)
		if n % 3 == 0 do match.run_ticks(&m, 2)
		done(t, &m)
	}
}

// Sets whose first value isn't zero have their bits elsewhere in the match
@(test)
sets_from_a_number_on :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	odd := match.singleton(&m, game.Odd)
	testing.expect_value(t, odd.far, bit_set[game.Far_Flag]{.A, .C})
	testing.expect_value(t, odd.late, bit_set[game.Late_Flag]{.High})
	testing.expect(t, odd.held == {.Low})
	testing.expect_value(t, odd.seen, [6]bool{true, false, true, false, true, false})
	testing.expect(t, commands.set_flags(&m, {.B, .C}, {.Low, .High}, {.High}))
	match.run_ticks(&m, 4)
	odd = match.singleton(&m, game.Odd)
	testing.expect_value(t, odd.far, bit_set[game.Far_Flag]{.B, .C})
	testing.expect(t, odd.late == {.Low, .High} && odd.held == {.High})
	testing.expect_value(t, odd.seen, [6]bool{false, true, true, true, true, true})
	odd.far, odd.late, odd.held = {.A}, {.Low}, {.Low}
	testing.expect(t, match.poke(&m, odd))
	match.run_ticks(&m, 3)
	testing.expect_value(t, match.singleton(&m, game.Odd).seen, [6]bool{true, false, false, true, false, false})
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

// A console takes no number that its command's own type can't hold
@(test)
console_knows_the_types :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	if !match.has_console(&m) do return // A release
	for line in ([]string{"small_numbers 128 1 1", "small_numbers -129 1 1", "small_numbers 1 65536 1", "small_numbers 1 -1 1", "small_numbers 1 1 300", "SmallNumbers 257 1 1", "small_numbers 1+1 1 1", "tell_line a\x00b", "bind F6 small_numbers 1 70000 1"}) {
		answer, ok := match.console(&m, line)
		testing.expectf(t, !ok, "%q was taken: %s", line, answer)
	}
	answer, _ := match.console(&m, "small_numbers 1 65536 1")
	testing.expect_value(t, answer, "medium is a u16, from 0 to 65535: it can't be 65536")
	match.run_ticks(&m, 3)
	testing.expect_value(t, match.singleton(&m, game.Odd).count, 0)
	for line in ([]string{"small_numbers -128 65535 127", `tell_line "two words"`}) {
		answer2, ok := match.console(&m, line)
		testing.expectf(t, ok, "%q: %s", line, answer2)
	}
	match.run_ticks(&m, 3)
	odd := match.singleton(&m, game.Odd)
	testing.expect_value(t, odd.count, 2)
	testing.expect_value(t, odd.small, -128)
	testing.expect_value(t, odd.medium, 65535)
	testing.expect_value(t, odd.hp, 127)
	testing.expect_value(t, odd.line, "two words")
	list := [dynamic]i16{-300, 5}
	defer delete(list)
	testing.expect(t, commands.small_lists(&m, {-128, 127}, list))
	match.run_ticks(&m, 3)
	odd = match.singleton(&m, game.Odd)
	testing.expect_value(t, odd.small, -128 - 295)
	testing.expect_value(t, odd.near, [2]game.Hp{-128, 127})
}

// Text and lists arrive wherever they are in a command
@(test)
nested_text_arrives :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	context.allocator = context.temp_allocator
	NAME :: "a longer name, that no short text's room would hold: 0123456789"
	ann, bob := game.Seat{NAME, {4, 5, 6}, 1, "spare"}, game.Seat {
			name = "Bob",
			n    = 2,
		}
	testing.expect(
		t,
		commands.seat_people(
			&m,
			{{"a", ""}, {"c", "d"}},
			{ann, bob},
			{{1, 2}, {}, {3}},
			{"x", i32(7), nil, ann},
			[2]game.Seat{bob, ann},
			#partial{.Clubs = ann},
		),
	)
	match.run_ticks(&m, 4)
	seated, _ := match.singleton(&m, game.Seated)
	a := NAME + "/1/spare/4/5/6"
	testing.expect_value(
		t,
		seated.line,
		fmt.tprintf(
			"a,,c,d, %s Bob/2/- [1,2,] [] [3,] text x number 7 nothing seat %s few Bob/2/- few %s clubs %s",
			a,
			a,
			a,
			a,
		),
	)
	testing.expect_value(t, seated.grid, [2][2]string{{"a", ""}, {"c", "d"}})
	testing.expect_value(t, seated.seats[0].tags[2], 6)
	testing.expect_value(t, seated.seats[1].name, "Bob")
	testing.expect(t, commands.seat_people(&m, {}, {}, {}, {}, nil, {})) // And without any
	match.run_ticks(&m, 4)
	seated, _ = match.singleton(&m, game.Seated)
	testing.expect_value(t, seated.line, ",,,, /0/- /0/- [] [] [] nothing nothing nothing nothing clubs /0/-")
	testing.expect_value(t, seated.count, 2)
}

// Each kind of value that Cheetah's own console knows otherwise, and a command that goes to an entity
@(test)
console_says_what_it_sends :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	if !match.has_console(&m) do return
	yes :: proc(t: ^testing.T, m: ^match.Match, line: string, at := #caller_location) -> game.Odd {
		answer, ok := match.console(m, line)
		testing.expectf(t, ok, "%q: %s", line, answer, loc = at)
		match.run_ticks(m, 4)
		return match.singleton(m, game.Odd)
	}
	no :: proc(t: ^testing.T, m: ^match.Match, line, why: string, at := #caller_location) {
		answer, ok := match.console(m, line)
		testing.expectf(t, !ok, "%q was taken: %s", line, answer, loc = at)
		testing.expectf(t, strings.contains(answer, why), "%q: %s", line, answer, loc = at)
	}
	testing.expect_value(t, yes(t, &m, "large_number 18446744073709551615").large, max(u64))
	testing.expect_value(t, yes(t, &m, "LARGENUMBER 9223372036854775808").large, 1 << 63)
	no(t, &m, "large_number -1", "from 0 to 18446744073709551615")
	no(t, &m, "large_number 18446744073709551616", "from 0")
	// By Odin's number of it, in which the first bit is A
	testing.expect_value(t, yes(t, &m, "some_flags 1").far, bit_set[game.Far_Flag]{.A})
	testing.expect_value(
		t,
		yes(t, &m, fmt.tprintf("some_flags %d", transmute(u32)bit_set[game.Far_Flag]{.A, .B, .C})).far,
		bit_set[game.Far_Flag]{.A, .B, .C},
	)
	testing.expect_value(t, yes(t, &m, "some_flags 0").far, bit_set[game.Far_Flag]{})
	no(t, &m, "some_flags 67108864", "far is a")
	testing.expect_value(t, yes(t, &m, "some_vector -5,2147483647").vector, [2]i32{-5, 2147483647})
	no(t, &m, "some_vector 5,2147483648", "out of range")
	no(t, &m, "some_vector 5 6", "Too many")
	no(t, &m, "some_small 5,6", "from game code") // Two small numbers are a list to the match
	// Whatever its name is written like, and whatever is in quotes
	no(t, &m, "SMALLNUMBERS 1 1 300", "from -128 to 127")
	no(t, &m, "Small_Numbers 1 1 300", "from -128 to 127")
	testing.expect_value(t, yes(t, &m, `Tell_Line "say \"so\" \\ now"`).line, `say "so" \ now`)
	no(t, &m, "bind F6 LARGE_NUMBER -1", "from 0")
	// An enum's own names, exactly before in other letters
	testing.expect_value(t, yes(t, &m, "taste event").medium, 7)
	testing.expect_value(t, yes(t, &m, "taste Event").medium, 8)
	testing.expect_value(t, yes(t, &m, "taste good").medium, 9)
	testing.expect_value(t, yes(t, &m, "taste .Good").medium, 9)
	no(t, &m, "taste EVENT", "more than one")
	no(t, &m, "taste bad", "")
	// What's entered comes back as it was written, and does the same again
	yes(t, &m, "large_number 18446744073709551615")
	yes(t, &m, "some_flags 1")
	testing.expect_value(t, match.ask_console(&m, "", .Up), "some_flags 1")
	testing.expect_value(t, match.ask_console(&m, "", .Up), "large_number 18446744073709551615")
	testing.expect_value(t, match.ask_console(&m, "", .Down), "some_flags 1")
	testing.expect_value(t, match.ask_console(&m, "", .Down), "")
	for line in ([]string{`large_number "123`, `large_number 42"`, `tell_line "a`}) {
		no(t, &m, line, "a quote is open")
	}
	no(t, &m, "calc", "a tool of the console's own")
	// Whom it goes to comes last
	target: string
	it: sim.Entity
	for row in match.rows(&m, game.Counter) {
		if row.n > 5 {
			it = row.entity
			target = fmt.tprintf("@%x:%x", row.entity.birth, row.entity.lineage)
		}
	}
	yes(t, &m, fmt.tprintf("mark_it 47 %s", target))
	counter, _ := match.get(&m, it, game.Counter)
	testing.expectf(t, counter.n >= 1047 && counter.n < 1060, "%d", counter.n)
	no(t, &m, fmt.tprintf("MarkIt 300 %s", target), "from -128 to 127")
	// A text that no command can have
	quiet := m.quiet
	m.quiet = true
	testing.expect(t, !commands.tell_line(&m, "a\x00b"))
	testing.expectf(
		t,
		strings.contains(m.messages[len(m.messages) - 1], "zero character"),
		"%s",
		m.messages[len(m.messages) - 1],
	)
	m.problems, m.quiet = 0, quiet
}

// What a match keeps is of the allocator it was started with, whatever is the context's later
@(test)
keeps_its_allocator :: proc(t: ^testing.T) {
	track: mem.Tracking_Allocator
	mem.tracking_allocator_init(&track, context.allocator)
	defer mem.tracking_allocator_destroy(&track)
	m: match.Match
	{
		context.allocator = mem.tracking_allocator(&track)
		if !begin(t, &m, {"--seed", "3"}) do return
	}
	{
		context.allocator = context.temp_allocator
		match.forget_types(&m)
	}
	free_all(context.temp_allocator)
	match.run_ticks(&m, 3)
	testing.expect(t, len(match.rows(&m, game.Everything)) == 1)
	m.quiet = true
	bad := transmute([]u8)string("not a recording")
	why, ok := match.watch(&m, bad)
	testing.expect(t, !ok)
	testing.expectf(t, strings.contains(why, "recording"), "%q", why)
	_, why, ok = match.check_recording(&m, bad)
	testing.expect(t, !ok)
	testing.expectf(t, strings.contains(why, "recording"), "%q", why)
	match.stop(&m)
	testing.expect_value(t, len(track.allocation_map), 0)
	testing.expect_value(t, len(track.bad_free_array), 0)
}

// ...and whoever sends something else by a program of their own, sends nothing
@(test)
match_knows_the_types :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer match.stop(&m)
	type: u32
	for c in m.layout.commands {
		if c.name == "SmallNumbers" do type = u32(c.type)
	}
	for wrong in ([][3]i32{{128, 1, 1}, {1, 65536, 1}, {1, 1, -200}, {5, 6, 7}}) {
		wrong := wrong
		testing.expect(t, m.api.command(m.handle, type, 0, 0, ([^]u8)(&wrong), size_of(wrong)))
	}
	match.run_ticks(&m, 4)
	odd := match.singleton(&m, game.Odd)
	testing.expect_value(t, odd.count, 1)
	testing.expect_value(t, odd.small, 5)
}

@(test)
says_why_a_request_failed :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer match.stop(&m)
	m.quiet = true
	first, ok := match.request(&m, .Join, "")
	testing.expect(t, !ok)
	was := strings.clone(first)
	defer delete(was)
	_, ok = match.request(&m, .Start, "nowhere")
	testing.expect(t, !ok)
	testing.expect_value(t, first, was)
	why, taken := match.request(&m, .Connect, "127.0.0.1", 4294967305)
	testing.expect(t, !taken)
	testing.expect_value(t, why, "4294967305 can't be a port")
	_, taken = match.request(&m, .Join, "a\x00b")
	testing.expect(t, !taken)
}

// What's in a Maybe and in a union is looked at as well: whoever sends a command can write any number there
@(test)
match_looks_inside :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer match.stop(&m)
	type: u32
	for c in m.layout.commands {
		if c.name == "SmallInside" do type = u32(c.type)
	}
	testing.expect_value(t, m.layout.types[type].size, 20)
	// As the match has it
	Raw :: struct {
		maybe, there, tag, whole: i32,
		broken:                   f32,
	}
	for wrong in ([]Raw{{128, 1, 0, 0, 0}, {-129, 1, 1, 5, 0}, {1, 1, 1, 128, 0}, {0, 0, 1, -129, 0}, {0, 0, 3, 0, 0}, {0, 0, -1, 0, 0}}) {
		wrong := wrong
		testing.expect(t, m.api.command(m.handle, type, 0, 0, ([^]u8)(&wrong), size_of(wrong)))
	}
	match.run_ticks(&m, 4)
	testing.expect_value(t, match.singleton(&m, game.Odd).count, 0)
	came := [3][2]i64{{-128, 127}, {50, 60}, {127, 60}}
	for right, n in ([]Raw{{-128, 1, 1, 127, 0}, {0, 0, 0, 0, 0}, {127, 1, 2, 0, 1.5}}) {
		right := right
		testing.expect(t, m.api.command(m.handle, type, 0, 0, ([^]u8)(&right), size_of(right)))
		match.run_ticks(&m, 4)
		odd := match.singleton(&m, game.Odd)
		testing.expect_value(t, odd.count, i32(n) + 1)
		testing.expect_value(t, [2]i64{odd.small, odd.medium}, came[n])
	}
}

// Arrays in arrays with sides of different lengths, read, written and sent
@(test)
uneven_sides :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	want: game.Uneven
	for i in 0 ..< 2 {
		for j in 0 ..< 3 do want.board[i][j] = i32(i * 10 + j)
	}
	for i in 0 ..< 3 {
		for j in 0 ..< 2 {
			for k in 0 ..< 4 do want.deep[i][j][k] = u8(i * 100 + j * 10 + k)
		}
	}
	for i in 0 ..< 4 {
		for j in 0 ..< 3 do want.points[i][j] = {f32(i), f32(j)}
	}
	want.named[.Spades] = {5, 6}
	check :: proc(t: ^testing.T, m: ^match.Match, want: game.Uneven, loc := #caller_location) {
		u, _ := match.singleton(m, game.Uneven)
		testing.expect_value(t, u.board, want.board, loc)
		testing.expect_value(t, u.deep, want.deep, loc)
		testing.expect_value(t, u.named, want.named, loc)
		testing.expect_value(t, u.points, want.points, loc)
		testing.expect_value(t, u.sum, want.sum, loc)
		if testing.expect_value(t, len(u.rows), 1, loc) {
			testing.expect_value(t, u.rows[0], [3][2]i32{{1, 2}, {3, 4}, {5, 6}}, loc)
		}
	}
	check(t, &m, want)
	want.board[1][2], want.deep[2][1][3], want.points[3][2], want.named[.Clubs] = 99, 7, {8, 9}, {-3, 4}
	u, _ := match.singleton(&m, game.Uneven)
	u.board, u.deep, u.points, u.named = want.board, want.deep, want.points, want.named
	testing.expect(t, match.poke(&m, u))
	match.run_ticks(&m, 3)
	check(t, &m, want)
	want.board = {{1, 2, 3}, {4, 5, 6}}
	want.named = #partial {
		.Clubs  = {1, 2},
		.Hearts = {5, 6},
		.Spades = {7, 8},
	}
	want.sum = 602
	testing.expect(t, commands.set_board(&m, want.board, want.named))
	match.run_ticks(&m, 4)
	check(t, &m, want)
}

// The name a type is bound by is the match's own copy: the caller's can be gone
@(test)
keeps_the_names_it_binds :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	Values :: struct {
		n: u64,
	}
	name := strings.clone("LargeNumber")
	match.bind(&m, Values, name)
	(transmute([]u8)name)[0] = 'X'
	delete(name)
	testing.expect_value(t, match.bind(&m, Values, "LargeNumber").name, "LargeNumber")
}

@(test)
prefabs_as_values :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	wolf, bear := match.prefab(&m, game.Wolf, game.Enemy), match.prefab(&m, game.Bear, game.Enemy)
	testing.expect(t, wolf != bear && wolf != {} && bear != {} && match.prefab(&m, game.List, game.Health) != {})
	enemies :: proc(m: ^match.Match, rank: i32) -> (n: int) {
		for row in match.rows(m, game.Enemy) do n += int(row.rank == rank)
		return
	}

	testing.expect(t, commands.choose(&m, {bear, 9})) // At most three
	match.run_ticks(&m, 3)
	order := match.singleton(&m, game.Order)
	testing.expect_value(t, order.orders, 3)
	testing.expect_value(t, order.bears, 1)
	testing.expect(
		t,
		order.what == bear &&
		order.other == wolf &&
		order.any == {} &&
		order.two == {bear, wolf} &&
		!order.same &&
		order.known,
	)
	testing.expect(t, len(order.history) == 1 && order.history[0] == bear)
	which, there := order.maybe.?
	testing.expect(t, there && which == bear)
	testing.expect_value(t, enemies(&m, 5), 3)
	testing.expect_value(t, enemies(&m, 0), 3) // Their cubs
	health, _ := match.get(&m, order.last, game.Health)
	testing.expect_value(t, health.value, 5)

	testing.expect(t, commands.choose(&m, {wolf, -4}, match.prefab(&m, game.List, game.Health))) // At least one
	match.run_ticks(&m, 3)
	order = match.singleton(&m, game.Order)
	testing.expect_value(t, order.orders, 4)
	testing.expect(t, order.other == bear && order.same && !order.known && order.wolves == 1)
	testing.expect_value(t, enemies(&m, 1), 1)

	// None, and a number that no such prefab has: what the command gets is none
	testing.expect(t, commands.choose(&m, {{}, 1}))
	testing.expect(t, commands.choose(&m, {transmute(sim.Prefab(game.Enemy))i32(77), 1}))
	match.run_ticks(&m, 3)
	order = match.singleton(&m, game.Order)
	testing.expect_value(t, order.others, 2)
	testing.expect(t, order.what == {} && !match.exists(&m, order.last))
	testing.expect_value(t, m.problems, 0)
	testing.expect(t, match.prefab(&m, game.List, game.Enemy) == {}) // It has none, and that's said
	testing.expect_value(t, m.problems, 1)
	// Called as the game's own
	Wolf :: struct {
		enemy: game.Enemy,
	}
	testing.expect(t, match.prefab(&m, Wolf, game.Enemy) == {})
	testing.expect_value(t, m.problems, 2)
	m.problems = 0
}

@(test)
commands_with_defaults :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	list: [dynamic]f32
	defer delete(list)
	append(&list, -1, 0.5, 7)
	testing.expect(t, commands.ask(&m, reach = {2, 1, 2, -5, list, {50, 3}, 2000, 77}))
	match.run_ticks(&m, 3)
	asked := match.singleton(&m, game.Asked)
	testing.expect_value(t, asked.steps, 3)
	testing.expect_value(t, asked.speed, 1.5)
	testing.expect_value(t, asked.name, "none \"yet\"")
	testing.expect_value(t, asked.suit, game.Suit.Spades)
	testing.expect_value(t, asked.part, game.Part{})
	testing.expect(t, asked.yes && asked.tiny == -4 && asked.maybe == nil && asked.big == 1 << 63 && asked.half == 0.1)
	testing.expect(
		t,
		asked.rank == .Hearts &&
		asked.wide == game.WIDE &&
		asked.none == 0 &&
		asked.reach.fine == 0.1 &&
		asked.reach.finer == 0.9999999999999999,
	)
	testing.expect(
		t,
		asked.there == game.Zeros{} &&
		asked.not_there == nil &&
		asked.below &&
		asked.reach.many == 1000 &&
		asked.reach.some == 32,
	)
	testing.expect_value(t, asked.tags, [3]i32{1, 2, 0})
	testing.expect_value(t, asked.sums, [4]i32{31, 41, 3, 2})
	testing.expect(
		t,
		asked.nobody == nil &&
		asked.somebody != nil &&
		asked.few != nil &&
		asked.reach.half == f32(1.0000000596046448),
	)
	testing.expect_value(t, asked.reach.count, -2)
	testing.expect(
		t,
		len(asked.reach.list) == 3 &&
		asked.reach.list[0] == 0 &&
		asked.reach.list[1] == 0.5 &&
		asked.reach.list[2] == 1,
	)
	testing.expect_value(t, asked.reach.far, [2]i32{9, 3})
	testing.expect(t, commands.ask(&m, 8, name = "", reach = {}))
	match.run_ticks(&m, 3)
	asked = match.singleton(&m, game.Asked)
	testing.expect(t, asked.steps == 8 && asked.name == "" && asked.speed == 1.5)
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

// Between two ticks a union's numbers glide while it holds the same type, and never in from what it held before
@(test)
a_union_glides_within_its_type :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	heats, places, between, outside := 0, 0, 0, 0
	for _ in 0 ..< 400 {
		match.frame(&m, 1.0 / 240)
		for row in match.rows(&m, game.Moody) {
			switch v in row.component.mood {
			case f32:
				heats += 1
				if v < 100 || v > 108 do outside += 1
				if v != math.floor(v) do between += 1
			case [2]f32:
				places += 1
				if v.x < 200 || v.x > 208 || v.y < 300 || v.y > 308 do outside += 1
				if v.x != math.floor(v.x) do between += 1
			}
		}
	}
	testing.expect(t, heats > 50)
	testing.expect(t, places > 50)
	testing.expect(t, between > 50)
	testing.expect_value(t, outside, 0)
}
