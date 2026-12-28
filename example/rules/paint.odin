// Grids, loops over all of their cells at once, and files that the match's machine keeps.
//
// Cheetah 0.55.0 keeps them when its own runner plays the rules (`cheetah purr run`). In a match that a program starts
// nothing is written, and what waits for an answer never goes on: docs/LIMITS.md.
package rules

import "cheetah:sim"

CELLS :: [2]i32{28, 18}
CELL :: f32(0.5)
INKS :: i32(len(COLORS))

@(singleton)
Paint :: struct {
	colors: sim.Grid2(u8), // 0 for none
	wet:    sim.Grid3(f32), // A layer for each ink
	saved:  i32, // Bytes
	pages:  [dynamic]string,
	said:   string,
}

@(on)
make_paint :: proc(_: sim.Early_Spawned, _: sim.With(Main), paint: ^Paint) {
	paint.colors = sim.grid2(CELLS.x, CELLS.y, u8)
	paint.wet = sim.grid3(CELLS.x, CELLS.y, INKS, f32)
}

// Outside of the station it's outside of the grid, which reads as zero and takes nothing
paint_cell :: proc(at: [2]f32) -> [2]i32 {
	corner := PLACES[.Paint] - SIZE / 2
	return {i32(sim.floor((at.x - corner.x) / CELL)), i32(sim.floor((at.y - corner.y) / CELL))}
}

@(system)
drip :: proc(paint: ^Paint, players: []Player_Row) {
	for row in players {
		at := paint_cell(row.body.position)
		sim.set_cell3(&paint.wet, {at.x, at.y, row.player.number % INKS}, 1)
	}
}

// The body runs for all cells at once, on several threads. It reads the grid as it was before the loop
@(system, after = drip)
spread :: proc(paint: ^Paint) {
	for at in sim.parallel_places(paint.wet) {
		around :=
			sim.cell3(paint.wet, at + {1, 0, 0}) +
			sim.cell3(paint.wet, at - {1, 0, 0}) +
			sim.cell3(paint.wet, at + {0, 1, 0}) +
			sim.cell3(paint.wet, at - {0, 1, 0})
		sim.set_cell3(&paint.wet, at, (sim.cell3(paint.wet, at) * 12 + around) / 16 * 0.97)
	}
}

@(system, after = spread)
dry :: proc(paint: ^Paint) {
	for at in sim.parallel_places(paint.colors) {
		best := f32(0.3)
		color := sim.cell(paint.colors, at)
		for ink in 0 ..< INKS {
			if wet := sim.cell3(paint.wet, {at.x, at.y, ink}); wet > best {
				best = wet
				color = u8(ink) + 1
			}
		}
		sim.set_cell(&paint.colors, at, color)
	}
}

// Only Cheetah's own runner keeps files so far, which `cheetah purr run` starts. In a program with a match in it, as this
// example's, nothing is saved and nothing answers: https://github.com/PurrNet/Cheetah/issues/93
PICTURE :: "paint/picture"

@(on)
keep_picture :: proc(used: Used, paint: ^Paint) {
	if used.station != .Paint do return
	if used.again {
		paint.said = "asked for it"
		sim.start(read_back, paint)
		return
	}
	bytes := sim.grid_bytes(paint.colors)
	paint.saved = i32(len(bytes))
	copy_ := sim.clone(paint.colors) // `copy_ := paint.colors` would be refused: in Odin both would have the same cells
	sim.set_cell(&copy_, {0, 0}, 0)
	sim.save(PICTURE, bytes)
	sim.save("paint/corner", sim.grid_bytes(copy_))
	sim.list_saved("paint/", sim.NONE) // Answered with sim.Listed, in a later tick
}

@(on)
listed :: proc(listed: sim.Listed, paint: ^Paint) {paint.pages = sim.clone(listed.keys)}

// In a task, the answer can be waited for
@(task)
read_back :: proc(paint: ^Paint) {
	answer := sim.wait_load(PICTURE)
	if !answer.found {
		paint.said = "nothing was saved"
		return
	}
	paint.said = "read" if sim.read_grid(&paint.colors, answer.bytes) else "that's no picture"
	if len(sim.wait_list("paint/").keys) > 1 do sim.delete_saved("paint/corner")
	sim.load("paint/corner") // Answered with sim.Loaded. Given an entity, only that one hears it
}

@(on)
loaded :: proc(loaded: sim.Loaded, paint: ^Paint) {
	if !loaded.found && !loaded.failed do paint.said = "read, and the corner is gone"
}
