// Scenes, files, prefabs with others under them, and tasks that wait for each other.
package roles

import "cheetah:sim"
import "tools"

// --- scenes

@(component)
Tile :: struct {
	n: i32,
}

@(component)
Lamp :: struct {
	lit:  bool,
	name: string,
}

@(initial)
LAMP :: Lamp {
	lit  = true,
	name = "lamp",
}

@(component)
Link :: struct {
	to: sim.Entity `purr:"required"`,
}

// With values of its own
@(scene, number = 3)
Cave :: struct {
	depth: i32,
	seen:  [dynamic]i32,
	name:  string,
}

@(initial)
CAVE :: Cave {
	depth = 9,
	name  = "cave",
}

@(scene)
Attic :: struct {
	dusty: bool,
}

@(singleton)
Places :: struct {
	cave, attic, ship: sim.Entity,
	tiles, freed:      i32,
}

@(system, stage = Order.First)
travel :: proc(_: sim.With(Main), places: ^Places, time: sim.Time) {
	switch time.tick {
	case 1:
		cave := CAVE
		cave.depth = 3
		places.cave = sim.load_scene(cave)
		places.attic = sim.load_scene(Attic{}, Tile{n = 50})
	case 4:
		sim.unload_scene(places.cave)
	}
}

@(on)
fill_cave :: proc(_: sim.Early_Spawned, cave: ^Cave) {
	for i in 0 ..< cave.depth {
		sim.spawn(Tile{i})
		append(&cave.seen, i * i)
	}
	sim.print(sim.format("cave %d deep, %s, %d", cave.depth, cave.name, cave.seen[2]))
}

@(system)
in_cave :: proc(tile: Tile, _: sim.In(Cave), places: ^Places) {places.tiles += tile.n}
@(system)
not_in_cave :: proc(tile: Tile, _: sim.Not_In(Cave), places: ^Places) {places.tiles += tile.n * 100}
@(on)
tile_gone :: proc(_: sim.Destroyed, _: Tile, places: ^Places) {places.freed += 1}
@(system, after = {in_cave, not_in_cave})
tell_places :: proc(places: Places, time: sim.Time, world: sim.World, _: sim.With(Main)) {
	if time.tick < 6 {
		say(
			time,
			sim.format(
				"tiles %d freed %d depth %d",
				places.tiles,
				places.freed,
				sim.get(world, places.cave, Cave).depth,
			),
		)
	}
}

// --- prefabs and what's under what

@(prefab)
Mast :: struct {
	place: sim.Transform,
	lamp:  Lamp,
}

@(prefab)
Ship :: struct {
	place:      sim.Transform,
	tile:       Tile,
	link:       Link `purr:"to=stern"`,
	bow, stern: Mast,
	plain:      Lamp,
}

@(initial)
SHIP :: Ship {
	tile = {n = 7},
	bow = {lamp = {name = "bow"}},
}

@(initial)
MAST :: Mast {
	lamp = {name = "mast", lit = true},
}

@(system)
sail :: proc(_: sim.With(Main), places: ^Places, world: ^sim.World, time: sim.Time) {
	switch time.tick {
	case 2:
		places.ship = sim.spawn_prefab(Ship, Tile{n = 8})
	case 3:
		ship := places.ship
		say(time, sim.format("ship tile %d children %d", sim.get(world^, ship, Tile).n, sim.child_count(world^, ship)))
		for i in 0 ..< sim.child_count(world^, ship) {
			at := sim.child(world^, ship, i)
			lamp := sim.get(world^, at, Lamp)
			say(time, sim.format("child %d %s %v %v", i, lamp.name, lamp.lit, sim.parent(world^, at) == ship))
		}
		first := sim.first_child(world^, ship)
		say(time, sim.format("linked to child 1: %v", sim.get(world^, ship, Link).to == sim.child(world^, ship, 1)))
		if place, ok := sim.edit(world, first, sim.Transform); ok do place.position = {1, 0, 0}
		if place, ok := sim.edit(world, ship, sim.Transform); ok {
			place.position = {0, 5, 0}
			place.rotation = sim.axis_angle([3]f32{0, 1, 0}, f32(90))
		}
	case 4:
		first := sim.first_child(world^, places.ship)
		where_ := sim.local_to_world(world^, first)
		say(time, sim.format("bow at %.2f %.2f %.2f", where_[0, 3], where_[1, 3], where_[2, 3]))
		beside, under := sim.next_sibling(world^, first), sim.parent_to_world(world^, first)
		say(
			time,
			sim.format(
				"beside %v, under %.2f %.2f %.2f",
				beside == sim.child(world^, places.ship, 1),
				under[0, 3],
				under[1, 3],
				under[2, 3],
			),
		)
		sim.set_parent(first, sim.NONE)
	case 5:
		say(time, sim.format("children %d", sim.child_count(world^, places.ship)))
		sim.destroy(places.ship)
	case 6:
		say(time, sim.format("ship %v", sim.exists(world^, places.ship)))
	}
}

