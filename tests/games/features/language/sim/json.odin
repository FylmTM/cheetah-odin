// JSON.
package features

import "cheetah:sim"

Save_Data :: struct {
	coins: i32 `purr:"json=gold"`,
}

read_coins :: proc(text: string) -> i32 {
	loaded := sim.read_json(text, Save_Data)
	return (loaded.? or_else Save_Data{}).coins
}

save_coins :: proc(coins: i32) -> string {
	return sim.write_json(Save_Data{coins = coins})
}

@(system)
check_json :: proc() {_ = read_coins(save_coins(7))}
