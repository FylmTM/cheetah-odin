// How a match starts, who is in it, and what the editor can do to it
package game

import "cheetah:sim"

@(on)
setup :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	for at in PILLARS do sim.spawn(PILLAR, Pos{at})
}

// The first hero nobody plays, now taken: players leave, so a count of them doesn't say. -1: all are taken
take_slot :: proc(match: ^Match) -> i32 {
	for slot in i32(0) ..< HEROES {
		if match.heroes & (1 << u32(slot)) != 0 do continue
		match.heroes |= 1 << u32(slot)
		return slot
	}
	return -1
}

fresh_player :: proc(slot: i32, auto: bool) -> Player {
	player := PLAYER
	player.slot, player.auto = slot, auto
	return player
}

spawn_player :: proc(slot: i32, auto: bool) -> sim.Entity { return sim.spawn(fresh_player(slot, auto), Pos{start_of(slot)}) }

start_of :: proc(slot: i32) -> [2]f32 { return {SIZE / 2 - 1.5 + f32(slot), SIZE / 2} }

@(row) Bot_Row :: struct { entity: sim.Entity, player: Player, _: sim.Without(sim.Owner) }
@(row) Owned_Row :: struct { entity: sim.Entity, owner: sim.Owner, player: Player }

// With every hero taken, a bot makes room. A host that goes on from a checkpoint has the heroes of friends who were in it,
// and no Player_Left for them: they join again, and have theirs back
@(on)
join :: proc(joined: sim.Player_Joined, match: ^Match, bots: []Bot_Row, owned: []Owned_Row) {
	for row in owned do if row.owner.player == joined.player do return
	slot := take_slot(match)
	for i in i32(0) ..< HEROES do if slot < 0 && match.bots & (1 << u32(i)) != 0 do slot = i
	if slot < 0 do return
	if match.bots & (1 << u32(slot)) != 0 {
		match.bots &~= 1 << u32(slot)
		for bot in bots do if bot.player.slot == slot do sim.destroy(bot.entity)
	}
	sim.add(spawn_player(slot, false), sim.Owner{joined.player})
}

@(on)
leave :: proc(left: sim.Player_Left, match: ^Match, players: []Owned_Row) {
	for row in players {
		if row.owner.player != left.player do continue
		match.heroes &~= 1 << u32(row.player.slot)
		sim.destroy(row.entity)
	}
}

@(row) Blade_Id :: struct { entity: sim.Entity, _: sim.With(Blade) }
@(row) Hero_Row :: struct { entity: sim.Entity, player: Player }

@(on)
again :: proc(_: New_Round, match: ^Match, world: ^sim.World, players: []Hero_Row, enemies: []Enemy_Id, bolts: []Bolt_Id, gems: []Gem_Id, blades: []Blade_Id) {
	for row in enemies do sim.destroy(row.entity)
	for row in bolts do sim.destroy(row.entity)
	for row in gems do sim.destroy(row.entity)
	for row in blades do sim.destroy(row.entity)
	for row in players {
		sim.set(world, row.entity, fresh_player(row.player.slot, row.player.auto))
		sim.set(world, row.entity, Pos{start_of(row.player.slot)})
		sim.snap(row.entity)
	}
	match.time = 0
	match.spawn_debt = 0
	match.kills = 0
	match.gem_bank = 0
	match.over = false
	match.over_for = 0
}

// Anyone's to give: with friends, whoever is ready first
@(command)
restart :: proc(match: Match, _: sim.Sender) { if match.over do sim.send(New_Round{}) }

// ------------------------------------------------------------------------------- the editor's tools, for the host alone

may_edit :: proc(sender: sim.Sender) -> bool { return sender == sim.player(0) }

@(command)
place_enemies :: proc(kind: i32, at: [2]f32, count: i32, match: ^Match, sender: sim.Sender) {
	if !may_edit(sender) do return
	for _ in 0 ..< sim.clamp(count, 1, 200) {
		way := sim.next_float(&match.random) * TURN
		far := sim.sqrt(sim.next_float(&match.random) * f32(count)) * 0.5
		spawn_enemy(Kind(sim.clamp(kind, 0, 4)), at + toward(way) * far, 1)
	}
}

@(command)
place_pillar :: proc(at: [2]f32, sender: sim.Sender) { if may_edit(sender) do sim.spawn(PILLAR, Pos{at}) }

REMOVE_REACH :: 0.9 // Of a click, from a pillar's middle

@(command)
remove_pillar :: proc(at: [2]f32, pillars: []Pillar_Row, sender: sim.Sender) {
	if !may_edit(sender) do return
	for row in pillars do if sim.distance(row.pos.at, at) < REMOVE_REACH do sim.destroy(row.entity)
}

@(command)
add_bot :: proc(match: ^Match, sender: sim.Sender) {
	if !may_edit(sender) do return
	slot := take_slot(match)
	if slot < 0 do return
	match.bots |= 1 << u32(slot)
	spawn_player(slot, true)
}

@(command)
clear_enemies :: proc(enemies: []Enemy_Id, sender: sim.Sender) {
	if !may_edit(sender) do return
	for row in enemies do sim.destroy(row.entity)
}

// Events and commands are numbered in the order they are declared in, and that is what they're called on the wire. This one
// is after the commands because the arena this was ported from has it there: tests/arena.sh compares the numbers.
@(event) New_Round :: struct {}
