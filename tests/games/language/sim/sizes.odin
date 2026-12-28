#+feature dynamic-literals
package language

// Generics of numbers and constants, literals that go nowhere, comparisons as numbers, and names that come to be the
// same

sizes :: proc(out: ^Out) {
	{
		i := 1
		v := i32(([3]int{4, 5, 6})[1])
		say(out, "li1 a", v)
		w := (map[string]int{"q" = 5})["q"]
		say(out, "li1 b", w)
		say(out, "li1 c", i32(len([2]int{1, 2})))
		say(out, "li1 d", i32(len([dynamic]int{1, 2, 3})))
	}
	{
		n := 0
		for x in ([3]int{1, 2, 3}) do n += x
		say(out, "li2 n", n)
		for x in ([dynamic]int{1, 2, 3}) do n += x
		say(out, "li2 m", n)
		for k, v in (map[int]int{1 = 2}) do n += k * v
		say(out, "li2 o", n)
	}
	{
		i := 1
		b := i > 5 && ([dynamic]int{4, 5})[i] == 5
		say(out, "li3 b", b)
		c := i < 5 && ([dynamic]int{4, f_li3(&i)})[1] == 7
		say(out, "li3 c", c)
		say(out, "li3 i", i)
	}
	{
		say(out, "li4 x", (P_li4{1, 2}).x)
		say(out, "li4 y", (P_li4{1, {3, 4}}).y[1])
		say(out, "li4 z", ([2]P_li4{{1, {2, 3}}, {4, {5, 6}}})[1].y[0])
	}
	{
		i := 0
		x := ([dynamic][2]int{{1, 2}, {3, 4}})[g_li5(&i)][g_li5(&i) - 1]
		say(out, "li5 x", x)
		say(out, "li5 i", i)
	}
	{
		a, ok := (map[int]int{1 = 5})[1]
		say(out, "li6 a", a)
		say(out, "li6 ok", ok)
		say(out, "li6 e", ([E_li6]int{.A = 3, .B = 4})[.B])
	}
	{
		say(out, "nm1 x", odin_t1(3))
		say(out, "nm1 y", u(4))
	}
	{
		a := [3]int{1, 2, 3}
		say(out, "nm2 x", f_i64([]int{1, 2}) + f([]i64{5, 6}) + f_int(9))
	}
	{
		a := [2]int{1, 2}
		o1(a[:])
		say(out, "sc1 x", a[0])
		o2(a[:])
		say(out, "sc1 y", a[0])
		o3(a[:])
		say(out, "sc1 z", a[0])
		o4(a[:], w)
		say(out, "sc1 w", a[0])
	}
	{
		s := E2s_bs1{.A, .C}
		n := 0
		for v in s do n += int(v) + 1
		say(out, "bs1 n", n)
		t := transmute(E2s_bs1)u8(255)
		for v in t do n += int(v) + 10
		say(out, "bs1 m", n)
		u := transmute(W_bs1)u64(0xffff_ffff_ffff_ffff)
		for v in u do n += int(v)
		say(out, "bs1 o", n)
	}
	{
		i := 2
		m := map[int]int {
			1 = 1,
		}
		say(out, "bl1 a", int(i == 2) + 1)
		say(out, "bl1 b", i32(1 in m) * 3)
		say(out, "bl1 d", u8(!(i == 2)))
		say(out, "bl1 e", i64(i == 2 || i == 3) << 3)
		n := 1
		n += int(i == 2)
		say(out, "bl1 n", n)
		say(out, "bl1 g", i32(i == 2) | i32(i == 3) << 1)
	}
	{
		i := 2
		c := bool(i == 3)
		say(out, "bl2 c", c)
		t := i == 2
		say(out, "bl2 t", int(t))
	}
	{
		a: f32 = 1
		q := quaternion(x = a, y = 0, z = 0, w = 1)
		p: quaternion128 = quaternion(x = 1, y = 2, z = 3, w = 4)
		r := p * quaternion(x = 1, y = 0, z = 0, w = 0)
		say(out, "qu1 x", r.x)
		say(out, "qu1 w", r.w)
		s := q + quaternion(x = 1, y = 1, z = 1, w = 1)
		say(out, "qu1 s", s.x)
		t := quaternion128(quaternion(x = 1, y = 0, z = 0, w = 2))
		say(out, "qu1 t", t.w)
		u := quaternion(x = 1, y = 2, z = 3, w = 4) * p
		say(out, "qu1 u", u.y)
		say(out, "qu1 v", v_qu1(quaternion(x = 1, y = 2, z = 3, w = 4)))
		say(out, "qu1 eq", p == quaternion(x = 1, y = 2, z = 3, w = 4))
	}
	{
		say(out, "gr1 a", g_gr1([3]i32{}))
		say(out, "gr1 b", g_gr1([2]i32{}))
		say(out, "gr1 c", g_gr1([2]f32{}))
		say(out, "gr1 d", w_gr1([2]i32{}))
		say(out, "gr1 e", w_gr1([3]i32{}))
		say(out, "gr1 f", w_gr1([2]f32{}))
		say(out, "gr1 h", w_gr1(i32(1)))
	}
	{
		m := map[int]int {
			1 = 1,
			2 = 2,
		}
		for k in m do m[k] += 5
		say(out, "mc1 a", m[1] + m[2])
		for k, &v in m do v += 1
		say(out, "mc1 b", m[1] + m[2])
		o := map[int]int{}
		for k in m do o[k] += 2
		say(out, "mc1 c", len(o))
	}
	{
		a := [3]int{1, 2, 3}
		say(out, "gn1 a", sum_gn1(a))
		say(out, "gn1 b", sum_gn1([2]f32{1.5, 2}))
		r := first_gn1(a, 2)
		say(out, "gn1 c", r[0] + r[1])
		say(out, "gn1 d", i32(len(r)))
		say(out, "gn1 e", dot_gn1(a, [3]int{4, 5, 6}))
		say(out, "gn1 f", half_gn1([4]i32{}))
	}
	{
		r: Ring_gn2(int, 4)
		push_gn2(&r, 5)
		push_gn2(&r, 6)
		for i in 0 ..< 5 do push_gn2(&r, i)
		say(out, "gn2 a", total_gn2(r))
		say(out, "gn2 n", r.n)
		t: Ring_gn2(f32, 2)
		push_gn2(&t, 1.5)
		say(out, "gn2 b", t.items[0])
		u: Two_gn2(3)
		u.r.items[2] = 9
		u.x[5] = 1
		say(out, "gn2 u", total_gn2(u.r) + u.x[5])
		w: Ring_gn2(N = 2, T = i32)
		push_gn2(&w, 7)
		say(out, "gn2 w", w.items[0])
		z := make_ring_gn2(int, 3)
		say(out, "gn2 z", i32(len(z.items)))
	}
	{
		say(out, "gn3 a", m_gn3(1, true))
		say(out, "gn3 b", m_gn3(1, false))
		say(out, "gn3 c", k_gn3(.B))
		say(out, "gn3 d", k_gn3(E_gn3.A))
		say(out, "gn3 e", p_gn3(2.5))
		say(out, "gn3 f", s_gn3("yo"))
		say(out, "gn3 g", n_gn3(5))
		say(out, "gn3 h", n_gn3(-5))
		g: G_gn3(.B, true)
		g.x = 3
		say(out, "gn3 i", of_gn3(g))
	}
	{
		K :: 3
		a: [K]int
		a[2] = 4
		b: [K + 1]int
		b[3] = 2
		say(out, "gn4 a", a[2] + b[3] + K)
		{
			K :: 2
			c: [K]int
			c[1] = 8
			say(out, "gn4 b", c[1] + i_gn4(&c))
		}
		d: [K]int
		d[2] = 1
		say(out, "gn4 c", d[2])
		say(out, "gn4 n", nest_gn4())
	}
	{
		x := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		say(out, "gn5 a", tr_gn5(x))
		y := [E_gn5]int {
			.A = 1,
			.B = 2,
		}
		say(out, "gn5 b", se_gn5(y))
		say(out, "gn5 c", fib_gn5(6))
		say(out, "gn5 d", wh_gn5([4]int{}))
		say(out, "gn5 e", cl_gn5([2]int{1, 2}))
	}
	{
		say(out, "gn6 a", g_gn6([3]int{}))
		say(out, "gn6 b", g_gn6([4]int{}))
		say(out, "gn6 c", g_gn6(R_gn6(int, 3){}))
		say(out, "gn6 d", f_gn6(1, 3))
		say(out, "gn6 e", f_gn6(1, 4))
		say(out, "gn6 h", h_gn6([2]i32{1, 2}))
	}
	{
		a: f32 = 1
		x := quaternion(x = a, y = 2, z = 3, w = 4)
		say(out, "qu2 x", x.x + x.w)
	}
	{
		say(out, "kn1 x", shown_table_kn1([2]int{7, 8}))
		say(out, "kn1 y", shown_table2_kn1([2]int{7, 8}))
	}
	{
		say(out, "og1 x", w_og1(Outer_og1{}))
		say(out, "og1 y", w_og1(Inner_og1{}))
		say(out, "og1 z", w_og1(Base_og1{}))
	}
	{
		x: [dynamic][2]int
		append(&x, [2]int{1, 2})
		say(out, "ll1 a", x[0][1])
	}
	{
		x := [dynamic][2]int{{1, 2}, {3, 4}}
		say(out, "ll2 a", x[1][1])
	}
	{
		x := [dynamic][2]int{{1, 2}, {3, 4}}
		x[1][0] = 7
		for v in x do say(out, "ll3 a", v[0])
		m := map[int][3]int {
			1 = {1, 2, 3},
		}
		m[1] = {4, 5, 6}
		say(out, "ll3 m", m[1][2])
	}
	{
		x: [2][dynamic]int
		append(&x[1], 4)
		say(out, "ll4 a", x[1][0])
		y: [dynamic][5]i32
		append(&y, [5]i32{})
		y[0][4] = 3
		say(out, "ll4 y", y[0][4])
		s: S_ll4
		append(&s.l, [2]int{3, 4})
		say(out, "ll4 s", s.l[0][1])
	}
	{
		x := f_ll5(3)
		say(out, "ll5 a", x[1][0])
		y := x[0]
		say(out, "ll5 b", y[1])
		z := [dynamic][dynamic][2]int{{{1, 2}}}
		for v in z do say(out, "ll5 c", v[0][1])
		w := g_ll5(x)
		say(out, "ll5 d", w[2][1])
		t := h_ll5()
		say(out, "ll5 e", t.l[0][0])
		p, q := k_ll5()
		say(out, "ll5 f", p[0][0] + q)
	}
	{
		n := 0
		x := f_ll6(&n)[0][1] + len(f_ll6(&n))
		say(out, "ll6 a", x)
		say(out, "ll6 n", n)
		l := [dynamic]int{5}
		say(out, "ll6 b", g_ll6(&l[0])[0][0])
		say(out, "ll6 c", l[0])
		for v in f_ll6(&n) do say(out, "ll6 d", v[0])
	}
}

