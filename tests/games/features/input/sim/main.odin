// The match that the features' code is in.
package features

import "cheetah:sim"

@(scene)
Main :: struct {}

@(on)
begin :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	sim.spawn(Racer{})
}
