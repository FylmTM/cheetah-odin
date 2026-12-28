// Where a body was a while ago, for a shot that a player aimed at what they saw then
package sim_packages

import "cheetah:box2d"
import "cheetah:sim"

@(settings)
SETTINGS :: sim.Settings {
	title      = "Packages",
	max_rewind = 0.5,
}

@(singleton)
Past :: struct {
	mover: sim.Entity,
}

@(on)
setup_past :: proc(_: sim.Early_Spawned, _: sim.With(Main), past: ^Past) {
	body := box2d.BODY
	body.type, body.position, body.velocity, body.rewind = .Kinematic, {-30, 20}, {6, 0}, true
	past.mover = sim.spawn(body, box2d.CIRCLE)
}

@(system, after = box2d.Physics_Stages.Step)
look_back :: proc(past: Past, physics: box2d.Physics, world: sim.World, time: sim.Time) {
	if time.tick != 60 do return
	at := sim.get(world, past.mover, box2d.Body).position
	then := at - [2]f32{6 * 20 * time.dt, 0}
	scene, ok := box2d.rewind(physics, {tick = time.tick - 20, alpha = 1, valid = true})
	_, before := box2d.raycast(scene, then + {0, 5}, then - {0, 5})
	_, there_now := box2d.raycast(scene, at + {0, 5}, at - {0, 5})
	_, now := box2d.raycast(physics, at + {0, 5}, at - {0, 5})
	_, too_old := box2d.rewind(physics, {tick = time.tick - 50, alpha = 1, valid = true})
	sim.print(
		sim.format(
			"20 ticks ago %v: it was there %v, not here yet %v, is here now %v; 50 ago %v",
			ok,
			before,
			!there_now,
			now,
			too_old,
		),
	)
}
