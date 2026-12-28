// Loops, switches, defer and ways out of them.
package language

import "cheetah:sim"

Step :: enum {
	Idle,
	Walk = 5,
	Run,
	Jump = 10,
}

bump :: proc(n: ^i32, by: i32) -> i32 {
	n^ += by
	return n^
}

yes :: proc(n: ^i32) -> bool {
	n^ += 1
	return true
}

find :: proc(list: []i32, value: i32) -> (at: int, ok: bool) {
	for x, i in list {
		if x == value do return i, true
	}
	return -1, false
}

control :: proc(out: ^Out) {
	log: [dynamic]i32
	for i in 0 ..< 3 do append(&log, i32(i))
	for i in i32(2) ..= 4 do append(&log, i)
	for i := 2; i >= 0; i -= 1 do append(&log, i32(i) * 10)
	say(out, "ranges", log[:])
	clear(&log)
	for i := 10; i > 0; i -= 3 {
		if i == 4 do continue
		append(&log, i32(i))
	}
	say(out, "for", log[:])
	clear(&log)
	n: i32
	for n < 5 {
		n += 2
	}
	say(out, "while", n)
	for {
		n -= 1
		if n < 0 do break
	}
	say(out, "forever", n)
	calls: i32
	for i in 0 ..< bound(&calls) {
		_ = i
	}
	say(out, "end again", calls)

	outer: for y in i32(0) ..< 4 {
		for x in i32(0) ..< 4 {
			if x == 2 do continue outer
			if y == 3 do break outer
			append(&log, y * 10 + x)
		}
	}
	say(out, "labels", log[:])
	clear(&log)
	found: {
		for x in i32(0) ..< 9 {
			if x * x > 20 {
				append(&log, x)
				break found
			}
		}
		append(&log, -1)
	}
	append(&log, 7)
	say(out, "block", log[:])
	clear(&log)

	for k in i32(0) ..< 12 {
		switch k {
		case 0:
			append(&log, 100)
		case 1, 3:
			append(&log, 101)
		case 4 ..< 6:
			append(&log, 102)
		case 6 ..= 7:
			append(&log, 103)
			fallthrough
		case 8:
			append(&log, 104)
		case:
			if k == 9 do break
			append(&log, 105)
		}
	}
	say(out, "switch", log[:])
	clear(&log)
	for k in i32(0) ..< 6 {
		switch {
		case k < 2:
			append(&log, k)
		case k == 3:
			if k == 3 {
				break
			}
			append(&log, -5)
		case k > 3 && k < 5:
			continue
		case:
			append(&log, k * 2)
		}
		append(&log, 1000 + k)
	}
	say(out, "switch true", log[:])
	clear(&log)
	for s in Step {
		#partial switch s {
		case .Walk:
			append(&log, 1)
		case .Run, .Jump:
			append(&log, i32(s))
		case:
			append(&log, 0)
		}
	}
	say(out, "enum", log[:])
	clear(&log)
	switch x := bump(&n, 5); x {
	case 4:
		append(&log, x)
	case:
		append(&log, -x)
	}
	say(out, "switch init", log[:])
	clear(&log)
	sw: switch n {
	case 4:
		for i in 0 ..< 3 {
			if i == 1 do break sw
			append(&log, i32(i))
		}
		append(&log, 9)
	}
	say(out, "break switch", log[:])
	clear(&log)

	c: i32
	if false && yes(&c) do c += 100
	if true || yes(&c) do c += 10
	if n > 0 && yes(&c) && !yes(&c) do c = 0
	say(out, "short", c)
	c = 0
	b := n == 0 && find_ok(&log, &c)
	say(out, "short stmt", b)
	say(out, "short stmt n", c)
	b = n == 4 && find_ok(&log, &c)
	say(out, "short stmt 2", c)
	if !b do say(out, "no", c)
	list := [?]i32{4, 8, 15}
	if at, ok := find(list[:], 8); ok {
		say(out, "if init", at)
	} else {
		say(out, "if init", -1)
	}
	if at, ok := find(list[:], 9); ok {
		say(out, "else", at)
	} else if n == 4 {
		say(out, "else if", at)
	} else {
		say(out, "else", -9)
	}

	say(out, "defer", deferred(&log, 0))
	say(out, "defer early", deferred(&log, 1))
	say(out, "defer order", log[:])
	clear(&log)
	for i in i32(0) ..< 4 {
		defer append(&log, 50 + i)
		if i == 1 do continue
		if i == 3 do break
		append(&log, i)
	}
	say(out, "defer loop", log[:])
	clear(&log)
	say(out, "defer result", defer_result())
	when size_of(int) == 8 {
		say(out, "when", 64)
	} else {
		say(out, "when", 32)
	}
	z: i32 = 1
	{
		z := z + 1
		z += 5
		say(out, "shadow", z)
	}
	say(out, "shadowed", z)
	{
		z := bump(&z, 1)
		say(out, "shadow 2", z)
	}
	w: i32 = 3
	w += bump(&w, 10)
	say(out, "op order", w)
	w = w + bump(&w, 1)
	say(out, "order", w)
	arr: [4]i32
	at: i32
	arr[at] = bump(&at, 2)
	arr[bump(&at, 1)] += 5
	say(out, "index order", arr[:])
	say(out, "index n", at)
	p, q := i32(1), i32(2)
	p, q = q, p
	p, q = q + p, p - q
	say(out, "swap", p * 10 + q)
	arr[0], arr[1], arr[2] = arr[2], arr[0], arr[1]
	say(out, "rotate", arr[:])
	i := i32(0)
	i, arr[i] = 2, 77
	say(out, "parallel", arr[:])
	v := i32(5) if n > 100 else bump(&n, 1) if n == 4 else 0
	say(out, "ternary", v)
	m, ok := find(list[:], 15)
	say(out, "two", m)
	_ = ok
	_, ok = find(list[:], 3)
	say(out, "blank", ok)
	say(out, "goes on", countdown(5))
	k: i32
	for k < 10 {
		k += 1
		if k %% 2 == 0 {
			continue
		}
		if k > 6 {
			break
		}
		append(&log, k)
	}
	say(out, "odd", log[:])
	clear(&log)
	for a, b := i32(0), i32(10); a < b; a, b = a + 1, b - 2 {
		if a == 1 do continue
		append(&log, a * 100 + b)
	}
	say(out, "two variables", log[:])
	clear(&log)
	list2: [dynamic]i32
	append(&list2, 1, 2, 3)
	for x, i in list2 {
		if i == 0 {
			append(&list2, 9)
			list2[1] = 7
		}
		append(&log, x)
	}
	say(out, "live list", log[:])
	clear(&log)
	#reverse for x, i in list2 do append(&log, x * 10 + i32(i))
	say(out, "reverse list", log[:])
	clear(&log)
	fixed := [3]i32{1, 2, 3}
	for x, i in fixed {
		if i == 0 do fixed[1] = 50
		append(&log, x)
	}
	say(out, "live array", log[:])
	clear(&log)
	for &x in fixed do x += 1
	for &x, i in list2 {
		x *= i32(i)
	}
	say(out, "by place", fixed[:])
	say(out, "by place 2", list2[:])
	it := Iterator {
		left = 4,
	}
	for x, i in next(&it) {
		if x == 2 do continue
		append(&log, x * 10 + i)
	}
	say(out, "iterator", log[:])
	clear(&log)
	say(out, "deep", deep(3))
	say(out, "early", early(7))
	say(out, "early 2", early(-7))
	for s in Step.Walk ..= Step.Run do append(&log, i32(s))
	say(out, "enum range", log[:])
	hidden: for i in i32(0) ..< 3 {
		switch i {
		case 1:
			continue hidden
		case 2:
			break hidden
		}
		append(&log, i + 40)
	}
	say(out, "switch in loop", log[:])
	sim.ensure(true)
}

