// box3d through the generated bindings.
package features
import "cheetah:box3d"
import "cheetah:sim"

@(on)
drop_marble :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	body := box3d.BODY
	body.position = {0, 5, 0}
	sim.spawn(body, box3d.SPHERE)
}
