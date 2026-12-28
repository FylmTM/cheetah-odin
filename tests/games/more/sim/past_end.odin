// Cheetah's own rule for what isn't there: past the end of a list a read gives zeros and a write does nothing. A number
// too large for an int of Purr's is past every end, and doesn't come back as a small one
package more

import "cheetah:animator"
import "cheetah:sim"

@(singleton)
Past :: struct {
	done:          bool,
	read, written: i32,
	turn:          matrix[2, 2]f32,
	rate, forward: i32,
	refs:          i32,
}

PRESET :: animator.Clip {
	rate = 24,
}

@(system)
past_the_end :: proc(past: ^Past) {
	if past.done do return
	past.done = true
	numbers: [dynamic]i32
	append(&numbers, 1, 2, 3)
	fixed := [3]i32{1, 2, 3}
	place := [2]f32{1, 2}
	turn: matrix[2, 2]f32
	for at in ([5]i64{4294967297, -4294967295, 3, -1, 9223372036854775807}) {
		past.read += numbers[at] + fixed[at] + i32(place[at]) + i32(turn[at, at])
		numbers[at] = 9
		fixed[at] = 9
		place[at] = 9
		turn[at, 0] = 9
		turn[1, at] = 9
		turn[at, at] = 9
	}
	far: u32 = 4294967295
	past.read += numbers[far]
	for n in numbers do past.written += n
	for n in fixed do past.written += n
	past.written += i32(place.x + place.y)
	past.turn = turn
	past.rate = i32(animator.CLIP.rate) + i32(PRESET.rate)
	clip := animator.CLIP
	past.rate += i32(clip.rate)
	past.forward = i32(animator.CONTROLLER.forward.z)
	one := sim.Ref(Lantern) {
		entity = sim.NONE,
	}
	if one.entity == sim.NONE do past.refs += 1
	one.entity = sim.NONE
	if one == {} do past.refs += 1
}
