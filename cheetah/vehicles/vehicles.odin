// Made by `cheetah bind vehicles` from the package's own Purr sources: changes here are lost.
package vehicles

import "cheetah:box3d"
import "cheetah:sim"

// Which package a match with this in it is built with
PURR_PACKAGE :: "vehicles"

// On the car's body. What's said of the whole car is each wheel's until something else is said of that wheel by itself, and
// the last said is what it does. Set by the functions below
@(purr = "Vehicles.Vehicle", component)
Vehicle :: struct {
	// Newtons, of each wheel that drives: forward where it's above 0
	engine_force:  f32,
	steering:      f32, // Radians, of each wheel that steers
	// Of every wheel: how much of its momentum it can take in a step, in newton seconds
	brake:         f32,
	// The package's own: how often each was said of the car. A wheel that has another number has something newer to do
	engine_said:   i32,
	steering_said: i32,
	brake_said:    i32,
}

// On a wheel's entity, beside its Wheel and the Part that says whose it is. The settings are code's to write at any time
@(purr = "Vehicles.VehicleWheel", component)
Vehicle_Wheel :: struct {
	position:       [3]f32, // Where it's hung from, in its body's frame
	radius:         f32,
	rest_length:    f32, // How far under where it's hung from its center hangs
	// How far it goes either way from there: up only, as nothing holds a wheel below where it hangs
	travel:         f32,
	stiffness:      f32, // Its spring, for each kilogram of the body
	most_force:     f32, // The most its spring and damper push with, in newtons
	// Its damper as it's pushed in, for each kilogram of the body
	compression:    f32,
	relaxation:     f32, // ...and as it's let out
	// How much of what it's pressed on the ground with its tire holds
	friction_slip:  f32,
	// How much a turn leans the car: 0 not at all, 1 as much as a real one's
	roll_influence: f32,
	drives:         bool, // The car's engine force is its
	steers:         bool, // The car's steering is
	// What was last said of it by itself, or given to it when it was told apart
	engine_force:   f32,
	steering:       f32,
	brake:          f32,
	engine_said:    i32, // The package's own: the car's, when that was
	steering_said:  i32,
	brake_said:     i32,
}

// What a Vehicle_Wheel begins with. A literal without it is zero where it says nothing.
@(initial)
VEHICLE_WHEEL :: Vehicle_Wheel {
	radius         = 0.5,
	rest_length    = 0.15,
	travel         = 0.2,
	stiffness      = 5.88,
	most_force     = 6000,
	compression    = 0.83,
	relaxation     = 0.88,
	friction_slip  = 10.5,
	roll_influence = 0.1,
}

@(purr = "Vehicles.CarPedals")
Car_Pedals :: struct {
	// -1 to 1: below 0 is backwards, and a brake while it still goes forward
	throttle:  f32,
	steer:     f32, // -1 to 1: above 0 is to the right
	brake:     f32, // 0 to 1
	handbrake: bool, // Locks the wheels that don't steer
}

// In meters, seconds and degrees, whatever the car weighs and however many wheels it has
@(purr = "Vehicles.CarSettings")
Car_Settings :: struct {
	top_speed:                f32,
	reverse_speed:            f32,
	// From standing: less the faster it goes, 3 tenths of it at top speed
	acceleration:             f32,
	// How much speed a second the brake takes, as far as the tires hold
	braking:                  f32,
	steer_angle:              f32, // How far its wheels steer, standing
	steer_angle_at_top_speed: f32,
	steer_speed:              f32, // How fast they get there
	// Bars between its wheels, as much of their springs: 0 is none, 1 as stiff again
	anti_roll:                f32,
	downforce:                f32, // What presses it down at top speed, as much of its weight
}

// What a Car_Settings begins with. A literal without it is zero where it says nothing.
@(initial)
CAR_SETTINGS :: Car_Settings {
	top_speed                = 40,
	reverse_speed            = 10,
	acceleration             = 8,
	braking                  = 12,
	steer_angle              = 35,
	steer_angle_at_top_speed = 8,
	steer_speed              = 150,
	anti_roll                = 0.5,
}

// What a car's wheels add up to
@(purr = "Vehicles.CarWheels")
Car_Wheels :: struct {
	all:      i32,
	drive:    i32,
	grounded: bool,
	// How far the ground turns it about the way it faces through their springs, in newton meters
	lean:     f32,
	wide:     f32, // How far from its middle the widest of them is
}

