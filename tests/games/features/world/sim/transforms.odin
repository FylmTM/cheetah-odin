// Transforms and children.
package features

import "cheetah:sim"


@(on)
make_child :: proc(_: sim.Spawned, _: sim.With(Main)) {
	parent := sim.spawn(sim.Transform{})
	child := sim.spawn(sim.Transform{})
	sim.set_parent(child, parent, keep = false)
}
