// Multiplayer settings and a scene for the documentation examples.
package features
import "cheetah:sim"

@(scene)
Main :: struct {}

@(settings)
SETTINGS :: sim.Settings {
	max_players      = 4,
	max_rewind       = 0.5,
	prediction_range = 30,
}

@(component)
Pawn :: struct {
	position: [3]f32 `purr:"position"`,
}
