// Copies and sorting of lists, sets, and grids of cells.
package sim

import "core:slice"

_ :: slice // Only generic procedures use it

// Lists and maps are Odin's own `[dynamic]T` and `map[K]V`: `append`, `clear`, `len`, `in`, `delete_key`, indexing and
// loops all work in a simulation. In a match a map's loop goes in the order its keys came.

// A list or a map of its own with the same in it. `b := a` of one is refused: in Odin both would share the same memory.
@(purr = "clone")
clone :: proc {
	clone_list,
	clone_map,
	clone_grid2,
	clone_grid3,
}

@(purr = "clone")
clone_list :: proc(list: [dynamic]$T) -> [dynamic]T {
	result := make([dynamic]T, len(list))
	copy(result[:], list[:])
	return result
}

@(purr = "clone")
clone_map :: proc(source: map[$K]$V) -> map[K]V {
	result := make(map[K]V, len(source))
	for k, v in source do result[k] = v
	return result
}

// Sorts by which of two comes first. Those that are alike keep their order.
@(purr = "sort")
sort :: proc(list: ^[dynamic]$T, less: proc(a, b: T) -> bool) {slice.stable_sort_by(list[:], less)}

// Values each kept once, in the order they came.
@(purr = "Set<{T}>")
Set :: struct($T: typeid) {
	items: [dynamic]T,
}

@(purr = "{0}.Add({1})")
set_add :: proc(set: ^Set($T), value: T) -> bool {
	if slice.contains(set.items[:], value) do return false
	append(&set.items, value)
	return true
}

@(purr = "{0}.Has({1})")
set_has :: proc(set: Set($T), value: T) -> bool {return slice.contains(set.items[:], value)}
@(purr = "{0}.Remove({1})")
set_remove :: proc(set: ^Set($T), value: T) -> bool {
	i, found := slice.linear_search(set.items[:], value)
	if found do ordered_remove(&set.items, i)
	return found
}

@(purr = "{0}.count")
set_len :: proc(set: Set($T)) -> i32 {return i32(len(set.items))}
@(purr = "{0}.Clear()")
set_clear :: proc(set: ^Set($T)) {clear(&set.items)}

// A grid of cells, for a map or an influence field. Reading outside it gives zero, and writing there does nothing. An
// axis whose size is 0 is open: every place along it is in the grid, and only those that were written take memory.
@(private)
in_grid :: proc(size: [$N]i32, at: [N]i32) -> bool {
	for n, i in size {
		if n != 0 && (at[i] < 0 || at[i] >= n) do return false
	}
	return true
}

@(purr = "Grid2<{T}>")
Grid2 :: struct($T: typeid) {
	size:  [2]i32,
	cells: [dynamic]T,
	open:  map[[2]i32]T,
}

@(purr = "Grid2({0}, {1})")
grid2 :: proc(width, height: i32, $T: typeid) -> (grid: Grid2(T)) {
	grid.size = {max(width, 0), max(height, 0)}
	resize(&grid.cells, int(grid.size.x) * int(grid.size.y))
	return
}

@(purr = "{0}[{1}]")
cell :: proc(grid: Grid2($T), at: [2]i32) -> (value: T) {
	if !in_grid(grid.size, at) do return
	if len(grid.cells) == 0 do return grid.open[at]
	return grid.cells[int(at.y) * int(grid.size.x) + int(at.x)]
}

@(purr = "{0}[{1}] = {2}")
set_cell :: proc(grid: ^Grid2($T), at: [2]i32, value: T) {
	if !in_grid(grid.size, at) do return
	if len(grid.cells) == 0 {
		grid.open[at] = value
		return
	}
	grid.cells[int(at.y) * int(grid.size.x) + int(at.x)] = value
}

@(purr = "Grid3<{T}>")
Grid3 :: struct($T: typeid) {
	size:  [3]i32,
	cells: [dynamic]T,
	open:  map[[3]i32]T,
}

@(purr = "Grid3({0}, {1}, {2})")
grid3 :: proc(width, height, depth: i32, $T: typeid) -> (grid: Grid3(T)) {
	grid.size = {max(width, 0), max(height, 0), max(depth, 0)}
	resize(&grid.cells, int(grid.size.x) * int(grid.size.y) * int(grid.size.z))
	return
}

@(purr = "{0}[{1}]")
cell3 :: proc(grid: Grid3($T), at: [3]i32) -> (value: T) {
	if !in_grid(grid.size, at) do return
	if len(grid.cells) == 0 do return grid.open[at]
	return grid.cells[(int(at.z) * int(grid.size.y) + int(at.y)) * int(grid.size.x) + int(at.x)]
}

@(purr = "{0}[{1}] = {2}")
set_cell3 :: proc(grid: ^Grid3($T), at: [3]i32, value: T) {
	if !in_grid(grid.size, at) do return
	if len(grid.cells) == 0 {
		grid.open[at] = value
		return
	}
	grid.cells[(int(at.z) * int(grid.size.y) + int(at.y)) * int(grid.size.x) + int(at.x)] = value
}

@(purr = "clone")
clone_grid2 :: proc(grid: Grid2($T)) -> Grid2(T) {return {grid.size, clone_list(grid.cells), clone_map(grid.open)}}
@(purr = "clone")
clone_grid3 :: proc(grid: Grid3($T)) -> Grid3(T) {return {grid.size, clone_list(grid.cells), clone_map(grid.open)}}

// A grid's cells in as few bytes as they come to, for sim.save, and back: `ok` is false for bytes that no grid of T has
// made, and the grid stays as it is then. An enum's value that has no name is read back as 0.
grid_bytes :: proc {
	grid2_bytes,
	grid3_bytes,
}

@(purr = "{0}.ToBytes()", simulation, reads)
grid2_bytes :: proc(grid: Grid2($T)) -> [dynamic]u8 {only_in_a_match()}
@(purr = "{0}.ToBytes()", simulation, reads)
grid3_bytes :: proc(grid: Grid3($T)) -> [dynamic]u8 {only_in_a_match()}
read_grid :: proc {
	read_grid2,
	read_grid3,
}

@(purr = "NAME({0}, {1})", simulation, with = `bool NAME(mut Grid2<{T}> grid, List<byte> bytes)
{
    if (Grid2<{T}>.FromBytes(bytes) is Grid2<{T}> got)
    {
        {fits}
        grid = got.Copy();
        return true;
    }
    return false;
}`)
read_grid2 :: proc(grid: ^Grid2($T), bytes: [dynamic]u8) -> (ok: bool) {only_in_a_match()}
@(purr = "NAME({0}, {1})", simulation, with = `bool NAME(mut Grid3<{T}> grid, List<byte> bytes)
{
    if (Grid3<{T}>.FromBytes(bytes) is Grid3<{T}> got)
    {
        {fits}
        grid = got.Copy();
        return true;
    }
    return false;
}`)
read_grid3 :: proc(grid: ^Grid3($T), bytes: [dynamic]u8) -> (ok: bool) {only_in_a_match()}
