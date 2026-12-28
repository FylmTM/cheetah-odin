// Every function of Cheetah's math, natively and in a match: the bits of what they give have to be the same.
// generated.odin has the calls, and here is what they're called with.
package maths

import "cheetah:sim"

@(settings)
SETTINGS :: sim.Settings {
	title     = "Maths",
	tick_rate = 60,
}

@(scene)
Main :: struct {}

Out :: struct {
	lines: [dynamic]string,
	name:  string,
	bits:  i64,
}

TIMES :: 60

@(on)
run :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	out: Out
	run_all(&out)
	for line in out.lines do sim.print(line)
}

run_all :: proc(out: ^Out) {
	for number in i32(0) ..< CASES {
		one(out, number)
		done(out)
	}
}

say :: proc(out: ^Out, name: string) {
	out.name = name
	out.bits = 17
}

done :: proc(out: ^Out) {append(&out.lines, sim.format("%s = %d", out.name, out.bits))}

// Small and large, round and not, the edges of asin and acos, and what isn't a number at the end
@(rodata)
VALUES := [?]f64 {
	0,
	1,
	-1,
	0.5,
	-0.25,
	2,
	3,
	-3.7,
	0.1,
	100.25,
	0.999999,
	-0.000123,
	7,
	45,
	90,
	-180,
	6.2831855,
	1.5707964,
	12345.678,
	1e-20,
	-1e10,
	0.75,
	33.3,
	-2.5,
}

a_f64 :: proc(i, k: i32) -> f64 {return VALUES[(i * (7 + k * 2) + k * 5) % len(VALUES)] + f64(i / len(VALUES)) * 0.37}
a_f32 :: proc(i, k: i32) -> f32 {
	if i == TIMES - 1 && k == 0 do return f32(1e38) * 10
	return f32(a_f64(i, k))
}

a_i64 :: proc(i, k: i32) -> i64 {return i64(a_f64(i, k) * 1000003)}
a_i32 :: proc(i, k: i32) -> i32 {return i32(a_i64(i, k) % 2147483647)}

fold :: proc {
	fold_f32,
	fold_f64,
	fold_i32,
	fold_i64,
	fold_quaternion128,
	fold_f32_2,
	fold_f32_3,
	fold_f32_4,
	fold_f64_2,
	fold_f64_3,
	fold_f64_4,
	fold_i32_2,
	fold_i32_3,
	fold_i32_4,
	fold_f32_2x2,
	fold_f32_3x3,
	fold_f32_4x4,
	fold_f64_2x2,
	fold_f64_3x3,
	fold_f64_4x4,
}

fold_i64 :: proc(out: ^Out, x: i64) {out.bits = out.bits * 1000003 + x}
fold_i32 :: proc(out: ^Out, x: i32) {fold_i64(out, i64(x))}
// One zero, one NaN
fold_f32 :: proc(out: ^Out, x: f32) {fold_i64(out, i64(transmute(i32)(x + 0)) if x == x else 1)}
// Its bits: the power of two and the digits after it
fold_f64 :: proc(out: ^Out, x: f64) {
	// One NaN, an infinity, one zero
	if x != x || x - x != 0 || x == 0 {
		fold_f32(out, f32(x))
		return
	}
	v, power := abs(x), i64(0)
	for v >= 2 {
		v /= 2
		power += 1
	}
	for v < 1 {
		v *= 2
		power -= 1
	}
	fold_i64(out, i64(v * 4503599627370496)) // Whole, as it has 53 of them
	fold_i64(out, power * 2 + (1 if x < 0 else 0))
}

fold_quaternion128 :: proc(out: ^Out, q: quaternion128) {
	fold_f32(out, q.x)
	fold_f32(out, q.y)
	fold_f32(out, q.z)
	fold_f32(out, q.w)
}

a_quaternion128 :: proc(i, k: i32) -> quaternion128 {
	return quaternion(
		x = a_f32(i % 20, k) / 10,
		y = a_f32(i % 20, k + 1),
		z = a_f32(i % 20, k + 2),
		w = 1 + a_f32(i % 20, k + 3),
	)
}

a_f32_2 :: proc(i, k: i32) -> [2]f32 {return {a_f32(i + 0, k), a_f32(i + 1, k)}}
fold_f32_2 :: proc(out: ^Out, v: [2]f32) {
	for x in v do fold_f32(out, x)
}

a_f32_3 :: proc(i, k: i32) -> [3]f32 {return {a_f32(i + 0, k), a_f32(i + 1, k), a_f32(i + 2, k)}}
fold_f32_3 :: proc(out: ^Out, v: [3]f32) {
	for x in v do fold_f32(out, x)
}

a_f32_4 :: proc(i, k: i32) -> [4]f32 {return {a_f32(i + 0, k), a_f32(i + 1, k), a_f32(i + 2, k), a_f32(i + 3, k)}}
fold_f32_4 :: proc(out: ^Out, v: [4]f32) {
	for x in v do fold_f32(out, x)
}

