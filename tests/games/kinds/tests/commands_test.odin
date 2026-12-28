#+feature dynamic-literals
// What a player sends: commands with every kind of value, the input, and requests to join or leave.
package tests

import "cheetah:match"
import "cheetah:sim"
import "core:fmt"
import "core:math"
import "core:strings"
import "core:testing"
import game "game:sim"
import "gen:commands"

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

// Each key and button is a bit of its own: letting one go leaves the others held
@(test)
keys_and_buttons :: proc(t: ^testing.T) {
	input: match.Input
	for key in match.Key do match.key_set(&input, key, true, true)
	for key in match.Key {
		match.key_set(&input, key, false)
		testing.expectf(t, !match.key_down(&input, key), "%v is still held", key)
		testing.expectf(t, match.key_pressed(&input, key), "%v wasn't pressed", key)
		for other in match.Key {
			if other != key do testing.expectf(t, match.key_down(&input, other), "%v let %v go", key, other)
		}
		match.key_set(&input, key, true)
	}
	for button in match.Mouse_Button {
		input.mouse_buttons, input.mouse_pressed = 1 << u32(button), 1 << u32(button)
		for other in match.Mouse_Button {
			testing.expect_value(t, match.mouse_down(&input, other), other == button)
			testing.expect_value(t, match.mouse_pressed(&input, other), other == button)
		}
	}
}
