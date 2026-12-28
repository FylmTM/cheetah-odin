// A match for ../native, which reads it wrong
package misread

import "cheetah:sim"

@(singleton)
Match :: struct {
	round: i32,
}

@(singleton)
Mark :: struct {
	at: [2]f32,
}

@(component)
Player :: struct {
	at: [2]f32,
}

@(component)
Coin :: struct {
	at: [2]f32,
}

@(system)
count :: proc(match: ^Match) {match.round += 1}

end_it :: proc() {inside()}
inside :: proc() {sim.destroy(sim.NONE)}
only_declares :: proc() {
	inside :: proc() {sim.destroy(sim.NONE)}
	_ = inside
}

declares_and_calls :: proc() {
	inside :: proc() {sim.destroy(sim.NONE)}
	inside()
}

made_there :: proc() -> Player {
	sim.destroy(sim.NONE)
	return {}
}
