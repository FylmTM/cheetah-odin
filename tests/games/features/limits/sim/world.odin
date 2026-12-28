// Match-owned state, filtered systems and tasks for docs/LIMITS.md.
package features

import "cheetah:sim"

@(scene)
Main :: struct {}

@(component)
Player :: struct {
	health: i32,
}

@(initial)
PLAYER :: Player {
	health = 100,
}

@(singleton)
Score :: struct {
	points: i32,
}

@(event, shown)
Hit :: struct {
	self:   sim.Entity,
	line:   i32,
	damage: i32,
}

@(system)
count :: proc(score: ^Score) {
	score.points += 1
}

@(system)
in_arena :: proc(player: ^Player, _: sim.In(Arena)) {
	player.health = max(player.health, 0)
}

@(on)
hit_player :: proc(hit: Hit, _: sim.Self, player: ^Player) {
	player.health -= hit.damage
}

@(command)
set_title :: proc(title: string, lobby: ^Lobby, _: sim.Sender) {
	lobby.title = title
}

@(task)
heal_later :: proc(world: ^sim.World, id: sim.Entity) {
	if player, ok := sim.edit(world, id, Player); ok {
		player.health += 1
	}
	sim.wait_ticks(1)
	if player, ok := sim.edit(world, id, Player); ok {
		player.health += 1
	}
}

@(on)
begin :: proc(_: sim.Early_Spawned, _: sim.With(Arena), world: ^sim.World) {
	id := sim.spawn(PLAYER)
	sim.start(heal_later, world, id)
}

@(on)
check_values :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	items: [dynamic]Item
	copies := copy_items(items[:])
	sim.print(sim.format("%d %d %d", copy_scores(), use_range(), grow_map()))
	sim.print(sim.format("%d %d %d", text_size("café"), read_score("{\"points\":42}"), append_empty()))
	sim.print(format_position({1, 2}))
	_ = ordered_sum()
	_ = copy_argument()
	_ = unwrap(i32(3))
	_ = len(copies)
	sim.print(PLAN.name)
}

@(scene)
Arena :: struct {}

@(on)
load_arena :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	sim.load_scene(Arena{})
}

@(singleton)
Lobby :: struct {
	title: string,
}
