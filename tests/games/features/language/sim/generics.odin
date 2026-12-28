// Generics and overloads.
package features

import "cheetah:sim"

keep :: proc(value: $T) -> T {return value}

boost :: proc {
	boost_ammo,
	boost_speed,
}

boost_ammo :: proc(ammo: i32) -> i32 {return keep(ammo) * 2}

boost_speed :: proc(speed: f32) -> f32 {return keep(speed) * 2}

@(system)
check_generics :: proc() {_ = boost(i32(4)); _ = boost(f32(1.5))}
