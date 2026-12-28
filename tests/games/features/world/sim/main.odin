// Shared match state for the world examples.
package features

import "cheetah:sim"

@(scene)
Main :: struct {}

@(component)
Body :: struct {
	hp: i32,
	at: [2]f32 `purr:"position"`,
}

@(component)
Sleeping :: struct {}

@(singleton)
Totals :: struct {
	n, steps, result: i32,
	target:           sim.Entity,
}

@(on)
setup :: proc(_: sim.Early_Spawned, _: sim.With(Main), totals: ^Totals) {
	totals.target = sim.spawn(Body{hp = 10})
}
