// Bounds on incoming command data.
package features
import "cheetah:sim"

Purchase :: struct {
	count: i32 `purr:"min=0,max=10"`,
}

@(command)
buy :: proc(order: Purchase, racer: ^Racer, _: sim.Owned) {
	racer.name = sim.format("Bought %d", order.count)
}

@(command)
buy_count :: proc(count: i32, racer: ^Racer, _: sim.Owned) {
	racer.name = sim.format("Bought %d", clamp(count, 0, 10))
}
