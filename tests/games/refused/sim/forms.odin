// Types and forms that Odin has and a match hasn't. Each is said once, and nothing more of what uses it afterwards.
package refused

import "cheetah:sim"

@(singleton)
Forms :: struct {
	n: i32,
}

Too_Long :: struct {
	a: [4097]i32, //! an array in a simulation has 1 to 4096 elements
}

too_long :: proc(out: ^Forms) {
	long: Too_Long
	out.n = long.a[0]
}

not_square :: proc(out: ^Forms) {
	m: matrix[2, 3]f32 //! a matrix in a simulation is 2 by 2
	out.n = i32(m[0, 0])
}

many_pointer :: proc(out: ^Forms) {
	x: [4]i32
	p: [^]i32 = &x[0] //! a simulation has no type [^]i32
	out.n = p[0]
}

set_of_numbers :: proc(out: ^Forms) {
	b: bit_set[0 ..= 7] //! a bit_set of a simulation is of an enum
	b += {3}
	out.n = i32(card(b))
}

casts_by_itself :: proc(out: ^Forms) {
	f: f32 = 2.5
	out.n = auto_cast f //! a simulation has no auto_cast
}

counts_without_sign :: proc(out: ^Forms) {
	for i in u64(0) ..< 3 do out.n += i32(i) //! a simulation counts no loop in u64
}

keeps_between :: proc(out: ^Forms) {
	@(static) kept: i32 //! a simulation keeps nothing between two calls
	kept += 1
	out.n = kept
}

makes_new :: proc(out: ^Forms) {
	x := new(i32) //! a simulation can't allocate by hand
	out.n = x^
}

complex_number :: proc(out: ^Forms) {
	c: complex64 = 1 //! a simulation has no type complex64
	out.n = 1 if c == 0 else 2
}

holds_any :: proc(out: ^Forms) {
	x: any = out.n //! a simulation has no type any
	out.n = 1 if x == nil else 2
}

wide_and_narrow :: proc(out: ^Forms) {
	wide: i128 = 3 //! a simulation has no type i128
	narrow: f16 = 3 //! a simulation has no type f16
	out.n = i32(wide) + i32(narrow)
}

raw_ones :: proc(out: ^Forms) {
	p: rawptr //! a simulation has no type rawptr
	s: cstring = "a" //! a simulation has no type cstring
	out.n = i32(p == nil) + i32(len(s))
}

laid_out :: proc(out: ^Forms) {
	parts: #soa[4]Forms //! a simulation has no #soa or #simd arrays
	bits: bit_field u8 {
		//! a simulation has no type bit_field
		a: u8 | 4,
	}
	fixed: [dynamic; 4]i32 //! a simulation has no type [dynamic; 4]i32
	shared: struct #raw_union {
		//! a struct of a simulation can't be #raw_union or #packed
		a: i32,
		b: f32,
	}
	bits.a = 1
	append(&fixed, 1)
	out.n = parts[0].n + i32(bits.a) + fixed[0] + shared.a
}

@(system, stage = 3) //! a stage is a value of an enum
at_a_number :: proc(out: ^Forms) {out.n += 1}
@(command, channel = 2) //! a channel is a value of an enum
by_a_number :: proc(_: sim.Sender, out: ^Forms) {out.n += 1}

@(system)
uses_forms :: proc(out: ^Forms) {
	too_long(out)
	not_square(out)
	many_pointer(out)
	set_of_numbers(out)
	casts_by_itself(out)
	counts_without_sign(out)
	keeps_between(out)
	makes_new(out)
	complex_number(out)
	holds_any(out)
	wide_and_narrow(out)
	raw_ones(out)
	laid_out(out)
}
