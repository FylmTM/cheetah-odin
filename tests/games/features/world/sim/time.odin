// Slow motion and fixed steps.
package features

import "cheetah:sim"


@(system)
slow :: proc(scale: ^sim.Time_Scale) {sim.set_time_scale(scale, 0.5)}

@(system, fixed)
fixed_step :: proc(totals: ^Totals) {totals.steps += 1}
