// Flags.
package features

import "cheetah:sim"

Ability :: enum {
	Jump,
	Dash,
}

Loadout :: struct {
	abilities: bit_set[Ability],
}

can_dash :: proc(loadout: Loadout) -> bool {
	return .Dash in loadout.abilities
}

@(system)
check_flags :: proc() {_ = can_dash({{.Dash}})}
