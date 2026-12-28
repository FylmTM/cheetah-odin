// Text editing.
package features

import "cheetah:sim"

pilot_tag :: proc(name: string) -> string {
	clean := sim.to_upper(sim.trim(name))
	return sim.substring(clean, 0, 3)
}

@(system)
check_editing :: proc() {_ = pilot_tag("  pilot  ")}
