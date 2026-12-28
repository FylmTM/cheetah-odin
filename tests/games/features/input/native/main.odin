// Code of a program with a match in it, as docs/FEATURES.md shows it.
package native

import "../sim"
import "cheetah:match"
import "gen:commands"

rename_mine :: proc(m: ^match.Match) {
	for racer in match.rows(m, sim.Racer) {
		if racer.mine do commands.rename(m, racer.entity, "Ada")
	}
}
