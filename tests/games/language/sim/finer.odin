#+feature dynamic-literals
package language

import "cheetah:sim"

// Where a match could easily give something close to what Odin does, but not the same

finer :: proc(out: ^Out) {
	clones(out)
	choices_of_calls(out)
	rounded_late(out, 16777217.0)
	rounded_late(out, 1.0000000596046448)
	rounded_late(out, 0.1)
	rounded_late(out, -1.1)
	rounded_late_f64(out, 1.0 / 49)
	rounded_late_f64(out, 1.0000000000000001)
	rounded_late_f64(out, 0.1)
	typed_around(out, true, 3, 1.5, 7)
	typed_around(out, false, -3, 0.1, 9)
	whole_powers(out, 0.1, 3)
	whole_powers(out, 1.1, 1e8)
	whole_powers(out, 1.0000000000000001, 16777217)
	whole_powers(out, 1.0000000000000001, 1.00000000000000002)
	sums_of_four(out)
	signs_of_zero(out)
	clones_in_place(out)
	choices_picked(out, 1)
	choices_picked(out, 0)
	alone_in_calls(out, true)
	alone_in_calls(out, false)
	letters(out, 1)
	letters(out, 0)
	unary_plus(out, 16777217)
	unary_plus(out, 1.1)
}

// ----------------------------------------------------------------------------------------------------------- sim.clone

Keeps :: struct {
	list:  [dynamic]int,
	names: map[int]int,
}

first_after :: proc(list: [dynamic]int, from: ^Keeps) -> int {
	from.list[0] = 50
	return list[0]
}

cloned_of :: proc(k: ^Keeps) -> [dynamic]int {return sim.clone(k.list)}
sum_after :: proc(from: ^Keeps, lists: ..[dynamic]int) -> (s: int) {
	from.list[0] = 60
	for l in lists do s += l[0]
	return
}

clones :: proc(out: ^Out) {
	k: Keeps
	append(&k.list, 1, 2)
	k.names[3] = 4
	array := [2][dynamic]int{sim.clone(k.list), sim.clone(k.list)}
	lists := [dynamic][dynamic]int{sim.clone(k.list)}
	by_name := map[int][dynamic]int {
		0 = sim.clone(k.list),
	}
	maps := [1]map[int]int{sim.clone(k.names)}
	kept := [1]Keeps{{list = sim.clone(k.list)}}
	either := sim.clone(k.list) if len(k.list) > 1 else {}
	maybe: Maybe([dynamic]int) = sim.clone(k.list)
	a, b := sim.clone(k.list), sim.clone(k.names)
	set: map[int][dynamic]int
	set[7] = sim.clone(k.list)
	k.list[0] = 7
	k.names[3] = 8
	append(&k.list, 9)
	say(out, "array", array[0][0] + array[1][0] * 10 + len(array[1]) * 100)
	say(out, "lists", lists[0][0])
	say(out, "by name", by_name[0][0])
	say(out, "maps", maps[0][3])
	say(out, "kept", kept[0].list[0])
	say(out, "either", either[0])
	say(out, "maybe", maybe.?[0])
	say(out, "a", a[0])
	say(out, "b", b[3])
	say(out, "set", set[7][0])
	array[0][0] = 20
	say(out, "only one", array[1][0] * 100 + k.list[0])
	say(out, "handed over", first_after(sim.clone(k.list), &k))
	say(out, "there", k.list[0])
	c := cloned_of(&k)
	k.list[0] = 51
	say(out, "given back", c[0])
	say(out, "several", sum_after(&k, sim.clone(k.list), sim.clone(k.list)))
	say(out, "at once", sim.clone(k.list)[0])
}

// --------------------------------------------------------------------------------------------- which one of a group

A_Whole :: distinct int
A_Real :: distinct f64
A_Flag :: distinct bool
A_Words :: distinct string
A_Side :: enum {
	Left,
	Right,
}

A_Sides :: bit_set[A_Side]

whole_whole :: proc(x: A_Whole) -> int {return 1}
whole_any :: proc(x: $T) -> int {return 2}
pick_whole :: proc {
	whole_whole,
	whole_any,
}

real_real :: proc(x: A_Real) -> int {return 1}
pick_real :: proc {
	real_real,
	whole_any,
}

flag_flag :: proc(x: A_Flag) -> int {return 1}
pick_flag :: proc {
	flag_flag,
	whole_any,
}

