// Tasks that wait.
package features

import "cheetah:sim"

@(task)
arm :: proc() {sim.wait_seconds(0.5)}

@(task)
arm_then_fire :: proc(totals: ^Totals) {
	pending := sim.start(arm)
	sim.await(pending)
	totals.n += 1
}

@(on)
start_fuse :: proc(_: sim.Spawned, _: sim.With(Main), totals: ^Totals) {sim.start(arm_then_fire, totals)}
