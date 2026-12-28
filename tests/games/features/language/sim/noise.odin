// Noise.
package features

import "cheetah:sim"

terrain_height :: proc(at: [2]f32, seed: i32) -> f32 {
	return sim.perlin(at * 0.1, seed) * 20
}

@(system)
check_noise :: proc() {_ = terrain_height({2, 3}, 17)}
