// Sets.
package features

import "cheetah:sim"

open_chest :: proc(opened: ^sim.Set(i32), id: i32) -> bool {
	if sim.set_has(opened^, id) do return false
	return sim.set_add(opened, id)
}

@(system)
check_sets :: proc() {opened: sim.Set(i32); _ = open_chest(&opened, 7)}
