// Tests of the example's rules: they start the match, play it and read it as a program does. No window opens.
//
//	cheetah odin test example/tests -define:ODIN_TEST_THREADS=1
//
// A program runs one match at a time, so the tests run one after the other.
package tests

import "../rules"
import "cheetah:box2d"
import "cheetah:match"
import "cheetah:sim"
import "core:fmt"
import "core:os"
import "core:slice"
import "core:strings"
import "core:testing"
import "gen:commands"

// A match with one player, who stands at a station
begin :: proc(t: ^testing.T, m: ^match.Match, at: rules.Station, away: [2]f32 = {}) -> (player: sim.Entity) {
	context.allocator = context.temp_allocator
	match.only_this_machine()
	m.quiet = true // What it says is in m.messages
	if why, ok := match.start(m, match.FOLDER, {"--seed", "7"}); !ok do testing.fail_now(t, why)
	match.check_desync(m) // Runs every tick twice and compares: m.problems counts what differs
	match.run_ticks(m, 5)
	for row in match.rows(m, rules.Player) do player = row.entity
	stand(t, m, player, rules.PLACES[at] + away)
	return
}

finish :: proc(t: ^testing.T, m: ^match.Match) {
	testing.expectf(t, m.problems == 0, "%v", m.messages[:])
	match.stop(m)
	free_all(context.temp_allocator)
}

// `poke` writes a component, for a test that begins in the middle of something
stand :: proc(t: ^testing.T, m: ^match.Match, player: sim.Entity, at: [2]f32) {
	body, _ := match.get(m, player, box2d.Body)
	body.position = at
	testing.expect(t, match.poke(m, body, player))
	match.run_ticks(m, 2)
}

press :: proc(m: ^match.Match, key: match.Key) {
	input: match.Input
	match.key_set(&input, key, true, pressed = true)
	match.run_ticks(m, 1, &input)
	match.run_ticks(m, 2) // What it sent is heard, and what that spawned is there
}

state :: proc(m: ^match.Match, $T: typeid) -> T {
	value, _ := match.singleton(m, T)
	return value
}

count :: proc(m: ^match.Match, $T: typeid) -> int {return len(match.rows(m, T))}

// Helpers are ordinary procedures, and give the same as in a match, to the bit
@(test)
helpers :: proc(t: ^testing.T) {
	testing.expect_value(t, rules.station_at({8, 0}), rules.Station.Board)
	testing.expect_value(t, rules.station_at({0, 5.5}), nil)
	testing.expect_value(t, rules.initials("Ada Lovelace"), "AL")
	free_all(context.temp_allocator)
}

@(test)
walking :: proc(t: ^testing.T) {
	m: match.Match
	player := begin(t, &m, .Board)
	input: match.Input
	match.key_set(&input, .D, true)
	match.run_ticks(&m, match.rate(&m), &input) // For a second
	body, _ := match.get(&m, player, box2d.Body)
	testing.expectf(t, abs(body.position.x - 8 - rules.SPEED) < 0.3, "%v", body.position)
	testing.expect(t, commands.rename(&m, player, "  Ada, who has a very long name"))
	match.run_ticks(&m, 3)
	row, _ := match.get(&m, player, rules.Player, .Verified)
	testing.expect_value(t, row.name, "Ada, who has a v")
	testing.expect_value(t, match.players(&m), 1)
	finish(t, &m)
}

@(test)
shooting :: proc(t: ^testing.T) {
	m: match.Match
	player := begin(t, &m, .Range)
	shots, hits, fewest := 0, 0, 3
	for _ in 0 ..< 200 {
		if targets := match.rows(&m, rules.Target); len(targets) > 0 {
			at, _ := match.get(&m, targets[0].entity, box2d.Body)
			match.set_input(&m, rules.Look{at = at.position})
		}
		input: match.Input
		match.key_set(&input, .Left_Ctrl, true)
		match.run_ticks(&m, 1, &input)
		for shot in match.events(&m, rules.Shot, .Verified) {
			shots += 1
			hits += int(shot.hit)
		}
		fewest = min(fewest, count(&m, rules.Target))
	}
	testing.expectf(t, shots > 8 && hits > 6 && fewest < 3, "%d shots, %d hits, %d targets", shots, hits, fewest)
	row, _ := match.get(&m, player, rules.Player)
	testing.expect(t, row.score > 0)
	match.run_ticks(&m, 150) // They come back
	testing.expect_value(t, count(&m, rules.Target), 3)
	finish(t, &m)
}