CAR_STANDS: f32 : 0.5

set_engine_force :: proc {
	set_engine_force_1,
	set_engine_force_2,
}

// What the whole car does, from now on: each of its wheels that drives, or steers, or every one
@(purr = "Vehicles.SetEngineForce({0}, {1})", simulation)
set_engine_force_1 :: proc(vehicle: ^Vehicle, force: f32) {sim.only_in_a_match()}
// What one wheel does by itself, until the whole car is told again
@(purr = "Vehicles.SetEngineForce({0}, {1}, {2})", simulation)
set_engine_force_2 :: proc(wheel: ^Vehicle_Wheel, vehicle: Vehicle, force: f32) {sim.only_in_a_match()}

set_steering :: proc {
	set_steering_1,
	set_steering_2,
}

@(purr = "Vehicles.SetSteering({0}, {1})", simulation)
set_steering_1 :: proc(vehicle: ^Vehicle, radians: f32) {sim.only_in_a_match()}
@(purr = "Vehicles.SetSteering({0}, {1}, {2})", simulation)
set_steering_2 :: proc(wheel: ^Vehicle_Wheel, vehicle: Vehicle, radians: f32) {sim.only_in_a_match()}

set_brake :: proc {
	set_brake_1,
	set_brake_2,
}

@(purr = "Vehicles.SetBrake({0}, {1})", simulation)
set_brake_1 :: proc(vehicle: ^Vehicle, brake: f32) {sim.only_in_a_match()}
@(purr = "Vehicles.SetBrake({0}, {1}, {2})", simulation)
set_brake_2 :: proc(wheel: ^Vehicle_Wheel, vehicle: Vehicle, brake: f32) {sim.only_in_a_match()}

engine_force_of :: proc {
	engine_force_of_1,
	engine_force_of_2,
	engine_force_of_3,
}

// What a wheel does: the car's, or its own where that's newer
@(purr = "Vehicles.EngineForceOf({0}, {1})", simulation)
engine_force_of_1 :: proc(wheel: Vehicle_Wheel, vehicle: Vehicle) -> f32 {sim.only_in_a_match()}
// What it does, for the same two
@(purr = "Vehicles.EngineForceOf({0}, {1})", simulation)
engine_force_of_2 :: proc(world: sim.World, wheel: sim.Entity) -> f32 {sim.only_in_a_match()}
@(purr = "Vehicles.EngineForceOf({0}, {1}, {2}, {3})", simulation)
engine_force_of_3 :: proc(world: sim.World, wheel: sim.Entity, car: sim.Entity, held: Vehicle) -> f32 {
	sim.only_in_a_match()
}

steering_of :: proc {
	steering_of_1,
	steering_of_2,
	steering_of_3,
}

@(purr = "Vehicles.SteeringOf({0}, {1})", simulation)
steering_of_1 :: proc(wheel: Vehicle_Wheel, vehicle: Vehicle) -> f32 {sim.only_in_a_match()}
@(purr = "Vehicles.SteeringOf({0}, {1})", simulation)
steering_of_2 :: proc(world: sim.World, wheel: sim.Entity) -> f32 {sim.only_in_a_match()}
@(purr = "Vehicles.SteeringOf({0}, {1}, {2}, {3})", simulation)
steering_of_3 :: proc(world: sim.World, wheel: sim.Entity, car: sim.Entity, held: Vehicle) -> f32 {
	sim.only_in_a_match()
}

brake_of :: proc {
	brake_of_1,
	brake_of_2,
	brake_of_3,
}

@(purr = "Vehicles.BrakeOf({0}, {1})", simulation)
brake_of_1 :: proc(wheel: Vehicle_Wheel, vehicle: Vehicle) -> f32 {sim.only_in_a_match()}
@(purr = "Vehicles.BrakeOf({0}, {1})", simulation)
brake_of_2 :: proc(world: sim.World, wheel: sim.Entity) -> f32 {sim.only_in_a_match()}
@(purr = "Vehicles.BrakeOf({0}, {1}, {2}, {3})", simulation)
brake_of_3 :: proc(world: sim.World, wheel: sim.Entity, car: sim.Entity, held: Vehicle) -> f32 {sim.only_in_a_match()}

