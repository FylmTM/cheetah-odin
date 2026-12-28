#+feature dynamic-literals
// Procedures: generic ones, default and named arguments, several results, procedures as arguments.
package language

import "cheetah:sim"

Stack :: struct($T: typeid) {
	items: [dynamic]T,
	most:  i32,
}

Pair :: struct($A, $B: typeid) {
	a: A,
	b: B,
}

push :: proc(s: ^Stack($T), value: T) {
	append(&s.items, value)
	s.most = max(s.most, i32(len(s.items)))
}

top :: proc(s: Stack($T)) -> (value: T, ok: bool) {
	if len(s.items) == 0 do return
	return s.items[len(s.items) - 1], true
}

largest :: proc(a, b: $T) -> T {return a if a > b else b}
sum :: proc(list: []$T) -> (total: T) {
	for x in list do total += x
	return
}

index_of :: proc(list: []$T, value: T) -> int {
	for x, i in list {
		if x == value do return i

	}
	return -1
}

filter :: proc(list: []$T, keep: proc(x: T) -> bool) -> (result: [dynamic]T) {
	for x in list {
		if keep(x) do append(&result, x)

	}
	return
}

each :: proc(list: [dynamic]$T, state: ^$S, do_: proc(x: T, state: ^S)) {
	for x in list do do_(x, state)
}

pair :: proc(a: $A, b: $B) -> Pair(A, B) {return {a, b}}
kind_of :: proc($T: typeid) -> i32 {
	when T == i32 {
		return 1
	} else when T == f32 {
		return 2
	} else {
		return 3
	}
}

zero_of :: proc($T: typeid) -> T {
	z: T
	return z
}

swap :: proc(a, b: ^$T) {a^, b^ = b^, a^}

describe :: proc {
	describe_int,
	describe_pair,
	describe_text,
}

describe_int :: proc(x: i32) -> string {return "int"}
describe_pair :: proc(x, y: i32) -> string {return "pair"}
describe_text :: proc(x: string) -> string {return x}

even :: proc(x: i32) -> bool {return x % 2 == 0}

generics :: proc(out: ^Out) {
	s: Stack(i32)
	push(&s, 4)
	push(&s, 6)
	v, ok := top(s)
	say(out, "stack", v)
	say(out, "ok", ok)
	say(out, "most", s.most)
	f: Stack([2]f32)
	_, ok = top(f)
	say(out, "empty", ok)
	push(&f, [2]f32{1, 2})
	w, _ := top(f)
	say(out, "vectors", w)
	say(out, "largest", largest(i32(3), 5))
	say(out, "largest f32", largest(f32(3), 2.5))
	say(out, "sum", sum([]i32{1, 2, 3}))
	fs := [3]f32{0.5, 1, 2}
	say(out, "sum f32", sum(fs[:]))
	list := [dynamic]i32{5, 6, 7, 8}
	say(out, "index", index_of(list[:], 7))
	say(out, "no index", index_of(list[:], 70))
	evens := filter(list[:], even)
	say(out, "filter", evens[:])
	odds := filter(list[:], proc(x: i32) -> bool {
		return x % 2 == 1
	})
	say(out, "filter literal", odds[:])
	total: i64
	each(list, &total, proc(x: i32, state: ^i64) {
		state^ += i64(x)
	})
	say(out, "each", total)
	p := pair(i32(3), "three")
	say(out, "pair", p.b)
	say(out, "pair 2", p.a)
	say(out, "kind", kind_of(i32) * 100 + kind_of(f32) * 10 + kind_of(string))
	say(out, "zero", zero_of(f32))
	a, b := i32(1), i32(2)
	swap(&a, &b)
	say(out, "swap", a * 10 + b)
	say(out, "group", describe(5))
	say(out, "group 2", describe(5, 6))
	say(out, "group 3", describe("me"))
}

Mode :: enum {
	Slow,
	Fast,
}

defaults :: proc(a: i32, b: i32 = 7, mode := Mode.Fast) -> i32 {return a * 100 + b * 10 + i32(mode)}
many :: proc(first: i32, rest: ..i32) -> i32 {
	n := first
	for r in rest do n = n * 3 + r
	return n
}

three :: proc() -> (a: i32, b: f32, c: string) {return 1, 2.5, "c"}
named :: proc(x: i32) -> (double, half: i32) {
	double = x * 2
	half = x / 2
	if x > 10 {
		half = -1
		return
	}
	return double + 1, half
}

fib :: proc(n: i32) -> i32 {return n if n < 2 else fib(n - 1) + fib(n - 2)}
apply :: proc(x: i32, f: proc(x: i32) -> i32) -> i32 {return f(f(x))}
plus_one :: proc(x: i32) -> i32 {return x + 1}
note :: proc(log: ^[dynamic]i32, x: i32) -> i32 {
	append(log, x)
	return x
}

three_args :: proc(a, b, c: i32) -> i32 {return a * 100 + b * 10 + c}

