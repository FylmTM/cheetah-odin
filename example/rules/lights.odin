// Tasks: procedures that wait and go on in a later tick. They're part of the match, and are rolled back with it
package rules

import "cheetah:sim"

LAMPS :: 8

@(component)
Lamp :: struct {
	number: i32,
	light:  f32,
}

@(singleton)
Lights :: struct {
	show, finale: sim.Task,
	starter:      sim.Player_Id,
	rounds:       i32,
	how:          enum {
		Dark,
		Running,
		Stopped,
		Over,
	},
}

@(on)
make_lamps :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	for n in i32(0) ..< LAMPS do sim.spawn(Lamp{number = n})
}

@(on)
switch_lights :: proc(used: Used, lights: ^Lights) {
	if used.station != .Lights do return
	if sim.is_running(lights.show) {
		sim.cancel(&lights.show) // What awaits it never goes on
		if sim.is_cancelled(lights.show) do lights.how = .Stopped
		return
	}
	if lights.how == .Running do return
	show := sim.start(light_show, lights, 3)
	lights.show = show
	lights.starter = used.player
	lights.finale = sim.start(light_finale, lights, show)
}

// -1 for all of them
@(event)
Lit :: struct {
	number: i32,
}

@(task)
light_show :: proc(lights: ^Lights, rounds: i32) {
	for lights.rounds = 0; lights.rounds < rounds; lights.rounds += 1 {
		for n in i32(0) ..< LAMPS {
			sim.send(Lit{n})
			sim.wait_ticks(5)
		}
		sim.wait_seconds(0.25) // Longer in slow motion. sim.wait_unscaled_seconds isn't
	}
}

// Runs beside the other, and goes on when that one is over
@(task)
light_finale :: proc(lights: ^Lights, show: sim.Task) {
	lights.how = .Running
	sim.await(show)
	sim.ensure(sim.is_completed(show))
	lights.how = .Over
	lights.starter = sim.NO_PLAYER
	for _ in 0 ..< 3 {
		sim.send(Lit{-1})
		sim.wait_unscaled_seconds(0.4)
		sim.wait_steps(1) // To the next fixed step: see clock.odin
	}
}

// `each`: runs once for every entity that has a Lamp, though the event is sent to nobody in particular
@(on, each)
light_up :: proc(lit: Lit, self: sim.Self, lamp: ^Lamp) {
	if lit.number != -1 && lit.number != lamp.number do return
	// A task that has a component ends with its entity. These two ask for, and end, those of one entity
	if sim.count_tasks(self, glow) > 0 do sim.cancel_tasks(self, glow)
	if sim.count_tasks(self) < 5 do sim.start(glow, lamp)
}

@(task)
glow :: proc(lamp: ^Lamp) {
	for lamp.light = 1; lamp.light > 0.02; lamp.light *= 0.9 do sim.wait_ticks(1)
	lamp.light = 0
}
