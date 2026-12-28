// Broadcast and targeted events, field changes and presentation identity.
package features
import "cheetah:sim"

@(event)
Hit :: struct {
	damage: i32,
}

@(event)
Blast :: struct {
	damage: i32,
}

@(component)
Health :: struct {
	value: i32,
	lost:  i32,
}

@(on, each)
hurt :: proc(hit: Blast, health: ^Health) {
	health.value -= hit.damage
}

@(command)
blast :: proc(target: sim.Entity, _: sim.Sender) {
	sim.send(Blast{damage = 1})
	sim.send_to(target, Hit{damage = 2})
}

@(on, field = "value")
health_changed :: proc(change: sim.Changed(Health, i32), health: ^Health) {
	health.lost = max(change.old - change.value, 0)
}

@(event, shown)
Impact :: struct {
	self: sim.Entity,
	line: i32,
}

@(on)
targeted_hit :: proc(hit: Hit, health: ^Health) {health.value -= hit.damage}
