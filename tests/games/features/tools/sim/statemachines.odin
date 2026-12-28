// statemachines through the generated bindings.
package features
import "cheetah:sim"
import "cheetah:statemachines"

@(component)
Guard :: struct {
	machine: statemachines.Machine,
	mood:    i32,
	entries: i32,
}

@(system)
enter_mood :: proc(guard: ^Guard, time: sim.Time) {
	if previous, entered := statemachines.change(&guard.machine, guard.mood, time.tick); entered {
		guard.entries += 1
	}
}
