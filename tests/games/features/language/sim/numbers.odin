// Numbers.
package features

import "cheetah:sim"

ammo_score :: proc(ammo: u8, score: i64, speed: f32) -> f64 {
	bonus := i64(ammo) * 100
	return f64(score + bonus) * f64(speed)
}

@(system)
check_numbers :: proc() {_ = ammo_score(12, 1000, 2.5)}
