#+feature dynamic-literals
package language

import "cheetah:sim"

// Constants, scopes, `when` and generics whose constants matter: the fifth review's

// Which of a group is called
by_array :: proc(x: [$N]$T) -> i32 { return 1 }
by_slice :: proc(x: $U/[]$E) -> i32 { return 2 }
by_shape :: proc{by_array, by_slice}
shape_of :: proc(x: $V) -> i32 { return by_shape(x) }
sliced :: proc(x: ^[3]i32) -> i32 { return by_shape(x[:]) }
any_of :: proc(x: $T) -> i32 { return 1 }
list_of :: proc(x: []$E) -> i32 { return 2 }
by_any_list :: proc{any_of, list_of}
list_shape :: proc(x: $V) -> i32 { return by_any_list(x) }
is_slice :: proc(x: $U/[]$E) -> bool { return U == []E }

number_i32 :: proc($N: i32) -> i32 { return 1 }
number_f32 :: proc($N: f32) -> i32 { return 1 }
number_int :: proc($N: int) -> i32 { return 1 }
plain_f32 :: proc(x: f32) -> i32 { return 2 }
plain_i32 :: proc(x: i32) -> i32 { return 2 }
plain_int :: proc(x: int) -> i32 { return 2 }
plain_any :: proc(x: $T) -> i32 { return 2 }
pick_a :: proc{number_i32, plain_f32}
pick_b :: proc{number_f32, plain_i32}
pick_c :: proc{number_i32, plain_int}
pick_d :: proc{number_i32, plain_any}
pick_e :: proc{number_int, plain_int}
pick_f :: proc{number_f32, plain_any}
picks :: proc(out: ^Out, x: $T) {
	say(out, "pick a", pick_a(2.0)*10 + pick_a(2)); say(out, "pick b", pick_b(2.0)*10 + pick_b(2)); say(out, "pick c", pick_c(2.0)*10 + pick_c(2))
	say(out, "pick d", pick_d(2.0)*10 + pick_d(2)); say(out, "pick e", pick_e(2.0)*10 + pick_e(2)); say(out, "pick f", pick_f(2.0)*10 + pick_f(2))
}

// A `$F: f32` is what was written, until something is worked out with it
whole :: proc($F: f32) -> i64 { return i64(F) }
whole_64 :: proc($F: f64) -> i64 { return i64(F) }
wide :: proc($F: f32) -> f64 { return f64(F) }
is_tenth :: proc($F: f32) -> bool { return F == 0.1 }
of_flag :: proc($B: bool) -> bool { return B }
unrounded :: proc(out: ^Out, $F: f32) {
	K :: F; K2 : f32 : F; K3 :: f32(F); K4 :: F + 0; K5 :: -F
	say(out, "alias", i64(K)); say(out, "typed", i64(K2)); say(out, "cast", i64(K3)); say(out, "sum", i64(K4)); say(out, "negated", i64(K5)); say(out, "plus", i64(+F))
	say(out, "one more", i64(F + 1)); say(out, "one less", i64(F - 1.0)); say(out, "times", f64(F * 3)); say(out, "max", i64(max(F, 1))); say(out, "abs", i64(abs(F))); say(out, "chosen", i64(F if true else 1))
	say(out, "same", F == 16777217.0); say(out, "more", F > 16777216.0); say(out, "passed", whole(F)); say(out, "passed negated", whole(-F)); say(out, "through f64", whole_64(f64(F)))
	x: f32 = F; say(out, "variable", x); say(out, "variable is it", x == F)
}

