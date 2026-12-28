#+feature dynamic-literals
// The native side of kinds: everything that `cheetah:match` reads, sends and says.
package tests

import other "../other_sources"
import "cheetah:match"
import "cheetah:sim"
import "core:math"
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