f_li3 :: proc(i: ^int) -> int {
	i^ += 1
	return 7
}

P_li4 :: struct {
	x: int,
	y: [2]int,
}

g_li5 :: proc(i: ^int) -> int {
	i^ += 1
	return i^
}

E_li6 :: enum {
	A,
	B,
}

odin_t1 :: proc(odin_x: int) -> int {
	n := 0
	a, b := p(&n)
	return a + b + odin_x
}

p :: proc(n: ^int) -> (int, int) {
	n^ += 1
	return n^, 2
}

u :: proc(odin_t1: int) -> int {
	n := 1
	outer: for i in 0 ..< 3 {
		for j in 0 ..< 3 {
			if j == 1 do continue outer
			n += odin_t1
		}
	}
	return n
}

f :: proc(x: []$T) -> int {return int(x[0])}
f_i64 :: proc(x: []int) -> int {return x[1]}
f_int :: proc(x: int) -> int {
	f_i64 := x
	return f_i64 + f([]i64{100})
}

w :: proc(a: []int) {a[0] += 7}
r :: proc(a: []int) {}
o1 :: proc(a: []int) {
	if a[0] > 0 {
		w :: proc(a: []int) {a[0] += 100}
		w(a)
	}
	w(a)
}

o2 :: proc(a: []int) {
	{
		h(a)
		h :: proc(a: []int) {w(a)}
	}
	h :: proc(a: []int) {}
	h(a)
}