@(test)
crates :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m, .Crates, {0, 2})
	crate := match.rows(&m, rules.Crate)[0].entity
	body, _ := match.get(&m, crate, box2d.Body)
	body.position = rules.PLACES[.Crates] + {5, 1}
	match.poke(&m, body, crate)
	match.run_ticks(&m, 5)
	testing.expect_value(t, match.rows(&m, rules.Plate)[0].crates, 1)
	body.position = rules.PLACES[.Crates] + {0, 3.5}
	match.poke(&m, body, crate)
	match.run_ticks(&m, 5)
	testing.expect_value(t, match.rows(&m, rules.Plate)[0].crates, 0)
	press(&m, .E)
	match.run_ticks(&m, 10)
	pushed, _ := match.get(&m, crate, box2d.Body)
	testing.expect(t, pushed.position.y > body.position.y + 0.05)
	finish(t, &m)
}

@(test)
lights :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m, .Lights)
	press(&m, .E)
	testing.expect_value(t, state(&m, rules.Lights).how, rules.Lights{how = .Running}.how)
	match.run_ticks(&m, 30)
	lit := 0
	for lamp in match.rows(&m, rules.Lamp) do lit += int(lamp.light > 0)
	testing.expect(t, lit > 2)
	press(&m, .E) // Again: it stops
	testing.expect_value(t, fmt.tprint(state(&m, rules.Lights).how), "Stopped")
	press(&m, .E)
	match.run_ticks(&m, 300)
	testing.expect_value(t, fmt.tprint(state(&m, rules.Lights).how), "Over")
	finish(t, &m)
}

@(test)
caves :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m, .Cave, {-6, 0})
	was := state(&m, rules.Caves)
	testing.expect(t, was.rocks > 0 && was.gems == 1 && was.visits == 1)
	for _ in 0 ..< 4 {
		press(&m, .E)
		match.run_ticks(&m, 5)
	}
	now := state(&m, rules.Caves)
	testing.expect(t, now.now != was.now && !match.exists(&m, was.now) && now.visits == 5)
	testing.expect_value(t, now.gems, rules.DEEPEST) // As deep as it is
	press(&m, .E) // The hall beside it, whose gems stay when it goes
	match.run_ticks(&m, 5)
	testing.expect_value(t, state(&m, rules.Caves).gems, 5 + 6)
	press(&m, .E)
	match.run_ticks(&m, 5)
	testing.expect_value(t, state(&m, rules.Caves).gems, 5 + 6)
	finish(t, &m)
}

@(test)
carts :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m, .Carts, {0, -3})
	milk := match.prefab(&m, rules.Milk_Cart, rules.Cargo)
	testing.expect(t, commands.order(&m, {what = milk, count = 9})) // `max` makes it 3
	match.run_ticks(&m, 125)
	bottles := 0
	for cargo in match.rows(&m, rules.Cargo) {
		if cargo.name == "milk" do bottles += 1
	}
	testing.expect_value(t, bottles, 3)
	testing.expect_value(t, state(&m, rules.Yard).parts, 3) // Two wheels and a crane
	for cart in match.rows(&m, rules.Cart) {
		place, _ := match.get(&m, cart.entity, sim.Transform)
		testing.expect(t, place.scale == 1 && place.position.x > -5)
	}
	testing.expect(t, commands.break_wheel(&m, state(&m, rules.Cart_Orders).last))
	match.run_ticks(&m, 3)
	loose := state(&m, rules.Yard).loose
	for row in m.packet.entities {
		if row.entity == loose do testing.expect_value(t, row.parent, match.NONE)
	}
	testing.expect_value(t, state(&m, rules.Yard).parts, 2)
	finish(t, &m)
}

@(test)
paint :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m, .Paint)
	match.run_ticks(&m, 30)
	middle := rules.paint_cell(rules.PLACES[.Paint])
	testing.expect_value(t, sim.cell(state(&m, rules.Paint).colors, middle), 1)
	press(&m, .E)
	match.run_ticks(&m, 5)
	testing.expect(t, state(&m, rules.Paint).saved > 0)
	press(&m, .R)
	match.run_ticks(&m, 10)
	// Once Cheetah answers here too, this is "read, and the corner is gone", and there are two pages
	testing.expect_value(t, state(&m, rules.Paint).said, "asked for it")
	finish(t, &m)
}

