#+feature dynamic-literals
package language

import "cheetah:sim"

// Which procedure, which type and which bits: what a third look at the translator found, and what's beside it

With_Default :: proc(x: i32, y: i32 = 1) -> int {return 1}
Without_Default :: proc(x: i32) -> int {return 2}
by_defaults :: proc {
	With_Default,
	Without_Default,
}

of_many :: proc(x: ..i32) -> int {return 1}
by_count :: proc {
	of_many,
	Without_Default,
}

to_float :: proc(x: i32, y: f32) -> int {return 1}
to_integer :: proc(x: i32, y: i32) -> int {return 2}
by_literal :: proc {
	to_float,
	to_integer,
}

an_array :: proc(x: [2]i32) -> int {return 1}
a_list :: proc(x: [dynamic]i32) -> int {return 3}
a_slice :: proc(x: []i32) -> int {return 2}
by_list :: proc {
	an_array,
	a_list,
	a_slice,
}

any_kind :: proc(x: $T) -> int {return 1}
just_i32 :: proc(x: i32) -> int {return 2}
any_slice :: proc(x: $T/[]$E) -> int {return 3}
by_kind :: proc {
	any_kind,
	just_i32,
	any_slice,
}

choose_all :: proc(out: ^Out, x: $T) {
	a := [2]T{x, x}
	d := [dynamic]T{x}
	say(out, "defaults", by_defaults(x))
	say(out, "count", by_count(x))
	say(out, "literal", by_literal(x, 1))
	say(out, "literal 2", by_literal(x, 1.5))
	say(out, "slice of an array", by_list(a[:]))
	say(out, "slice of a list", by_list(d[:]))
	say(out, "an array", by_list(a))
	say(out, "a list", by_list(d))
	say(out, "any kind", by_kind(f32(x)))
	say(out, "this kind", by_kind(x))
	say(out, "a kind of slice", by_kind(d[:]))
	say(out, "a text", by_kind("a"))
}

shown_to_defer :: proc(n: ^int) -> (r: int) {
	r = 4
	defer n^ = r
	return 7
}

two_shown :: proc(n: ^int) -> (x, y: int) {
	x = 1
	y = 2
	defer n^ = x * 10 + y
	return y, x
}

pair_of :: proc(n: ^int) -> [2]int {
	n^ += 1
	return {n^, 2}
}

five_of :: proc(n: ^int) -> [5]int {
	n^ += 1
	return {n^, 2, 3, 4, 5}
}

maybe_pair :: proc() -> ([2]int, bool) #optional_ok {return {3, 4}, true}
replaces :: proc(a: ^[dynamic]int) -> int {
	a^ = {7}
	return 0
}

small_one :: proc() -> int {
	D :: distinct i8
	n := D(127)
	n += 1
	return int(n)
}

large_one :: proc() -> int {
	D :: distinct i16
	n := D(127)
	n += 1
	return int(n)
}

one_more_of :: proc(n: $T) -> int {return int(n + 1)}
small_one_through :: proc() -> int {
	D :: distinct i8
	return one_more_of(D(127))
}

large_one_through :: proc() -> int {
	D :: distinct i16
	return one_more_of(D(127))
}

in_a_generic :: proc(x: $T) -> int {
	Mine :: struct {
		v: T,
	}
	m := Mine{x}
	m.v += 100
	return int(m.v)
}

Small_Enum :: enum u8 {
	A,
	B,
}

Signed_Enum :: enum i8 {
	A = -1,
	B = 7,
}

Plain_Enum :: enum {
	A,
	B,
}

Small_Set :: bit_set[Small_Enum;u8]
@(private = "file")
Wide_Set :: bit_set[Plain_Enum;u64]
Gaps :: enum {
	A = 0,
	B = 2,
}

Gap_Set :: bit_set[Gaps;u8]
Late :: enum {
	A = 3,
	B = 5,
}

Late_Set :: bit_set[Late]
Later_Set :: bit_set[Late;u8]
Eighth :: enum {
	A = 0,
	B = 7,
}

Signed_Set :: bit_set[Eighth;i8]
Order :: enum {
	A = 2,
	B = 1,
}

A_Struct :: struct {
	x: int,
	y: f32,
}

B_Struct :: struct {
	x: int,
	y: f32,
}

C_Struct :: distinct A_Struct
Deepest :: struct {
	x: int,
}

