// Development-only commands.
package features
import "cheetah:sim"

@(singleton)
Cheat_Coins :: struct {
	value: i32,
}

@(command, dev)
give_coins :: proc(coins: ^Cheat_Coins, _: sim.Sender) {
	coins.value += 100
}
