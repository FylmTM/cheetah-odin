// Sparse components.
package features

import "cheetah:sim"


@(component, sparse)
Burning :: struct {
	ticks: i32,
}

@(system)
burn :: proc(body: ^Body, burning: Burning) {
	if burning.ticks > 0 do body.hp -= 1
}