words_words :: proc(x: A_Words) -> int {return 1}
pick_words :: proc {
	words_words,
	whole_any,
}

side_known :: proc($x: A_Side) -> int {return 10 + int(x)}
side_given :: proc(x: A_Side) -> int {return 20 + int(x)}
pick_side :: proc {
	side_known,
	side_given,
}

none_sides :: proc(x: A_Sides) -> int {return 1 + card(x)}
none_maybe :: proc(x: Maybe(int), y := 0) -> int {return 2}
pick_none_of :: proc {
	none_sides,
	none_maybe,
}

many_any :: proc(x: ..$T) -> int {return 1}
many_i32 :: proc(x: ..i32) -> int {return 2}
pick_many :: proc {
	many_any,
	many_i32,
}

few_any :: proc(a: int, x: ..$T) -> int {return 1}
few_i64 :: proc(a: i32, x: ..i64) -> int {return 2}
pick_few :: proc {
	few_any,
	few_i64,
}

letter_i32 :: proc(x: i32) -> int {return 1}
letter_rune :: proc(x: rune) -> int {return 2}
pick_letter :: proc {
	letter_i32,
	letter_rune,
}

which_int :: proc(x: int) -> int {return 1}
which_i64 :: proc(x: i64) -> int {return 2}
which_f32 :: proc(x: f32) -> int {return 3}
which_f64 :: proc(x: f64) -> int {return 4}
which :: proc {
	which_int,
	which_i64,
	which_f32,
	which_f64,
}

// An argument with a type says what the bare numbers before it are
later_says :: proc(x: ..$T) -> int {return which(x[0]) * 10 + int(x[0])}
both_say :: proc(a, b: $T) -> int {return which(a) * 10 + int(a) + int(b)}
rest_says :: proc(a: $T, x: ..T) -> int {return which(a) * 10 + int(a) + len(x)}
array_says :: proc(a: $T, b: [2]T) -> int {return which(a) * 10 + int(a + b[1])}
later_f32 :: proc(x: ..f32) -> int {return 2}
later_after :: proc(a: i32, x: ..$T) -> int {return 3}
pick_later :: proc {
	many_any,
	later_f32,
	later_after,
}

given_text :: proc(a: i32, x: ..string) -> int {return 1}
given_any :: proc(a: int, x: ..$T) -> int {return 2} 	// Nothing says what T is when there's nothing for it
pick_given :: proc {
	given_text,
	given_any,
}

choices_of_calls :: proc(out: ^Out) {of_calls(out, 1)}
// Generic, so that the compiler has to choose by itself
of_calls :: proc(out: ^Out, $N: int) {
	say(out, "whole", pick_whole(1))
	say(out, "real", pick_real(1.5))
	say(out, "real of 1", pick_real(1))
	say(out, "flag", pick_flag(true))
	say(out, "words", pick_words("a"))
	say(out, "side", pick_side(.Right))
	say(out, "side", pick_side(A_Side.Right))
	v := A_Side.Right
	say(out, "side", pick_side(v))
	say(out, "none", pick_none_of(nil))
	say(out, "many", pick_many(1))
	say(out, "many", pick_many(1, 2))
	say(out, "few", pick_few(1, 2))
	say(out, "letter", pick_letter('s'))
	f: f32 = 1.5
	l: i64 = 3
	i: i32 = 4
	say(out, "later says", later_says(1, f))
	say(out, "later says", later_says(1, 1, l))
	say(out, "later says", later_says(2.5, 1))
	say(out, "both say", both_say(1, f))
	say(out, "both say", both_say(b = l, a = 1))
	say(out, "rest says", rest_says(1, f))
	say(out, "array says", array_says(1, [2]f32{1, 2}))
	say(out, "pick later", pick_later(1, f))
	say(out, "pick later", pick_later(1, l))
	say(out, "pick later", pick_later(2.5, f))
	say(out, "pick given", pick_given(1))
	say(out, "pick given", pick_given(i))
	say(out, "pick given", pick_given(1, 2))
	none: A_Sides = nil
	say(out, "nil set", card(none))
}

// ------------------------------------------------------------------------------------------ when a constant is rounded