calls :: proc(out: ^Out) {
	say(out, "defaults", defaults(1))
	say(out, "named", defaults(b = 2, a = 1))
	say(out, "enum", defaults(1, mode = .Slow))
	say(out, "many", many(1, 2, 3))
	say(out, "many none", many(1))
	list := [dynamic]i32{4, 5}
	say(out, "many spread", many(1, ..list[:]))
	a, b, c := three()
	say(out, "three", b)
	say(out, "three c", c)
	say(out, "three a", a)
	d, h := named(8)
	say(out, "named results", d * 100 + h)
	d, h = named(20)
	say(out, "named results 2", d * 100 + h)
	say(out, "fib", fib(15))
	say(out, "apply", apply(3, plus_one))
	say(out, "apply literal", apply(3, proc(x: i32) -> i32 {
			return x * x
		}))
	log: [dynamic]i32
	say(out, "order", three_args(note(&log, 1), note(&log, 2), note(&log, 3)))
	say(out, "order named", three_args(c = note(&log, 4), a = note(&log, 5), b = note(&log, 6)))
	x := note(&log, 7) - note(&log, 8) * note(&log, 9)
	say(out, "order sum", x)
	arr := [3]i32{note(&log, 10), note(&log, 11), note(&log, 12)}
	say(out, "order literal", arr[:])
	it := Item {
		count = note(&log, 13),
		id    = note(&log, 14),
	}
	say(out, "order struct", it.id - it.count)
	say(out, "log", log[:])
	n := i32(3)
	y := n + bump(&n, 4) + n
	say(out, "reads", y)
	z := largest(n, bump(&n, 1))
	say(out, "reads 2", z)
	say(out, "nested", three_args(fib(5), many(1, fib(4), 2), defaults(0, fib(3))))
	say(out, "pop in call", three_args(pop(&log), pop(&log), 0))
	g := [2]i32{pop(&log), i32(len(log))}
	say(out, "pop then len", g.x * 100 + g.y)
	hash: u32 = 2166136261
	for ch in "cheetah" {
		hash ~= u32(ch)
		hash *= 16777619
	}
	say(out, "fnv", hash)
}

text :: proc(out: ^Out) {
	s := "hé😀z"
	say(out, "count", sim.char_count(s))
	say(out, "letter", sim.char_at(s, 1))
	say(out, "contains", sim.contains(s, "é"))
	say(out, "find", sim.index_of(s, "z"))
	say(out, "none", sim.index_of(s, "q"))
	say(out, "part", sim.substring(s, 1, 2))
	say(out, "upper", sim.to_upper("abc"))
	say(out, "less", "abc" < "abd")
	say(out, "same", s == "hé😀z")
	n: i32
	for ch in s do n = n * 7 + i32(ch)
	say(out, "loop", n)
	say(out, "escape", "a\"b\\c{d}é\tq")
	say(out, "format", sim.format("%d|%.2f|%03d|%x|%%|%s|{x}|%c", 5, f32(1.005), 7, 255, "t", 'q'))
	say(out, "f64", sim.format("%.3f %.0f %f", 2.0 / 3, 2.5, f32(1) / 3))
	say(out, "negative", sim.format("%03d %d %.1f", -5, -7, f32(-0.25)))
	say(out, "big", sim.format("%d", min(i64)))
	say(out, "bool", sim.format("%v %t", true, false))
	v, ok := sim.parse_i32("12")
	say(out, "parse", v)
	say(out, "parse ok", ok)
	_, ok = sim.parse_i32("x")
	say(out, "parse no", ok)
	say(out, "raw", `a\n"b"`)
	say(out, "starts", sim.starts_with(s, "h"))
	say(out, "replace", sim.replace("a-b-a", "a", "cc"))
}

maths :: proc(out: ^Out) {
	x: f32 = -3
	for i in 0 ..< 12 {
		x += 0.537
		y := x * 1.37
		n: i64
		mix :: proc(n: ^i64, v: f32) {n^ = n^ * 31 + i64(transmute(i32)v)}
		mix(&n, sim.sin(x))
		mix(&n, sim.cos(x))
		mix(&n, sim.tan(x))
		mix(&n, sim.atan2(y, x))
		mix(&n, sim.exp(x))
		mix(&n, sim.floor(y))
		mix(&n, sim.ceil(y))
		mix(&n, sim.round(y))
		mix(&n, sim.sqrt(abs(y)))
		mix(&n, sim.pow(abs(x), y))
		mix(&n, sim.log(abs(x)))
		mix(&n, sim.lerp(x, y, 0.3))
		mix(&n, sim.frac(y))
		mix(&n, abs(x))
		mix(&n, min(x, y))
		mix(&n, max(x, y, 0))
		mix(&n, clamp(x, -1, 1))
		mix(&n, sim.sign(x))
		mix(&n, sim.smooth_step(-1, 1, x))
		mix(&n, sim.length([3]f32{x, y, 1}))
		mix(&n, sim.asin(sim.saturate(x)))
		say(out, "mix", n)
		say(out, "f64", sim.sin(f64(x)) + sim.exp(f64(y) * 0.1))
	}
	r := sim.random_seeded(77)
	say(out, "random", sim.next_int(&r))
	say(out, "random below", sim.next_int(&r, 10))
	say(out, "random float", sim.next_float(&r))
	say(out, "random range", sim.next_float(&r, 3, 5))
	say(out, "random direction", sim.next_direction2(&r))
	say(out, "random bool", sim.next_bool(&r))
	say(out, "noise", sim.perlin([2]f32{1.5, 2.5}))
}
