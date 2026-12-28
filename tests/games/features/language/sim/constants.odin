// Constants, tables and conditional code.
package features

import "cheetah:sim"

HARD_MODE :: true

@(rodata)
DAMAGE := [3]i32{4, 8, 12}

LOOT_TEXT :: #load("loot.txt")

weapon_damage :: proc(level: i32) -> i32 {
	damage := DAMAGE[level]
	when HARD_MODE do damage *= 2
	return damage
}

@(system)
check_constants :: proc() {_ = weapon_damage(1)}