rounded_late :: proc(out: ^Out, $F: f32) {
	say(out, "if", (F if true else 0.0) - F)
	say(out, "if*", (F if true else F) * F)
	say(out, "of it", (f32(F) if true else 0.0) - F)
	say(out, "abs", abs(F))
	say(out, "abs>1", abs(F) > 1)
	say(out, "abs-F", abs(F) - F)
	say(out, "min", min(F, f32(F)) - F)
	say(out, "max", max(F, f32(F)) * F)
	say(out, "clamp", clamp(F, -1, 1) - F)
	n := (1 if true else 2) * 0.5
	say(out, "whole", n)
	say(out, "ends", clamp(F, 5, 3))
	say(out, "ends", clamp(F * 0 + 4, 5, 3))
	say(out, "ends", clamp(f32(4), 5, 3))
	say(out, "ends", clamp(4, 5, 3))
	say(out, "ends", clamp(9, 5, 3))
	x, high := F, f32(3)
	say(out, "ends", clamp(x, 5, high))
}

rounded_late_f64 :: proc(out: ^Out, $F: f64) {
	say(out, "if", (F if true else 0.0) - F)
	say(out, "abs", abs(F) - F)
	say(out, "min", min(F, f64(F)) - F == 0)
	say(out, "max", max(F, 0.1) - F == 0)
	say(out, "min*", min(F, 1) * F)
	say(out, "min*", min(1, F) * F)
	say(out, "max*", max(F, 1) * F)
	say(out, "max*", max(1, F, 0) * F)
	say(out, "clamp*", clamp(F, 1, 2) * F)
	say(out, "clamp*", clamp(1, 0.5, F) * F)
	say(out, "clamp", clamp(F, -1, 1) - F == 0)
	say(out, "clamp", clamp(F, 0.5, 1) * F)
}

// A choice between bare numbers takes its type from what's around it
typed_around :: proc(out: ^Out, b: bool, i: i32, f: f32, u: u64) {
	{
		v := (1 if b else 2) * 0.5
		say(out, "1", v)
	}
	{
		v := (1 if b else 2) + f
		say(out, "2", v)
	}
	{
		v := 1 if b else 2.5
		say(out, "3", v)
	}
	{
		v := (1.5 if b else 2) * f
		say(out, "4", v)
	}
	{
		v := f * (1 if b else 2)
		say(out, "5", v)
	}
	{
		v := (1 if b else 2) / 2
		say(out, "6", v)
	}
	{
		v := (1 if b else 2) / 2.0
		say(out, "7", v)
	}
	{
		v := (1 if b else 2) << 3
		say(out, "8", v)
	}
	{
		v := (1 if b else i) * 2
		say(out, "9", v)
	}
	{
		v := -(1 if b else 2) * 0.5
		say(out, "10", v)
	}
	{
		v := (1 if b else 2) == 1.5
		say(out, "11", v)
	}
	{
		v := (1 if b else 2) * (0.5 if b else 1)
		say(out, "12", v)
	}
	{
		v := (1 if b else 2) + u
		say(out, "13", v)
	}
	{
		v := u + (1 if b else 2)
		say(out, "14", v)
	}
	{
		v := f + ((1 if b else 2) / 2)
		say(out, "15", v)
	}
	{
		v := ((1 if b else 2) / 2) + f
		say(out, "16", v)
	}
	{
		v := max(1 if b else 2, 0.5)
		say(out, "17", v)
	}
	{
		v := abs(-1 if b else 2)
		say(out, "18", v)
	}
	{
		v := (1 if b else 2) * (3 if b else 4) / 2
		say(out, "19", v)
	}
	{
		v := f32(1 if b else 2) / 2
		say(out, "20", v)
	}
	{
		v := (255 if b else 2) + u8(1)
		say(out, "21", v)
	}
	{
		v := (f if b else 2) * 0.5
		say(out, "22", v)
	}
	{
		v := (1 if b else 2) + (0.5)
		say(out, "23", v)
	}
	x: f32 = (1 if b else 2) / 2
	{
		v := x
		say(out, "24", v)
	}
	y: f64 = 1 if b else 0.1
	{
		v := y
		say(out, "25", v)
	}
	z := (1 if b else 2) / 2
	{
		v := z
		say(out, "26", v)
	}
	{
		v := int((1 if b else 4) / 2.0)
		say(out, "27", v)
	}
	{
		v := max(1 if b else 2, f)
		say(out, "28", v)
	}
	{
		v := (1 if b else 2) < 1.5
		say(out, "29", v)
	}
	x += (1 if b else 2) / 4
	{
		v := x
		say(out, "30", v)
	}
	x = (1 if b else 2) / 4 + f
	{
		v := x
		say(out, "31", v)
	}
	{
		v := as_it_is((1 if b else 2) / 4)
		say(out, "32", v)
	}
	{
		v := (0.1 if b else 0.2) * f - 0.3
		say(out, "33", v)
	}
	{
		v := 1 if b else (2 if i > 0 else 0.25)
		say(out, "34", v)
	}
	{
		v := f64((1 if b else 2) / 4)
		say(out, "35", v)
	}
	{
		v := (1 << uint(u)) + (1 if b else 2)
		say(out, "36", v)
	}
}

