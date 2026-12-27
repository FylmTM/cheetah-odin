package state_new

First :: struct { added: int, y: int, p: ^int, any_: rawptr }
Shrinks :: struct { added: int, arr: [2]int, s: []int, two: []int, none: []int, after: [2]int }
Keyed :: struct { added: int, a: int, m: map[^int]int, words: map[string]int, buffer: [4]u8 }
Fixed :: struct { added: int, a: int, list: [dynamic; 4]^int }
Flag :: enum { New, C, A }
Pair :: struct { x, y: i32 }
Changes :: struct {
	u:      union { bool, int, f64 },
	u2:     union { bool, int, f64 },
	wide:   u128,
	narrow: i8,
	fits:   i8,
	scalar: Pair,
	set:    bit_set[Flag],
	small:  bit_set[Flag; u16],
	gone:   Flag,
	fixed:  [dynamic; 5]f64,
	deep:   struct { inner: [2]f32 },
	minus:  i128,
}
