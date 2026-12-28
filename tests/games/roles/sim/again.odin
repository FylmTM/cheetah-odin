// What a task reads before it waits stays what it was, though the rest of the statement comes after, and what it reads
// afterwards is new
package roles

import "cheetah:sim"

@(singleton)
Bag :: struct {
	value: i32,
}

@(component)
Sack :: struct {
	value: i32,
}

@(row)
Sack_Row :: struct {
	sack: Sack,
}

@(system, stage = Order.First)
fill_bag :: proc(_: sim.With(Main), time: sim.Time, bag: ^Bag) {bag.value = time.tick}
@(system, stage = Order.First)
fill_sack :: proc(time: sim.Time, sack: ^Sack) {sack.value = time.tick}
@(on)
make_sack :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {sim.spawn(Sack{})}
@(system)
read_again :: proc(sack: Sack, bag: Bag, time: sim.Time) {
	if time.tick == 6 do sim.start(reads_around_waits, bag, sack)
}

@(task)
reads_around_waits :: proc(bag: Bag, sack: Sack) {
	from := bag.value
	sim.print(
		sim.format("again in a list %d %v %d", bag.value - from, sim.wait_load("roles/none").found, bag.value - from),
	)
	from = bag.value
	sum := bag.value + i32(len(sim.wait_list("nothing/here").keys))
	sim.print(sim.format("again in a sum %d %d", sum - from, bag.value - from))
	from = sack.value
	either := (sack.value if from > 0 else 0) + i32(len(sim.wait_list("nothing/here").keys)) * 2 + sack.value
	sim.print(sim.format("again of a component %d %d", either - 2 * from, sack.value - from))
	from = bag.value
	pair := [2]i32{bag.value - from, i32(len(sim.wait_list("nothing/here").keys)) + bag.value - from}
	sim.print(sim.format("again in an array %d %d", pair[0], pair[1]))
}

// A Ref that has lost its component finds nothing, and the entity in it, asked for by itself, is still there
@(component, sparse)
Wick :: struct {
	n: i32,
}

@(component)
Tin :: struct {
	n: i32,
}

@(singleton)
Candle :: struct {
	wick: sim.Ref(Wick),
	pair: [2]sim.Ref(Wick),
}

@(on)
make_candle :: proc(_: sim.Early_Spawned, _: sim.With(Main), candle: ^Candle) {
	candle.wick = {sim.spawn(Tin{23}, Wick{1})}
	candle.pair[1].entity = candle.wick.entity
}

tin_of :: proc(world: sim.World, who: sim.Entity) -> i32 {return sim.get(world, who, Tin).n}
@(system)
burn_down :: proc(candle: ^Candle, world: ^sim.World, time: sim.Time, _: sim.With(Main)) {
	if time.tick == 1 do sim.remove(candle.wick.entity, Wick)
	if time.tick != 3 do return
	who := candle.wick.entity
	say(
		time,
		sim.format(
			"candle %d %d %d %d %d %d",
			sim.get(world^, candle.wick, Tin).n,
			sim.get(world^, candle.wick.entity, Tin).n,
			sim.get(world^, who, Tin).n,
			tin_of(world^, candle.wick),
			tin_of(world^, candle.pair[1].entity),
			sim.get(world^, candle.pair[1].entity, Tin).n,
		),
	)
	through, by_itself: bool
	if tin, ok := sim.edit(world, candle.wick, Tin); ok {
		tin.n += 100
		through = true
	}
	if tin, ok := sim.edit(world, candle.pair[1].entity, Tin); ok {
		tin.n += 1
		by_itself = true
	}
	candle.pair[0].entity = candle.pair[1].entity
	say(
		time,
		sim.format(
			"candle %v %v %d %v %v %v",
			through,
			by_itself,
			tin_of(world^, who),
			sim.exists(world^, candle.wick),
			sim.exists(world^, candle.wick.entity),
			candle.pair[0] == candle.wick,
		),
	)
	sim.destroy(candle.pair[0].entity)
	if sim.has(world^, candle.wick.entity, Tin) do say(time, "candle there until the end of the tick")
}

// A field without a name can't be given, and the rest of the scene arrives all the same
@(scene)
Cellar :: struct {
	_:     i32,
	depth: i32,
}

@(on)
fill_cellar :: proc(_: sim.Early_Spawned, cellar: Cellar) {
	sim.print(sim.format("cellar %d deep", cellar.depth))
}

// What asks the match itself, inside other calls: of the tick before, and of its seed
@(system)
asks_inside :: proc(world: sim.World, who: sim.Self, sack: Sack, time: sim.Time) {
	if time.tick != 7 do return
	cellar := Cellar {
		depth = 4,
	}
	sim.load_scene(cellar)
	say(
		time,
		sim.format("lesser of two ticks %d", min(sim.get_previous(world, who, Sack).value, sack.value) - time.tick),
	)
	order: [dynamic]i32
	append(&order, 3, 1, 2)
	sim.sort(&order, proc(a, b: i32) -> bool {return a - sim.match_seed() < b - sim.match_seed()})
	say(time, sim.format("sorted with the seed %d %d %d", order[0], order[1], order[2]))
}