// Scopes
seen_by_its_own :: proc($N: i32) -> i32 {
	h :: proc(v: i32 = N) -> i32 { return v }
	{ N :: 5; k :: h; if false do return k() + N }
	return h()
}
in_if :: proc($N: int) -> int { if N :: 7; true { a: [N]i32; return len(a) }; return 0 }
in_switch :: proc($N: int) -> int { switch N :: 7; N { case 3: return 30; case 7: return 70 }; return N }
in_for :: proc($N: int) -> int { n := 0; for N :: 7; n < N; { n += 1 }; return n }
on_the_way :: proc($N: int) -> int {
	switch N {
	case 3: N :: 5; if N == 0 do return N; fallthrough
	case 4: return N
	}
	return 0
}
when_after :: proc($N: int) -> int {
	K :: 2
	{ when N == 3 { a: [K]i32; K :: 5; return len(a) } else when N == 4 { K :: 6; return K } }
	return K
}
when_before :: proc($N: int) -> int { a: [K]i32; when N == 3 { K :: 4 } else { K :: 5 }; return len(a) }
when_chosen :: proc($N: int) -> int { SMALL :: N < LIMIT; LIMIT :: 4; when SMALL { helper :: proc() -> int { return 1 }; return helper() + LIMIT } else { return LIMIT } }
@(private="file") gone_from :: proc(leave: bool) -> i32 {
	n: i32
	outer: { when true { defer n += 100; if leave do break outer; n += 1 }; n += 10 }
	return n
}
gone_from_case :: proc(out: ^Out, k: i32) -> (n: i32) {
	switch k {
	case 1: when true { if k == 1 do break; n += 1 }; n += 10
	case 2: when size_of(int) == 8 || true { defer n += 5 }; n *= 2
	}
	return
}
own_name :: proc() -> int { N :: 7; h :: proc($N: int) -> int { return N }; return h(5)*10 + N }

// Types without names, in generic procedures
own_enum :: proc($N: int) -> int { e: enum { A = N, B }; e = .B; b := int(e); e = .A; return int(e)*10 + b }
own_union :: proc($N: int) -> int { u: union { [N]i32, i32 } = [N]i32{}; v, ok := u.([N]i32); return len(v) if ok else -1 }

Crowded :: struct { out, out_, in_, ref, ref_, ref__: i32 }
Crowd :: enum { out, out_, ref, base_, base }

writes_nine :: proc(a: []i32) { a[2] += 9 }
through_alias :: proc(a: []i32, $w: proc(a: []i32)) { k :: w; p :: k; p(a) }

scopes :: proc(out: ^Out) {
	say(out, "array", shape_of([3]i32{})); three := [3]i32{1, 2, 3}; say(out, "sliced", sliced(&three)); say(out, "list", list_shape([dynamic]i32{1})); say(out, "array 2", list_shape([3]i32{}))
	say(out, "is slice", is_slice(three[:]))
	picks(out, 1)
	say(out, "whole", whole(16777217.0) - whole(16777216.0)); say(out, "whole 64", whole_64(9007199254740993.0)); say(out, "wide", wide(0.1)); say(out, "tenth", is_tenth(0.1))
	F :: 0.1; say(out, "exact", of_flag(F == 0.1)); THIRD :: 1.0/3; thirds: [int(THIRD*3)]i32; say(out, "thirds", len(thirds))
	unrounded(out, 16777217.0)
	say(out, "its own", seen_by_its_own(3)); say(out, "if", in_if(3)); say(out, "switch", in_switch(3)); say(out, "for", in_for(3)); say(out, "on the way", on_the_way(3))
	say(out, "when after", when_after(3)*100 + when_after(4)*10 + when_after(9)); say(out, "when before", when_before(3)*10 + when_before(4)); say(out, "when chosen", when_chosen(3)*10 + when_chosen(9))
	say(out, "gone", gone_from(true)); say(out, "not gone", gone_from(false)); say(out, "case", gone_from_case(out, 1)*100 + gone_from_case(out, 2)); say(out, "own name", own_name())
	say(out, "enums", own_enum(2)*1000 + own_enum(3)); say(out, "unions", own_union(2)*10 + own_union(3))
	say(out, "braces", sim.substring("a{1}b", 1, 3)); say(out, "braces in", sim.contains("a{1}b{0}", "{0}")); say(out, "at", sim.index_of("x{0*}{T}", "{T}"))
	c := Crowded{out = 1, out_ = 2, in_ = 3, ref = 4, ref_ = 5, ref__ = 6}; c.out_ += 10; say(out, "crowded", c.out*100000 + c.out_*1000 + c.in_*100 + c.ref*10 + c.ref_ + c.ref__)
	who := Crowd.out_; say(out, "crowd", who == .out_ && who != .out); say(out, "crowd name", sim.format("%v %v %v", who, Crowd.base, Crowd.base_))
	say(out, "of zeros", ([3]i32{})[2]); say(out, "x of zeros", ([2]i32{}).x); say(out, "y of two", ([2]i32{5, 6}).y); n: i32; for v in ([3]i32{}) do n += v + 1; say(out, "over zeros", n)
	through_alias(three[:], writes_nine); say(out, "alias writes", three[2])
}
