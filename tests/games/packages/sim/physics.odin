// Box2D and Vehicles (which brings Box3D), through the bindings that `cheetah bind` makes.
package sim_packages

import "cheetah:box2d"
import "cheetah:sim"

@(scene)
Main :: struct {}

@(component)
Ball :: struct {
	bounces: i32,
	landed:  bool,
}

@(component)
Zone :: struct {
	entered, left: i32,
}

@(component)
Shot :: struct {
	fuse: i32,
}

@(singleton)
Report :: struct {
	floor, ball, zone, wall: sim.Entity,
	steps:                   i32,
}

@(on)
setup :: proc(_: sim.Early_Spawned, _: sim.With(Main), report: ^Report, physics: ^box2d.Physics) {
	physics.gravity = {0, -20}
	ground := box2d.BODY
	ground.type = .Static
	report.floor = sim.spawn(ground, box2d.Box{size = {40, 1}, friction = 0.6})
	ball := box2d.BODY
	ball.position = {0, 5}
	ball.velocity = {3, 0}
	round := box2d.CIRCLE
	round.bounce = 0.5
	report.ball = sim.spawn(ball, round, Ball{})
	ground.position = {2, 1}
	zone := box2d.BOX
	zone.size = {2, 4}
	zone.sensor = true
	report.zone = sim.spawn(ground, zone, Zone{})
	ground.position = {8, 2}
	report.wall = sim.spawn(ground, box2d.Box{size = {1, 4}}, box2d.Collision_Filter{category = 2, mask = -1})
	// A literal is zero where it says nothing, also in what Cheetah would begin with something: static, and no weight
	sim.spawn(box2d.Body{position = {-10, 9}}, box2d.CIRCLE)
}

// Before the package's step: what it writes is what this tick steps from
@(system, before = box2d.Physics_Stages.Step)
push :: proc(ball: Ball, body: ^box2d.Body, time: sim.Time) {
	if time.tick == 90 do body.impulse = {0, 6}
}

@(on)
hit :: proc(touch: box2d.Touched, self: sim.Self, ball: ^Ball, report: Report, time: sim.Time) {
	if touch.sensor do return
	ball.bounces += 1
	if !ball.landed {
		sim.print(
			sim.format(
				"%d landed on the floor %v, part of itself %v",
				time.tick,
				touch.other == report.floor,
				touch.part == self,
			),
		)
	}
	ball.landed = true
}

@(on)
enter :: proc(touch: box2d.Touched, zone: ^Zone) {
	if touch.sensor do zone.entered += 1
}

@(on)
leave :: proc(parted: box2d.Parted, zone: ^Zone) {
	if parted.sensor do zone.left += 1
}

hundredth :: proc(v: f32) -> i32 {return i32(sim.round(v * 100))}

// After it: what the step made of the bodies
@(system, after = box2d.Physics_Stages.Step)
look :: proc(report: ^Report, physics: box2d.Physics, world: sim.World, time: sim.Time) {
	report.steps += 1
	switch time.tick {
	case 1:
		still := sim.get(world, report.floor, box2d.Body)
		sim.print(sim.format("floor static %v, gravity scale %d", still.type == .Static, i32(still.gravity_scale)))
		none := sim.get(world, report.floor, box2d.Circle)
		sim.print(sim.format("no circle: radius %d", hundredth(none.radius)))
		missed, has := sim.try_get(world, report.floor, box2d.Circle)
		sim.print(sim.format("no circle: %v, radius %d", has, hundredth(missed.radius)))
	case 5:
		// Rays, from the left through the ball's height to the wall
		if ray, ok := box2d.raycast(physics, {-5, 2}, {20, 2}); ok {
			sim.print(
				sim.format(
					"ray met the wall %v at %d, normal %d",
					ray.entity == report.wall,
					hundredth(ray.point.x),
					i32(ray.normal.x),
				),
			)
		}
		only_first := box2d.QUERY_FILTER
		only_first.mask = 1
		_, met := box2d.raycast(physics, {-5, 2}, {20, 2}, only_first)
		sim.print(sim.format("ray over the wall's category met %v", met))
		all, _ := box2d.raycast_all(physics, {-5, 2}, {20, 2}, include_sensors = true)
		sim.print(sim.format("%d along the ray with sensors", len(all)))
		for one in all {
			sim.print(sim.format("  at %d, the zone %v", hundredth(one.point.x), one.entity == report.zone))
		}
		found, some := box2d.overlap(physics, box2d.Circle{radius = 1}, {8, 2}, 0)
		sim.print(sim.format("overlap %v %d", some, len(found)))
	case 180:
		ball := sim.get(world, report.ball, Ball)
		zone := sim.get(world, report.zone, Zone)
		body := sim.get(world, report.ball, box2d.Body)
		sim.print(
			sim.format(
				"ball bounced %v, stopped by the wall %v, on the floor %v; zone %d in %d out",
				ball.bounces > 2,
				body.position.x < 7.6,
				body.position.y > 0.9,
				zone.entered,
				zone.left,
			),
		)
	}
}