a_f64_2 :: proc(i, k: i32) -> [2]f64 {return {a_f64(i + 0, k), a_f64(i + 1, k)}}
fold_f64_2 :: proc(out: ^Out, v: [2]f64) {
	for x in v do fold_f64(out, x)
}

a_f64_3 :: proc(i, k: i32) -> [3]f64 {return {a_f64(i + 0, k), a_f64(i + 1, k), a_f64(i + 2, k)}}
fold_f64_3 :: proc(out: ^Out, v: [3]f64) {
	for x in v do fold_f64(out, x)
}

a_f64_4 :: proc(i, k: i32) -> [4]f64 {return {a_f64(i + 0, k), a_f64(i + 1, k), a_f64(i + 2, k), a_f64(i + 3, k)}}
fold_f64_4 :: proc(out: ^Out, v: [4]f64) {
	for x in v do fold_f64(out, x)
}

a_i32_2 :: proc(i, k: i32) -> [2]i32 {return {a_i32(i + 0, k), a_i32(i + 1, k)}}
fold_i32_2 :: proc(out: ^Out, v: [2]i32) {
	for x in v do fold_i32(out, x)
}

a_i32_3 :: proc(i, k: i32) -> [3]i32 {return {a_i32(i + 0, k), a_i32(i + 1, k), a_i32(i + 2, k)}}
fold_i32_3 :: proc(out: ^Out, v: [3]i32) {
	for x in v do fold_i32(out, x)
}

a_i32_4 :: proc(i, k: i32) -> [4]i32 {return {a_i32(i + 0, k), a_i32(i + 1, k), a_i32(i + 2, k), a_i32(i + 3, k)}}
fold_i32_4 :: proc(out: ^Out, v: [4]i32) {
	for x in v do fold_i32(out, x)
}

a_f32_2x2 :: proc(i, k: i32) -> (m: matrix[2, 2]f32) {
	for row in i32(0) ..< 2 {
		for column in i32(0) ..< 2 do m[row, column] = a_f32(i + row * 3 + column, k)

	}
	return
}

fold_f32_2x2 :: proc(out: ^Out, m: matrix[2, 2]f32) {
	for row in 0 ..< 2 {
		for column in 0 ..< 2 do fold_f32(out, m[row, column])
	}
}

a_f32_3x3 :: proc(i, k: i32) -> (m: matrix[3, 3]f32) {
	for row in i32(0) ..< 3 {
		for column in i32(0) ..< 3 do m[row, column] = a_f32(i + row * 3 + column, k)

	}
	return
}

fold_f32_3x3 :: proc(out: ^Out, m: matrix[3, 3]f32) {
	for row in 0 ..< 3 {
		for column in 0 ..< 3 do fold_f32(out, m[row, column])
	}
}

a_f32_4x4 :: proc(i, k: i32) -> (m: matrix[4, 4]f32) {
	for row in i32(0) ..< 4 {
		for column in i32(0) ..< 4 do m[row, column] = a_f32(i + row * 3 + column, k)

	}
	return
}

fold_f32_4x4 :: proc(out: ^Out, m: matrix[4, 4]f32) {
	for row in 0 ..< 4 {
		for column in 0 ..< 4 do fold_f32(out, m[row, column])
	}
}

a_f64_2x2 :: proc(i, k: i32) -> (m: matrix[2, 2]f64) {
	for row in i32(0) ..< 2 {
		for column in i32(0) ..< 2 do m[row, column] = a_f64(i + row * 3 + column, k)

	}
	return
}

fold_f64_2x2 :: proc(out: ^Out, m: matrix[2, 2]f64) {
	for row in 0 ..< 2 {
		for column in 0 ..< 2 do fold_f64(out, m[row, column])
	}
}

a_f64_3x3 :: proc(i, k: i32) -> (m: matrix[3, 3]f64) {
	for row in i32(0) ..< 3 {
		for column in i32(0) ..< 3 do m[row, column] = a_f64(i + row * 3 + column, k)

	}
	return
}

fold_f64_3x3 :: proc(out: ^Out, m: matrix[3, 3]f64) {
	for row in 0 ..< 3 {
		for column in 0 ..< 3 do fold_f64(out, m[row, column])
	}
}

a_f64_4x4 :: proc(i, k: i32) -> (m: matrix[4, 4]f64) {
	for row in i32(0) ..< 4 {
		for column in i32(0) ..< 4 do m[row, column] = a_f64(i + row * 3 + column, k)

	}
	return
}

fold_f64_4x4 :: proc(out: ^Out, m: matrix[4, 4]f64) {
	for row in 0 ..< 4 {
		for column in 0 ..< 4 do fold_f64(out, m[row, column])
	}
}