// 1e3 is a whole number, and one that's written so is an f64 at once where a constant of that type goes
whole_powers :: proc(out: ^Out, $F, $G: f64) {
	x: f32 = 1e3 / 7
	y := 1e3
	z := 1e+2 / 7
	w: [1e1]int
	v := 10e-1
	u := 1.0e300 * 1e-299
	C :: 1e2 / 3
	t := 1E1 << 2
	s := 1.e1 / 4
	say(out, "x", x)
	say(out, "y", y / 7)
	say(out, "z", z)
	say(out, "w", len(w))
	say(out, "v", v / 4)
	say(out, "u", u)
	say(out, "C", C)
	say(out, "t", t)
	say(out, "s", s)
	say(out, "F*G", F * G)
	say(out, "F/G", F / G)
	say(out, "F-G", F - G)
	say(out, "F*G*G", F * G * G)
	say(out, "min", min(F, G) * F)
	say(out, "max", max(F, G) * F)
	say(out, "min", min(G, F) * F)
	say(out, "max", max(G, F) * F)
	say(out, "clamp", clamp(F, G, 5) * F)
	for i in 0 ..< 1e0 do say(out, "i", i)
	switch y {
	case 1e3 ..= 1e4:
		say(out, "in", y)
	case:
		say(out, "out", y)
	}
}

// ------------------------------------------------------------------------------------------------------------ matrices

sums_of_four :: proc(out: ^Out) {
	m := matrix[4, 4]f32{
		1e8, 1, -1e8, 1,
		1, 1, 1, 1,
		-1e8, 1, 0, 0,
		1, 1, 0, 0,
	}
	w := matrix[4, 4]f64{
		1e20, 1, -1e20, 1,
		1, 1, 1, 1,
		-1e20, 1, 0, 0,
		1, 1, 0, 0,
	}
	t := matrix[3, 3]f32{
		1e8, 1, -1e8,
		1, 1, 1,
		-1e8, 1, 0,
	}
	v, u, s := [4]f32{1, 1, 1, 1}, [4]f64{1, 1, 1, 1}, [3]f32{1, 1, 1}
	a, b, c, d, e, f, g := v * m, m * v, m * m, u * w, w * u, s * t, t * s
	for i in 0 ..< 4 {
		say(out, "v*m", a[i])
		say(out, "m*v", b[i])
		say(out, "u*w", d[i])
		say(out, "w*u", e[i])
		for k in 0 ..< 4 do say(out, "m*m", c[i, k])
	}
	for i in 0 ..< 3 {
		say(out, "s*t", f[i])
		say(out, "t*s", g[i])
	}
}

