package carry_test

import "core:testing"
import "cheetah:carry"
import old "old"
import new "new"


@(test)
case_union_changes :: proc(t: ^testing.T) {
	U :: union { i16, f64, bool }
	V :: union { bool, u8, i16 }
	A :: struct { a, b, c, d: U }
	B :: struct { a, b, c, d: V }
	becomes(t, A{i16(-12), false, f64(2.5), nil}, B{i16(-12), false, nil, nil}, {"c"})
}

@(test)
case_maybe :: proc(t: ^testing.T) {
	A :: struct { a, b: Maybe(i32), c, d, e: union { bool, i32 } }
	B :: struct { a, b: union { f64, i32 }, c, d, e: Maybe(i32) }
	becomes(t, A{i32(0),nil,i32(34),false,nil}, B{i32(0),nil,i32(34),nil,nil}, {"d"})
}

@(test)
case_pointer_maybe :: proc(t: ^testing.T) {
	A :: struct { x: int, p, q: Maybe(^int) }
	B :: struct { more, x: int, p, q: Maybe(^int) }
	a := A{x=34}
	a.p = &a.x
	b: B
	converts(t, &b, &a)
	p, present := b.p.(^int)
	testing.expect(t, present && p == &b.x && b.x == 34 && b.q == nil && b.more == 0)
}

@(test)
case_no_nil :: proc(t: ^testing.T) {
	U :: union #no_nil { i32, bool, f32 }
	V :: union #no_nil { bool, i32 }
	A :: struct { a, b, c: U }
	B :: struct { a, b, c: V }
	becomes(t, A{i32(0),true,f32(4)}, B{i32(0),true,false}, {"c"})
}

@(test)
case_no_nil_removed_zero :: proc(t: ^testing.T) {
	A :: struct { x: union #no_nil { i16, bool } }
	B :: struct { x: union #no_nil { f32, bool } }
	becomes(t, A{i16(0)}, B{f32(0)}, {"x"})
}

@(test)
case_nil_to_no_nil :: proc(t: ^testing.T) {
	A :: struct { x: union { i32, bool } }
	B :: struct { x: union #no_nil { i32, bool } }
	becomes(t, A{nil}, B{i32(0)}, {"x"})
}

@(test)
case_union_packages :: proc(t: ^testing.T) {
	A :: struct { a, b: union { old.Piece, new.Piece, i32 } }
	B :: struct { a, b: union { new.Piece, old.Piece, i32 } }
	becomes(t, A{new.Piece{7}, old.Piece{0}}, B{new.Piece{7}, old.Piece{0}})
}

@(test)
case_union_removed_twin :: proc(t: ^testing.T) {
	A :: struct { x: union { old.Piece, new.Piece } }
	B :: struct { x: union { new.Piece } }
	a := A{old.Piece{7}}
	b: B
	converts(t, &b, &a, {"x"})
	if got, ok := b.x.(new.Piece); ok {
		testing.expectf(t, false, "expected nil, got state_new.Piece with n=%d", got.n)
	}
	testing.expect(t, b.x == nil)
	becomes(t, A{new.Piece{8}}, B{new.Piece{8}})
}

@(test)
case_union_changed_payload :: proc(t: ^testing.T) {
	A :: struct { x: union { old.Pair, int } }
	B :: struct { x: union { int, new.Pair } }
	becomes(t, A{old.Pair{3,5}}, B{new.Pair{3,5}})
}

Box :: struct($T: typeid) { n: T }

@(test)
case_union_generic_arms :: proc(t: ^testing.T) {
	A :: struct { x: union { Box(i32), Box(i64) } }
	B :: struct { x: union { Box(i64), Box(i32) } }
	becomes(t, A{Box(i32){7}}, B{Box(i32){7}})
	becomes(t, A{Box(i64){9}}, B{Box(i64){9}})
}

Review_Unit :: struct($Tag: typeid) { n: i32 }

@(test)
case_union_phantom_generic :: proc(t: ^testing.T) {
	A :: struct { x: union { Review_Unit(i32), Review_Unit(f32) } }
	B :: struct { x: union { Review_Unit(f32), Review_Unit(i32) } }
	becomes(t, A{Review_Unit(i32){7}}, B{Review_Unit(i32){7}})
}

@(test)
case_union_replaced_specialization :: proc(t: ^testing.T) {
	A :: struct { x: union { Box(i32), bool } }
	B :: struct { x: union { bool, Box(i64) } }
	becomes(t, A{Box(i32){7}}, B{nil}, {"x"})
}

@(test)
case_union_mixed_nil_tags :: proc(t: ^testing.T) {
	A :: struct { x, y: union #no_nil { i32, bool } }
	B :: struct { x, y: union { bool, i32 } }
	becomes(t, A{i32(0), false}, B{i32(0), false})
	becomes(t, B{true, i32(51)}, A{true, i32(51)})
}

// Behind a pointer or in a list the packages count as well
@(test)
case_union_wrapped_twins :: proc(t: ^testing.T) {
	one, two := old.Piece{7}, new.Piece{8}
	A :: struct { a, b: union { ^old.Piece, ^new.Piece }, c: union { [2]old.Piece, [2]new.Piece } }
	B :: struct { a, b: union { ^new.Piece, ^old.Piece }, c: union { [2]new.Piece, [2]old.Piece } }
	testing.expect(t, !carry.same(info(A), info(B)))
	a := A{&one, &two, [2]old.Piece{{1}, {2}}}
	b: B
	lost: []string
	if at := carry.stuck(info(B), info(A)); at == "" do at, lost = carry.value(&b, &a, info(B), info(A))
	else { testing.expect_value(t, at, "a"); return } // A union with addresses that changed is made anew
	testing.expect(t, b.a == &one); testing.expect(t, b.b == &two)
}
@(test)
case_union_twin_arrays :: proc(t: ^testing.T) {
	A :: struct { c, d: union { [2]old.Piece, [2]new.Piece } }
	B :: struct { c, d: union { [2]new.Piece, [2]old.Piece } }
	testing.expect(t, !carry.same(info(A), info(B)))
	becomes(t, A{[2]old.Piece{{1}, {2}}, [2]new.Piece{{3}, {4}}}, B{[2]old.Piece{{1}, {2}}, [2]new.Piece{{3}, {4}}})
}
