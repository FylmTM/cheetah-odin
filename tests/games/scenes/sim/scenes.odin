// The same as ../original/scenes.purr
package scenes

import "cheetah:sim"

@(settings)
SETTINGS :: sim.Settings {
	tick_rate   = 60,
	prediction  = .Owned,
	max_players = 4,
}

@(scene)
Main :: struct {}
@(scene)
Arena :: struct {
	level: i32,
}

@(component)
Thing :: struct {
	n, seen: i32,
}

@(component)
Friend :: struct {
	of: sim.Entity,
}

@(component)
Gone :: struct {
	n: i32,
}

@(component)
Body :: struct {
	level: i32,
}

@(component)
Fire :: struct {
	left: i32,
}

@(singleton)
Keeper :: struct {
	arena, stays, goes, fire: sim.Entity,
	joined:                   i32,
	group:                    sim.Visibility_Group,
}

@(on)
begin :: proc(_: sim.Early_Spawned, _: sim.With(Main), keeper: ^Keeper) {
	keeper.arena = sim.load_scene(Arena{level = 1})
	keeper.fire = sim.spawn(Fire{left = 3})
	keeper.group = sim.create_group(sim.these({sim.player(0), sim.player(2)}))
}

@(on)
build :: proc(_: sim.Early_Spawned, arena: Arena, keeper: ^Keeper) {
	thing := sim.spawn(Thing{n = arena.level * 10})
	if arena.level == 1 {
		keeper.stays = thing
		keeper.goes = sim.spawn(Thing{n = 5}, Friend{of = thing})
	}
}

@(on)
where_is :: proc(_: sim.Spawned, me: sim.Self, thing: Thing, keeper: Keeper) {
	if me == keeper.stays do sim.keep_loaded(me)
	sim.print(sim.format("1 where %d %v %v", thing.n, sim.scene_of(me) == keeper.arena, sim.scene_of(me) == sim.NONE))
}

@(on)
join :: proc(joined: sim.Player_Joined, keeper: ^Keeper) {
	keeper.joined += 1
	if joined.scene == sim.NONE {
		sim.print(sim.format("2 joined %v", joined.rejoined))
	} else {
		sim.print(sim.format("2 again %v %v", joined.rejoined, joined.scene == keeper.arena))
	}
}

@(system)
change :: proc(thing: ^Thing, time: sim.Time) {
	if time.tick < 9 do thing.n += time.tick
}

@(system, after = change)
watch :: proc(friend: Friend, world: sim.World, time: sim.Time) {
	if time.tick > 12 do return
	had := sim.had(world, friend.of, Thing)
	was, there := sim.try_get_previous(world, friend.of, Thing)
	sim.print(
		sim.format(
			"3 tick %d was %d %v %v %d is %d %v",
			time.tick,
			sim.get_previous(world, friend.of, Thing).n,
			had,
			there,
			was.n,
			sim.get(world, friend.of, Thing).n,
			sim.had(world, friend.of, Gone),
		),
	)
}

@(system)
switch_over :: proc(keeper: ^Keeper, time: sim.Time, world: sim.World) {
	switch time.tick {
	case 10:
		next := Arena {
			level = 2,
		}
		keeper.arena = sim.switch_scene(next)
		sim.join_again(keeper.arena)
	case 12:
		sim.print(sim.format("4 stays %v goes %v", sim.exists(world, keeper.stays), sim.exists(world, keeper.goes)))
	case 13:
		sim.destroy_group(keeper.group)
	}
}

@(task)
burn :: proc(fire: ^Fire, every: i32) {
	for _ in 0 ..< 100 {
		sim.wait_ticks(every)
		fire.left += 1
	}
}

@(task)
smoke :: proc(fire: ^Fire) {
	sim.wait_ticks(500)
	fire.left = 0
}

@(system)
light :: proc(me: sim.Self, fire: ^Fire, time: sim.Time) {
	if time.tick == 1 {
		sim.start(burn, fire, 1)
		sim.start(burn, fire, 2)
		sim.start(smoke, fire)
	}
	if time.tick < 4 || time.tick > 9 do return
	sim.print(
		sim.format(
			"5 tick %d tasks %d burns %d left %d",
			time.tick,
			sim.count_tasks(me),
			sim.count_tasks(me, burn),
			fire.left,
		),
	)
	if time.tick == 6 do sim.cancel_tasks(me, burn)
	if time.tick == 8 do sim.cancel_tasks(me)
}

@(system)
slow :: proc(speed: ^sim.Time_Scale, time: sim.Time) {
	if time.tick != 34 do return
	sim.set_time_scale(speed, 0.5)
	sim.start(unscaled)
	sim.start(scaled)
	sim.start(stepped)
}

@(task)
unscaled :: proc() {
	sim.wait_unscaled_seconds(0.5)
	sim.print("6 unscaled over")
	sim.start(report, i32(1))
}

@(task)
scaled :: proc() {
	sim.wait_seconds(0.5)
	sim.print("6 scaled over")
	sim.start(report, i32(2))
}

@(task)
stepped :: proc() {
	sim.wait_steps(5)
	sim.print("6 five steps over")
	sim.start(report, i32(3))
}

@(event)
Told :: struct {
	by: i32,
}

@(task)
report :: proc(by: i32) {sim.send(Told{by})}
@(on)
hear :: proc(told: Told, time: sim.Time) {sim.print(sim.format("7 %d at %d", told.by, time.tick))}
