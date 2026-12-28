// Unions and optional values.
package features

import "cheetah:sim"

Reward :: union {
	i32,
	string,
}

reward_coins :: proc(reward: Reward, fallback: Maybe(i32)) -> i32 {
	switch value in reward {
	case i32:
		return value
	case string:
		return sim.parse_i32(value) or_else 0
	}
	return fallback.? or_else 0
}

@(system)
check_optional :: proc() {_ = reward_coins(i32(7), nil)}