o3 :: proc(a: []int) {
	k :: w
	k(a)
	{
		k :: r
		k(a)
	}
}

o4 :: proc(a: []int, w: proc(a: []int)) {
	w(a)
	{
		w :: r
		w(a)
	}
}

E2_bs1 :: enum {
	A,
	C = 2,
	D = 5,
}

E2s_bs1 :: bit_set[E2_bs1;u8]
EW_bs1 :: enum {
	A = 0,
	B = 40,
	C = 63,
}

W_bs1 :: bit_set[EW_bs1;u64]

v_qu1 :: proc(q: quaternion128) -> f32 {return q.z}

o_gr1 :: proc(x: [2]i32) -> int {return 1}
t_gr1 :: proc(x: [$N]$Y) -> int {return N}
n_gr1 :: proc(x: $T) -> int where T == i32 {return 9}
g_gr1 :: proc {
	o_gr1,
	t_gr1,
}

k_gr1 :: proc {
	o_gr1,
	t_gr1,
	n_gr1,
}

w_gr1 :: proc(x: $T) -> int {return k_gr1(x)}

sum_gn1 :: proc(x: [$N]$T) -> int {
	s := 0
	for v in x do s += int(v)
	return s * 10 + N
}

first_gn1 :: proc(x: [$N]int, $M: int) -> [M]int {
	r: [M]int
	for i in 0 ..< min(N, M) do r[i] = x[i]
	return r
}

