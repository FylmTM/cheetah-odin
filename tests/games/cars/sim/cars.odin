// Cheetah's own test game of its vehicles, ../original/cars.purr, in Odin: a car of 1000 kg on a floor, its two rear
// wheels driving and its two front ones steering, told what to do at steps of its own. tests/packages.sh compares every
// number of the two.
package cars

import "cheetah:box3d"
import "cheetah:sim"
import "cheetah:vehicles"

@(settings)
SETTINGS :: sim.Settings {
	title     = "Cars",
	tick_rate = 60,
}

@(scene)
Main :: struct {}

Kind :: enum {
	Drive,
	Steer,
	Brake,
	Slide,
	Own,
	Many,
}

@(singleton)
Road :: struct {
	kind:   Kind, // By the match's seed
	cars:   i32,
	step:   i32, // The physics steps the first car has had
	built:  bool,
	car:    sim.Entity,
	said:   [2]f32, // The rear left wheel's brake as the World has it, and as code that has its car in hand does (.Own)
	at:     [3]f32, // Where that wheel is
	floor:  sim.Entity,
	stands: bool, // It stands on that, and the car, which is no wheel, on nothing and nowhere
	wheels: [dynamic]sim.Entity, // Every car's: front left, front right, rear left, rear right
}

@(initial)
ROAD :: Road {
	cars = 1,
}

@(component)
Place :: struct {
	index: i32,
}

make_car :: proc(at: [3]f32, road: ^Road) {
	body, shape := box3d.BODY, box3d.BOX
	body.position, body.mass, body.linear_damping, body.angular_damping = at, 1000, 0.1, 0.1
	shape.size = {1.6, 0.5, 3.6}
	car := sim.spawn(body, shape, vehicles.Vehicle{})
	if road.car == sim.NONE do road.car = car
	for i in i32(0) ..< 4 {
		wheel := vehicles.VEHICLE_WHEEL
		wheel.position = {0.8 if i % 2 == 0 else -0.8, -0.1, 1.3 if i < 2 else -1.3}
		wheel.radius, wheel.rest_length, wheel.travel, wheel.stiffness = 0.4, 0.3, 0.3, 40
		wheel.most_force, wheel.compression, wheel.relaxation, wheel.friction_slip = 20000, 2, 3, 3
		wheel.drives, wheel.steers = i >= 2, i < 2
		part := box3d.Part{}
		part.of = car
		append(&road.wheels, sim.spawn(part, box3d.WHEEL, Place{i}, wheel))
	}
}

@(system, before = box3d.Physics_Stages.Step)
build :: proc(road: ^Road, physics: ^box3d.Physics) {
	if road.built {
		road.step += 1
		return
	}
	road.built = true
	road.kind = Kind(sim.match_seed() % 6)
	if road.kind == .Many do road.cars = 3
	physics.gravity = {0, -9.8, 0}
	ground, floor := box3d.BODY, box3d.BOX
	ground.type, ground.position = .Static, {0, -1, 0}
	floor.size = {4000, 2, 4000}
	road.floor = sim.spawn(ground, floor)
	for i in 0 ..< road.cars do make_car({f32(i * 6), 1, 0}, road)
}

@(system, before = box3d.Physics_Stages.Step)
drive :: proc(road: Road, vehicle: ^vehicles.Vehicle) {
	step, kind := road.step - 1, road.kind
	if kind == .Own do return
	driven := step >= 120 && (step < 300 || kind == .Drive)
	vehicles.set_engine_force(vehicle, (6000 if kind == .Slide else 1500) if driven else 0)
	#partial switch kind {
	case .Steer, .Many:
		vehicles.set_steering(vehicle, 0.3 if step >= 300 else 0)
	case .Slide:
		vehicles.set_steering(vehicle, 0.6 if step >= 300 else 0)
	case .Brake:
		vehicles.set_brake(vehicle, 20 if step >= 330 else 0)
	}
}