signs_of_zero :: proc(out: ^Out) {
	x, y := f32(-0.0), f64(-0.0)
	d, e := matrix[2, 2]f64{
			y, y,
			y, y,
		}, matrix[4, 4]f32{
			x, x, x, x,
			x, x, x, x,
			x, x, x, x,
			x, x, x, x,
		}
	n: f32 = 1
	say(out, "d", (d * [2]f64{1, 1}).x)
	say(out, "d", ([2]f64{1, 1} * d).x)
	say(out, "d", (d * (-d))[0, 0])
	say(out, "e", (e * [4]f32{1, 1, 1, 1}).x)
	say(out, "e", ([4]f32{1, 1, 1, 1} * e).x)
	say(out, "e", (e * (-e))[0, 0])
	say(out, "d*1", (d * 1)[0, 1])
	say(out, "2*e", (2 * e)[0, 1])
	say(out, "n*e", (n * e)[0, 1])
	huge := matrix[2, 2]f32{
		1e38, 2,
		3, x,
	}
	huge[0, 0] *= 1e10
	h, i, j, k := huge * 2, 2 * huge, huge * 3, (n * 10) * huge
	for r in 0 ..< 2 {
		for c in 0 ..< 2 {
			say(out, "h", h[r, c] == h[r, c])
			if h[r, c] == h[r, c] do say(out, "h", h[r, c])
			say(out, "i", i[r, c] == i[r, c])
			if j[r, c] == j[r, c] do say(out, "j", j[r, c])
			say(out, "k", k[r, c])
			say(out, "h + 1", (huge + 1)[r, c])
		}
	}
	a, b, c := matrix[2, 2]f32{
			x, x,
			x, x,
		}, matrix[3, 3]f32{
			x, x, x,
			x, x, x,
			x, x, x,
		}, matrix[4, 4]f64{
			y, y, y, y,
			y, y, y, y,
			y, y, y, y,
			y, y, y, y,
		}
	two, three, four := [2]f32{1, 1}, [3]f32{1, 1, 1}, [4]f64{1, 1, 1, 1}
	say(out, "2", (a * two).x)
	say(out, "2", (two * a).y)
	say(out, "2", (a * (-a))[0, 1])
	say(out, "3", (b * three).z)
	say(out, "3", (three * b).x)
	say(out, "4", (c * four).x)
	say(out, "4", (four * c).w)
	say(out, "4", (c * (-c))[3, 2])
	say(out, "itself", a[0, 0])
	say(out, "scaled", (a * 1)[0, 0])
	say(out, "scaled", (1 * a)[0, 0])
	say(out, "scaled", (n * a)[0, 0])
}

// ------------------------------------------------------------------------------------------------ after another review

clones_in_place :: proc(out: ^Out) {
	list := [dynamic]int{1}
	names := map[int]int {
		0 = 2,
	}
	v: [2][dynamic]int
	w: [1]map[int]int
	n: [1][1][dynamic]int
	v[0] = sim.clone(list)
	w[0] = sim.clone(names)
	n[0][0] = sim.clone(list)
	v[1], v[0] = sim.clone(list), sim.clone(v[0])
	list[0] = 7
	names[0] = 8
	say(out, "v", v[0][0])
	say(out, "v", v[1][0])
	say(out, "w", w[0][0])
	say(out, "n", n[0][0][0])
	list = sim.clone(list)
	list[0] += 1
	say(out, "itself", list[0])
	list[0], _ = 11, set_eight(&names)
	say(out, "one of two", list[0] + names[0])
	one, two := both(sim.clone(list))
	say(out, "both", one[0] * 10 + two)
}

set_eight :: proc(m: ^map[int]int) -> int {
	m[0] = 8
	return 8
}

both :: proc(from: [dynamic]int) -> ([dynamic]int, int) {
	a := sim.clone(from)
	a[0] += 1
	return a, a[0]
}

Hand :: enum {
	Left,
	Right,
}

Foot :: enum {
	Left,
	Toe,
}

Whole_Or :: union {
	int,
	f64,
}

c_i32 :: proc(x: i32) -> int {return 1}
c_any :: proc(x: $T) -> int {return 2}
c_f32 :: proc(x: f32) -> int {return 3}
c_maybe :: proc(x: Maybe(int), y := 0) -> int {return 4}
c_union :: proc(x: Whole_Or) -> int {return 5}
c_big :: proc(v: int, x: i32) -> int {return 6}
c_small :: proc(v: i32, x: int) -> int {return 7}
c_flag :: proc(x: Maybe(bool)) -> int {return 8}
c_word :: proc(x: A_Words) -> int {return 9}
c1 :: proc {
	c_i32,
	c_any,
}

c2 :: proc {
	c_f32,
	c_any,
}

c3 :: proc {
	c_maybe,
	c_any,
}

c4 :: proc {
	c_union,
	c_i32,
}

c5 :: proc {
	c_big,
	c_small,
}

c6 :: proc {
	c_flag,
	c_any,
}

c7 :: proc {
	c_word,
	c_any,
}

h_known :: proc($x: Hand) -> int {return 10}
h_foot :: proc(x: Foot) -> int {return 11}
h1 :: proc {
	h_known,
	h_foot,
}

h_second :: proc(v: int, $x: Hand) -> int {return 12}
h_first :: proc($v: int, x: Foot) -> int {return 13}
h2 :: proc {
	h_second,
	h_first,
}

h_two :: proc(x: Hand, y: int) -> int {return 14}
h3 :: proc {
	h_known,
	h_two,
}

