// Slices.
package features

import "cheetah:sim"

total_ammo :: proc(ammo: []i32) -> (total: i32) {
	for n in ammo do total += n
	return
}

starting_ammo :: proc() -> i32 {
	ammo := [3]i32{4, 8, 12}
	return total_ammo(ammo[:])
}

@(system)
check_slices :: proc() {_ = starting_ammo()}
