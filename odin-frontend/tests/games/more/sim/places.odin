// What a scene has is made before the match goes on
package more

import "cheetah:sim"

@(scene) Main :: struct { seed: i32 }
@(initial) MAIN :: Main{seed = 41}
@(scene) Dungeon :: struct { rooms, seed: i32, places: i32, names: [dynamic]string }
@(component) Room :: struct { n: i32 }
@(row) Room_Row :: struct { room: Room }
@(singleton) Dug :: struct { times, seed, rooms, at, names, names_there, there: i32, sizes, digs: [dynamic]i32, ready_inside, ready, ready_for_nobody: bool }

// What's spawned while a scene is prepared would be another entity on each machine: the rooms come when it's there
dig :: proc(dungeon: Dungeon, dug: ^Dug, places: i32) {
	for i in 0 ..< dungeon.rooms {
		append(&dug.digs, dungeon.seed * 10 + i + places)
		dug.rooms += 1
		if dug.rooms > 1000 do return
	}
}

@(prepare)
make_main :: proc(_: Main, dug: ^Dug, world: sim.World, self: sim.Self) {
	dug.times += 1
	dug.seed = sim.get(world, self, Main).seed + 1
	for i in 0 ..< i32(20000) do append(&dug.sizes, i)
}

// Its parameters, and what's in it, are called as the scene's own fields are
@(prepare)
make_dungeon :: proc(dungeon: Dungeon, places: ^Dug, self: sim.Self, world: sim.World, time: sim.Time) {
	seed := dungeon.seed + 1
	names := sim.clone(dungeon.names)
	append(&names, "end")
	places.times += 1
	places.seed = seed
	for i in 0 ..< i32(20000) do append(&places.sizes, i * seed)
	dig(dungeon, places, dungeon.places)
	places.ready_inside = sim.is_prepared(self)
	there := sim.get(world, self, Dungeon)
	places.at, places.names, places.names_there = time.tick, i32(len(names)), i32(len(there.names))
}
@(on)
dungeon_there :: proc(_: sim.Early_Spawned, dungeon: Dungeon, self: sim.Self, dug: ^Dug) {
	for n in dug.digs { sim.spawn(Room{n = n}); dug.there += 1 if n >= dungeon.seed * 10 else 0 }
	dug.ready, dug.ready_for_nobody = sim.is_prepared(self), sim.is_prepared(self, sim.player(3))
}
@(system)
go_down :: proc(_: sim.With(Main), time: sim.Time) {
	if time.tick != 8 do return
	sim.add(sim.spawn(Here{}, sim.Visibility{}), sim.Owner{}, sim.Transform{}) // Cheetah's own, all zeros
	names: [dynamic]string
	append(&names, "a", "b")
	sim.load_scene(Dungeon{rooms = 3, seed = 4, places = 100, names = sim.clone(names)})
}
