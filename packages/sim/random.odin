// Random numbers that are the same on every machine.
package sim

// A random number generator: eight bytes of state, kept wherever the game puts them. In a component or a singleton that
// nothing seeded, the match seeds it, differently for each. Every number drawn steps it, so a tick that runs again
// draws the same ones.
@(purr = "Random")
Random :: struct {
	state: i64,
}

// The match's own number, from who started it: the same on every machine.
@(purr = "Random.seed", simulation, reads)
match_seed :: proc() -> i32 {only_in_a_match()}

// A generator for the seed. Seeds beside each other give sequences that have nothing to do with each other.
@(purr = "Random({0})")
random_seeded :: proc "contextless" (seed: i64) -> (r: Random) {
	cheetah_random_seeded(seed, &r)
	return
}

next_int :: proc {
	next_int_any,
	next_int_below,
	next_int_between,
}

next_float :: proc {
	next_float_unit,
	next_float_below,
	next_float_between,
}

// From 0 to 2147483647.
@(purr = "{0}.NextInt()")
next_int_any :: proc "contextless" (r: ^Random) -> i32 {return cheetah_random_int(r)}
// From 0 up to `most`, not included. 0 if `most` is 0 or less.
@(purr = "{0}.NextInt({1})")
next_int_below :: proc "contextless" (r: ^Random, most: i32) -> i32 {return cheetah_random_int_below(r, most)}
// From `least` up to `most`, not included.
@(purr = "{0}.NextInt({1}, {2})")
next_int_between :: proc "contextless" (r: ^Random, least, most: i32) -> i32 {
	return cheetah_random_int_between(r, least, most)
}

// From 0 up to 1, not included.
@(purr = "{0}.NextFloat()")
next_float_unit :: proc "contextless" (r: ^Random) -> f32 {return cheetah_random_float(r)}
@(purr = "{0}.NextFloat({1})")
next_float_below :: proc "contextless" (r: ^Random, most: f32) -> f32 {return cheetah_random_float_below(r, most)}
@(purr = "{0}.NextFloat({1}, {2})")
next_float_between :: proc "contextless" (r: ^Random, least, most: f32) -> f32 {
	return cheetah_random_float_between(r, least, most)
}

@(purr = "{0}.NextBool()")
next_bool :: proc "contextless" (r: ^Random) -> bool {return cheetah_random_bool(r)}

next_float2 :: proc {
	next_float2_unit,
	next_float2_between,
}

next_float3 :: proc {
	next_float3_unit,
	next_float3_between,
}

// Each number from 0 up to 1, x first.
@(purr = "{0}.NextFloat2()")
next_float2_unit :: proc "contextless" (r: ^Random) -> (v: [2]f32) {
	cheetah_random_float2(r, &v)
	return
}

@(purr = "{0}.NextFloat2({1}, {2})")
next_float2_between :: proc "contextless" (r: ^Random, least, most: [2]f32) -> (v: [2]f32) {
	least, most := least, most
	cheetah_random_float2_between(r, &least, &most, &v)
	return
}

@(purr = "{0}.NextFloat3()")
next_float3_unit :: proc "contextless" (r: ^Random) -> (v: [3]f32) {
	cheetah_random_float3(r, &v)
	return
}

@(purr = "{0}.NextFloat3({1}, {2})")
next_float3_between :: proc "contextless" (r: ^Random, least, most: [3]f32) -> (v: [3]f32) {
	least, most := least, most
	cheetah_random_float3_between(r, &least, &most, &v)
	return
}

// A direction of length 1, every one as likely.
@(purr = "{0}.NextFloat2Direction()")
next_direction2 :: proc "contextless" (r: ^Random) -> (v: [2]f32) {
	cheetah_random_float2_direction(r, &v)
	return
}

@(purr = "{0}.NextFloat3Direction()")
next_direction3 :: proc "contextless" (r: ^Random) -> (v: [3]f32) {
	cheetah_random_float3_direction(r, &v)
	return
}

// A rotation, every one as likely.
@(purr = "{0}.NextQuaternionRotation()")
next_rotation :: proc "contextless" (r: ^Random) -> (q: quaternion128) {
	cheetah_random_rotation(r, &q)
	return
}
