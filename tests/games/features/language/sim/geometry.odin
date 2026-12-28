// Vectors, matrices and quaternions.
package features

import "cheetah:sim"

turn_shot :: proc(direction: [3]f32) -> [3]f32 {
	turn := sim.axis_angle([3]f32{0, 1, 0}, f32(90))
	basis: matrix[4, 4]f32 = sim.trs({0, 0, 0}, turn, {1, 1, 1})
	return sim.rotate(basis, direction)
}

@(system)
check_geometry :: proc() {_ = turn_shot({1, 0, 0})}
