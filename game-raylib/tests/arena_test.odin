package tests

import "core:os"
import "core:testing"
import "cheetah:match"
import "cheetah:sim"
import game "game:sim"
import "gen:commands"
import "../view"

// ----------------------------------------------------------------------------------- the rules' own procedures, as they are

@(test)
input_is_never_trusted :: proc(t: ^testing.T) {
	cleaned :: proc(move: [2]f32) -> [2]f32 { c := game.Controls{move}; game.sanitize(&c); return c.move }
	testing.expect_value(t, cleaned({3, 4}), [2]f32{0.6, 0.8})
	testing.expect_value(t, cleaned({0.3, 0}), [2]f32{0.3, 0})
	nan := transmute(f32)u32(0x7fc00000)
	testing.expect_value(t, cleaned({nan, 1}), [2]f32{})
	testing.expect_value(t, cleaned({1e30, 1e30}), [2]f32{})
}

@(test)
nobody_stands_in_a_pillar :: proc(t: ^testing.T) {
	pillars: [dynamic][2]f32
	defer delete(pillars)
	append(&pillars, [2]f32{10, 10})
	at := game.pushed_out({10.2, 10}, 0.35, pillars)
	testing.expect(t, abs(at.x - 10.9) < 0.001 && at.y == 10)
	testing.expect_value(t, game.pushed_out({12, 10}, 0.35, pillars), [2]f32{12, 10})
	testing.expect_value(t, game.keep_in({-5, 50}, 1), [2]f32{1, game.SIZE - 1})
}

@(test)
every_place_has_neighbours_in_the_grid :: proc(t: ^testing.T) {
	for at in ([][2]f32{{0, 0}, {44, 44}, {-1e6, 1e6}, {22, 0}}) {
		cell := game.cell_of(at)
		testing.expect(t, cell - game.CELLS - 1 >= 0 && cell + game.CELLS + 1 < game.CELLS * game.CELLS)
	}
}

@(test)
offers_are_three_and_useful :: proc(t: ^testing.T) {
	round := game.Match{random = sim.random_seeded(5)}
	player := game.fresh_player(0, false)
	player.bolts, player.blades, player.reload = game.BOLTS_MOST, game.BLADES_MOST, game.RELOAD_LEAST
	for _ in 0 ..< 200 {
		game.offer(&player, &round)
		a, b, c := player.choice0, player.choice1, player.choice2
		testing.expect(t, a != b && b != c && a != c)
		for choice in ([]i32{a, b, c}) do switch game.Upgrade(choice) {
		case .Multishot, .Blade, .Rate: testing.fail(t) // At their most already
		case .Damage, .Speed, .Magnet, .Health, .Pierce:
		}
	}
}

// ---------------------------------------------------------------------------------------------------------- the match itself

begin :: proc(t: ^testing.T, m: ^match.Match, seed := "1") {
	if why, ok := match.start(m, match.FOLDER, {"--seed", seed}); !ok do testing.fail_now(t, why)
	for i := 0; i < 30 && len(match.rows(m, game.Player)) == 0; i += 1 do match.run_ticks(m, 1) // It takes a few to join
	if len(match.rows(m, game.Player)) != 1 { match.stop(m); testing.fail_now(t, "nobody joined") }
}
hero :: proc(m: ^match.Match) -> match.Row(game.Player) { return match.rows(m, game.Player)[0] }
place :: proc(m: ^match.Match, of: sim.Entity) -> [2]f32 { pos, _ := match.get(m, of, game.Pos); return pos.at }

@(test)
a_match_begins_with_its_level :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m)
	defer match.stop(&m)
	pillars := match.rows(&m, game.Pillar)
	testing.expect_value(t, len(pillars), len(game.PILLARS))
	for at in game.PILLARS {
		found := false
		for p in pillars do if place(&m, p.entity) == at do found = true
		testing.expect(t, found)
	}
	p := hero(&m)
	testing.expect(t, p.mine && !p.auto && p.health == 100 && p.slot == 0)
	testing.expect_value(t, match.singleton(&m, game.Tuning), game.TUNING)
	testing.expect_value(t, m.problems, 0)
}

@(test)
walking :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m)
	defer match.stop(&m)
	from := place(&m, hero(&m).entity)
	input: match.Input
	match.key_set(&input, .D, true)
	match.run_ticks(&m, 30, &input)
	to := place(&m, hero(&m).entity)
	testing.expect(t, abs(to.x - from.x - 2.3) < 0.3 && to.y == from.y) // 4.6 tiles a second
	testing.expect(t, !hero(&m).left)
}

@(test)
the_computer_plays :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m, "7")
	defer match.stop(&m)
	commands.auto_play(&m, hero(&m).entity, true)
	kills, ups: int
	for _ in 0 ..< 60 * 40 {
		match.run_ticks(&m, 1)
		for fx in match.events(&m, game.Fx, .Verified) {
			if fx.kind == .Kill do kills += 1
			if fx.kind == .Level_Up do ups += 1
		}
	}
	p := hero(&m)
	round := match.singleton(&m, game.Match)
	testing.expect(t, p.auto && round.kills > 20 && p.level > 2)
	testing.expect_value(t, i32(ups), p.level - 1)
	testing.expect(t, abs(kills - int(round.kills)) <= 2) // Those of the last ticks aren't confirmed yet
	testing.expect_value(t, match.status(&m).resyncs, 0)
	testing.expect_value(t, m.problems, 0)
}