dot_gn1 :: proc(a: [$N]$T, b: [N]T) -> T {
	s: T
	for i in 0 ..< N do s += a[i] * b[i]
	return s
}

half_gn1 :: proc(x: [$N]$T) -> f32 {return N / 2 + 0.5 * N}

Ring_gn2 :: struct($T: typeid, $N: int) {
	items: [N]T,
	n:     int,
}

push_gn2 :: proc(r: ^Ring_gn2($T, $N), v: T) {
	r.items[r.n % N] = v
	r.n += 1
}

total_gn2 :: proc(r: Ring_gn2($T, $N)) -> int {
	s := 0
	for v in r.items do s += int(v)
	return s
}

Two_gn2 :: struct($K: int) {
	r: Ring_gn2(int, K),
	x: [K * 2]int,
}

make_ring_gn2 :: proc($T: typeid, $N: int) -> Ring_gn2(T, N) {
	r: Ring_gn2(T, N)
	return r
}

E_gn3 :: enum {
	A,
	B,
}

m_gn3 :: proc(x: int, $F: bool) -> int {
	when F {
		return x + 100
	} else {
		return x
	}
}

k_gn3 :: proc($V: E_gn3) -> int {
	when V == .B {
		return 7
	} else {
		return 8
	}
}

p_gn3 :: proc($F: f32) -> f32 {return F * 2}
s_gn3 :: proc($T: string) -> string {return T}
n_gn3 :: proc($N: int) -> int {
	when N < 0 {
		return -N * 2
	} else {
		return N
	}
}

G_gn3 :: struct($V: E_gn3, $B: bool) {
	x: int,
}

