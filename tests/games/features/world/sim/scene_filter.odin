// Filter by scene.
package features

import "cheetah:sim"


@(system)
arena_heal :: proc(body: ^Body, _: sim.In(Arena)) {
	body.hp += 1
}