// What each card says it does, and nothing besides
@(test)
upgrades_do_what_they_say :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m)
	defer match.stop(&m)
	tuning := match.singleton(&m, game.Tuning)
	tuning.immortal = true // Health is a card's alone
	testing.expect(t, match.poke(&m, tuning))
	for upgrade in game.Upgrade do for full in ([]bool{false, true}) { // As it begins, and with as much as there may be
		p := hero(&m)
		p.damage, p.reload, p.bolts, p.speed = 10, 0.5, 2, 1
		p.blades, p.magnet, p.pierce = 1, 2, 0
		p.health, p.health_most = 30, 100
		if full do p.reload, p.bolts, p.blades, p.health = 0.13, 9, 8, 90
		p.pending, p.choice0, p.choice1, p.choice2 = 1, 7 if upgrade != .Pierce else 0, i32(upgrade), 5 if upgrade != .Magnet else 1
		was := p.component
		testing.expect(t, match.poke(&m, p.component, p.entity))
		match.run_ticks(&m, 1)
		testing.expect(t, commands.choose(&m, p.entity, 1))
		match.run_ticks(&m, 3)
		now := hero(&m)
		damage, reload, bolts, speed, blades, magnet, pierce, health, health_most := was.damage, was.reload, was.bolts, was.speed, was.blades, was.magnet, was.pierce, was.health, was.health_most
		switch upgrade {
		case .Damage:    damage = 13
		case .Rate:      reload = 0.41 if !full else 0.12
		case .Multishot: bolts = 3 if !full else 9
		case .Speed:     speed = 1.1
		case .Blade:     blades = 2 if !full else 8
		case .Magnet:    magnet = 3.2
		case .Health:    health_most, health = 125, 80 if !full else 125
		case .Pierce:    pierce = 1
		}
		same :: proc(a, b: f32) -> bool { return abs(a - b) < 0.0001 }
		testing.expectf(t, now.pending == 0 && now.damage == damage && same(now.reload, reload) && now.bolts == bolts && same(now.speed, speed) && now.blades == blades &&
			same(now.magnet, magnet) && now.pierce == pierce && now.health_most == health_most && now.health >= health && now.health <= health + 1, "%v: from %v to %v", upgrade, was, now.component)
		commands.choose(&m, p.entity, 0) // Nothing is on offer now
		match.run_ticks(&m, 2)
		testing.expect(t, hero(&m).damage == damage && hero(&m).pierce == pierce)
	}
	testing.expect_value(t, m.problems, 0)
}

@(test)
upgrades_wait_in_line :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m)
	defer match.stop(&m)
	p := hero(&m)
	p.xp = 200
	testing.expect(t, match.poke(&m, p.component, p.entity))
	match.run_ticks(&m, 5)
	pending := hero(&m).pending
	testing.expect(t, pending >= 5)
	commands.choose(&m, p.entity, 7) // Nothing that was offered
	match.run_ticks(&m, 3)
	testing.expect_value(t, hero(&m).pending, pending)
	offers: map[[3]i32]bool
	defer delete(offers)
	for left := pending; left > 0; left -= 1 {
		p = hero(&m)
		testing.expect_value(t, p.pending, left)
		testing.expect(t, p.choice0 != p.choice1 && p.choice1 != p.choice2 && p.choice0 != p.choice2)
		offers[{p.choice0, p.choice1, p.choice2}] = true
		commands.choose(&m, p.entity, 1)
		match.run_ticks(&m, 3)
	}
	testing.expect_value(t, hero(&m).pending, 0)
	testing.expect(t, len(offers) > 2)
}

@(test)
nothing_leaves_the_arena :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m)
	defer match.stop(&m)
	commands.place_enemies(&m, i32(game.Kind.Ogre), {5, 5}, 1)
	match.run_ticks(&m, 3)
	for far in ([?][2]f32{{22, 60}, {-1e9, 1e9}, {44, 44}}) {
		testing.expect(t, match.poke(&m, game.Pos{far}, match.rows(&m, game.Enemy)[0].entity))
		match.run_ticks(&m, 5)
		for pos in match.rows(&m, game.Pos) do testing.expect(t, pos.at.x >= 0 && pos.at.x <= 44 && pos.at.y >= 0 && pos.at.y <= 44)
	}
}

@(test)
a_crowd_is_as_large_as_asked_for :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m)
	defer match.stop(&m)
	tuning := match.singleton(&m, game.Tuning)
	tuning.immortal, tuning.crowd = true, 60
	testing.expect(t, match.poke(&m, tuning))
	most := 0
	for _ in 0 ..< 60 {
		match.run_ticks(&m, 1)
		most = max(most, len(match.rows(&m, game.Enemy)))
	}
	testing.expect_value(t, most, 60)
}