@(test)
board :: proc(t: ^testing.T) {
	m: match.Match
	player := begin(t, &m, .Board)
	testing.expect_value(t, len(state(&m, rules.Board).lines), 2)
	testing.expect_value(t, state(&m, rules.Board).sum, 2.5)
	commands.write(&m, player, "grün, grün and 40")
	commands.write(&m, player, "/ink 2")
	match.run_ticks(&m, 3)
	now := state(&m, rules.Board)
	testing.expect_value(t, now.lines[2].text, "grün, grün and 40")
	testing.expect_value(t, now.sum, 42.5)
	testing.expect_value(t, now.words["grün"], 2)
	testing.expect(t, strings.contains(now.json, `{"word":"grün","n":2}`), now.json)
	json := strings.clone(now.json, context.temp_allocator) // What a match gives is there until its next frame
	testing.expect_value(t, sim.set_len(now.writers), 2)
	testing.expect_value(t, match.rows(&m, rules.Player)[0].number, 2)
	testing.expect(t, commands.wipe(&m))
	match.run_ticks(&m, 3)
	testing.expect(t, len(state(&m, rules.Board).lines) == 0 && state(&m, rules.Board).json == json)
	finish(t, &m)
}

@(test)
cards :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m, .Cards)
	card := match.rows(&m, rules.Card)[0]
	testing.expect(t, card.mine && card.value > 0)
	press(&m, .E)
	testing.expect(t, match.rows(&m, rules.Card)[0].seen_by != card.seen_by)
	press(&m, .R)
	testing.expect(t, match.rows(&m, rules.Card)[0].seen_by == card.seen_by)
	testing.expect(t, commands.show_card(&m, card.entity, sim.player(1)))
	match.run_ticks(&m, 3)
	testing.expect(t, match.rows(&m, rules.Card)[0].seen_by != card.seen_by)
	testing.expect_value(t, count(&m, rules.Secret), 1)
	finish(t, &m)
}

@(test)
clock :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m, .Clock)
	steps :: proc(m: ^match.Match) -> i32 {
		was := state(m, rules.Clock).steps
		match.run_ticks(m, 40)
		return state(m, rules.Clock).steps - was
	}
	testing.expect_value(t, steps(&m), 40)
	press(&m, .E)
	testing.expect_value(t, steps(&m), 10)

	press(&m, .E)
	testing.expect_value(t, steps(&m), 40)
	finish(t, &m)
}

@(test)
flock :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m, .Flock, {-6, 0})
	testing.expect_value(t, count(&m, rules.Bird), rules.BIRDS)
	testing.expect(t, state(&m, rules.Tracks).moved > 0)
	press(&m, .E)
	afraid := 0
	for bird in match.rows(&m, rules.Bird) do afraid += int(bird.fear > 0)
	testing.expect_value(t, afraid, rules.BIRDS)
	finish(t, &m)
}

@(test)
guard :: proc(t: ^testing.T) {
	m: match.Match
	player := begin(t, &m, .Board)
	match.run_ticks(&m, 60)
	walks := match.rows(&m, rules.Guard)[0]
	testing.expect(t, walks.doing == .Walking && walks.alarms == 0)
	stand(t, &m, player, rules.PLACES[.Guard]) // Between the walls
	match.run_ticks(&m, 400)
	hunts := match.rows(&m, rules.Guard)[0]
	testing.expect(t, hunts.alarms > 0)
	middle := rules.PLACES[.Guard]
	for corner in hunts.path do testing.expect(t, !rules.in_wall((corner - middle) * 1.0001) || len(hunts.path) == 2)
	finish(t, &m)
}

@(test)
meadow :: proc(t: ^testing.T) {
	m: match.Match
	player := begin(t, &m, .Board)
	// The flowers near the player, wherever they go, and those left behind are taken away
	for at in ([?][2]f32{{-25, -5.5}, {25, 5.5}}) {
		stand(t, &m, player, at)
		match.run_ticks(&m, 90)
		flowers := match.rows(&m, rules.Flower)
		testing.expect(t, len(flowers) > 5)
		for flower in flowers do testing.expect(t, abs(flower.at.x - at.x) <= 32)
	}
	finish(t, &m)
}