// Whether the car's engine force, or its steering, is this wheel's, from the next time it's said: until then the wheel
// does what it does
@(purr = "Vehicles.SetDrives({0}, {1}, {2})", simulation)
set_drives :: proc(wheel: ^Vehicle_Wheel, vehicle: Vehicle, drives: bool) {sim.only_in_a_match()}

@(purr = "Vehicles.SetSteers({0}, {1}, {2})", simulation)
set_steers :: proc(wheel: ^Vehicle_Wheel, vehicle: Vehicle, steers: bool) {sim.only_in_a_match()}

car_of :: proc {
	car_of_1,
	car_of_2,
}

// Its car, for the functions above:
//     world.Edit<VehicleWheel>(left, wheel) { SetBrake(wheel, CarOf(world, left), 5); }
@(purr = "Vehicles.CarOf({0}, {1})", simulation)
car_of_1 :: proc(world: sim.World, wheel: sim.Entity) -> Vehicle {sim.only_in_a_match()}
// ...for code that has a car, which this may be a wheel of: `held` is that car's as the code has it, with what it said of
// it so far, which the World doesn't have yet
@(purr = "Vehicles.CarOf({0}, {1}, {2}, {3})", simulation)
car_of_2 :: proc(world: sim.World, wheel: sim.Entity, car: sim.Entity, held: Vehicle) -> Vehicle {
	sim.only_in_a_match()
}

// Where it is and how it's turned, steered and rolled, as the last step left it on its body
@(purr = "Vehicles.PoseOf({0}, {1}, out {r0}, out {r1})", simulation)
pose_of :: proc(world: sim.World, wheel: sim.Entity) -> (at: [3]f32, turned: quaternion128, ok: bool) {
	sim.only_in_a_match()
}

// ...on its body, from where that is and as it's turned
@(purr = "Vehicles.PoseOnCar({0}, {1}, out {r0}, out {r1})", simulation)
pose_on_car :: proc(world: sim.World, wheel: sim.Entity) -> (at: [3]f32, turned: quaternion128, ok: bool) {
	sim.only_in_a_match()
}

// The body it stands on, whichever of that one's shapes it's on: none in the air
@(purr = "Vehicles.GroundOf({0}, {1})", simulation)
ground_of :: proc(world: sim.World, wheel: sim.Entity) -> sim.Entity {sim.only_in_a_match()}

// How well a wheel holds: 1 where its tire gives all that's asked of it, toward 0 as it slides
@(purr = "Vehicles.GripOf({0})", simulation)
grip_of :: proc(wheel: box3d.Wheel) -> f32 {sim.only_in_a_match()}

// How fast it turns, in turns a minute
@(purr = "Vehicles.RpmOf({0})", simulation)
rpm_of :: proc(wheel: box3d.Wheel) -> f32 {sim.only_in_a_match()}

// A number code or a player gave, between two others: `low` where it's no number
@(purr = "Vehicles.Within({0}, {1}, {2})", simulation)
within :: proc(x: f32, low: f32, high: f32) -> f32 {sim.only_in_a_match()}

@(purr = "Vehicles.AddWheel({0}, {1}, {2}, {3})", simulation)
add_wheel :: proc(cars: ^map[sim.Entity]Car_Wheels, car: sim.Entity, wheel: box3d.Wheel, own: Vehicle_Wheel) {
	sim.only_in_a_match()
}

// What a wheel's brake takes so that `wheels` of them take `slows` meters a second off a car every second
@(purr = "Vehicles.BrakeFor({0}, {1}, {2}, {3})", simulation)
brake_for :: proc(mass: f32, slows: f32, wheels: i32, dt: f32) -> f32 {sim.only_in_a_match()}

// Tells a car's wheels what its pedals mean, and answers how fast it goes forward
@(purr = "Vehicles.DriveCar({0}, {1}, {2}, {3}, {4}, {5})", simulation)
drive_car :: proc(
	world: ^sim.World,
	car: sim.Entity,
	settings: Car_Settings,
	pedals: Car_Pedals,
	wheels: Car_Wheels,
	dt: f32,
) -> f32 {
	sim.only_in_a_match()
}

// Locks a wheel of a car whose handbrake is pulled, for this step, after `Fit`, which lets it go again: it slides as rubber
// does on a road, whatever its own friction, which may be far more than any tire's, so the tail comes round
@(purr = "Vehicles.Lock({0}, {1}, {2})", simulation)
lock :: proc(wheel: ^box3d.Wheel, own: Vehicle_Wheel, mass: f32) {sim.only_in_a_match()}