Iterator :: struct {
	left: i32,
}

next :: proc(it: ^Iterator) -> (value, index: i32, ok: bool) {
	if it.left == 0 do return
	it.left -= 1
	return it.left, 3 - it.left, true
}

bound :: proc(calls: ^i32) -> i32 {
	calls^ += 1
	return 3
}

find_ok :: proc(log: ^[dynamic]i32, n: ^i32) -> bool {
	append(log, 1)
	n^ += 1
	return len(log) > 1
}

deferred :: proc(log: ^[dynamic]i32, way: i32) -> i32 {
	x: i32 = 1
	defer append(log, x)
	defer {
		append(log, x * 2)
		x += 5
	}
	if way == 1 {
		x = 8
		return x
	}
	{
		defer append(log, 77)
		x = 3
	}
	return x + 100
}

defer_result :: proc() -> (n: i32) {
	defer n *= 2
	n = 5
	return n + 1
}

countdown :: proc(n: i32) -> i32 {
	if n == 0 do return 0
	return n + countdown(n - 1)
}

deep :: proc(n: i32) -> i32 {
	total: i32
	a: for i in 0 ..< n {
		b: for j in 0 ..< n {
			for k in 0 ..< n {
				if k == 2 do continue b
				if j == 2 do continue a
				if i == 2 do break a
				total += i * 100 + j * 10 + k
			}
		}
		total += 10000
	}
	return total
}

early :: proc(x: i32) -> i32 {
	switch {
	case x > 5:
		if x > 6 do return 1
		return 2
	case x < 0:
		return 3
	}
	return 4
}
