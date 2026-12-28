// Physics with cheetah:box2d: bodies that push each other, sensors, and finding what's near
package rules

import "cheetah:box2d"
import "cheetah:sim"

@(component)
Crate :: struct {
	on_plate: bool,
}

@(component)
Plate :: struct {
	crates: i32,
}

@(on)
make_crates :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	middle := PLACES[.Crates]
	body := box2d.BODY
	body.linear_damping, body.angular_damping = 4, 4
	for n in 0 ..< 5 {
		body.position = middle + {f32(n) * 1.6 - 5, -1}
		sim.spawn(body, box2d.Box{size = {1, 1}, density = 0.3, friction = 0.4}, Crate{})
	}
	plate := box2d.BODY
	plate.type, plate.position = .Static, middle + {5, 1}
	sim.spawn(plate, box2d.Box{size = {2.5, 2.5}, sensor = true}, Plate{})
	// Walls around all stations
	for wall in ([4][4]f32{{0, -17, 66, 1}, {0, 17, 66, 1}, {-33, 0, 1, 34}, {33, 0, 1, 34}}) {
		sim.spawn(box2d.Body{position = wall.xy}, box2d.Box{size = wall.zw})
	}
}

// To one entity, from Box2D: the plate hears what comes onto it and what leaves it
@(on)
onto_plate :: proc(touch: box2d.Touched, plate: ^Plate, world: ^sim.World) {
	if crate, ok := sim.edit(world, touch.other, Crate); ok {
		crate.on_plate = true
		plate.crates += 1
	}
}

@(on)
off_plate :: proc(parted: box2d.Parted, plate: ^Plate, world: ^sim.World) {
	if !sim.has(world^, parted.other, Crate) do return
	sim.set(world, parted.other, Crate{on_plate = false}) // All of it, where sim.edit changes a part
	plate.crates -= 1
}

// An event of the game's own that's sent to one entity: each crate near the blast
@(event)
Pushed :: struct {
	by: [2]f32,
}

@(on)
blast :: proc(used: Used, world: sim.World, physics: box2d.Physics) {
	if used.station != .Crates do return
	at := sim.get(world, used.by, box2d.Body).position
	near, _ := box2d.overlap(physics, box2d.Circle{radius = 3}, at, 0)
	for one in near {
		if sim.has(world, one, Crate) {
			away := sim.get(world, one, box2d.Body).position - at
			sim.send_to(one, Pushed{sim.normalize(away) * 2})
		}
	}
}

@(on)
pushed :: proc(push: Pushed, body: ^box2d.Body, _: sim.With(Crate)) {body.impulse += push.by}