// One wheel by itself, and the whole car after it: the last said is what each does
@(system, before = box3d.Physics_Stages.Step)
apart :: proc(road: Road, world: ^sim.World) {
	if road.kind != .Own || road.car == sim.NONE do return
	left := road.wheels[2]
	car := vehicles.car_of(world^, left)
	switch road.step - 1 {
	case 10:
		if vehicle, ok := sim.edit(world, road.car, vehicles.Vehicle); ok do vehicles.set_engine_force(vehicle, 100)
	case 20:
		if wheel, ok := sim.edit(world, left, vehicles.Vehicle_Wheel); ok do vehicles.set_engine_force(wheel, car, 700)
	case 30:
		if wheel, ok := sim.edit(world, left, vehicles.Vehicle_Wheel); ok do vehicles.set_drives(wheel, car, false)
	case 40:
		if vehicle, ok := sim.edit(world, road.car, vehicles.Vehicle); ok do vehicles.set_engine_force(vehicle, 300)
	case 50:
		if wheel, ok := sim.edit(world, left, vehicles.Vehicle_Wheel); ok do vehicles.set_drives(wheel, car, true)
	case 60:
		if vehicle, ok := sim.edit(world, road.car, vehicles.Vehicle); ok do vehicles.set_engine_force(vehicle, 300)
	case 70:
		if wheel, ok := sim.edit(world, left, vehicles.Vehicle_Wheel); ok do vehicles.set_brake(wheel, car, 5)
	case 80:
		if vehicle, ok := sim.edit(world, road.car, vehicles.Vehicle); ok do vehicles.set_brake(vehicle, 0)
	}
}

// The car's own code says it of the car and then of a wheel, in one tick: the wheel's is the last
@(system, before = box3d.Physics_Stages.Step)
both :: proc(self: sim.Self, road: ^Road, vehicle: ^vehicles.Vehicle, world: ^sim.World) {
	if road.kind != .Own || road.step - 1 != 90 do return
	left := road.wheels[2]
	vehicles.set_brake(vehicle, 3)
	road.said = {vehicles.brake_of(world^, left), vehicles.brake_of(world^, left, self, vehicle^)}
	if wheel, ok := sim.edit(world, left, vehicles.Vehicle_Wheel); ok {
		vehicles.set_brake(wheel, vehicles.car_of(world^, left, self, vehicle^), 8)
	}
	at, _, found := vehicles.pose_of(world^, left)
	road.at = at
	_, _, car_too := vehicles.pose_of(world^, self)
	road.stands =
		found &&
		vehicles.ground_of(world^, left) == road.floor &&
		!car_too &&
		vehicles.ground_of(world^, self) == sim.NONE
}

// Where the cars and wheels are, and what each wheel does
@(system, after = box3d.Physics_Stages.Step)
look :: proc(road: Road, world: sim.World, time: sim.Time, _: sim.With(Main)) {
	if time.tick % 20 != 0 || !road.built do return
	for wheel, i in road.wheels {
		at, turned, found := vehicles.pose_of(world, wheel)
		hangs, _, on := vehicles.pose_on_car(world, wheel)
		rolls := sim.get(world, wheel, box3d.Wheel)
		sim.print(
			sim.format(
				"%d %d %v %.4f %.4f %.4f %.4f %v %.4f %.1f %.2f %.1f %.3f %.2f %v",
				time.tick,
				i,
				found,
				at.x,
				at.y,
				at.z,
				turned.w,
				on,
				hangs.y,
				vehicles.engine_force_of(world, wheel),
				vehicles.steering_of(world, wheel),
				vehicles.brake_of(world, wheel),
				vehicles.grip_of(rolls),
				vehicles.rpm_of(rolls),
				vehicles.ground_of(world, wheel) == road.floor,
			),
		)
	}
	sim.print(
		sim.format("%d said %.1f %.1f at %.4f stands %v", time.tick, road.said.x, road.said.y, road.at.z, road.stands),
	)
}
