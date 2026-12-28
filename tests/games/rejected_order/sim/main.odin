// Cheetah looks at the order of the systems once all else is right
package rejected_order

import "cheetah:sim"

@(settings)
SETTINGS :: sim.Settings {
	title     = "Rejected",
	tick_rate = 60,
}

@(scene)
Main :: struct {}
@(singleton)
Wave :: struct {
	n: i32,
}

@(system, after = ring_b)
ring_a :: proc(wave: ^Wave) {wave.n += 1} 	//! these systems are ordered in a loop
@(system, after = ring_a)
ring_b :: proc(wave: ^Wave) {wave.n += 2}