// ---------------------------------------------------------------------- what cheetah:match has for tests and for tools

@(test)
back_in_time :: proc(t: ^testing.T) {
	m: match.Match
	player := begin(t, &m, .Board)
	match.keep(&m, 10)
	match.run_ticks(&m, 60)
	testing.expect(t, match.pause(&m) && match.travel(&m).state == .Paused)
	now := int(match.travel(&m).shown)
	testing.expect(t, match.show(&m, now - 30))
	match.frame(&m, 0)
	testing.expect_value(t, int(match.travel(&m).shown), now - 30)
	testing.expect(t, match.step(&m))
	match.frame(&m, 0)
	testing.expect_value(t, int(match.travel(&m).shown), now - 29)
	testing.expect(t, match.continue_from_here(&m) && match.pause(&m, false))
	match.run_ticks(&m, 1)
	testing.expect(t, match.exists(&m, player) && int(match.travel(&m).last) < now)
	finish(t, &m)
}

@(test)
recorded :: proc(t: ^testing.T) {
	m: match.Match
	player := begin(t, &m, .Range)
	match.keep(&m, 5)
	match.run_ticks(&m, 60)
	commands.write(&m, player, "this is recorded")
	match.run_ticks(&m, 60)
	data := match.recording(&m)
	defer delete(data)
	ticks, readable := match.recorded_ticks(data)
	testing.expectf(t, readable && len(ticks) >= 110, "%d ticks", len(ticks))
	finish(t, &m)

	// Another match plays it and compares every tick
	again: match.Match
	begin(t, &again, .Board)
	travel, why, ok := match.check_recording(&again, data)
	testing.expectf(t, ok && travel.differs == 0 && travel.checked > 100, "%s %v", why, travel)
	match.replay_end(&again)
	finish(t, &again)
}

@(test)
checkpoint :: proc(t: ^testing.T) {
	m: match.Match
	player := begin(t, &m, .Board)
	commands.write(&m, player, "before")
	match.run_ticks(&m, 3)
	said, saved := match.save_checkpoint(&m, CHECKPOINTS, "test")
	testing.expect(t, saved, said)
	defer {
		files, _ := os.read_all_directory_by_path(CHECKPOINTS, context.temp_allocator)
		for f in files {
			if strings.has_prefix(f.name, "test") do os.remove(f.fullpath)
		}
	}
	commands.write(&m, player, "after")
	match.run_ticks(&m, 3)
	testing.expect_value(t, len(state(&m, rules.Board).lines), 4)
	loaded: bool
	said, loaded = match.load_checkpoint(&m, CHECKPOINTS, "test")
	testing.expect(t, loaded, said)
	match.run_ticks(&m, 3)
	testing.expect_value(t, len(state(&m, rules.Board).lines), 3)
	finish(t, &m)
}

CHECKPOINTS :: ".build/checkpoints"

@(test)
from_the_console :: proc(t: ^testing.T) {
	m: match.Match
	player := begin(t, &m, .Board)
	testing.expect(t, match.has_console(&m) && match.has_command(&m, "give") && !match.has_command(&m, "take"))
	answer, ok := match.console(&m, "give 15")
	testing.expect(t, ok, answer)
	match.run_ticks(&m, 3)
	row, _ := match.get(&m, player, rules.Player)
	testing.expect_value(t, row.score, 15)
	_, ok = match.console(&m, "give everything")
	testing.expect(t, !ok)
	finish(t, &m)
}

@(test)
the_end :: proc(t: ^testing.T) {
	m: match.Match
	player := begin(t, &m, .Lights)
	commands.rename(&m, player, "Ada")
	commands.give(&m)
	match.run_ticks(&m, 3)
	press(&m, .E)
	names := make([dynamic]string, context.temp_allocator)
	for _ in 0 ..< 60 {
		match.run_ticks(&m, 1)
		for event in match.all_events(&m) do append(&names, event.type) // Whatever there is, by its name
	}
	testing.expect(t, slice.contains(names[:], "Lit"))
	commands.end(&m)
	for _ in 0 ..< 10 do match.frame(&m, 1.0 / 60)
	result, there := match.singleton(&m, rules.Game)
	testing.expect(t, there && match.status(&m).state == .None)
	testing.expect_value(t, result.best, "Ada")
	testing.expect_value(t, result.points, 10)
	finish(t, &m)
}
