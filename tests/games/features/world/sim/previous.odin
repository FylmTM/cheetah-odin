// Tick-start values.
package features

import "cheetah:sim"


@(row)
Before_Row :: struct {
	was: sim.Previous(Body),
}

@(system)
count_before :: proc(rows: []Before_Row, totals: ^Totals) {
	for row in rows do totals.n += row.was.value.hp
}
