// Cases that a review found: defer, defaults, overloads and constants of enums.
package language

import "cheetah:sim"

step_on :: proc(p: ^int) -> int {
	p^ += 1
	return 0
}

Shelf :: struct {
	m: map[int]int,
}

// A constant of a block that a deferred statement uses is the block's own, and gone after it
after_defer :: proc($N: int) -> int {
	{
		N :: 6
		defer _ = N
	}
	return N
}

sized_after :: proc($N: int) -> int {
	{
		N :: 6
		defer _ = N
	}
	a: [N]i32
	return len(a)
}

chosen_after :: proc($N: int) -> int {
	{
		N :: 6
		defer _ = N
	}
	when N == 2 {
		return 1
	}
	return 0
}

defers_own :: proc($N: int, p: ^int) -> int {
	{
		N :: 6
		defer p^ += N
	}
	return N
}

// A constant that both sides of a `when` have
both_sides :: proc($N: int) -> int {
	when N == 3 {
		K :: 5
		h :: proc() -> int {
			return 1
		}
		return K * 10 + h()
	} else {
		K :: 7
		h :: proc() -> int {
			return 2
		}
		return K * 10 + h()
	}
}

// Which of a group a generic calls
Choice :: enum {
	A,
	B,
	C,
}

Another :: enum {
	B,
	D,
}

with_default :: proc(x: i32, y: int = 4) -> int {return 2}
with_rest :: proc(x: ..i32) -> int {return 3}
with_any :: proc(x: $T) -> int {return 1}
with_bool :: proc(x: bool) -> int {return 5}
with_constant :: proc($x: bool) -> int {return 6}
of_suit :: proc(x: i32, s: Choice) -> int {return 7}
of_other :: proc(x: i32, s: Another) -> int {return 8}
int_and_f32 :: proc(x: i32, y: f32) -> int {return 9}
any_and_i32 :: proc(x: $T, y: i32) -> int {return 4}
group_e :: proc {
	int_and_f32,
	any_and_i32,
}

group_a :: proc {
	with_any,
	with_default,
}

group_b :: proc {
	with_any,
	with_rest,
}

group_c :: proc {
	with_constant,
	with_bool,
}

group_d :: proc {
	of_suit,
	of_other,
}

picked_by :: proc($K: int) -> int {
	return(
		group_a(i32(1)) * 1000 +
		group_b(i32(1)) * 100 +
		group_d(1, .A) * 10 +
		group_d(1, .D) +
		group_e(i32(1), 1) * 10000 \
	)
}

picked_flag :: proc($K: int) -> int {return group_c(true)}
picked_element :: proc(out: ^Out, list: []$T) {
	say(out, "element", list[1])
	say(out, "element of", list[1] + list[0])
}

// Names that are also the frontend's
Named :: struct {
	NAME, NAME_, NAME__, E, T: int,
}

Name :: enum {
	NAME,
	NAME_,
	NAME__,
	E,
	T,
}

quaternions :: proc(out: ^Out, name: string, a, b: quaternion128) {
	for q in ([]quaternion128{a * b, b * a, a * 2, -a, a + b}) {
		say(out, name, q.x)
		say(out, name, q.y)
		say(out, name, q.z)
		say(out, name, q.w)
	}
}

again :: proc(out: ^Out) {
	say(out, "after defer", after_defer(2) * 100 + sized_after(2) * 10 + chosen_after(2))
	p := 0
	say(out, "deferred", defers_own(2, &p) * 10 + defers_own(3, &p))
	say(out, "deferred", p)
	say(out, "both sides", both_sides(3) * 100 + both_sides(4))
	say(out, "picked", picked_by(1))
	say(out, "picked flag", picked_flag(1))
	picked_element(out, []i32{4, 5})
	picked_element(out, []f32{4, 5})

	shelves: [2]Shelf
	shelves[0].m[0] = 10
	shelves[1].m[0] = 20
	i := 0
	v, ok := shelves[i].m[step_on(&i)]
	say(out, "key moves it", v if ok else -1)
	say(out, "moved", i)
	i = 0
	v = shelves[i].m[step_on(&i)] or_else -1
	say(out, "or else", v)
	i = 0
	v = shelves[i].m[step_on(&i)]
	say(out, "alone", v)
	maps: [2]map[int]int
	maps[0][0] = 10
	maps[1][0] = 20
	i = 0
	v, ok = maps[i][step_on(&i)]
	say(out, "of maps", v if ok else -1)
	i = 0
	_, ok = maps[i][step_on(&i) + 1]
	say(out, "none", ok)

	n := Named{3, 4, 5, 6, 7}
	say(out, "named", n.NAME * 10000 + n.NAME_ * 1000 + n.NAME__ * 100 + n.E * 10 + n.T)
	for name in Name do say(out, "name", sim.format("%v", name))

	quaternions(
		out,
		"small",
		quaternion(x = 0.1, y = 0.2, z = 0.3, w = 0.4),
		quaternion(x = -0.1, y = 9.3, z = 0.011, w = 0.6),
	)
	quaternions(out, "large", quaternion(x = 1, y = 1, z = 1, w = 1), quaternion(x = 1e8, y = 1, z = -1e8, w = 1))
	quaternions(out, "larger", quaternion(x = 1, y = 2, z = 3, w = 4), quaternion(x = 1, y = 1e8, z = 1, w = -1e8))

	tenths := matrix[4, 4]f32{
		0.1, 1.3, 1e6, -2.4,
		-5.7, 1e-05, 3.8, 100.2,
		0.1, 1.3, 1e6, -2.4,
		-5.7, 1e-05, 3.8, 100.2,
	}
	big := matrix[2, 2]f32{
		1e8, 1,
		-1e8, 1,
	}
	ones := matrix[2, 2]f32{
		1, 1,
		1, 1,
	}
	product := tenths * tenths
	by := tenths * [4]f32{0.1, 1.1, 2.1, 3.1}
	two := big * ones
	back := ones * big
	at := [2]f32{1, 1} * big
	for r in 0 ..< 4 {
		say(out, "by", by[r])
		for c in 0 ..< 4 do say(out, "product", product[r, c])
	}
	for c in 0 ..< 4 {
		column := tenths[c]
		say(out, "column", column[(c + 1) % 4])
		say(out, "column", tenths[c][c])
		tenths[c, 1] += f32(c)
	}
	for r in 0 ..< 4 do say(out, "written", tenths[r, 1])
	for r in 0 ..< 2 {
		say(out, "at", at[r])
		for c in 0 ..< 2 {
			say(out, "two", two[r, c])
			say(out, "back", back[r, c])
		}
	}
}

