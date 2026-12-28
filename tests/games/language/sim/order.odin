#+feature dynamic-literals
package language

import "cheetah:sim"

// Which thing happens first, and how often. Every expression here changes something while it's worked out.

step_up :: proc(n: ^i32) -> i32 {
	n^ += 1
	return n^
}

step_by_ :: proc(n: ^i32, by: i32) -> i32 {
	n^ += by
	return n^
}

digit :: proc(n: ^i32, d: i32) -> i32 {
	n^ = n^ * 10 + d
	return d
}

real :: proc(n: ^i32, d: i32) -> f32 {
	n^ = n^ * 10 + d
	return f32(d)
}

index_and :: proc(i: ^int, give: i32) -> i32 {
	i^ += 1
	return give
}

next_index :: proc(i: ^int) -> int {
	i^ += 1
	return i^
}

Three :: struct {
	a, b, c: i32,
}

two_of :: proc(n: ^i32) -> [dynamic]i32 {
	n^ += 1
	return {n^, n^}
}

three_of :: proc(n: ^i32) -> [3]i32 {
	n^ += 1
	return {n^, n^ * 10, n^ * 100}
}

wide_of :: proc(n: ^i32) -> [5]i32 {
	n^ += 1
	return {n^, 2, 3, 4, 5}
}

matrix_of :: proc(n: ^i32) -> matrix[2, 2]f32 {
	n^ = n^ * 10 + 2
	return {1, 2, 3, 4}
}

quaternion_of :: proc(n: ^i32) -> quaternion128 {
	n^ = n^ * 10 + 3
	return quaternion(x = f32(n^), y = 2, z = 3, w = 4)
}

pack3 :: proc(a, b, c: i32) -> i32 {return a * 10000 + b * 100 + c}
change_first :: proc(a: ^[5]i32) -> i32 {
	a[0] += 100
	return 1
}

add_both :: proc(a, b: ^i32) {
	a^ += 10
	b^ += 1
}

add_to :: proc(a: ^i32, by: i32) {a^ += by}
change_y :: proc(a: ^[2]i32) -> i32 {
	a.y = 10
	return 3
}

Sign :: enum {
	A,
	B,
	C,
}

Signs :: bit_set[Sign]
flags_of :: proc(n: ^i32) -> Signs {
	n^ += 1
	return {.A}
}

run_it :: proc(out: ^Out, cb: proc(out: ^Out) -> i32) -> i32 {return cb(out)}
loud :: proc(out: ^Out) -> i32 {
	say(out, "loud", i32(1))
	return 1
}

two_sums :: proc(out: ^Out) -> (i32, i32) {
	n: i32
	defer say(out, "deferred", n)
	return digit(&n, 1) + n, digit(&n, 2) + n
}

ping :: proc(out: ^Out, n: i32) -> i32 {return n if n <= 0 else pong(out, n - 1)}
pong :: proc(out: ^Out, n: i32) -> i32 {
	if n == 1 do say(out, "pong", n)
	return ping(out, n - 1)
}