of_gn3 :: proc(g: G_gn3($V, $B)) -> int {
	when V == .B && B {
		return g.x * 2
	} else {
		return 0
	}
}

i_gn4 :: proc(c: ^[$N]int) -> int {
	c[0] = N
	return c[0]
}

nest_gn4 :: proc() -> int {
	L :: 4
	h :: proc(x: int) -> int {
		t: [L]int
		t[x] = L
		return t[x]
	}
	return h(3)
}

E_gn5 :: enum {
	A,
	B,
}

tr_gn5 :: proc(m: matrix[$R, $C]f32) -> f32 {
	s: f32
	for i in 0 ..< R do s += f32(R * C)
	return s
}

se_gn5 :: proc(x: [$K]$V) -> int {
	s := 0
	for v in x do s += int(v)
	return s
}

fib_gn5 :: proc($N: int) -> int {
	when N < 2 {
		return N
	} else {
		return fib_gn5(N - 1) + fib_gn5(N - 2)
	}
}

wh_gn5 :: proc(x: [$N]int) -> int where N == 4 {return N}
cl_gn5 :: proc(x: [$N]int) -> int {
	h :: proc(y: int) -> int {return y * 2}
	return h(N) + x[N - 1]
}

R_gn6 :: struct($T: typeid, $N: int) {
	x: [N]T,
}

a_gn6 :: proc(x: [3]int) -> int {return 1}
b_gn6 :: proc(x: [$N]int) -> int {return 2}
c_gn6 :: proc(x: R_gn6($T, $N)) -> int {return 3}
g_gn6 :: proc {
	a_gn6,
	b_gn6,
	c_gn6,
}

f_gn6 :: proc(x: int, $N: int) -> int {
	y: [N]int
	return i32len_gn6(y) + x
}

i32len_gn6 :: proc(x: [$N]int) -> int {return N}
h_gn6 :: proc(x: $T/[$N]$E) -> int {return N * int(x[0])}

shown_table_kn1 :: proc(shown_table_kn1_K: [2]int) -> int {
	K :: [2]int{1, 2}
	return K[0] * 10 + shown_table_kn1_K[0]
}

shown_table2_kn1 :: proc(shown_table2_kn1_K: [2]int) -> int {
	{
		K :: [2]int{3, 4}
		if K[0] != 3 do return 0
	}
	K :: [2]int{1, 2}
	return K[1] * 10 + shown_table2_kn1_K[1]
}

Base_og1 :: struct {
	v: int,
}

Inner_og1 :: struct {
	using b: Base_og1,
}

Outer_og1 :: struct {
	using i: Inner_og1,
}

one_og1 :: proc(x: Base_og1) -> int {return 1}
two_og1 :: proc(x: Inner_og1) -> int {return 2}
g_og1 :: proc {
	one_og1,
	two_og1,
}

w_og1 :: proc(x: $T) -> int {return g_og1(x)}

S_ll4 :: struct {
	l: [dynamic][2]int,
}

f_ll5 :: proc(n: int) -> [dynamic][2]int {
	r: [dynamic][2]int
	for i in 0 ..< n do append(&r, [2]int{i, i * 2})
	return r
}

g_ll5 :: proc(x: [dynamic][2]int) -> map[int][2]int {
	r: map[int][2]int
	for v, i in x do r[i] = v
	return r
}

H_ll5 :: struct {
	l: [dynamic][2]int,
}

h_ll5 :: proc() -> H_ll5 {return H_ll5{l = {{5, 6}}}}
k_ll5 :: proc() -> ([dynamic][2]int, int) {return {{7, 8}}, 1}

f_ll6 :: proc(n: ^int) -> [dynamic][2]int {
	n^ += 1
	r: [dynamic][2]int
	append(&r, [2]int{n^, 7})
	return r
}

g_ll6 :: proc(n: ^int) -> (r: [dynamic][3]int) {
	defer n^ = 9
	append(&r, [3]int{n^, 0, 0})
	return
}