// --- tasks

@(singleton)
Work :: struct {
	steps, fuses: i32,
	task, other:  sim.Task,
	done:         bool,
}

@(task)
count_down :: proc(from: i32, name: string) {
	for i := from; i > 0; i -= 1 {
		sim.print(sim.format("%s %d", name, i))
		sim.wait_ticks(1)
	}
	if from == 3 do return
	sim.wait_seconds(0.04)
	sim.print(sim.format("%s over", name))
}

@(task)
waits_for :: proc(other: sim.Task, pair: tools.Pair(i32, string)) {
	sim.await(other)
	swapped := tools.swap(pair)
	sim.print(sim.format("waited %s %d", swapped.a, swapped.b))
}

@(system)
work :: proc(_: sim.With(Main), work: ^Work, time: sim.Time) {
	switch time.tick {
	case 1:
		work.task = sim.start(count_down, 2, "two")
		sim.start(waits_for, work.task, tools.Pair(i32, string){4, "four"})
		work.other = sim.start(count_down, 3, "three")
	case 2:
		say(time, sim.format("running %v %v", sim.is_running(work.task), sim.is_running(work.other)))
		sim.cancel(&work.other)
	case 7:
		say(
			time,
			sim.format(
				"running %v %v cancelled %v completed %v",
				sim.is_running(work.task),
				sim.is_running(work.other),
				sim.is_cancelled(work.other),
				sim.is_completed(work.task),
			),
		)
	}
}

// --- the match's own speed

@(system, fixed)
steps :: proc(_: sim.With(Main), work: ^Work) {work.steps += 1}
@(system)
slow_down :: proc(_: sim.With(Main), speed: ^sim.Time_Scale, time: sim.Time, work: Work) {
	if time.tick == 2 do sim.set_time_scale(speed, 0.5)
	if time.tick == 3 do say(time, sim.format("delta %.3f of %.3f", time.delta, time.dt))
	if time.tick == 10 do say(time, sim.format("steps %d now %.2f t %.2f", work.steps, time.now, time.t))
	if time.tick == 9 {
		say(
			time,
			sim.format(
				"rate %d before %.3f at %.1f stepping %v rewinds %.1f seed %d",
				time.tick_rate,
				time.step_now,
				time.ticks,
				time.stepping,
				time.max_rewind,
				sim.match_seed(),
			),
		)
	}
}

// --- the server's files

@(system)
store :: proc(_: sim.With(Main), time: sim.Time) {
	bytes: [dynamic]u8
	append(&bytes, 7, 8)
	if time.tick == 1 {
		sim.save("roles/a", bytes)
		sim.save("roles/b", bytes)
	}
	if time.tick == 3 {
		sim.load("roles/a")
		sim.load("roles/none")
		sim.list_saved("roles/", sim.NONE)
	}
	if time.tick == 5 do sim.delete_saved("roles/b")
	if time.tick == 7 do sim.load("roles/b")
}

@(on)
start_reading :: proc(_: sim.Spawned, _: sim.With(Main), work: ^Work, mapped: ^Mapped) {
	sim.start(reads_files, work, mapped)
}

// The same, waited for. What's changed meanwhile is there afterwards, and the parts of a statement keep their order
@(task)
reads_files :: proc(work: ^Work, map_: ^Mapped) {
	first := sim.wait_load("roles/none")
	sim.print(sim.format("read none %v %v", first.found, first.failed))
	sim.print(sim.format("read bad %v", sim.wait_load("").failed))
	map_.ground = sim.grid2(20, 10, i32)
	sim.set_cell(&map_.ground, {3, 4}, 77)
	sim.set_cell3(&map_.deep, {1, 2, 3}, .Rock)
	sim.save("maps/ground", sim.grid_bytes(map_.ground))
	sim.save("maps/deep", sim.grid_bytes(map_.deep))
	before :=
		sim.cell(map_.ground, {3, 4}) +
		i32(len(sim.wait_load("maps/ground").bytes)) -
		i32(len(sim.grid_bytes(map_.ground)))
	copied := sim.clone(map_.ground)
	sim.set_cell(&map_.ground, {3, 4}, 5)
	saved := sim.wait_load("maps/ground")
	good := sim.read_grid(&map_.again, saved.bytes)
	deep := sim.read_grid(&map_.deep_again, sim.wait_load("maps/deep").bytes)
	wrong: [dynamic]u8
	append(&wrong, 1, 2, 3)
	bad := sim.read_grid(&map_.again, wrong)
	sim.print(
		sim.format(
			"read %d %v %v %v: %d %d %d %d",
			before,
			good,
			deep,
			bad,
			sim.cell(map_.ground, {3, 4}),
			sim.cell(map_.again, {3, 4}),
			sim.cell(copied, {3, 4}),
			i32(sim.cell3(map_.deep_again, {1, 2, 3})),
		),
	)
	small: sim.Grid2(i8)
	wide := sim.grid2(3, 3, i32)
	sim.set_cell(&wide, {1, 2}, 127)
	fits := sim.read_grid(&small, sim.grid_bytes(wide))
	sim.set_cell(&wide, {0, 0}, 128)
	too_wide := sim.read_grid(&small, sim.grid_bytes(wide))
	deeper := sim.grid3(3, 3, 3, i32)
	sim.set_cell3(&deeper, {2, 2, 2}, -1)
	unnamed := sim.read_grid(&map_.deep_again, sim.grid_bytes(deeper))
	sim.print(
		sim.format(
			"read narrow %v %v: %d; unnamed %v %d",
			fits,
			too_wide,
			i32(sim.cell(small, {1, 2})),
			unnamed,
			i32(sim.cell3(map_.deep_again, {2, 2, 2})),
		),
	)
	page := sim.wait_list("maps/")
	next := sim.wait_list("maps/", page.keys[0])
	sim.print(
		sim.format("read pages %d %s %d %v %v", len(page.keys), page.keys[1], len(next.keys), next.more, next.failed),
	)
}

