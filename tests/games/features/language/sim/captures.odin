// Functions that capture variables.
package features

import "cheetah:sim"

with_bonus :: proc(value, bonus: i32) -> i32 {return value + bonus}

boosted_damage :: proc() -> i32 {
	bonus: i32 = 3
	return with_bonus(4, bonus)
}

@(system)
check_captures :: proc() {_ = boosted_damage()}