choices_picked :: proc(out: ^Out, $K: int) {
	b := K > 0
	n := uint(3)
	say(out, "c1", c1(1 if b else 2))
	say(out, "c1", c1(1 << n))
	say(out, "c1", c1(1))
	say(out, "c1", c1('a' if b else 'b'))
	say(out, "c1", c1(1.0 if b else 2))
	say(out, "c1", c1(min(1 if b else 2, 3)))
	say(out, "c2", c2(1.0 if b else 2))
	say(out, "c2", c2(1 if b else 2))
	say(out, "c3", c3(1 if b else 2))
	say(out, "c3", c3(1))
	say(out, "c4", c4(1 if b else 2))
	say(out, "c5", c5(1, 1 if b else 2))
	say(out, "c6", c6(true if b else false))
	say(out, "c6", c6(n == 3))
	say(out, "c6", c6(true))
	say(out, "c7", c7("a" if b else "b"))
	say(out, "c7", c7("a"))
	say(out, "h1", h1(.Left))
	say(out, "h2", h2(1, .Left))
	say(out, "h3", h3(.Left))
}

// What's bare in them is worked with as if it were alone
alone_in_calls :: proc(out: ^Out, b: bool) {
	f, g := f32(1), u8(3)
	a: f32 = abs((1 if b else 3) / 2)
	c: f32 = max((1 if b else 3) / 2, 0)
	d: f32 = clamp((1 if b else 3) / 2, 0, 1)
	e: f32 = min((1 if b else 3) / 2, 1)
	h: u8 = abs((300 if b else 1) / 2)
	i: u8 = abs(300 if b else 1)
	j: f64 = max((1 if b else 3) / 2, 0.5)
	k: f32 = abs((0.03 if b else 0.3) * 3)
	say(out, "abs", a)
	say(out, "max", c)
	say(out, "clamp", d)
	say(out, "min", e)
	say(out, "u8", h)
	say(out, "u8", i)
	say(out, "f64", j)
	say(out, "f32", k)
	say(out, "cast", f32(abs((1 if b else 3) / 2)))
	say(out, "with", abs((1 if b else 3) / 2) + f)
	say(out, "with", abs((1 if b else 3) / 2) * g)
	say(out, "with", min((1 if b else 3), 2) + f)
	alone := abs((1 if b else 3) / 2)
	say(out, "alone", alone)
	say(out, "arm", (min(1, 2) if b else 3) + f)
	say(out, "arm", (max(1, 2) if b else 3) + g)
	say(out, "arm", (abs(-1) if b else 3) + f)
	say(out, "arm", (len([3]int) if b else 4) + f)
	say(out, "arm", (clamp(5, 1, 3) if b else 3) + f)
	v: [3]int
	by_side: [Hand]int
	NAME :: "abc"
	half := len(v) / 2.0
	third := len(Hand) * f
	byte_: u8 = len(v)
	say(out, "len", len(v) + f)
	say(out, "len", half)
	say(out, "len", third)
	say(out, "len", byte_)
	say(out, "len", len(NAME) + g)
	say(out, "len", len(NAME) / 2 + f)
	say(out, "len", len(by_side) / f)
}

sort_of :: proc(x: $T) -> int {
	when T == rune {
		return 1
	} else when T == f64 {
		return 2
	} else {
		return 3
	}
}

letters :: proc(out: ^Out, $K: int) {
	b := K > 0
	x := ('a' if b else 'b') + 0.0
	y := ('a' if b else 'b') / 2.0
	z := 'a' + 1.0
	w: f32 = 'a' + 0.5
	u: f32 = 'a' / 2.0
	v: f32 = 'a' / 2
	t := 97.0 if b else 'b'
	say(out, "letter", sort_of(x))
	say(out, "letter", int(x))
	say(out, "letter", sort_of(y))
	say(out, "letter", int(y))
	say(out, "letter", sort_of(z))
	say(out, "letter", int(z))
	say(out, "letter", w)
	say(out, "letter", u)
	say(out, "letter", v)
	say(out, "letter", sort_of(t))
}

unary_plus :: proc(out: ^Out, $F: f32) {
	say(out, "plus", +F == F)
	say(out, "plus", +F - F)
	G :: +F
	say(out, "plus", G)
	say(out, "minus", -F + F)
	say(out, "minus", (-matrix[2, 2]f32{
				0, 1,
				2, 3,
			})[0, 0])
}
