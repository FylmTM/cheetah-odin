// Lists that share their room, and ones that have less of it now
package carry_test

import "core:slice"
import "core:testing"
import "cheetah:carry"
import "new"
import "old"

@(test)
as_long_as_the_longest :: proc(t: ^testing.T) {
	A :: struct { all, small: [dynamic]i32 }
	B :: struct { all, small: [dynamic]u8 }
	C :: struct { small, all: [dynamic]u8 }
	a: A; b: B; c: C
	append(&a.all, 7, -1)
	a.small = a.all
	resize(&a.small, 1)
	defer delete(a.all)
	converts(t, &b, &a, {"all"}) // What small has of it is all there
	converts(t, &c, &a, {"all"})
	defer { delete(b.all); delete(c.all) }
	testing.expect(t, raw_data(b.all) == raw_data(b.small) && slice.equal(b.all[:], []u8{7, 0}) && slice.equal(b.small[:], []u8{7}))
	testing.expect(t, raw_data(c.all) == raw_data(c.small) && slice.equal(c.all[:], []u8{7, 0}) && slice.equal(c.small[:], []u8{7}))
}

// The one with more of them is found inside of the list's own elements, and the other way round
@(test)
longest_inside :: proc(t: ^testing.T) {
	Old :: struct { of: [dynamic]i32 }
	New :: struct { more: int, of: [dynamic]i64 }
	A :: struct { first: [dynamic]i32, rows: [dynamic]Old, last: [dynamic]i32 }
	B :: struct { first: [dynamic]i64, rows: [dynamic]New, last: [dynamic]i64 }
	a: A; b: B
	append(&a.first, 1, 2, 3)
	append(&a.rows, Old{a.first}, Old{a.first})
	a.last = a.first
	resize(&a.first, 1)
	resize(&a.rows[0].of, 2)
	defer { delete(a.first); delete(a.rows) }
	converts(t, &b, &a)
	defer { delete(b.first); delete(b.rows) }
	testing.expect(t, slice.equal(b.first[:], []i64{1}) && slice.equal(b.rows[0].of[:], []i64{1, 2}) && slice.equal(b.rows[1].of[:], []i64{1, 2, 3}) && slice.equal(b.last[:], []i64{1, 2, 3}))
	testing.expect(t, raw_data(b.first) == raw_data(b.last) && raw_data(b.first) == raw_data(b.rows[0].of) && raw_data(b.first) == raw_data(b.rows[1].of))
}

@(test)
cleared_ones_share :: proc(t: ^testing.T) {
	A :: struct { a, b, alone: [dynamic]i32 }
	B :: struct { a, b, alone: [dynamic]i64 }
	a: A; b: B
	append(&a.a, 7, 9)
	append(&a.alone, 1)
	clear(&a.a); clear(&a.alone)
	a.b = a.a
	defer { delete(a.a); delete(a.alone) }
	converts(t, &b, &a)
	append(&b.a, 6); append(&b.b, 8); append(&b.alone, 5)
	defer { delete(b.a); delete(b.alone) }
	testing.expect(t, raw_data(b.a) == raw_data(b.b) && raw_data(b.a) != raw_data(b.alone) && slice.equal(b.a[:], []i64{8}))
}

@(test)
told_of_each :: proc(t: ^testing.T) {
	A :: struct { items: [2][dynamic]i32, copy: [dynamic]i32 }
	B :: struct { items: [2][dynamic]u8, copy: [dynamic]u8 }
	a: A; b: B
	append(&a.items[0], -1); append(&a.items[1], -2)
	a.copy = a.items[1]
	defer for it in a.items do delete(it)
	converts(t, &b, &a, {"items", "copy"})
	for it in b.items do delete(it)

	Row :: struct { x: [dynamic]i32 }
	Now :: struct { x: [dynamic]u8 }
	C :: struct { a, b: [dynamic]Row }
	D :: struct { a, b: [dynamic]Now }
	c: C; d: D
	resize(&c.a, 2)
	append(&c.a[1].x, -1)
	c.b = c.a
	resize(&c.b, 1)
	defer { delete(c.a[1].x); delete(c.a) }
	converts(t, &d, &c, {"a.x"}) // b hasn't the row that lost something
	delete(d.a[1].x); delete(d.a)
}

@(test)
less_room :: proc(t: ^testing.T) {
	Row :: struct { text: string, number: i32 }
	A :: struct { rows: [dynamic; 2]Row, selected: ^Row }
	B :: struct { rows: [dynamic; 1]Row, selected: ^Row }
	a: A; b: B
	append(&a.rows, Row{"first", 7}, Row{"last", 9})
	a.selected = &a.rows[0]
	converts(t, &b, &a, {"rows"})
	testing.expect(t, len(b.rows) == 1 && b.rows[0] == {"first", 7} && b.selected == &b.rows[0])
	a.selected = &a.rows[1]
	b = {}
	at, _ := carry.value(&b, &a, info(B), info(A)) // This one isn't there any more
	testing.expect_value(t, at, "selected")
}

// A union's types of one name, from two packages, that changed places
@(test)
whose_piece :: proc(t: ^testing.T) {
	Index :: enum { First, Second }
	own :: proc(t: ^testing.T, x: $X, $Y: typeid, loc := #caller_location) {
		A :: struct { held: union { X, Y } }
		B :: struct { more: int, held: union { Y, X } }
		a := A{held = x}
		b: B
		testing.expect(t, !carry.same(info(type_of(a.held)), info(type_of(b.held))), loc = loc)
		at, lost := carry.value(&b, &a, info(B), info(A))
		_, is := b.held.(X)
		testing.expectf(t, at == "" && len(lost) == 0 && is, "%v: %q %v %v", loc, at, lost, b.held)
	}
	fixed: [dynamic; 2]old.Piece
	append(&fixed, old.Piece{7})
	own(t, fixed, [dynamic; 2]new.Piece)
	own(t, [Index]old.Piece{.First = {7}, .Second = {9}}, [Index]new.Piece)
	own(t, struct { p: old.Piece }{{7}}, struct { p: new.Piece })
	A :: struct { held: union { map[int]old.Piece, map[int]new.Piece } }
	B :: struct { held: union { map[int]new.Piece, map[int]old.Piece } }
	testing.expect(t, !carry.same(info(A), info(B)))
}
