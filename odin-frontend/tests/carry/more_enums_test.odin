package carry_test

import "core:testing"
import "cheetah:carry"

@(test)
case_enum_names_and_indices :: proc(t: ^testing.T) {
	Before :: enum i8 { Red = -3, Green, Blue, Amber }
	After :: enum i16 { Blue = 4, Pink, Red, Orange }
	A :: struct { a, b, renamed, removed: Before, by_color: [Before]i16 }
	B :: struct { a, b, renamed, removed: After, by_color: [After]i32 }
	becomes(t, A{.Red, .Blue, .Green, .Amber, {.Red=7, .Green=5, .Blue=-8, .Amber=19}},
		B{.Red, .Blue, After(0), After(0), {.Blue=-8, .Red=7, .Pink=0, .Orange=0}}, {"renamed","removed"})
}

@(test)
case_enum_reused_numbers :: proc(t: ^testing.T) {
	Before :: enum u8 { Low, Medium, High }
	After :: enum u8 { High, Normal, Low }
	A :: struct { mode: Before, table: [Before]int }
	B :: struct { mode: After, table: [After]int }
	becomes(t, A{.Medium, {.Low=10,.Medium=20,.High=30}}, B{.High, {.High=30,.Normal=0,.Low=10}}, {"mode"})
	becomes(t, A{.Low, {.Low=2,.Medium=3,.High=4}}, B{.Low, {.High=4,.Normal=0,.Low=2}})
}

@(test)
case_enum_sets :: proc(t: ^testing.T) {
	Word :: distinct u16
	Before :: enum { A = 4, B = 7, C = 11 }
	After :: enum { C = 2, A = 9, D = 10 }
	A :: struct { a: bit_set[Before], b: bit_set[Before; Word], c: bit_set[Before; u16], guard: u8 }
	B :: struct { a: bit_set[After; Word], b: bit_set[After], c: bit_set[After; u16], guard: u8 }
	becomes(t, A{{.A,.C},{.C},{.A,.B},99}, B{{.A,.C},{.C},{.A},99}, {"c"})
	becomes(t, A{{.B},{.B},{.B},98}, B{{},{},{},98}, {"a","b","c"})
}

@(test)
case_range_sets :: proc(t: ^testing.T) {
	Word :: distinct u16
	A :: struct { a: bit_set[11..=19], b: bit_set[11..=19; Word], c: bit_set[25..=32; u8], guard: u8 }
	B :: struct { a: bit_set[9..=22; Word], b: bit_set[12..=23], c: bit_set[29..=36; u8], guard: u8 }
	becomes(t, A{{11,12,19},{12,15,19},{25,29,32},79}, B{{11,12,19},{12,15,19},{29,32},79}, {"c"})
	becomes(t, A{{},{11},{25},81}, B{{},{},{},81}, {"b","c"})
}

@(test)
case_negative_ranges :: proc(t: ^testing.T) {
	A :: struct { x: bit_set[-4..=3] }
	B :: struct { x: bit_set[-7..=7] }
	becomes(t, A{{-4,-1,0,3}}, B{{-4,-1,0,3}})
}

@(test)
case_explicit_endian_set :: proc(t: ^testing.T) {
	A :: struct { x: bit_set[0..=15; u16be] }
	B :: struct { x: bit_set[0..=15; u16] }
	testing.expect(t, !carry.same(info(bit_set[0..=15; u16be]), info(bit_set[0..=15; u16])))
	becomes(t, A{{1}}, B{{1}})
}

@(test)
case_higher_range_sets :: proc(t: ^testing.T) {
	A :: struct { x: bit_set[90..=97; u8], y: bit_set[0..=127; u128] }
	B :: struct { x: bit_set[0..=127], y: bit_set[90..=97] }
	becomes(t, A{{91,97},{90,96}}, B{{91,97},{90,96}})
}

@(test)
case_changed_endian_set :: proc(t: ^testing.T) {
	A :: struct { x: bit_set[0..=15; u16be] }
	B :: struct { x: bit_set[0..=31; u32] }
	testing.expect(t, !carry.same(info(bit_set[0..=15; u16be]), info(bit_set[0..=31; u32])))
	becomes(t, A{{1}}, B{{1}})
}

@(test)
case_negative_enum_sets :: proc(t: ^testing.T) {
	From :: enum { A = -6, B = -1, C = 2 }
	To :: enum { C = -3, A = 0, B = 9 }
	A :: struct { x: bit_set[From] }
	B :: struct { x: bit_set[To] }
	becomes(t, A{{.A,.C}}, B{{.A,.C}})
}

@(test)
case_distinct_sets :: proc(t: ^testing.T) {
	From :: enum { First = 1, Last = 4 }
	To :: enum { Last = 2, First = 5 }
	Flags :: distinct bit_set[From]
	Other :: distinct bit_set[To; u16]
	A :: struct { x: Flags }
	B :: struct { x: Other }
	becomes(t, A{{.First}}, B{{.First}})
}

@(test)
case_enum_big_endian :: proc(t: ^testing.T) {
	From :: enum u16be { A = 1, B = 2 }
	To :: enum u16 { B = 3, A = 4 }
	A :: struct { x: From }
	B :: struct { x: To }
	becomes(t, A{.A}, B{.A})
}

@(test)
case_enum_big_endian_output :: proc(t: ^testing.T) {
	From :: enum u16 { A = 4 }
	To :: enum u16be { A = 1 }
	A :: struct { x: From }
	B :: struct { x: To }
	a := A{.A}
	b: B
	converts(t, &b, &a)
	testing.expect_value(t, u16(b.x), u16(To.A))
}

@(test)
case_enum_table_of_structs :: proc(t: ^testing.T) {
	From :: enum { A, B, C }
	To :: enum { C, New, A }
	A :: struct { x: [From]Box(i16) }
	B :: struct { x: [To]Box(u8) }
	becomes(t, A{{.A={7},.B={1000},.C={-5}}}, B{{.C={},.New={},.A={7}}}, {"x.n"})
}

@(test)
case_zero_member_and_missing_member :: proc(t: ^testing.T) {
	From :: enum { Off, On }
	To :: enum { On, Off }
	Alt :: enum { On, Different }
	A :: struct { x: From }
	B :: struct { x: To }
	C :: struct { x: Alt }
	becomes(t, A{.Off}, B{.Off})
	becomes(t, A{.Off}, C{.On}, {"x"})
}