Deeper :: struct {
	using c: Deepest,
}

Deep :: struct {
	y:       int,
	using b: Deeper,
}

read_deepest :: proc(c: Deepest) -> int {return c.x}
add_deepest :: proc(c: ^Deepest) {c.x += 1}

writes_first :: proc(x: []int) {x[0] += 9}
only_reads :: proc(x: []int) {_ = x[0]}
hands_on :: proc(x: []int, f: proc(x: []int)) {f(x)}
top_of_two :: proc(x: []int, f: proc(x: []int)) {hands_on(x, f)}
by_name :: proc(x: []int, f: proc(x: []int)) {f(x = x)}
sliced_again :: proc(x: []int, f: proc(x: []int)) {f(x[:])}
its_own :: proc(f: proc(x: []int)) -> int {
	a := [5]int{1, 2, 3, 4, 5}
	f(a[:])
	return a[0]
}

fro :: proc(x: []int, n: int) {
	if n > 0 {
		to_and(x, n - 1)
	} else {
		x[0] += 9
	}
}

to_and :: proc(x: []int, n: int) {
	if n > 0 do fro(x, n - 1)
}

a_local_one :: proc() -> int {
	inner :: proc(x: []int) {
		x[0] = 5
	}
	a := [5]int{1, 2, 3, 4, 5}
	inner(a[:])
	return a[0]
}

applied :: proc(x: $T, f: proc(a: T) -> T) -> T {return f(x)}
sees_type :: proc(a: $T) -> int {
	inner :: proc(b: T) -> T {return b + 1}
	return int(inner(a))
}

literal_sees_type :: proc(a: $T) -> int {return int(applied(a, proc(b: T) -> T {return b + 1}))}
@(private = "file")
called :: proc(f: proc() -> int) -> int {return f()}
sees_table :: proc(a: $T) -> int {
	K :: [2]int{1, 2}
	return called(proc() -> int {
			return K[1]
		}) + (10 if T == i16 else 20) * K[0]
}

