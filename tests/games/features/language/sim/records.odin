// Structs, enums and initial values.
package features

import "cheetah:sim"

Team :: enum {
	Red,
	Blue,
}

@(component)
Health :: struct {
	hp:   i32,
	team: Team,
}

@(initial)
HEALTH :: Health {
	hp   = 100,
	team = .Blue,
}

@(system)
check_records :: proc() {sim.spawn(HEALTH)}
