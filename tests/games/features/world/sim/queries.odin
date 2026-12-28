// Queries and filters.
package features

import "cheetah:sim"


@(row)
Awake_Row :: struct {
	body: Body,
	_:    sim.Without(Sleeping),
}

@(system)
count_awake :: proc(rows: []Awake_Row, totals: ^Totals) {
	for row in rows do totals.n += row.body.hp
}
