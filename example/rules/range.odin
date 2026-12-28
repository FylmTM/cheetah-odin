// Shooting: physics queries, events, components that come and go, handlers for what changed
package rules

import "cheetah:box2d"
import "cheetah:sim"

@(component)
Target :: struct {
	number, health: i32,
}

@(initial)
TARGET :: Target {
	health = 3,
}

// Few entities have one at a time, and it's often added and removed: that's what `sparse` is for
@(component, sparse)
Burning :: struct {
	ticks: i32,
}

@(on)
make_targets :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	for n in i32(0) ..< 3 do spawn_target(n)
}

spawn_target :: proc(number: i32) {
	target := TARGET
	target.number = number
	body := box2d.BODY
	body.type = .Kinematic
	body.position = PLACES[.Range] + {f32(number) * 3 - 3, -3}
	body.rewind = true // Cheetah remembers where it was
	sim.spawn(target, body, box2d.Circle{radius = 0.6})
}

@(system, before = box2d.Physics_Stages.Step)
move_targets :: proc(target: Target, body: ^box2d.Body, time: sim.Time) {
	body.velocity = {2 * sim.cos(time.t * 2 + f32(target.number)), 0}
}

// Predicted at once on the machine of whoever shoots. `shown` ones are only heard once by the program, though ticks are
// run again: `self` and `line`, which it has to begin with, say which one it is
@(event, shown)
Shot :: struct {
	self:     sim.Entity,
	line:     i32,
	from, to: [2]f32,
	hit:      bool,
}

RELOAD :: 12 // Ticks
@(component)
Gun :: struct {
	ready, burst: i32,
}

// What a component of an entity needs beside it can be added when it's spawned
@(on)
arm :: proc(_: sim.Spawned, self: sim.Self, _: Player) {sim.add(self, Gun{})}

// The shot goes through the world as the player saw it when they fired: others were in the past on their screen
@(system, after = box2d.Physics_Stages.Step)
shoot :: proc(
	self: sim.Self,
	player: Player,
	body: box2d.Body,
	gun: ^Gun,
	controls: Controls,
	screen: sim.View_Time,
	physics: box2d.Physics,
	world: ^sim.World,
	time: sim.Time,
) {
	if sim.went_down(controls.fire) do gun.burst = 0 // Since the last tick's input
	if sim.went_up(controls.fire) do gun.ready = time.tick + gun.burst * 5
	if !controls.fire || time.tick < gun.ready || !is_at(body.position, .Range) do return
	gun.ready = time.tick + RELOAD
	gun.burst = min(gun.burst + 1, 8)
	from := body.position + player.facing * 0.6
	to := from + player.facing * 12
	ray, hit := box2d.raycast(physics, from, to)
	if then, rewound := box2d.rewind(physics, screen); rewound do ray, hit = box2d.raycast(then, from, to)
	sim.send(Shot{self, time.tick, from, ray.point if hit else to, hit})
	if !hit do return
	if target, ok := sim.edit(world, ray.entity, Target); ok {
		target.health -= 1
		if target.health == 0 {
			add_score(world, self, 1)
		} else {
			sim.add(ray.entity, Burning{ticks = 90})
		}
	}
}

@(system)
heal :: proc(target: ^Target, _: sim.Without(Burning)) {
	if target.health > 0 do target.health = TARGET.health
}

@(system)
burn :: proc(self: sim.Self, burning: ^Burning) {
	burning.ticks -= 1
	if burning.ticks <= 0 do sim.remove(self, Burning)
}

// Heard after a tick in which the field became another
@(on, field = "health")
target_hurt :: proc(change: sim.Changed(Target, i32), self: sim.Self, _: sim.With(Target)) {
	if change.value <= 0 && change.old > 0 do sim.destroy(self)
}

// The entity is about to go, and what it had can be read once more
@(on)
target_gone :: proc(_: sim.Destroyed, target: Target) {sim.send(Fallen{target.number})}

@(event)
Fallen :: struct {
	number: i32,
}

// What a handler of an entity starts ends with that entity. This one has none, so the task goes on
@(on)
replace_target :: proc(fallen: Fallen) {sim.start(another_target, fallen.number)}

@(task)
another_target :: proc(number: i32) {
	sim.wait_seconds(2)
	spawn_target(number)
}