order :: proc(out: ^Out) {
	n: i32
	i: int
	// Arguments, operands, literals
	n = 0
	say(out, "arguments", pack3(n, step_up(&n), n))
	say(out, "arguments 2", pack3(step_up(&n), n, step_up(&n)))
	n = 0
	say(out, "named", pack3(c = digit(&n, 1), a = digit(&n, 2), b = digit(&n, 3)))
	say(out, "named order", n)
	n = 1
	say(out, "sum", n + step_up(&n))
	say(out, "sum 2", step_up(&n) + n)
	say(out, "sum 3", n * 100 + step_up(&n) * 10 + n)
	n = 1
	t := Three {
		c = step_up(&n),
		a = n,
		b = step_up(&n),
	}
	say(out, "struct", pack3(t.a, t.b, t.c))
	n = 1
	t = {n, step_up(&n), n}
	say(out, "struct 2", pack3(t.a, t.b, t.c))
	n = 0
	v := [3]i32 {
		2 = step_up(&n),
		1 = step_up(&n),
		0 = step_up(&n),
	}
	say(out, "array by index", pack3(v[0], v[1], v[2]))
	n = 0
	v = [3]i32 {
		0 = n,
		1 ..= 2  = step_up(&n),
	}
	say(out, "array by range", pack3(v[0], v[1], v[2]))
	n = 0
	v = {n, step_up(&n), n}
	say(out, "vector", pack3(v[0], v[1], v[2]))
	n = 0
	w := [5]i32{n, step_up(&n), n, step_up(&n), n}
	say(out, "array", w[:])
	n = 0
	w = {
		4 = step_up(&n),
		0 ..< 2  = step_up(&n),
		2 = n,
		3 = step_up(&n),
	}
	say(out, "array mixed", w[:])
	n = 0
	list := [dynamic]i32{n, step_up(&n), n, step_up(&n)}
	say(out, "list", list[:])
	n = 0
	q := quaternion(x = f32(n), y = real(&n, 1), z = f32(n), w = real(&n, 2))
	say(out, "quaternion", [3]f32{q.x, q.y, q.z})
	say(out, "quaternion order", n)
	n = 0
	q = quaternion(w = real(&n, 1), x = real(&n, 2), z = real(&n, 3), y = real(&n, 4))
	say(out, "quaternion named", [3]f32{q.x, q.y, q.z})
	say(out, "quaternion named order", n)
	n = 0
	q = -quaternion_of(&n)
	say(out, "quaternion minus", n)
	say(out, "quaternion minus x", q.x)
	n = 0
	m := real(&n, 1) * matrix_of(&n)
	say(out, "matrix", n)
	m = m * matrix_of(&n)
	say(out, "matrix 2", n)
	m = real(&n, 3) * m
	say(out, "matrix 3", n)
	say(out, "matrix value", m[0, 1])
	n = 0
	say(out, "least", min(digit(&n, 5), digit(&n, 1), digit(&n, 3)))
	say(out, "least order", n)
	n = 0
	say(out, "both", step_up(&n) > 5 && step_up(&n) > 0)
	say(out, "both after", n)
	n = 0
	say(out, "either", step_up(&n) > 5 || step_up(&n) > 0)
	say(out, "either after", n)
	say(out, "every", (step_up(&n) > 5) & (step_up(&n) > 0))
	say(out, "every after", n)

	// Places
	a := [5]i32{1, 2, 3, 4, 5}
	i = 0
	a[i] += index_and(&i, 20)
	say(out, "a[i] += f(&i)", a[:])
	i = 0
	a[i] = index_and(&i, 7)
	say(out, "a[i] = f(&i)", a[:])
	list = {1, 2, 3, 4, 5}
	i = 0
	list[i] += index_and(&i, 20)
	say(out, "list[i] += f(&i)", list[:])
	i = 0
	list[i] = index_and(&i, 7)
	say(out, "list[i] = f(&i)", list[:])
	add_both(&a[0], &a[3])
	say(out, "two elements", a[:])
	{
		j := i32(0)
		add_both(&a[j], &j)
		say(out, "element and index", a[:])
		say(out, "the index", j)
	}
	add_to(&a[2], change_first(&a))
	say(out, "copy after", a[:])
	add_to(&a[0], change_first(&a))
	say(out, "copy after 2", a[:])
	i = 0
	p := &a[i]
	i = 3
	p^ = 77
	say(out, "pointer", a[:])
	grid := [2][3]i32{{1, 2, 3}, {4, 5, 6}}
	i = 0
	say(out, "a[i][f(&i)]", grid[i][next_index(&i)])
	i = 0
	grid[i][next_index(&i)] = 50
	say(out, "a[i][f(&i)] =", grid[0][1])
	i = 0
	say(out, "a[i] + f(&i)", a[i] + index_and(&i, 1))
	xy := [2]i32{1, 2}
	i = 0
	xy[i] = change_y(&xy)
	say(out, "vector element", xy.x * 100 + xy.y)
	xy[i] += change_y(&xy)
	say(out, "vector element 2", xy.x * 100 + xy.y)
	i = 0
	xy[i] = index_and(&i, 4)
	say(out, "vector element 3", xy.x * 100 + xy.y)
	i = 1
	xy[i], n = index_and(&i, 8), 3
	say(out, "vector element 4", xy.x * 100 + xy.y)
	table := map[int]i32 {
		0 = 1,
		1 = 2,
	}
	i = 0
	if at, ok := &table[i]; ok {
		i = 1
		at^ += 10
	}
	say(out, "map pointer", table[0] * 100 + table[1])
	i = 0
	table[next_index(&i)] += 5
	say(out, "map key", table[1])
	i = 0
	a[next_index(&i)] += index_and(&i, 1)
	say(out, "a[f(&i)] += g(&i)", a[:])
	say(out, "a[f(&i)] after", i)

	// Worked out once, whatever's done with it
	n = 0
	grown: [dynamic]i32
	append(&grown, ..two_of(&n)[:])
	say(out, "append a list", grown[:])
	fixed := three_of(&n)
	append(&grown, ..fixed[:])
	append(&grown, ..grown[:])
	say(out, "append itself", grown[:])
	append(&grown, n, step_up(&n), n)
	say(out, "append three", grown[len(grown) - 3] * 100 + grown[len(grown) - 2] * 10 + grown[len(grown) - 1])
	n = 0
	empty: [dynamic]i32
	reserve(&empty, int(step_up(&n)))
	say(out, "reserve", n)
	made := make([dynamic]i32, int(step_up(&n)), int(step_up(&n)) + 5)
	say(out, "make", len(made))
	say(out, "make after", n)
	allocator_count := 4
	made2 := make([dynamic]i32, allocator_count)
	say(out, "make by name", len(made2))
	made3 := make([dynamic]i32, allocator_count, context.allocator)
	say(out, "make with an allocator", len(made3))
	room := make(map[int]i32, int(step_up(&n)))
	say(out, "make a map", n + i32(len(room)))
	n = 0
	say(out, "length", len(wide_of(&n)))
	say(out, "length after", n)
	say(out, "shifted out", step_up(&n) << 40)
	say(out, "shifted out after", n)
	n = 1
	say(out, "shift", n << u32(step_up(&n)))
	n = 0
	fs := Signs{.B}
	say(out, "sets", flags_of(&n) < fs)
	say(out, "sets 2", flags_of(&n) <= Signs{.A, .B})
	say(out, "sets 3", flags_of(&n) > fs)
	say(out, "sets after", n)
	say(out, "in", Sign(step_up(&n) - 4) in fs)
	say(out, "in after", n)
	fs = {.A, .B}
	for f in fs {
		say(out, "each flag", i32(f))
		fs -= {.B}
	}
	run_it(out, loud)
	_ = run_it(out, loud)
	_ = ping(out, 4)
	one, other := two_sums(out)
	say(out, "results", one * 1000 + other)
	list = {1, 2, 3}
	for x in list {
		if len(list) < 6 do append(&list, x * 10)
	}
	say(out, "grows in its loop", list[:])
	a = {1, 2, 3, 4, 5}
	for x, k in a {
		if k < 4 do a[k + 1] += x
	}
	say(out, "changes in its loop", a[:])

	// Loops to the last number there is
	n = 0
	for k in 2147483646 ..= 2147483647 {
		say(out, "to the end", k)
		n += 1
		if n == 5 do break
	}
	n = 0
	for k in i32(2147483646) ..= max(i32) {
		say(out, "to the end of i32", k)
		n += 1
		if n == 5 do break
	}
	n = 0
	last := max(i32)
	for k in last - 1 ..= last {
		say(out, "to the end, known later", k)
		n += 1
		if n == 5 do break
	}
	n = 0
	far := max(int)
	for k in far - 1 ..= far {
		say(out, "to the end of int", k)
		n += 1
		if n == 5 do break
	}
	n = 0
	for k in u8(254) ..= 255 {
		say(out, "to the end of u8", k)
		n += 1
		if n == 5 do break
	}
	n = 0
	end := i32(3)
	for k in i32(0) ..< end {
		if k < 3 do end += 1
		n += k
		if end > 20 do break
	}
	say(out, "an end that moves", n)

	// Leaving, falling through, deferring
	for k in 0 ..< 2 {
		label: switch k {
		case 0:
			break
		}
		say(out, "after a labelled switch", k)
	}
	for k in 0 ..< 3 {
		block: {
			if k == 1 do break
			if k == 0 do break block
			say(out, "in the block", k)
		}
		say(out, "after the block", k)
	}
	x := 0
	switch x {
	case 0:
		defer say(out, "deferred in a case", i32(1))
		fallthrough
	case 1:
		say(out, "the case after", i32(2))
	}
	switch x {
	case 0:
		defer say(out, "deferred in a case", i32(3))
		defer say(out, "and another", i32(4))
		fallthrough
	case 1:
		defer say(out, "and the next case's", i32(5))
		if x == 0 do break
		say(out, "never", i32(6))
	}
	switch x {
	case 0:
		inner := 5
		_ = inner
		fallthrough
	case 1:
		inner := 6
		say(out, "names of a case", inner)
	}
	n = 0
	switch 1 {
	case 2 ..< int(step_up(&n)):
		say(out, "in range", n)
	case:
		say(out, "not in range", n)
	}
	{
		y := i32(1)
		{
			defer say(out, "the name it had then", y)
			y := i32(2)
			say(out, "a new one", y)
		}
	}
	{
		y := i32(1)
		{
			defer {
				say(out, "outer", y)
				y := i32(9)
				say(out, "its own", y)
			}
			y += 1
		}
		say(out, "y", y)
	}

	// Numbers
	BIG :: ((1 << 80) << 30) >> 100
	say(out, "wide constant", BIG)
	say(out, "rounded once", transmute(i32)f32(1.0000000596046447753906250001))
	say(out, "bits", transmute(i32)f32(0h3f80_0000))
	say(out, "bits 2", f64(0h3ff0_0000_0000_0000))
	k := i32(-1)
	say(out, "hex", sim.format("%x %08x %x %02x", k, k, int(k), int(k)))
	say(out, "hex small", sim.format("%x %x %x %x %x", u8(200), i16(300), u16(65535), i64(-2), len(a)))
}
