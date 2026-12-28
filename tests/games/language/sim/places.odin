// Places that are written to by way of others: matrices, fields of fields, constant tables.
package language

import "cheetah:sim"

// The number at a row and a column known only now, in a variable, a field, a list and behind a pointer
Tilted :: struct {
	turn: matrix[3, 3]f32,
	all:  [dynamic]matrix[2, 2]f64,
}

matrix_places :: proc(out: ^Out) {
	t: Tilted
	append(&t.all, matrix[2, 2]f64{
			1, 2,
			3, 4,
		}, 1)
	for row in 0 ..< 3 {
		for column in 0 ..< 3 {
			t.turn[row, column] = f32(row * 10 + column)
			t.turn[column, row] *= 2
		}
	}
	for row in 0 ..< 3 do say(out, "row", [3]f32{t.turn[row, 0], t.turn[row, 1], t.turn[row, 2]})
	i, k := n32(1), n32(0)
	t.all[i][i, k] = 7
	t.all[k][k, i] -= 0.5
	say(out, "list", t.all[1][1, 0])
	say(out, "list", t.all[0][0, 1])
	say(out, "list", t.all[i][k, k])
	tilt(&t.turn, i)
	say(out, "pointer", t.turn * [3]f32{1, 10, 100})
	t.turn[2, k], t.turn[k, 2] = t.turn[k, 2], t.turn[2, k]
	say(out, "swap", t.turn * [3]f32{1, 10, 100})
	named := made(3)
	say(out, "named", named * [2]f32{1, 10})
}

tilt :: proc(m: ^matrix[3, 3]f32, at: i32) {
	m[at, at] += 100
	m[at, 0] = m[0, at]
}

made :: proc(n: f32) -> (m: matrix[2, 2]f32) {
	for row in 0 ..< 2 {
		for column in 0 ..< 2 do m[row, column] = n * f32(row - column)

	}
	return
}

// What of Cheetah's own the other parts don't call
rest_of_it :: proc(out: ^Out) {
	some: sim.Set(i32)
	sim.set_add(&some, 4)
	sim.set_clear(&some)
	say(out, "set", sim.set_len(some))
	say(out, "set", sim.set_has(some, 4))
	r := sim.random_seeded(5)
	say(out, "drawn", sim.next_direction3(&r))
	say(out, "drawn", sim.next_float2(&r))
	say(out, "drawn", sim.next_float2(&r, {-1, 5}, {1, 6}))
	say(out, "drawn", sim.next_float3(&r))
	say(out, "drawn", sim.next_float3(&r, -2, 2))
	q := sim.next_rotation(&r)
	say(out, "drawn", [3]f32{q.x, q.y, q.z})
	say(out, "drawn", q.w)
	say(out, "lower", sim.to_lower("MiXed 7"))
	say(out, "ends", sim.ends_with("a name", "name"))
	say(out, "ends", sim.ends_with("name", "a name"))
}

// Which number of a matrix it is, is known before what comes after it changes the row or the column
Rec :: struct {
	turn: matrix[2, 2]f32,
	n:    i32,
}

Turned :: struct {
	using inner: Rec,
	more:        [2]Rec,
}

LETTERS :: #load("notes.txt", string)
kept_places :: proc(out: ^Out) {
	to :: proc(p: ^i32, v: i32) -> f32 {
		p^ = v
		return f32(v) + 6
	}
	next :: proc(p: ^i32) -> i32 {
		p^ += 1
		return p^ - 1
	}
	both :: proc(p: ^i32) -> (f32, f32) {
		p^ = 1
		return 3, 4
	}
	one_and :: proc() -> (i32, f32) {return 1, 9}
	sums :: proc(out: ^Out, name: string, m: matrix[2, 2]f32) {
		say(out, name, m * [2]f32{1, 10})
		say(out, name, [2]f32{1, 10} * m)
	}
	m: matrix[2, 2]f32
	i := n32(0)
	i, m[i, i] = 1, 7
	sums(out, "together", m)
	m = {}
	i = 0
	m[i, i] = to(&i, 1)
	sums(out, "right", m)
	m = {}
	i = 0
	m[i, i] += to(&i, 1)
	sums(out, "added", m)
	m = {}
	i = 0
	m[i, 0] = to(&i, 1)
	sums(out, "row", m)
	m = {}
	i = 0
	m[0, i] = to(&i, 1)
	sums(out, "column", m)
	m = {}
	i = 0
	m[i, i], m[1, 0] = both(&i)
	sums(out, "two", m)
	m = {}
	i = 0
	i, m[i, i] = one_and()
	sums(out, "of a call", m)
	m = {}
	i = 0
	{
		p := &m[i, i]
		i = 1
		p^ = 5
		p^ += f32(i)
	}
	sums(out, "pointer", m)
	m = {1, 2, 3, 4}
	i = 0
	say(out, "read", m[i, next(&i)])
	say(out, "read", m[next(&i), 0])
	say(out, "read", i)
	i = 0
	say(out, "read", m[next(&i), next(&i)])
	table: map[i32]i32
	table[4] = 1
	i = 0
	say(out, "read", m[i, table[next(&i)] or_else 1])
	say(out, "read", i)
	ms: [3]matrix[2, 2]f32
	i = 0
	k := n32(1)
	ms[i][k, i] = to(&i, 2)
	ms[i][i - 2, k] += to(&i, 1)
	sums(out, "of some", ms[0])
	sums(out, "of some", ms[2])
	all: [2]Rec
	t: Turned
	i = 1
	all[1].turn[i, 0] = 4
	all[i].turn[0, 1] = 5
	all[0].turn[1, 1] = 6
	all[i].turn[1, i] -= 2
	sums(out, "in a list", all[0].turn)
	sums(out, "in a list", all[1].turn)
	t.turn[1, 0] = 3
	t.more[i].turn[1, 0] = 8
	t.more[1].turn[1, 0] *= 2
	sums(out, "inside", t.turn)
	sums(out, "inside", t.more[1].turn)
	NOTES :: #load("notes.txt")
	BYTES :: #load("notes.txt", []u8)
	say(out, "loaded", i32(NOTES[0]) + i32(BYTES[1]))
	say(out, "loaded", len(NOTES))
	say(out, "loaded", sim.char_count(LETTERS))
}

// What a Maybe holds, by its type
held :: proc(out: ^Out) {
	which :: proc(m: Maybe(i32)) -> i32 {
		#partial switch v in m {
		case i32:
			return v + 1
		case:
			return -1
		}
		return 0
	}
	say(out, "maybe", which(4))
	say(out, "maybe", which(nil))
	r: Maybe(Rec)
	say(out, "maybe", rec_of(r))
	r = Rec {
		n = 5,
	}
	say(out, "maybe", rec_of(r))
	some := [3]Maybe_Two{{{1, 2}}, {}, {{3, 4}}}
	sum: [2]f32
	for one, i in some {
		switch v in one.held {
		case nil:
			sum += 100
		case [2]f32:
			if i == 0 do continue
			sum += v
		case:
			sum -= 1
		}
	}
	say(out, "maybe", sum)
}

Maybe_Two :: struct {
	held: Maybe([2]f32),
}

rec_of :: proc(r: Maybe(Rec)) -> i32 {
	switch v in r {
	case Rec:
		return v.n
	case nil:
		return -2
	}
	return -3
}
