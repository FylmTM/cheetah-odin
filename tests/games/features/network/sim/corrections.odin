// A teleport skips interpolation for this entity.
package features
import "cheetah:sim"

@(command)
teleport :: proc(pawn: ^Pawn, self: sim.Self, _: sim.Owned) {
	pawn.position = {10, 0, 0}
	sim.snap(self)
}
