// Grids.
package features

import "cheetah:sim"

make_tiles :: proc() -> sim.Grid2(i32) {
	tiles := sim.grid2(8, 8, i32)
	sim.set_cell(&tiles, {2, 3}, 7)
	return tiles
}

@(system)
check_grids :: proc() {_ = make_tiles()}