// Tasks with parts of the match, as they are each time they go on. The one of an entity that's destroyed ends with it
@(component)
Fuse :: struct {
	n, left: i32,
}

@(on)
start_fuses :: proc(_: sim.Spawned, _: sim.With(Main)) {
	target := sim.spawn(Fuse{n = 9})
	for n in i32(1) ..= 3 do sim.spawn(Fuse{n = n, left = n * 2}, Aims{target})
}

@(row)
Fuse_Row :: struct {
	fuse: Fuse,
}

@(component)
Aims :: struct {
	at: sim.Entity,
}

@(on)
arm :: proc(_: sim.Spawned, fuse: ^Fuse, aims: Aims, world: ^sim.World, work: ^Work, all: []Fuse_Row) {
	sim.start(burns, fuse, aims.at, world, work, all)
}

@(task)
burns :: proc(fuse: ^Fuse, target: sim.Entity, world: ^sim.World, work: ^Work, all: []Fuse_Row) {
	for fuse.left > 0 {
		sim.wait_ticks(1)
		fuse.left -= 1
		if other, ok := sim.edit(world, target, Fuse); ok do other.left += 10
	}
	seen: i32
	for row in all do seen += row.fuse.n
	other, there := sim.try_get(world^, target, Fuse)
	work.fuses += 1
	sim.print(sim.format("fuse %d burnt, %v %d, %d seen, %d so far", fuse.n, there, other.left, seen, work.fuses))
}

@(system)
snuff :: proc(entity: sim.Self, fuse: Fuse, time: sim.Time) {
	if time.tick == 4 && fuse.n == 3 do sim.destroy(entity)
}

Kind_Of_Ground :: enum u8 {
	Air,
	Rock,
}

@(singleton)
Mapped :: struct {
	ground, again:    sim.Grid2(i32),
	deep, deep_again: sim.Grid3(Kind_Of_Ground),
}

@(on)
loaded :: proc(answer: sim.Loaded) {
	sim.print(sim.format("loaded %s %v %v %d", answer.key, answer.found, answer.failed, len(answer.bytes)))
}

@(on)
listed :: proc(answer: sim.Listed) {
	for key in answer.keys do sim.print(sim.format("listed %s", key))
}

// --- who sees what

@(system)
hide :: proc(_: sim.With(Main), time: sim.Time) {
	if time.tick != 1 do return
	audience := sim.nobody()
	sim.audience_add(&audience, sim.player(2))
	group := sim.create_group(audience)
	sim.audience_remove(&audience, sim.player(2))
	say(
		time,
		sim.format(
			"audience %v %v %v",
			sim.audience_has(audience, sim.player(2)),
			sim.audience_has(sim.everyone(), sim.player(1)),
			sim.audience_has(sim.only(sim.player(1)), sim.player(1)),
		),
	)
	sim.spawn(Lamp{name = "secret"}, sim.Visibility{group})
	sim.set_group(group, sim.only(sim.player(1)))
}

@(on)
lamp_seen :: proc(_: sim.Early_Spawned, lamp: Lamp, visibility: ^sim.Visibility) {
	sim.restrict(visibility, sim.only(sim.player(3)), Lamp)
	sim.print(sim.format("hidden %s", lamp.name))
}

// A jump out of two loops, with a wait between: what's to happen after it is kept across the wait
@(task)
leaves_loops :: proc() {
	outer: for i in i32(0) ..< 3 {
		for j in i32(0) ..< 3 {
			sim.wait_ticks(1)
			if i == 1 do continue outer
			if i == 2 do break outer
			if j == 1 do break
		}
		sim.print(sim.format("left %d", i))
	}
	total := [2]i32{adds(1), adds(2)}
	sim.wait_ticks(1)
	sim.print(sim.format("done with the loops %d", total[0] + total[1]))
}

adds :: proc(x: i32) -> i32 {return x + 1}
@(on)
start_leaving :: proc(_: sim.Spawned, _: sim.With(Main)) {sim.start(leaves_loops)}
