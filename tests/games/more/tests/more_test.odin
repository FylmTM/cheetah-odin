// The native side of more: scenes that take time, the console, a match's end, releases and two inputs.
package tests

import "cheetah:match"
import "cheetah:sim"
import "core:slice"
import "core:testing"
import "core:time"
import game "game:sim"
import "gen:commands"

begin :: proc(t: ^testing.T, m: ^match.Match, tick_rate := 0, args: []string = nil) -> bool {
	why, ok := match.start(m, match.FOLDER, args, tick_rate = tick_rate)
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

// The match's time waits for the scene to be made, and a tick asked for is a tick run
@(test)
prepares :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	first := match.singleton(&m, game.Dug)
	testing.expect_value(t, first.times, 1) // The first scene's
	testing.expect_value(t, first.seed, 42)
	from := m.packet.tick
	match.run_ticks(&m, 20)
	testing.expect_value(t, m.packet.tick, from + 20)
	dug := match.singleton(&m, game.Dug)
	testing.expect_value(t, dug.times, 2)
	testing.expect_value(t, dug.seed, 5)
	testing.expect_value(t, dug.rooms, 3)
	testing.expect_value(t, len(dug.sizes), 40000)
	testing.expect_value(t, dug.at, 9)
	testing.expect_value(t, dug.names, 3)
	testing.expect_value(t, dug.names_there, 2)
	testing.expect_value(t, dug.there, 3) // Its rooms are there when it is
	testing.expect(t, !dug.ready_inside && dug.ready && !dug.ready_for_nobody)
	n: i32
	for row in match.rows(&m, game.Room) do n += row.component.n
	testing.expect_value(t, n, 140 + 141 + 142)
}

// What the engine says a second time is told: these are what Purr writes of it, and its own tests hold it to JSON
@(test)
reads_and_writes_json :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	match.run_ticks(&m, 3)
	context.allocator = context.temp_allocator
	words := match.singleton(&m, game.Words)
	testing.expect_value(
		t,
		words.written,
		`{"id":"a1","name":"Lobby \"one\"","players":3,"tags":["fast","","new\nline"],"maxPlayers":16,"open":true,"rating":0.1,"created":-9007199254740993,"flags":255,"grade":"é","mode":"Custom","limits":{"min":0,"max":5},"scores":[1,2,3],"counts":{"a":3,"b":2},"history":[{"min":2,"max":0},{"min":0,"max":0},{"min":0,"max":0}],"event":12,"maybe":4,"at":[1.5,2],"by_mode":{"Ranked":5}}`,
	)
	testing.expect_value(t, words.again, words.written)
	testing.expect_value(
		t,
		words.bare,
		`{"id":"","name":"","players":0,"tags":[],"maxPlayers":0,"open":false,"rating":0,"created":0,"flags":0,"grade":"","mode":"Casual","limits":{"min":0,"max":0},"scores":[0,0,0],"counts":{},"history":[],"event":0,"at":[0,0],"by_mode":{}}`,
	)
	testing.expect_value(t, words.refused, 10)
	testing.expect_value(t, words.taken, 4)
	testing.expect_value(t, words.list, `[{"min":4,"max":0},{"min":0,"max":2}]`)
	testing.expect_value(t, words.lobby.counts["a"], 3)
	testing.expect_value(t, words.lobby.maybe, Maybe(i32)(4))
	testing.expect_value(t, words.report, game.report())
	testing.expect_value(t, words.back, words.report)
	testing.expect(t, len(words.report) > 1000)
}

RELEASE :: ODIN_OPTIMIZATION_MODE == .Speed // The test `more` runs these a second time like that

