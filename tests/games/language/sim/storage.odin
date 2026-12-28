#+feature dynamic-literals
package language

// What's the same memory and what isn't, and what's known where

End :: enum i32 {
	A = 2147483646,
	B = 2147483647,
}

Three_Things :: enum {
	A,
	B,
	C,
}

Things :: bit_set[Three_Things]
Holder :: struct {
	s: [dynamic]i32,
}

up :: proc(n: ^int) -> int {
	n^ += 1
	return n^
}

five :: proc(n: ^int) -> [5]int {
	n^ += 1
	return {10, 11, 12, 13, 14}
}

made_map :: proc(n: ^int) -> map[int]int {
	n^ += 1
	return {0 = n^}
}

truly :: proc(n: ^int) -> bool {
	n^ += 1
	return true
}

largest_of :: proc(x: $T) -> int {
	f :: proc() -> int {return int(max(T))}
	return f()
}

which_type :: proc(x: $T) -> int {
	f :: proc() -> int {
		when T == i32 {
			return 1
		} else {
			return 2
		}
	}
	return f()
}

is_even :: proc(n: int) -> bool {
	odd_one :: proc(n: int) -> bool {
		return n != 0 && even_one(n - 1)
	}
	even_one :: proc(n: int) -> bool {
		return n == 0 || odd_one(n - 1)
	}
	return even_one(n)
}

two_ints :: proc(a, b: ^int) {
	a^ += 10
	b^ += 1
}

last_kept :: proc(list: ^[dynamic]int) -> int {
	p := &list[0]
	if len(list) > 5 {
		append(list, 1)
		return 0
	} else {
		p^ += 1
	}
	p^ += 1
	return list[0]
}

storage :: proc(out: ^Out) {
	n := 0
	for k in End.A ..= End.B {
		n += 1
		if n == 5 do break
	}
	say(out, "to the enum's end", n)
	n = 0
	for k in Three_Things.A ..< Three_Things.C {
		if k == .A do continue
		n += 1
	}
	say(out, "half an enum", n)
	say(out, "twins", twin_a() * 10 + twin_b())
	say(out, "of files", of_file_a() * 100 + of_file_b())
	say(out, "largest", largest_of(i32(1)))
	say(out, "largest 2", largest_of(i64(2)))
	say(out, "type", which_type(i32(1)) * 10 + which_type(i64(1)))
	say(out, "even", is_even(6))
	say(out, "odd", is_even(7))
	n = 0
	x := five(&n)[up(&n)]
	say(out, "a call's element", x)
	say(out, "calls", n)
	n = 0
	x = made_map(&n)[0] or_else -1
	say(out, "a call's map", x)
	say(out, "map calls", n)
	n = 0
	y, ok := made_map(&n)[0]
	say(out, "a call's map 2", y)
	say(out, "there", ok)
	say(out, "map calls 2", n)
	a: [5]int
	r: int
	switch 0 {
	case a[0] ..= up(&a[0]):
		r = 1
	case:
		r = 2
	}
	say(out, "switch range", r)
	say(out, "switch range after", a[0])
	a = {}
	z := Things{Three_Things(a[0]), Three_Things(up(&a[0]))}
	say(out, "set", card(z))
	say(out, "set has", .A in z)
	n = 0
	m := map[int]int {
		n + 0 = up(&n),
	}
	say(out, "map literal", m[0])
	i := 0
	i += 1
	n = 0
	m[i] = up(&n)
	say(out, "other key", m[1])
	m[i + 0] += up(&n)
	say(out, "other key 2", m[1])
	flags: map[int]bool
	flags[0] &&= truly(&n)
	say(out, "and in a map", len(flags))
	say(out, "not called", n)
	flags[1] ||= truly(&n)
	say(out, "or in a map", flags[1])
	say(out, "called", n)
	bits := [3]bool{false, true, false}
	bits[0] ||= truly(&n)
	bits[1] &&= truly(&n)
	bits[2] &&= truly(&n)
	say(out, "and or", bits[0] && bits[1] && !bits[2])
	say(out, "called 2", n)

	T :: i32
	{
		defer say(out, "a type below", int(max(T)))
		T :: i64
		say(out, "a type here", int(max(T)))
	}
	say(out, "a constant below", BELOW * 2)
	BELOW :: OVER + 1
	OVER :: 20
	list := [dynamic]int{1, 2}
	p := &list[1]
	p^ = 5
	list[0] = 7
	two_ints(&list[0], p)
	say(out, "pointers in a list", list[0] * 100 + list[1])
	say(out, "last kept", last_kept(&list))
	holders := [dynamic]Holder{{{1, 2}}, {{3}}}
	sum: i32
	for h in holders {
		for v in h.s do sum += v

	}
	say(out, "lists in a list", sum)
	for &h in holders do append(&h.s, 9)
	say(out, "grown", len(holders[1].s))

	// Numbers at their edges
	zero, seven := 0, 7
	say(out, "by zero", seven / zero)
	say(out, "left by zero", seven % zero)
	say(out, "left by zero 2", -seven %% zero)
	say(out, "left", -seven %% 4)
	zero_32, seven_32 := i32(0), i32(7)
	say(out, "by zero 32", seven_32 / zero_32)
	say(out, "left by zero 32", seven_32 % zero_32)
	say(out, "left by zero 32 2", -seven_32 %% zero_32)
	zero_8, seven_8 := u8(0), u8(200)
	say(out, "by zero 8", seven_8 / zero_8)
	say(out, "left by zero 8", seven_8 % zero_8)
	say(out, "left by zero 8 2", seven_8 %% zero_8)
	zero_u, seven_u := u64(0), u64(1) << 63
	say(out, "left by zero u64", seven_u % zero_u == seven_u)
	say(out, "by zero u64", seven_u / zero_u == 0)
	o := f32(zero)
	nan := o / o
	one, two := f32(1 + zero), f32(2 + zero)
	say(out, "max nan", max(nan, one) + max(one, nan) + min(nan, two) + min(two, nan))
	say(out, "clamp crossed", clamp(one * 7, one * 5, two))
	say(out, "clamp crossed int", clamp(seven, 5 + zero, 2 + zero))
	say(out, "clamp nan", clamp(nan, one, two))
	say(out, "abs -0", transmute(u32)abs(-o))
}
