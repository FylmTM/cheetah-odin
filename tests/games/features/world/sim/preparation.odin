// Preparing a scene on another thread.
package features

import "cheetah:sim"


@(scene)
Cave :: struct {
	rooms: i32,
}

@(prepare)
dig :: proc(cave: Cave, totals: ^Totals) {
	for _ in 0 ..< cave.rooms do totals.n += 1
}
