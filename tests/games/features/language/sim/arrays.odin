// Arrays, lists and maps.
package features

import "cheetah:sim"

stock_ammo :: proc() -> i32 {
	ammo := [3]i32{4, 8, 12}
	recent: [dynamic]i32
	append(&recent, ammo[1])
	stock: map[i32]i32
	stock[7] = recent[0]
	return stock[7]
}

@(system)
check_arrays :: proc() {_ = stock_ammo()}
