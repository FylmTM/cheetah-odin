// Any entity’s components and handles.
package features

import "cheetah:sim"


@(system)
heal_target :: proc(world: ^sim.World, totals: Totals) {
	if body, ok := sim.edit(world, totals.target, Body); ok {
		body.hp += 1
	}
}