// What's marked `dev` is in every build but a release, and a view that sends it there gets a no
@(test)
sends_what_there_is :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	testing.expect_value(t, match.has_command(&m, "cheat"), !RELEASE)
	testing.expect(
		t,
		match.has_command(&m, "say") &&
		match.has_command(&m, "OddNames") &&
		match.has_command(&m, "odd_names") &&
		!match.has_command(&m, "Told") &&
		!match.has_command(&m, "none"),
	)
	testing.expect_value(t, commands.cheat(&m, 5), !RELEASE)
	testing.expect(
		t,
		commands.say(&m, "hello") &&
		commands.whisper(&m, "abc") &&
		commands.wave(&m) &&
		commands.odd_names(&m, 9, 1, 2, .Late, 3),
	)
	match.run_ticks(&m, 5)
	told := match.singleton(&m, game.Told)
	testing.expect_value(t, told.cheats, 0 if RELEASE else 5)
	testing.expect_value(t, told.cheat_ticks, 0 if RELEASE else told.ticks)
	testing.expect_value(t, told.says, 11)
	testing.expect_value(t, told.last, "hello")
	testing.expect_value(t, told.whispers, 3)
	testing.expect_value(t, told.odd, 1123)
	testing.expect_value(t, told.rate, 60)
}

@(test)
ticks_as_asked :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m, 30) do return
	defer done(t, &m)
	match.run_ticks(&m, 3)
	testing.expect_value(t, match.singleton(&m, game.Told).rate, 30)
}

// A line of the console does what it says, and says why it can't. A release takes none
@(test)
takes_lines :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	testing.expect_value(t, match.has_console(&m), !RELEASE)
	answer, ok := match.console(&m, "cheat 2+3")
	testing.expect_value(t, ok, !RELEASE)
	match.run_ticks(&m, 5)
	testing.expect_value(t, match.singleton(&m, game.Told).cheats, 0 if RELEASE else 5)
	if RELEASE do return
	testing.expect_value(t, answer, "Sent Cheat")
	for wrong in ([]string{"cheat", "cheat lots", "say hello", "none 1", `cheat "1`}) {
		why, fine := match.console(&m, wrong)
		testing.expectf(t, !fine && why != "", "%s: %v %s", wrong, fine, why)
	}
	answer, ok = match.console(&m, "calc (10 + 5) * 2")
	testing.expect(t, ok)
	testing.expect_value(t, answer, "30")
	testing.expect_value(t, match.ask_console(&m, "cheat_", .Next), "")
	testing.expect_value(t, match.ask_console(&m, "cheata", .Next), "CheatALot ")
	testing.expect_value(t, match.ask_console(&m, "", .Up), "calc (10 + 5) * 2")
	answer, ok = match.console(&m, "bind F6 cheat 7")
	testing.expect(t, ok)
	testing.expect_value(t, match.ask_console(&m, "", .Dump), "F6 Cheat 7")
	answer, ok = match.console(&m, "  bind  f9 cheat_a_lot")
	testing.expectf(t, ok, "%s", answer)
	testing.expect_value(t, match.ask_console(&m, "F9", .Shortcut), "Sent CheatALot")
	answer, ok = match.console(&m, "unbind F9")
	testing.expect(t, ok)
	answer, ok = match.console(&m, "help cheat_a_lot")
	testing.expectf(t, ok, "%s", answer)
	answer, ok = match.console(&m, "cheat_a_lot")
	testing.expect_value(t, answer, "Sent CheatALot")
	match.ask_console(&m, "F7 cheat 8\nF8 network", .Restore)
	testing.expect_value(t, match.ask_console(&m, "F6", .Shortcut), "")
	testing.expect_value(t, match.ask_console(&m, "F7", .Shortcut), "Sent Cheat")
	match.run_ticks(&m, 5)
	testing.expect_value(t, match.singleton(&m, game.Told).cheats, 2013)
}

// Its end is the match's last tick, and what came of it is there after that
@(test)
ends_with_a_result :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	match.run_ticks(&m, 5)
	testing.expect_value(t, match.singleton(&m, game.Race).result.winner, sim.NO_PLAYER)
	testing.expect_value(t, match.status(&m).state, match.Session_State.Playing)
	testing.expect(t, commands.win(&m, 3))
	me := match.player(&m)
	match.run_ticks(&m, 10)
	race := match.singleton(&m, game.Race)
	testing.expect_value(t, race.result.winner, me)
	testing.expect_value(t, race.result.laps[me], 3)
	testing.expect_value(t, race.result.line, "won in 3")
	testing.expect_value(t, match.status(&m).state, match.Session_State.None) // Over
	match.run_ticks(&m, 10)
	testing.expect_value(t, match.singleton(&m, game.Race).ticks, race.ticks)
}

