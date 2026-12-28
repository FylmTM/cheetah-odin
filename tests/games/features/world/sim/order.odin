// Systems, order and stages.
package features

import "cheetah:sim"


Order :: enum {
	Normal,
}

@(system, stage = Order.Normal)
heal :: proc(body: ^Body) {body.hp += 1}

@(system, after = heal)
count :: proc(body: Body, totals: ^Totals) {totals.n += body.hp}
