// Validating input for the feature examples.
package features

import "cheetah:sim"

@(input)
Limited_Steering :: struct {
	move: f32,
}

@(sanitize)
sanitize_steering :: proc(input: ^Limited_Steering) {
	input.move = clamp(input.move, -1, 1)
}
