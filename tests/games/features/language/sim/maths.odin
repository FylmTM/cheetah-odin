// Maths.
package features

import "cheetah:sim"

braking_speed :: proc(distance, deceleration: f32) -> f32 {
	return sim.sqrt(2 * deceleration * max(distance, 0))
}

@(system)
check_maths :: proc() {_ = braking_speed(9, 2)}
