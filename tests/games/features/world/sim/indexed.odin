// Indexed queries.
package features

import "cheetah:sim"


@(row)
Nearby_Row :: struct {
	body: Body,
}

@(system)
nearby :: proc(body: Body, rows: []Nearby_Row, totals: ^Totals) {
	for row in sim.indexed(rows) {
		if sim.distance(row.body.at, body.at) > 1 do continue
		totals.n += 1
	}
}