// Zeros where nothing is, whatever the type's initial values are
@(test)
nothing_is_zero :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	match.run_ticks(&m, 10)
	dark := match.singleton(&m, game.Dark)
	testing.expect_value(t, [4]i32{dark.missing, dark.resized, dark.made, dark.fresh}, [4]i32{})
	testing.expect(t, !dark.found)
	testing.expect_value(t, dark.by[1].name, "lit")
	testing.expect_value(t, dark.handle, 6)
	testing.expect_value(t, dark.refs, 1)
	lantern, ok := match.get(&m, dark.first, game.Lantern)
	testing.expect(t, ok && lantern.oil == 6)
}

// Past the end is past the end, however large the number
@(test)
past_the_end :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	match.run_ticks(&m, 5)
	past := match.singleton(&m, game.Past)
	testing.expect(t, past.done)
	testing.expect_value(t, past.read, 0)
	testing.expect_value(t, past.written, 15)
	testing.expect_value(t, past.turn, matrix[2, 2]f32{})
	testing.expect_value(t, past.rate, 60 + 24 + 60)
	testing.expect_value(t, past.forward, 1)
	testing.expect_value(t, past.refs, 2)
}

// Two inputs reach the match side by side, each through its own sanitizer; a map goes in the order its keys were added
@(test)
takes_two_inputs :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	for _ in 0 ..< 20 {
		testing.expect(t, match.set_input(&m, game.Feet{left = true, speed = 100}))
		testing.expect(t, match.set_input(&m, game.Hands{pressed = true, force = 100}))
		match.run_ticks(&m, 1)
	}
	climbers := match.rows(&m, game.Climber)
	if !testing.expect_value(t, len(climbers), 1) do return
	climber := climbers[0]
	// The first may come a tick or two later, not more
	testing.expect(t, climber.steps >= 18 && climber.steps == climber.holds)
	testing.expect_value(t, [2]i32{climber.fast, climber.strong}, [2]i32{5, 7})
	testing.expect(t, slice.equal(climber.order[:], []i32{50, 3, -4, 17, 9, 80}))
}

// However long a scene is prepared, a tick asked for is a tick run, and what's pressed after it is there about as soon
@(test)
waits_without_falling_behind :: proc(t: ^testing.T) {
	late: [2][2]int
	for turns, i in ([2]i32{10, 24_000_000}) {
		for rate, j in ([2]string{"60", "120"}) {
			m: match.Match
			why, ok := match.start(&m, match.FOLDER, {"--tick-rate", rate})
			if !testing.expectf(t, ok, "it didn't start: %s", why) do return
			defer done(t, &m)
			if !match.has_console(&m) do return // A release has no such command
			match.run_ticks(&m, 30)
			from := m.packet.tick
			match.run_ticks(&m, 50)
			testing.expect_value(t, m.packet.tick, from + 50) // At the rate that was asked for
			testing.expect(t, commands.load_slowly(&m, turns))
			for _ in 0 ..< 20 {
				before := m.packet.tick
				match.run_ticks(&m, 1)
				testing.expect_value(t, m.packet.tick, before + 1)
				if match.singleton(&m, game.Turned).scenes > 0 do break
			}
			testing.expect_value(t, match.singleton(&m, game.Turned).scenes, 1)
			match.set_input(&m, game.Feet{left = true, speed = 1})
			for match.rows(&m, game.Climber)[0].steps == 0 && late[i][j] < 60 {
				match.run_ticks(&m, 1)
				late[i][j] += 1
			}
		}
	}
	// One more each time the wait is four times as long
	for slow, j in late[1] do testing.expectf(t, slow <= late[0][j] + 8, "%v", late)
}

