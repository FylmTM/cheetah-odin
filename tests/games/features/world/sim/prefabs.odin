// Prefabs.
package features

import "cheetah:sim"


@(prefab)
Guard :: struct {
	body: Body,
}

@(initial)
GUARD :: Guard {
	body = {hp = 20},
}

@(on)
spawn_guard :: proc(_: sim.Spawned, _: sim.With(Main)) {
	chosen := sim.prefab(Guard, Body)
	sim.spawn_chosen(chosen)
}
