// Parallel loops.
package features

import "cheetah:sim"


@(singleton)
Heat :: struct {
	cells: [dynamic]i32,
}

@(system)
cool :: proc(heat: ^Heat) {
	for i in sim.parallel_places(heat.cells) do heat.cells[i] /= 2
}