// A match begins with its first tick, however many frames it takes to be there
@(test)
counts_from_the_start :: proc(t: ^testing.T) {
	for ticks in ([]int{1, 60}) {
		m: match.Match
		why, ok := match.start(&m, match.FOLDER)
		if !testing.expect(t, ok, why) do return
		defer done(t, &m)
		match.run_ticks(&m, ticks)
		testing.expect_value(t, m.packet.tick, ticks)
	}
	// Whose ticks add up to a hair less, or more
	for rate in ([]int{50, 30, 144}) {
		m: match.Match
		why, ok := match.start(&m, match.FOLDER, tick_rate = rate)
		if !testing.expect(t, ok, why) do return
		defer done(t, &m)
		for tick in 1 ..= 400 {
			match.run_ticks(&m, 1)
			if !testing.expectf(
				t,
				m.packet.tick == tick,
				"at %d a second, tick %d came for %d",
				rate,
				m.packet.tick,
				tick,
			) {
				break
			}
		}
	}
}

// What's asked for while a scene is prepared counts for the ticks that were asked for, and for a few more at most
@(test)
one_input_while_preparing :: proc(t: ^testing.T) {
	for stepping in ([]bool{false, true}) {
		m: match.Match
		if !begin(t, &m) do return
		defer done(t, &m)
		if !match.has_console(&m) do return
		match.keep(&m, 5)
		match.run_ticks(&m, 20)
		testing.expect(t, commands.load_slowly(&m, 24_000_000))
		for _ in 0 ..< 3 {
			from := m.packet.tick
			match.frame(&m, 1.0 / 60)
			if m.packet.tick == from do break
		}
		if stepping {
			testing.expect(t, match.pause(&m))
			testing.expect(t, match.step(&m))
		}
		from := m.packet.tick
		match.set_input(&m, game.Feet{left = true, speed = 1})
		began := time.tick_now()
		match.run_ticks(&m, 1)
		// What `match.wait_for_tick` gives at most: the tick itself, one for each of 4 changes that it sees, and one after
		// each of its waits, which a slow or busy machine has more of
		waited := time.tick_since(began)
		most: i32 = 1 + 4
		for wait := 250 * time.Millisecond; wait < waited; wait *= 4 do most += 1
		testing.expect_value(t, m.packet.tick, from + 1)
		if stepping do testing.expect(t, match.pause(&m, false))
		for _ in 0 ..< 90 {
			match.set_input(&m, game.Feet{})
			match.run_ticks(&m, 1)
		}
		steps := match.rows(&m, game.Climber)[0].steps
		testing.expectf(t, steps >= 1 && steps <= most, "%d steps in %v, stepping: %v", steps, waited, stepping)
	}
}

// What can't be shown doesn't take back a step that's on its way, and neither does pausing again
@(test)
a_step_stays_asked_for :: proc(t: ^testing.T) {
	for again in ([]bool{false, true}) {
		m: match.Match
		if !begin(t, &m) do return
		defer done(t, &m)
		if !match.has_console(&m) do return
		match.keep(&m, 5)
		match.run_ticks(&m, 20)
		testing.expect(t, commands.load_slowly(&m, 24_000_000))
		for _ in 0 ..< 3 {
			from := m.packet.tick
			match.frame(&m, 1.0 / 60)
			if m.packet.tick == from do break
		}
		testing.expect(t, match.pause(&m) && match.step(&m))
		if again {
			testing.expect(t, match.pause(&m))
		} else {
			testing.expect(t, !match.show(&m, -1))
		}
		from := m.packet.tick
		match.run_ticks(&m, 1)
		testing.expect_value(t, m.packet.tick, from + 1)
	}
}

