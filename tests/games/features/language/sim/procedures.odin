// Procedures as arguments.
package features

import "cheetah:sim"

add_one :: proc(value: i32) -> i32 {return value + 1}

apply_bonus :: proc(change: proc(_: i32) -> i32, value: i32) -> i32 {
	return change(value)
}

bonus_damage :: proc() -> i32 {return apply_bonus(add_one, 4)}

@(system)
check_procedures :: proc() {_ = bonus_damage()}