@(test)
a_round_ends_and_another_begins :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m)
	defer match.stop(&m)
	commands.restart(&m) // Too early: nothing
	match.run_ticks(&m, 60)
	testing.expect(t, match.singleton(&m, game.Match).time > 0.9)
	p := hero(&m)
	p.health = 1
	match.poke(&m, p.component, p.entity)
	commands.place_enemies(&m, i32(game.Kind.Ogre), place(&m, p.entity), 5)
	for i := 0; i < 300 && !match.singleton(&m, game.Match).over; i += 1 do match.run_ticks(&m, 1)
	testing.expect(t, match.singleton(&m, game.Match).over && hero(&m).down)
	commands.restart(&m)
	match.run_ticks(&m, 5)
	round := match.singleton(&m, game.Match)
	testing.expect(t, !round.over && round.time < 0.2 && round.kills == 0)
	p = hero(&m)
	testing.expect(t, !p.down && p.health == 100 && place(&m, p.entity) == game.start_of(0))
	testing.expect(t, len(match.rows(&m, game.Enemy)) < 5)
}

@(test)
a_friend_helps_up :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m)
	defer match.stop(&m)
	tuning := match.singleton(&m, game.Tuning)
	tuning.spawn_per_second, tuning.spawn_growth = 0, 0
	match.poke(&m, tuning)
	commands.add_bot(&m)
	match.run_ticks(&m, 3)
	testing.expect_value(t, len(match.rows(&m, game.Player)), 2)
	p := hero(&m)
	p.down, p.health = true, 0
	match.poke(&m, p.component, p.entity)
	match.run_ticks(&m, 60)
	testing.expect(t, hero(&m).down && hero(&m).revive > 0.4)
	match.run_ticks(&m, 70)
	testing.expect(t, !hero(&m).down && hero(&m).health >= 50)
	testing.expect(t, !match.singleton(&m, game.Match).over)
}

// Each tick is made again by Cheetah, from the same world and inputs, and nothing in it may come out otherwise
@(test)
every_tick_comes_out_the_same :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m)
	defer match.stop(&m)
	match.check_desync(&m)
	match.smooth_corrections(&m, 0)
	commands.place_enemies(&m, i32(game.Kind.Ghoul), {8, 0}, 200)
	match.run_ticks(&m, 900)
	testing.expect(t, len(match.rows(&m, game.Enemy)) > 100)
	testing.expect_value(t, m.problems, 0)
	match.smooth_corrections(&m, -1) // Cheetah has something against that, and what it says is counted
	match.run_ticks(&m, 2)
	testing.expect_value(t, m.problems, 1)
}

@(test)
the_editors_tools :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m)
	defer match.stop(&m)
	commands.place_pillar(&m, {5, 5})
	commands.place_enemies(&m, i32(game.Kind.Ghoul), {40, 40}, 25)
	match.run_ticks(&m, 3)
	testing.expect_value(t, len(match.rows(&m, game.Pillar)), len(game.PILLARS) + 1)
	ghouls := 0
	for e in match.rows(&m, game.Enemy) do if e.kind == .Ghoul do ghouls += 1
	testing.expect_value(t, ghouls, 25)
	commands.remove_pillar(&m, {5.5, 5})
	commands.clear_enemies(&m)
	match.run_ticks(&m, 3)
	testing.expect_value(t, len(match.rows(&m, game.Pillar)), len(game.PILLARS))
	testing.expect(t, len(match.rows(&m, game.Enemy)) < 3)
	for _ in 0 ..< 5 do commands.add_bot(&m) // There are but four heroes
	match.run_ticks(&m, 3)
	slots: bit_set[0 ..< 4]
	for p in match.rows(&m, game.Player) do slots += {int(p.slot)}
	testing.expect(t, card(slots) == 4 && len(match.rows(&m, game.Player)) == 4)
}

@(test)
a_recorded_match_comes_out_the_same :: proc(t: ^testing.T) {
	m: match.Match
	begin(t, &m, "42")
	match.keep(&m, 1)
	commands.auto_play(&m, hero(&m).entity, true)
	commands.place_enemies(&m, i32(game.Kind.Skeleton), {20, 20}, 60)
	match.run_ticks(&m, 600)
	data := match.recording(&m)
	defer delete(data)
	match.stop(&m)
	testing.expect(t, len(data) > 0)
	if why, ok := match.start(&m, match.FOLDER); !ok do testing.fail_now(t, why)
	defer match.stop(&m)
	went, why, ok := match.check_recording(&m, data)
	testing.expectf(t, ok, "%s", why)
	testing.expect_value(t, went.differs, 0)
	testing.expect(t, went.checked >= 590)
}

// -------------------------------------------------------------------------------------------------------------- the editor

@(test)
the_level_is_as_the_editor_writes_it :: proc(t: ^testing.T) {
	level := game.PILLARS
	file, err := os.read_entire_file(match.GAME + "/sim/level.odin", context.temp_allocator)
	testing.expect(t, err == nil)
	testing.expect_value(t, string(file), view.level_text(level[:]))
}