// A replay goes a tick on for each, whatever the match's rate, and stops at its end or where it's paused
@(test)
replays_as_asked :: proc(t: ^testing.T) {
	for rate in ([]int{1, 3, 25, 60, 100, 165}) {
		m: match.Match
		if !begin(t, &m, rate) do return
		defer done(t, &m)
		if !match.has_console(&m) do return
		match.keep(&m, 60)
		match.run_ticks(&m, 40)
		data := match.recording(&m)
		defer delete(data)
		why, ok := match.replay(&m, data)
		testing.expect(t, ok, why)
		match.frame(&m, 0)
		from := int(match.travel(&m).shown)
		match.run_ticks(&m, 3)
		testing.expect_value(t, int(match.travel(&m).shown), from) // It's paused
		testing.expect(t, match.pause(&m, false))
		for i in 1 ..= 20 {
			match.run_ticks(&m, 1)
			testing.expectf(
				t,
				int(match.travel(&m).shown) == from + i,
				"rate %d: %d of %d",
				rate,
				int(match.travel(&m).shown) - from,
				i,
			)
		}
		testing.expect(t, match.travel(&m).playing)
		match.run_ticks(&m, 60)
		testing.expect_value(t, match.travel(&m).shown, match.travel(&m).last)
		testing.expect_value(t, match.travel(&m).differs, 0)
	}
}

// What a scene's preparation spawns, sends, starts and rolls is there with it, and a replay makes the same
@(test)
prepares_with_spawns :: proc(t: ^testing.T) {
	Made :: struct {
		n, roll: i32,
		entity:  sim.Entity,
	}
	before: [dynamic]Made
	defer delete(before)
	for run in 0 ..< 2 {
		m: match.Match
		if !begin(t, &m, args = {"--seed", "7"}) do return
		defer done(t, &m)
		if !match.has_console(&m) do return
		match.keep(&m, 60)
		match.run_ticks(&m, 12)
		for size in ([]i32{5, 0, 8}) {
			testing.expect(t, commands.open_mine(&m, size))
			match.run_ticks(&m, 6)
		}
		mined := match.singleton(&m, game.Mined)
		testing.expect_value(t, mined.heard, 3)
		testing.expect_value(t, mined.sum, 13)
		testing.expect(t, mined.group != {})
		warmed: i32
		for row in match.rows(&m, game.Warmed) do warmed += row.n
		testing.expect_value(t, warmed, 13)
		n: int
		for row in match.rows(&m, game.Ore) {
			made := Made{row.n, row.roll, row.entity}
			if run == 0 {
				append(&before, made)
			} else if n < len(before) {
				testing.expect_value(t, made, before[n])
			}
			n += 1
		}
		testing.expect_value(t, n, 13 + 3 + 4)
		testing.expect_value(t, n, len(before))
		data := match.recording(&m)
		defer delete(data)
		why, ok := match.replay(&m, data)
		testing.expect(t, ok, why)
		match.frame(&m, 0)
		testing.expect(t, match.pause(&m, false))
		for _ in 0 ..< 60 do match.run_ticks(&m, 1)
		testing.expect_value(t, match.travel(&m).shown, match.travel(&m).last)
		testing.expect_value(t, match.travel(&m).differs, 0)
		again: int
		for row in match.rows(&m, game.Ore) {
			if again < len(before) do testing.expect_value(t, Made{row.n, row.roll, row.entity}, before[again])
			again += 1
		}
		testing.expect_value(t, again, len(before))
	}
}

// A step that's asked for while a scene is prepared comes when that is there
@(test)
steps_after_preparing :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	if !match.has_console(&m) do return
	match.keep(&m, 5)
	match.run_ticks(&m, 20)
	testing.expect(t, commands.load_slowly(&m, 24_000_000))
	for match.singleton(&m, game.Turned).scenes == 0 {
		from := m.packet.tick
		match.frame(&m, 1.0 / 60)
		if m.packet.tick != from do continue
		testing.expect(t, match.pause(&m))
		match.run_ticks(&m, 1)
		testing.expect_value(t, m.packet.tick, from)
		testing.expect(t, match.step(&m))
		match.run_ticks(&m, 1)
		testing.expect_value(t, m.packet.tick, from + 1)
		testing.expect(t, match.step(&m))
		match.run_ticks(&m, 1)
		testing.expect_value(t, m.packet.tick, from + 2)
		return
	}
}
