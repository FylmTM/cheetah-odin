// Reading predicted and confirmed events in the program.
package native
import rules "../sim"
import "cheetah:match"


Hit_Display :: struct {
	predicted, confirmed: i32,
}

show_hits :: proc(m: ^match.Match, display: ^Hit_Display) {
	for hit in match.events(m, rules.Hit) do display.predicted = hit.damage
	for hit in match.events(m, rules.Hit, .Verified) do display.confirmed = hit.damage
}
