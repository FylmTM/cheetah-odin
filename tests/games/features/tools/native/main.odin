// Tools for an embedded match.
package native
import rules "../sim"
import "cheetah:match"

travel :: proc(m: ^match.Match) {
	match.keep(m, 30)
	match.pause(m)
	match.step(m)
}

record :: proc(m: ^match.Match) -> bool {
	return match.save_recording(m, ".out/race.recording")
}

checkpoint :: proc(m: ^match.Match) -> bool {
	_, ok := match.save_checkpoint(m, ".out/checkpoints", "race")
	return ok
}

console :: proc(m: ^match.Match) {
	match.ask_console(m, "help", .Submit)
}

tune :: proc(m: ^match.Match) -> bool {
	return match.poke(m, rules.Tuning{run_speed = 5})
}
