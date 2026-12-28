// Scenes: load, switch, keep and join again.
package features

import "cheetah:sim"


@(scene)
Arena :: struct {
	round: i32,
}

@(on)
open_arena :: proc(_: sim.Spawned, _: sim.With(Main), totals: Totals) {
	sim.keep_loaded(totals.target)
	arena := sim.load_scene(Arena{round = 2})
	sim.join_again(arena)
}
