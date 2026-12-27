package carry_test

import "core:testing"
import "core:slice"
import "cheetah:carry"

// Every successful migration starts with a zeroed destination, as required by value.
// Check all reported paths, including multiplicity. For multi-loss cases use destination order.
converts :: proc(t: ^testing.T, dest: ^$D, src: ^$S, want: []string = nil, loc := #caller_location) {
	blocked := carry.stuck(info(D), info(S))
	if !testing.expectf(t, blocked == "", "%v preflight blocked at %q", loc, blocked) do return
	at, lost := carry.value(dest, src, info(D), info(S))
	testing.expectf(t, at == "", "%v conversion blocked at %q", loc, at)
	testing.expectf(t, slice.equal(lost, want), "%v expected lost %v, got %v", loc, want, lost)
}

becomes :: proc(t: ^testing.T, src: $S, want: $D, lost: []string = nil, loc := #caller_location) {
	got: D
	src := src
	converts(t, &got, &src, lost, loc)
	testing.expectf(t, got == want, "%v expected %+v, got %+v", loc, want, got)
}

@(test)
case_integer_limits :: proc(t: ^testing.T) {
	A :: struct { a, b, c, d, e, f: i32, g, h: u64, i: i8, j: u8, k: i128, l: u128 }
	B :: struct { a, b, c, d: i8, e, f: u8, g: i64, h: i128, i: i64, j: i16, k: i64, l: u64 }
	becomes(t, A{-129, -128, 127, 128, -1, 255, 1<<63, max(u64), -73, 255, i128(min(i64)), u128(max(u64))},
		B{0, -128, 127, 0, 0, 255, 0, i128(max(u64)), -73, 255, min(i64), max(u64)}, {"a","d","e","g"})
}

@(test)
case_float_casts :: proc(t: ^testing.T) {
	A :: struct { a: i16, b: i64, c: u32, d: f16, e: f32, f, g, h: f64, j: f32, k: f64 }
	B :: struct { a: f16, b: f32, c: f64, d: i16, e: u8, f, g: i8, h: u16, j: f16, k: f32 }
	becomes(t, A{-37, 16_777_217, max(u32), -11.75, 255.0, -128, 128, -3, 70000, 1e60},
		B{-37, 16_777_216, f64(max(u32)), -11, 255, -128, 0, 0, 0, 0}, {"g","h","j","k"})
}

@(test)
case_truth_and_runes :: proc(t: ^testing.T) {
	A :: struct { a: bool, b: b32, c: b64, d: i8, e: f64, f: u64, g: rune, h: u32, i: rune, j: i64 }
	B :: struct { a: u32, b: f32, c: b8, d: b32, e: bool, f: b64, g: i64, h: rune, i: u8, j: rune }
	becomes(t, A{true, false, true, -2, 0.125, 0, '\U0001f600', 955, '\u03bb', 1<<31},
		B{1, 0, true, true, true, false, 128512, '\u03bb', 0, 0}, {"i","j"})
}

@(test)
case_number_enum :: proc(t: ^testing.T) {
	E :: enum i16 { Below = -17, Neutral = 0, Above = 71 }
	A :: struct { a, b, c, d: E, e: i8, f: f32, g: u8, h: u32, i: i32 }
	B :: struct { a: i64, b: u16, c: f64, d: bool, e, f, g, h, i: E }
	becomes(t, A{.Below, .Below, .Above, .Neutral, -17, 71, 3, 65536, -18},
		B{-17, 0, 71, false, .Below, .Above, .Neutral, .Neutral, .Neutral}, {"b","g","h","i"})
}

@(test)
case_unnamed_zero :: proc(t: ^testing.T) {
	E :: enum u8 { One = 1 }
	A :: struct { x: int }
	B :: struct { x: E }
	becomes(t, A{0}, B{}, {"x"})
}

@(test)
case_fractional_enum :: proc(t: ^testing.T) {
	E :: enum u8 { One = 1 }
	A :: struct { x: f64 }
	B :: struct { x: E }
	becomes(t, A{1.5}, B{}, {"x"})
}

@(test)
case_high_unsigned_float :: proc(t: ^testing.T) {
	A :: struct { x: u128 }
	B :: struct { x: f64 }
	becomes(t, A{1<<127}, B{(1<<127)})
}

@(test)
case_float_to_large_signed :: proc(t: ^testing.T) {
	A :: struct { x: f64 }
	B :: struct { x: i128 }
	becomes(t, A{-(1<<127)}, B{min(i128)})
}

@(test)
case_float_to_large_unsigned :: proc(t: ^testing.T) {
	A :: struct { x: f64 }
	B :: struct { x: u128 }
	becomes(t, A{(1<<127)}, B{1<<127})
}

@(test)
case_high_unsigned_bool :: proc(t: ^testing.T) {
	A :: struct { x: u128 }
	B :: struct { x: bool }
	becomes(t, A{1<<127}, B{true})
}

@(test)
case_large_overflow :: proc(t: ^testing.T) {
	A :: struct { a, b, c: f64, d: u128, e: i128, f: i64 }
	B :: struct { a: u128, b: i128, c: u64, d: i128, e: i64, f: f16 }
	becomes(t, A{(1<<128), (1<<127), (1<<64), 1<<127, (1<<63), 100000}, B{}, {"a","b","c","d","e","f"})
}

@(test)
case_explicit_endian_integer :: proc(t: ^testing.T) {
	A :: struct { x: i16be }
	B :: struct { x: i32 }
	becomes(t, A{-2}, B{-2})
}

@(test)
case_unsigned_distinct :: proc(t: ^testing.T) {
	Id :: distinct u128
	A :: struct { x: Id }
	B :: struct { x: u128 }
	becomes(t, A{1<<127}, B{1<<127})
}

@(test)
case_number_to_endian :: proc(t: ^testing.T) {
	A :: struct { x: i8 }
	B :: struct { x: i16be }
	becomes(t, A{-2}, B{-2})
}

@(test)
case_explicit_endian_float :: proc(t: ^testing.T) {
	A :: struct { x: f32be }
	B :: struct { x: i32 }
	becomes(t, A{7}, B{7})
}

@(test)
case_number_to_endian_float :: proc(t: ^testing.T) {
	A :: struct { x: i32 }
	B :: struct { x: f32be }
	becomes(t, A{7}, B{7})
}

@(test)
case_number_to_large_enum :: proc(t: ^testing.T) {
	E :: enum u64 { Low, High = 1<<63 }
	A :: struct { x, y: u64 }
	B :: struct { x, y: E }
	becomes(t, A{1<<63, max(u64)}, B{.High, .Low}, {"y"})
	becomes(t, B{.High, .Low}, A{1<<63,0})
}

@(test)
case_full_byte_domain :: proc(t: ^testing.T) {
	A :: struct { x: i16 }
	B :: struct { x: u8 }
	C :: struct { x: i8 }
	for i in -256..=256 {
		v := i16(i)
		if i >= 0 && i < 256 do becomes(t, A{v}, B{u8(v)})
		else do becomes(t, A{v}, B{}, {"x"})
		if i >= -128 && i <= 127 do becomes(t, A{v}, C{i8(v)})
		else do becomes(t, A{v}, C{}, {"x"})
	}
}
