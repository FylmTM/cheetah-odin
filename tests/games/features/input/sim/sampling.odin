// Input sampling for the feature examples.
package features

import "cheetah:sim"

@(input)
Steering :: struct {
	move: f32,
}

@(sample)
sample_steering :: proc(input: ^Steering, devices: sim.Devices) {
	input.move = devices.gamepad.left_stick.x
}
