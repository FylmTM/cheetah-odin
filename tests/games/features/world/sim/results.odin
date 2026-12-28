// Task results.
package features

import "cheetah:sim"


@(task)
count_later :: proc(totals: ^Totals) {
	sim.wait_seconds(0.5)
	totals.result = 7
}

@(on)
start_count :: proc(_: sim.Spawned, _: sim.With(Main), totals: ^Totals) {
	sim.start(count_later, totals)
}
