// Publishing the final result before ending the match.
package features
import "cheetah:sim"

Race_Result :: struct {
	winner: sim.Player_Id,
}

@(singleton)
Race :: struct {
	result: Race_Result `purr:"result"`,
}

@(command)
finish :: proc(sender: sim.Sender, race: ^Race) {
	race.result.winner = sender
	sim.finish_match()
}
