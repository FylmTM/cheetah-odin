// Time: the match's own speed, steps of a fixed length, and before and after
package rules

import "cheetah:sim"

@(component)
Pendulum :: struct {
	angle, speed: f32,
}

@(singleton)
Clock :: struct {
	steps: i32,
	swung: f32,
}

@(event)
Slowed :: struct {
	to: f32,
}

@(on)
make_clock :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {sim.spawn(Pendulum{angle = 1})}

@(on)
slow_down :: proc(used: Used, speed: ^sim.Time_Scale) {
	if used.station != .Clock do return
	to := f32(0.25) if speed.value == 1 else 1
	sim.set_time_scale(speed, to)
	sim.send(Slowed{to})
}

// `fixed`: as often as the match's own time says, so half as often at half the speed.
@(system, fixed)
swing :: proc(pendulum: ^Pendulum, clock: ^Clock, time: sim.Time) {
	clock.steps += 1
	pendulum.speed -= sim.sin(pendulum.angle) * 7 * time.delta
	pendulum.angle += pendulum.speed * time.delta
}

// `sim.Previous` has what was there as the tick began. This one runs after everything in the stages before its own
@(row)
Pendulum_Row :: struct {
	entity: sim.Entity,
	before: sim.Previous(Pendulum),
}

@(system, stage = Stage.Last)
read_clock :: proc(clock: ^Clock, rows: []Pendulum_Row, world: sim.World) {
	for row in rows do clock.swung = sim.get(world, row.entity, Pendulum).angle - row.before.angle
}
