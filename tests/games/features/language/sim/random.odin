// Random numbers.
package features

import "cheetah:sim"

roll_loot :: proc(seed: i32) -> i32 {
	random := sim.random_seeded(i64(seed))
	return sim.next_int(&random, 1, 7)
}

@(system)
check_random :: proc() {_ = roll_loot(17)}
