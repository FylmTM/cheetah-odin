// Predicting input for the feature examples.
package features

import "cheetah:sim"

@(input)
Fading_Steering :: struct {
	move: f32,
}

@(extrapolate)
extrapolate_steering :: proc(input: ^Fading_Steering) {
	input.move *= 0.7
}
