// box2d through the generated bindings.
package features
import "cheetah:box2d"
import "cheetah:sim"

@(on)
drop_ball :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	body := box2d.BODY
	body.position = {0, 5}
	sim.spawn(body, box2d.CIRCLE)
}
