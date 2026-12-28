// Commands, as docs/FEATURES.md shows them. ../purr and ../unity have the same in Cheetah's other languages.
package features

import "cheetah:sim"

@(component)
Racer :: struct {
	name:  string,
	taken: bool,
}

// Only the player who owns this racer may rename it
@(command)
rename :: proc(name: string, racer: ^Racer, _: sim.Owned) {
	if n := sim.char_count(name); n >= 1 && n <= 16 do racer.name = name
}

// Any player may take a racer that nobody has
@(command)
claim :: proc(self: sim.Self, racer: ^Racer, sender: sim.Sender) {
	if racer.taken do return
	racer.taken = true
	sim.add(self, sim.Owner{sender})
}
