// A package that the rules import: its names are other ones than theirs.
package tools

VALUE :: 100
twice :: proc(x: $T) -> T {return x * 2}
Pair :: struct($A, $B: typeid) {
	a: A,
	b: B,
}

swap :: proc(p: Pair($A, $B)) -> Pair(B, A) {return {p.b, p.a}}
