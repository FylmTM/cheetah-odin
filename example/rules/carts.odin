// Prefabs: entities that are spawned with what they have, and with others under them
package rules

import "cheetah:sim"

@(component)
Cargo :: struct {
	name:   string,
	weight: i32,
}

@(component)
Wheel :: struct {
	speed: f32,
}

@(component)
Cart :: struct {
	speed: f32,
}

// Building fails for a prefab that leaves it empty
@(component)
Arm :: struct {
	crane: sim.Entity `purr:"required"`,
}

// A prefab's fields are components, or other prefabs: those are its children. The tag says which child is the arm's
// `crane`
@(prefab)
Wheel_Part :: struct {
	place: sim.Transform,
	wheel: Wheel,
}

@(prefab)
Crane :: struct {
	place: sim.Transform,
	wheel: Wheel,
}

@(prefab)
Coal_Cart :: struct {
	place:       sim.Transform,
	cart:        Cart,
	arm:         Arm `purr:"crane=crane"`,
	cargo:       Cargo,
	back, front: Wheel_Part,
	crane:       Crane,
}

@(prefab)
Milk_Cart :: struct {
	place:       sim.Transform,
	cart:        Cart,
	arm:         Arm `purr:"crane=crane"`,
	cargo:       Cargo,
	back, front: Wheel_Part,
	crane:       Crane,
}

@(initial)
COAL_CART :: Coal_Cart {
	place = {position = {-5, 0, 0}, rotation = 1, scale = {1, 1, 1}},
	cart = {speed = 1.5},
	cargo = {name = "coal", weight = 20},
	back = {place = {position = {-0.8, 0.6, 0}, rotation = 1, scale = {1, 1, 1}}, wheel = {speed = -4}},
	front = {place = {position = {0.8, 0.6, 0}, rotation = 1, scale = {1, 1, 1}}, wheel = {speed = -4}},
	crane = {place = {position = {0, -0.6, 0}, rotation = 1, scale = {1, 1, 1}}, wheel = {speed = 2}},
}

@(initial)
MILK_CART :: Milk_Cart {
	place = {position = {-5, 0, 0}, rotation = 1, scale = {1, 1, 1}},
	cart = {speed = 3},
	cargo = {name = "milk", weight = 5},
	back = {place = {position = {-0.8, 0.6, 0}, rotation = 1, scale = {1, 1, 1}}, wheel = {speed = -8}},
	front = {place = {position = {0.8, 0.6, 0}, rotation = 1, scale = {1, 1, 1}}, wheel = {speed = -8}},
	crane = {place = {position = {0, -0.6, 0}, rotation = 1, scale = {1, 1, 1}}, wheel = {speed = 4}},
}

// `next` holds any of the prefabs that have a Cargo, or none, which is {}
@(singleton)
Cart_Orders :: struct {
	next: sim.Prefab(Cargo),
	more: i32,
	last: sim.Ref(Arm),
}

// The program has prefabs too: match.prefab(&m, rules.Coal_Cart, rules.Cargo). A struct's `min` and `max` hold for
// what's sent
Wanted :: struct {
	what:  sim.Prefab(Cargo),
	count: i32 `purr:"min=1,max=3"`,
}

@(command)
order :: proc(wanted: Wanted, _: sim.Sender, carts: ^Cart_Orders) {carts.next, carts.more = wanted.what, wanted.count}

@(on)
use_carts :: proc(used: Used, carts: ^Cart_Orders) {
	if used.station != .Carts do return
	if carts.next == sim.prefab(Coal_Cart, Cargo) {
		carts.next = sim.prefab(Milk_Cart, Cargo)
	} else {
		carts.next = sim.prefab(Coal_Cart, Cargo)
	}
	carts.more = 1
}

@(system)
send_carts :: proc(carts: ^Cart_Orders, time: sim.Time) {
	if carts.more == 0 || time.tick % 40 != 0 do return
	carts.more -= 1
	carts.last = {sim.spawn_chosen(carts.next)}
}

// The first is there from the start, by its name, and with another place and Cargo than its own
@(on)
first_cart :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	place := sim.TRANSFORM
	place.position.x = -1
	sim.spawn_prefab(Coal_Cart, place, Cargo{name = "gold", weight = 50})
}

// Where a prefab's children are follows from where it is
@(system)
roll :: proc(self: sim.Self, cart: Cart, place: ^sim.Transform, time: sim.Time) {
	place.position.x += cart.speed * time.dt
	if place.position.x > 8 do sim.destroy(self) // With all that's under it
	if place.position.x > 5 && place.position.y == 0 {
		place.position = {-5, 2.5, 0}
		sim.snap(self) // It jumped: the program isn't to show it glide there
	}
}

@(system)
turn :: proc(wheel: Wheel, place: ^sim.Transform, time: sim.Time) {
	place.rotation = sim.mul(sim.axis_angle([3]f32{0, 0, 1}, wheel.speed * 60 * time.dt), place.rotation)
}

// What hangs on a crane's end, and how many parts a cart has, by going through the family
crane_end :: proc(world: sim.World, crane: sim.Entity) -> [2]f32 {
	end := sim.local_to_world(world, crane) * [4]f32{1.2, 0, 0, 1}
	return end.xy
}

parts_of :: proc(world: sim.World, cart: sim.Entity) -> (count: i32) {
	for one := sim.first_child(world, cart); one != sim.NONE; one = sim.next_sibling(world, one) do count += 1
	return
}

@(singleton)
Yard :: struct {
	end:   [2]f32,
	parts: i32,
	loose: sim.Entity,
}

// A wheel that comes off: under nothing, where it was
@(command)
break_wheel :: proc(_: sim.With(Cart), self: sim.Self, _: sim.Sender, world: sim.World, yard: ^Yard) {
	if sim.child_count(world, self) < 3 do return
	yard.loose = sim.child(world, self, 0)
	sim.set_parent(yard.loose, sim.NONE)
}

@(system, stage = Stage.Last)
look_at_carts :: proc(carts: Cart_Orders, world: sim.World, yard: ^Yard) {
	arm, there := sim.try_get(world, carts.last, Arm) // Nothing holds a sim.Ref to what it says: this tells
	if !there do return
	yard.end, yard.parts = crane_end(world, arm.crane), parts_of(world, sim.parent(world, arm.crane))
	under := sim.parent_to_world(world, arm.crane)
	sim.ensure(sim.exists(world, carts.last) && under[3, 3] == 1, "a cart has a place")
}
