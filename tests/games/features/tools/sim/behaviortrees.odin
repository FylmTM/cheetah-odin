// behaviortrees through the generated bindings.
package features
import "cheetah:behaviortrees"
import "cheetah:sim"

@(component)
Thinker :: struct {
	mind: behaviortrees.Mind,
}

@(system)
think :: proc(thinker: ^Thinker, time: sim.Time) {
	NODES :: []behaviortrees.Node{{kind = .Leaf, parent = -1, first = -1, next = -1}}
	if _, more := behaviortrees.next(&thinker.mind, NODES, time.tick); more {
		behaviortrees.report(&thinker.mind, .Success)
	}
}
