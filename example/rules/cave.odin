// Scenes: parts of the world that are loaded and unloaded while the match goes on
package rules

import "cheetah:sim"

CAVE :: 13 // Cells each way
DEEPEST :: 5

@(scene)
Cave :: struct {
	depth, seed: i32,
}

// With a number of its own, a scene can be renamed without breaking recordings and saves
@(scene, number = 7)
Hall :: struct {
	gems: i32,
}

@(component)
Rock :: struct {
	at: [2]i32,
}

@(component)
Gem :: struct {
	at:    [2]f32,
	worth: i32,
}

@(singleton)
Caves :: struct {
	now, hall:                 sim.Entity,
	seen_hall:                 bool,
	cells:                     sim.Grid2(bool),
	rocks, gems, kept, visits: i32,
}

@(on)
first_cave :: proc(_: sim.Spawned, _: sim.With(Main), caves: ^Caves) {
	caves.now = sim.load_scene(Cave{depth = 1, seed = 1})
}

// Makes what a scene has before it's part of the match. It runs on a thread of its own: the match waits for it, and the
// window doesn't
@(prepare)
dig :: proc(cave: Cave, caves: ^Caves) {
	random := sim.random_seeded(i64(cave.seed))
	caves.cells = sim.grid2(CAVE, CAVE, bool)
	at := [2]i32{CAVE / 2, CAVE / 2}
	for _ in 0 ..< 60 + cave.depth * 5 {
		sim.set_cell(&caves.cells, at, true)
		step :=
			[2]i32{sim.next_int(&random, -1, 2), 0} if sim.next_bool(&random) else {0, sim.next_int(&random, -1, 2)}
		at = sim.clamp(at + step, [2]i32{1, 1}, [2]i32{CAVE - 2, CAVE - 2})
	}
}

// Then the match goes on, and what this spawns belongs to the scene
@(on)
fill_cave :: proc(_: sim.Early_Spawned, cave: Cave, self: sim.Self, caves: Caves, game: ^Game) {
	if !sim.is_prepared(self) do return
	for y in i32(0) ..< CAVE {
		for x in i32(0) ..< CAVE {
			if !sim.cell(caves.cells, {x, y}) do sim.spawn(Rock{{x, y}})
		}
	}
	at := PLACES[.Cave]
	for _ in 0 ..< cave.depth do sim.spawn(Gem{at + sim.next_float2(&game.random, -3, 3), cave.depth})
	sim.join_again(self) // Each player joins once more, for this scene: the handler below
}

@(on)
visit :: proc(joined: sim.Player_Joined, caves: ^Caves) {
	if joined.scene != sim.NONE && joined.scene == caves.now do caves.visits += 1
}

@(on)
next_cave :: proc(used: Used, caves: ^Caves, world: sim.World, game: ^Game) {
	if used.station != .Cave do return
	depth := sim.get(world, caves.now, Cave).depth
	switch {
	case caves.hall != sim.NONE:
		sim.unload_scene(caves.hall)
		caves.hall = sim.NONE
	case depth == DEEPEST && !caves.seen_hall:
		// Beside the cave there is
		caves.hall = sim.load_scene(Hall{gems = 6})
		caves.seen_hall = true
	case:
		// In place of all that are loaded
		caves.now = sim.switch_scene(Cave{depth = depth % DEEPEST + 1, seed = sim.next_int(&game.random)})
		caves.seen_hall = false
	}
}

@(on)
fill_hall :: proc(_: sim.Early_Spawned, hall: Hall) {
	for n in 0 ..< hall.gems do sim.spawn(Gem{PLACES[.Cave] + {f32(n) - 2.5, 4}, 10})
}

@(on)
new_gem :: proc(_: sim.Spawned, self: sim.Self, gem: Gem, caves: Caves) {
	// It stays when its scene goes. sim.scene_of can only be asked by handlers
	if gem.worth == 10 && sim.scene_of(self) == caves.hall do sim.keep_loaded(self)
}

@(system)
count_none :: proc(caves: ^Caves) {caves.rocks, caves.gems, caves.kept = 0, 0, 0}
// A system can run for only those entities that a loaded scene has, or for those it hasn't
@(system, after = count_none)
count_rocks :: proc(_: sim.With(Rock), _: sim.In(Cave), caves: ^Caves) {caves.rocks += 1}
@(system, after = count_none)
count_gems :: proc(_: sim.With(Gem), caves: ^Caves) {caves.gems += 1}
@(system, after = count_none)
count_kept :: proc(_: sim.With(Gem), _: sim.Not_In(Cave), caves: ^Caves) {caves.kept += 1}

@(system)
take_gems :: proc(self: sim.Self, gem: Gem, players: []Player_Row, world: ^sim.World) {
	for row in players {
		if sim.distance(row.body.position, gem.at) < 0.7 {
			add_score(world, row.entity, gem.worth)
			sim.destroy(self)
			return
		}
	}
}