// What a loop over a list meets when the list changes under it
list_changes :: proc(out: ^Out) {
	{
		x: [dynamic]i32
		append(&x, 1, 2, 3)
		for v in x {
			say(out, "appends", v)
			if v < 3 do append(&x, 5)
		}
		say(out, "appended", x[:])
	}
	{
		x: [dynamic]i32
		n: int
		append(&x, 1, 2)
		for v in x {
			say(out, "injects", v)
			n += 1
			if n == 1 do inject_at(&x, 0, 5)
		}
		say(out, "injected", x[:])
	}
	{
		x: [dynamic]i32
		append(&x, 1, 2, 3)
		for v in x {
			say(out, "removes", v)
			if v == 1 do ordered_remove(&x, 0)
		}
		say(out, "removed", x[:])
	}
	{
		x: [dynamic]i32
		append(&x, 1, 2, 3)
		for v in x {
			say(out, "pops", v)
			if v == 1 do pop(&x)
		}
		say(out, "popped", x[:])
	}
	{
		x: [dynamic]i32
		append(&x, 1, 2, 3)
		for v in x {
			say(out, "clears", v)
			if v == 2 do clear(&x)
		}
		say(out, "cleared", x[:])
	}
	{
		x: [dynamic]i32
		append(&x, 1, 2, 3)
		#reverse for v, i in x {
			say(out, "back", v)
			if i == 2 do append(&x, 9)
			if i == 1 do ordered_remove(&x, 0)
		}
		say(out, "gone back", x[:])
	}
	{
		x: [dynamic]i32
		append(&x, 1, 2, 3)
		for v in x {
			say(out, "replaces", v)
			if v == 1 {
				x = {}
				append(&x, 7, 8)
			}
		}
		say(out, "replaced", x[:])
	}
	{
		x: [dynamic]i32
		append(&x, 1, 2, 3, 4)
		#reverse for v, i in x {
			say(out, "takes", v)
			if v == 3 {
				unordered_remove(&x, i)
			} else if v == 2 {
				take_first(&x)
			} else {
				continue
			}
		}
		say(out, "taken", x[:])
	}
	{
		x: [dynamic]i32
		append(&x, 1, 2, 3, 4)
		#reverse for v in x {
			say(out, "finds", v)
			for u, k in x {
				if u == v {
					ordered_remove(&x, k)
					break
				}
			}
		}
		say(out, "found", x[:])
	}
}

take_first :: proc(x: ^[dynamic]i32) {ordered_remove(x, 0)}

@(component)
Starts_Set :: struct {
	x: i32,
}

@(initial)
STARTS_SET :: Starts_Set {
	x = 57,
}

// An axis without a size goes on for ever, and the others end
half_open :: proc(out: ^Out) {
	for size in ([4][2]i32{{0, 3}, {3, 0}, {-2, 3}, {0, 0}}) {
		g := sim.grid2(size.x, size.y, i32)
		say(out, "its size", g.size.x * 10 + g.size.y)
		for at, i in ([6][2]i32{{1, 0}, {1000, 1}, {1, 3}, {1, -5}, {-5, 1}, {9, 800}}) {
			sim.set_cell(&g, at, i32(i) + 42)
			say(out, "a cell", sim.cell(g, at))
		}
		h := sim.clone(g)
		say(out, "its copy's", sim.cell(h, {1, 0}))
	}
	for size in ([3][3]i32{{2, 2, 0}, {0, 2, 2}, {2, 0, 0}}) {
		g := sim.grid3(size.x, size.y, size.z, i32)
		for at, i in ([5][3]i32{{1, 0, 9}, {99, 0, 3}, {1, 2, -1}, {1, 1, -1}, {-4, 1, 1}}) {
			sim.set_cell3(&g, at, i32(i) + 42)
			say(out, "of three", sim.cell3(g, at))
		}
	}
}

nothing_yet :: proc(out: ^Out) {
	half_open(out)
	list_changes(out)
	a: Maybe(Starts_Set)
	v, ok := a.?
	say(out, "missing", v.x)
	say(out, "missing", ok)
	w := a.? or_else {}
	say(out, "or zeros", w.x)
	a = Starts_Set {
		x = 4,
	}
	v, ok = a.?
	say(out, "there", v.x)
}