choices :: proc(out: ^Out) {
	choose_all(out, i32(4))
	n := 0
	v := shown_to_defer(&n)
	say(out, "defer sees", n)
	say(out, "returned", v)
	x, y := two_shown(&n)
	say(out, "defer sees both", n)
	say(out, "first", x)
	say(out, "second", y)

	n = 0
	pair := -pair_of(&n)
	say(out, "minus a pair", n * 100 + pair[0] * 10 + pair[1])
	five := -five_of(&n)
	say(out, "minus five", n * 100 + five[0] * 10 + five[4])
	say(out, "one of a pair", maybe_pair()[1])
	a := [dynamic]int{1}
	choice := false
	p := &a[0]
	say(out, "one side", replaces(&a) if choice else p^)
	m := map[int]int{}
	k := 1
	m[0] = m[0]
	m[k] = m[k]
	say(out, "put by itself", len(m))
	say(out, "is there", 0 in m && k in m)
	s := 0
	for e, i in a[:] {
		s += e
		if i == 0 do a[0] = 5
	}
	say(out, "slice looped over", s * 10 + a[0])
	for &e in a[:] do e += 1
	say(out, "changed in a slice", a[0])

	say(out, "small", small_one())
	say(out, "large", large_one())
	say(out, "small through", small_one_through())
	say(out, "large through", large_one_through())
	say(out, "in a generic", in_a_generic(i8(100)))
	say(out, "in a generic 2", in_a_generic(i32(100)))

	n = 256
	small := Small_Enum(n)
	say(out, "small enum", int(small))
	say(out, "is A", small == .A)
	say(out, "by name", sim.format("%v", small))
	n = 257
	say(out, "small enum 2", sim.format("%v", Small_Enum(n)))
	f := f32(1)
	say(out, "of a float", sim.format("%v", Plain_Enum(f)))
	n = 255
	say(out, "signed enum", sim.format("%v", Signed_Enum(n)))
	say(out, "signed as u8", u8(Signed_Enum(n)))
	r := u8(200)
	say(out, "signed of a u8", int(Signed_Enum(r)))
	say(out, "from another", sim.format("%v", Small_Enum(Order.B)))

	bits := i8(-1)
	signed := transmute(Signed_Set)bits
	say(out, "signed set", card(signed))
	say(out, "back", transmute(i8)signed)
	n = 8
	none := Small_Enum(n)
	set := Small_Set{none}
	say(out, "no such bit", none in set)
	say(out, "none of them", card(set))
	say(out, "empty", transmute(u8)set)
	n = 64
	beyond := Plain_Enum(n)
	wide := Wide_Set{.A}
	say(out, "beyond", beyond in wide)
	wide += {beyond}
	say(out, "beyond set", transmute(u64)wide)
	b2 := u8(2)
	gaps := transmute(Gap_Set)b2
	say(out, "the others", transmute(u8)~gaps)
	say(out, "has", card(gaps))
	u := u64(0x8000000000000001)
	odd := transmute(Wide_Set)u
	say(out, "the others 2", transmute(u64)~odd)
	say(out, "has 2", card(odd))
	GAPS :: ~Gap_Set{.A}
	say(out, "the others 3", transmute(u8)GAPS)
	late, later := Late_Set{.B}, Later_Set{.B}
	say(out, "from the first", transmute(u8)late)
	say(out, "from 0", transmute(u8)later)
	b2 = 0xff
	say(out, "all of them", card(transmute(Late_Set)b2))
	say(out, "B is in", .B in transmute(Late_Set)b2)
	n = 9
	ninth := Late(n)
	say(out, "the ninth", card(Late_Set{ninth}) * 10 + card(Later_Set{ninth}))
	n = 1
	first := Late(n)
	say(out, "before it", card(Late_Set{first}) * 10 + card(Later_Set{first}))

	say(out, "lesser text", min("z", "a", "b"))
	say(out, "greater text", max("z", "a"))
	say(out, "lesser enum", int(min(Order.A, Order.B)))
	o := Order.A
	say(out, "lesser enum 2", int(min(o, .B)))
	say(out, "greater enum", int(max(o, Order.B)))
	st := A_Struct{2, 1.5}
	say(out, "as another", B_Struct(st).x)
	cs := C_Struct(st)
	say(out, "as its own", cs.y)
	st = A_Struct(cs)
	say(out, "and back", st.x)
	deep := Deep{1, {{4}}}
	say(out, "the deepest", read_deepest(deep))
	add_deepest(&deep)
	say(out, "changed there", deep.x)
	{
		one :: proc(x: i32) -> int {
			return 1
		}
		two :: proc(x: i16) -> int {
			return 2
		}
		which :: proc {
			one,
			two,
		}
		say(out, "a group here", which(i16(1)) * 10 + which(i32(1)))
	}

	l := [5]int{1, 2, 3, 4, 5}
	top_of_two(l[:], writes_first)
	by_name(l[:], writes_first)
	sliced_again(l[:], writes_first)
	say(out, "through others", l[0])
	hands_on(f = writes_first, x = l[:])
	say(out, "the other way round", l[0])
	top_of_two(l[:], only_reads)
	fro(l[:], 2)
	to_and(l[:], 1)
	say(out, "to and fro", l[0])
	say(out, "its own", its_own(writes_first))
	say(out, "a local one", a_local_one())
	say(out, "sees the type", sees_type(i16(4)) + sees_type(i8(127)))
	say(out, "literal sees it", literal_sees_type(i16(4)) + literal_sees_type(i8(127)))
	say(out, "sees a table", sees_table(i16(1)) * 10 + sees_table(i32(1)))

	// The 0 that is less than none, and what's no number
	z: f32 = -0.0
	say(out, "minus 0", z)
	z = -0.0 + 0.0
	say(out, "minus 0 and 0", z)
	z = 0.0 * -1.0
	say(out, "0 times -1", z)
	MINUS :: -0.0
	z = -MINUS
	say(out, "minus minus 0", z)
	z = -0.0 * 1.0
	say(out, "times 1", z)
	z = 0.0 - 0.0
	say(out, "0 less 0", z)
	z = 1.0 - 1.0
	say(out, "1 less 1", z)
	say(out, "by its bits", f32(0h80000000))
	say(out, "infinite", f32(0h7f800000))
	z = 0h7f800000 * 2
	say(out, "twice that", z)
	z = -0h7f800000
	say(out, "less than all", z)
	nan := f32(0h7fc00000)
	say(out, "no number", nan != nan)
	d: f64 = 0h7ff0000000000000
	say(out, "infinite 64", d > 1.0e300)
	say(out, "of bits", f32(0h3fc00000))
	say(out, "greater than all", 0h7f800000 > 1.0)
}
