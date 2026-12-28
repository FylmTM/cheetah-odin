// Control flow.
package features

import "cheetah:sim"

// The first free place in a bag of 3 rows with 4 places each
free_place :: proc(bag: [12]i32) -> (row, column: i32, found: bool) {
	search: for y in i32(0) ..< 3 {
		for x in i32(0) ..< 4 {
			if bag[y * 4 + x] != 0 do continue
			row, column, found = y, x, true
			break search
		}
	}
	return
}

@(system)
check_flow :: proc() {_, _, _ = free_place({})}
