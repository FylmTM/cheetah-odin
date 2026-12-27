package state_old

// A pointer to the first of its fields, which isn't where the whole of it begins any more
First :: struct { y: int, p: ^int, any_: rawptr }
Shrinks :: struct { arr: [4]int, s: []int, two: []int, none: []int, after: [2]int }
Keyed :: struct { a: int, m: map[^int]int, words: map[string]int, buffer: [4]u8 }
Fixed :: struct { a: int, list: [dynamic; 4]^int }
Flag :: enum { A, B, C }
Pair :: struct { x, y: i32 }
Changes :: struct {
	u:      union { int, f32 },
	u2:     union { int, f32 },
	wide:   u8,
	narrow: i32,
	fits:   i32,
	scalar: f32,
	set:    bit_set[Flag],
	small:  bit_set[Flag; u8],
	gone:   Flag,
	fixed:  [dynamic; 4]i32,
	deep:   struct { inner: f32 },
	minus:  i16,
}
