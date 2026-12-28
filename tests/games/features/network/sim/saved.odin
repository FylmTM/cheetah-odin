// Rule-level storage, supported by the standalone runner.
package features
import "cheetah:sim"

@(command)
save_score :: proc(_: sim.Sender) {
	sim.save("score", sim.to_bytes("42"))
	sim.load("score")
}
