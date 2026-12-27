// What a view's state is after its types changed: cheetah/carry
package carry_test

import "core:mem"
import "core:slice"
import "core:testing"
import "core:time"
import "cheetah:carry"
import new "new"
import old "old"

stands :: proc(to, from: rawptr, to_type, from_type: carry.Info) -> string { s, lost := carry.value(to, from, to_type, from_type); assert(len(lost) == 0); return s }
info :: proc(T: typeid) -> carry.Info { return type_info_of(T) }

@(test)
what_can_stay :: proc(t: ^testing.T) {
	testing.expect(t, carry.same(info(old.Same), info(new.Same)))
	testing.expect(t, !carry.same(info(old.Other_Proc), info(new.Other_Proc)))
	testing.expect(t, !carry.same(info(old.Other_Target), info(new.Other_Target)))
	testing.expect_value(t, carry.stuck(info(new.Other_Proc), info(old.Other_Proc)), "act")
	testing.expect_value(t, carry.stuck(info(new.Proc_Of_State), info(old.Proc_Of_State)), "act")
	testing.expect_value(t, carry.stuck(info(new.State), info(old.State)), "")
	testing.expect_value(t, carry.stuck(info(new.Pointed), info(old.Pointed)), "")
	testing.expect(t, carry.hash(old.Same) == carry.hash(new.Same))
	testing.expect(t, carry.hash(old.Other_Proc) != carry.hash(new.Other_Proc))
	testing.expect(t, carry.hash(old.Team) != carry.hash(new.Team))
}

// What a pointer leads to can have other fields now: it's followed as far as that was carried too
@(test)
to_what_changed :: proc(t: ^testing.T) {
	Target :: old.Other_Target
	item: old.Item
	a, b := Target{&item}, new.Other_Target{}
	testing.expect_value(t, stands(&b, &a, info(new.Other_Target), info(Target)), "p")
	a.p = nil
	testing.expect_value(t, stands(&b, &a, info(new.Other_Target), info(Target)), "")
	s: old.State
	append(&s.items, old.Item{5, "five"}, old.Item{6, "six"})
	defer delete(s.items)
	s.chosen, s.link = &s.items[1], &s.first
	s.first.id = 3
	s.nodes = {&s.nodes, &s.items[0], 4}
	n: new.State
	testing.expect_value(t, stands(&n, &s, info(new.State), info(old.State)), "")
	defer delete(n.items)
	testing.expect(t, n.chosen == &n.items[1]); testing.expect_value(t, n.chosen.id, 6)
	testing.expect(t, n.link == &n.first); testing.expect_value(t, n.link.id, 3)
	testing.expect(t, n.nodes.next == &n.nodes); testing.expect(t, n.nodes.item == &n.items[0]); testing.expect_value(t, n.nodes.n, 4)
}

@(test)
by_names :: proc(t: ^testing.T) {
	a: old.State
	a.count, a.team, a.gone = 7, .Blue, "gone"
	a.by_team = {.Red = 1, .Green = 2, .Blue = 3}
	copy(a.buffer[:], "letters!")
	a.text, a.part = string(a.buffer[2:5]), a.buffer[4:]
	a.first = {1, "first"}
	a.place = &a.buffer[3]
	append(&a.items, old.Item{5, "five"}, old.Item{6, "six"})
	defer delete(a.items)
	b: new.State
	stands(&b, &a, info(new.State), info(old.State))
	defer delete(b.items)
	testing.expect_value(t, b.count, 7); testing.expect_value(t, b.team, new.Team.Blue); testing.expect_value(t, b.by_team, [new.Team]int{.Red = 1, .Green = 2, .Blue = 3, .Black = 0})
	testing.expect_value(t, b.added, [3]f64{}); testing.expect_value(t, b.first, new.Item{0, 1, "first"})
	testing.expect_value(t, len(b.items), 2); testing.expect_value(t, b.items[1], new.Item{0, 6, "six"})
	testing.expect_value(t, b.text, "tte"); testing.expect(t, raw_data(b.text) == &b.buffer[2]); testing.expect(t, raw_data(b.part) == &b.buffer[4] && len(b.part) == 4)
	testing.expect(t, b.place == &b.buffer[3])
	append(&b.items, new.Item{}) // It grows as any other
	testing.expect_value(t, b.items[0].name, "five")
}

@(test)
what_pointed_inside :: proc(t: ^testing.T) {
	a: old.Pointed
	a.a, a.spot = 1, {2, 3, 4}
	a.at, a.all = &a.spot[1], &a.spot
	append(&a.list, &a.spot[2], nil)
	defer delete(a.list)
	a.map_[5] = &a.spot[0]
	defer delete(a.map_)
	a.u = &a.spot[1]
	outside := old.Ring{&a.ring, 9}
	a.ring = {&outside, 8}
	b: new.Pointed
	stands(&b, &a, info(new.Pointed), info(old.Pointed))
	testing.expect_value(t, b.a, 1); testing.expect_value(t, b.spot, [3]f32{2, 3, 4})
	testing.expect(t, b.at == &b.spot[1]); testing.expect(t, b.all == &b.spot); testing.expect(t, b.list[0] == &b.spot[2] && b.list[1] == nil)
	testing.expect(t, b.map_[5] == &b.spot[0]); testing.expect(t, b.u.(^f32) == &b.spot[1])
	testing.expect(t, rawptr(b.ring.next) == &outside); testing.expect(t, rawptr(outside.next) == &b.ring) // Memory that's its own, and points back
}

@(test)
the_first_field :: proc(t: ^testing.T) {
	a := old.First{y = 8}
	a.p = &a.y
	b: new.First
	testing.expect_value(t, stands(&b, &a, info(new.First), info(old.First)), "")
	testing.expect(t, b.p == &b.y && b.p^ == 8)
	a.any_ = &a.y // The whole or its first field? Nothing says
	b = {}
	testing.expect_value(t, stands(&b, &a, info(new.First), info(old.First)), "any_")
}

@(test)
a_list_that_shrank :: proc(t: ^testing.T) {
	a := old.Shrinks{arr = {1, 2, 3, 4}, after = {8, 9}}
	a.two, a.none = a.arr[:2], a.arr[4:]
	b: new.Shrinks
	testing.expect_value(t, stands(&b, &a, info(new.Shrinks), info(old.Shrinks)), "")
	testing.expect(t, len(b.two) == 2 && raw_data(b.two) == &b.arr[0] && b.two[1] == 2 && len(b.none) == 0)
	a.s = a.arr[:]
	b = {}
	testing.expect_value(t, stands(&b, &a, info(new.Shrinks), info(old.Shrinks)), "s")
	testing.expect(t, raw_data(a.two) == &a.arr[0]) // Nothing was changed
	a.s = a.arr[1:3] // One of the two is gone
	b = {}
	testing.expect_value(t, stands(&b, &a, info(new.Shrinks), info(old.Shrinks)), "s")
}

@(test)
keys_that_point_inside :: proc(t: ^testing.T) {
	a: old.Keyed
	copy(a.buffer[:], "word")
	outside := 3
	a.m[&outside] = 1
	a.words[string(a.buffer[:])] = 5
	defer { delete(a.m); delete(a.words) }
	b: new.Keyed
	testing.expect_value(t, stands(&b, &a, info(new.Keyed), info(old.Keyed)), "")
	copy(a.buffer[:], "gone")
	testing.expect(t, b.m[&outside] == 1 && b.words["word"] == 5)
	copy(a.buffer[:], "word")
	a.m[&a.a] = 2
	b = {}
	testing.expect_value(t, stands(&b, &a, info(new.Keyed), info(old.Keyed)), "m")
}

@(test)
lists_of_a_fixed_size :: proc(t: ^testing.T) {
	a := old.Fixed{a = 6}
	append(&a.list, nil, &a.a)
	b: new.Fixed
	testing.expect_value(t, stands(&b, &a, info(new.Fixed), info(old.Fixed)), "")
	testing.expect(t, len(b.list) == 2 && b.list[1] == &b.a)
}

@(test)
what_cant_be_kept_is_said :: proc(t: ^testing.T) {
	a := old.Changes{u = 9, u2 = f32(1.5), wide = 17, narrow = 300, fits = -7, scalar = 2, set = {.A, .C}, small = {.A}, gone = .B, deep = {3}, minus = -2}
	append(&a.fixed, 4, 5)
	b: new.Changes
	field, lost := carry.value(&b, &a, info(new.Changes), info(old.Changes))
	testing.expect_value(t, field, "")
	testing.expect_value(t, b.u, 9); testing.expect_value(t, b.wide, 17); testing.expect_value(t, b.fits, -7); testing.expect_value(t, b.minus, -2)
	testing.expect_value(t, b.set, bit_set[new.Flag]{.A, .C}); testing.expect_value(t, b.small, bit_set[new.Flag; u16]{.A})
	testing.expect(t, len(b.fixed) == 2 && b.fixed[1] == 5)
	testing.expect(t, b.u2 == nil && b.narrow == 0 && b.scalar == {} && b.gone == .New)
	expected := []string{"u2", "narrow", "scalar", "gone", "deep.inner"}
	testing.expect_value(t, len(lost), len(expected))
	for name in expected { found := false; for l in lost do if l == name do found = true; testing.expectf(t, found, "%s isn't in %v", name, lost) }
	b = {}
	a.set = {.A, .B} // B is gone
	_, lost = carry.value(&b, &a, info(new.Changes), info(old.Changes))
	testing.expect(t, b.set == {.A} && len(lost) == len(expected) + 1)
}

// What no type tells of is found before anything is carried
@(test)
what_types_dont_tell :: proc(t: ^testing.T) {
	testing.expect_value(t, carry.unknown(info(old.Untold)), "deep.what"); testing.expect_value(t, carry.unknown(info(struct { a: int, t: map[int]typeid })), "t")
	testing.expect_value(t, carry.unknown(info(old.State)), ""); testing.expect_value(t, carry.unknown(info(any)), "?")
	testing.expect_value(t, carry.blurred(info(new.Blurred)), "one_of"); testing.expect_value(t, carry.blurred(info(struct { u: struct #raw_union { a: f32, b: u32 } })), "")
}

@(test)
columns :: proc(t: ^testing.T) {
	a := old.Columns{spot = {5, 6, 7}}
	three := make_soa(#soa[]old.Dot, 3)
	defer delete(three)
	for i in 0 ..< 3 do three[i] = {f32(i), &a.spot[i]}
	a.slice = three
	append_soa(&a.list, old.Dot{8, &a.spot[2]}, old.Dot{9, nil})
	defer delete(a.list)
	a.fixed[1] = {3, &a.spot[1]}
	a.first = &a.fixed[1]
	b: new.Columns
	testing.expect_value(t, stands(&b, &a, info(new.Columns), info(old.Columns)), "")
	for i in 0 ..< 3 { testing.expect_value(t, b.slice[i].x, f32(i)); testing.expect(t, b.slice[i].at == &b.spot[i]) }
	testing.expect(t, len(b.list) == 2 && b.list[0].at == &b.spot[2] && b.list[1].at == nil && b.list[1].x == 9)
	testing.expect(t, b.fixed[1].at == &b.spot[1] && b.fixed[1].x == 3)
	testing.expect(t, b.first == &b.fixed[1] && b.first.x == 3)
}

@(test)
bits_and_many :: proc(t: ^testing.T) {
	a := old.Bits{n = 4}; a.b.a = 3; a.b.c = 9
	b: new.Bits
	_, lost := carry.value(&b, &a, info(new.Bits), info(old.Bits)) // Other widths are another type, and it's said
	testing.expect(t, b.n == 4 && b.b.a == 0 && b.b.c == 0 && len(lost) == 1 && lost[0] == "b")
	beyond := [2]i32{1, 2}
	m := old.Many{a = 1, spot = {1, 2, 3, 4}}
	m.many, m.outside = raw_data(m.spot[2:]), raw_data(beyond[:])
	n: new.Many
	testing.expect_value(t, stands(&n, &m, info(new.Many), info(old.Many)), "")
	testing.expect(t, n.many == raw_data(n.spot[2:]) && n.none == nil && n.outside == raw_data(beyond[:]))
}

// Two fields with one list go on with one, and a text ends where it did
@(test)
one_list_twice :: proc(t: ^testing.T) {
	A :: struct { list, same: [dynamic]i32 }
	B :: struct { list, same: [dynamic]i64 }
	a: A; b: B
	append(&a.list, 4, 5)
	a.same = a.list
	testing.expect_value(t, stands(&b, &a, info(B), info(A)), "")
	testing.expect(t, raw_data(b.list) == raw_data(b.same) && len(b.same) == 2 && b.same[1] == 5)
	delete(b.list)
	A2 :: struct { short, long: [dynamic]i32 } // The first knows of fewer than there are
	B2 :: struct { short, long: [dynamic]i64 }
	c := A2{a.list, a.list}; d: B2
	resize(&c.short, 1)
	testing.expect_value(t, stands(&d, &c, info(B2), info(A2)), "")
	testing.expect(t, raw_data(d.short) == raw_data(d.long) && len(d.short) == 1 && len(d.long) == 2 && d.long[1] == 5)
	delete(d.long)
	delete(a.list)

	E :: struct { buf: [6]u8, name: cstring }
	F :: struct { buf: [2]u8, other: [6]u8, name: cstring }
	G :: struct { more: int, buf: [6]u8, name: cstring }
	e: E; f: F; g: G
	copy(e.buf[:], "hello")
	e.name = cstring(raw_data(e.buf[:]))
	testing.expect_value(t, stands(&f, &e, info(F), info(E)), "name")
	testing.expect_value(t, stands(&g, &e, info(G), info(E)), "")
	testing.expect(t, g.name == "hello" && rawptr(g.name) == rawptr(&g.buf))

	N :: struct { n: f64, more: i32 }
	M :: struct { n: f32, more: i32 }
	n := N{1e100, 3}; m: M
	_, lost := carry.value(&m, &n, info(M), info(N))
	testing.expect(t, len(lost) == 1 && lost[0] == "n" && m == M{0, 3})
}

@(test)
the_same_bytes_that_mean_another_thing :: proc(t: ^testing.T) {
	Old_Mode :: enum { Gone, Present }
	New_Mode :: enum { Other, Present }
	Old_Wide :: enum u64 { X = 0x8000000000000000, Y = 4 }
	New_Wide :: enum u64 { X = 3, Y = 8 }
	Old :: struct { mode, kept: Old_Mode, big, fine: f64, wide: Old_Wide, one, two: union { int, i64, bool }, only: union { int }, on: union { bool, b8 } }
	New :: struct { mode, kept: New_Mode, big, fine: f32, wide: New_Wide, one, two: union { bool, i64, int }, only: union { i64 }, on: union { b8, bool } }
	old := Old{.Gone, .Present, max(f64), 1.5, .X, int(19), i64(20), int(21), true}
	new: New
	stands, lost := carry.value(&new, &old, type_info_of(New), type_info_of(Old))
	testing.expect_value(t, stands, "")
	testing.expect(t, slice.equal(lost, []string{"mode", "big"}))
	testing.expect(t, new == New{.Other, .Present, 0, 1.5, .X, int(19), i64(20), i64(21), true})
}

@(test)
a_long_chain :: proc(t: ^testing.T) {
	Node :: struct { next: ^Node, number: int }
	Old :: struct { first: Node, last: ^Node }
	New :: struct { more: int, first: Node, last: ^Node }
	nodes := make([]Node, 200_000)
	defer delete(nodes)
	old: Old
	old.first.next = &nodes[0]
	for &n, i in nodes do n = {&nodes[i + 1] if i + 1 < len(nodes) else &old.first, i}
	old.last = &nodes[len(nodes) - 1]
	new: New
	stands, lost := carry.value(&new, &old, type_info_of(New), type_info_of(Old))
	testing.expect_value(t, stands, "")
	testing.expect_value(t, len(lost), 0)
	testing.expect(t, new.first.next == &nodes[0] && new.last == &nodes[len(nodes) - 1])
	testing.expect(t, new.last.next == &new.first) // The end of the chain leads back into the state
}

@(test)
things_of_no_size :: proc(t: ^testing.T) {
	Nothing :: struct {}
	Old :: struct { to: ^Nothing, one, two: [dynamic]Nothing, end: Nothing }
	New :: struct { to: ^Nothing, more: int, one, two: [dynamic]int, end: Nothing }
	old: Old
	new: New
	old.to = &old.end
	append(&old.one, Nothing{})
	append(&old.two, Nothing{}, Nothing{})
	defer { delete(old.one); delete(old.two); delete(new.one); delete(new.two) }
	stands, lost := carry.value(&new, &old, type_info_of(New), type_info_of(Old))
	testing.expect_value(t, stands, "")
	testing.expect_value(t, len(lost), 0)
	testing.expect(t, new.to == &new.end)
	testing.expect(t, len(new.one) == 1 && len(new.two) == 2 && raw_data(new.one) != raw_data(new.two))
}

@(test)
an_arena_that_moves_less_than_a_whole_line :: proc(t: ^testing.T) {
	Wide :: struct #align(32) { n: int }
	Old :: struct #align(64) { bytes: [512]u8, arena: mem.Arena, list: [dynamic]Wide }
	By_8 :: struct #align(64) { more: u64, bytes: [512]u8, arena: mem.Arena, list: [dynamic]Wide }
	By_64 :: struct #align(64) { more: [8]u64, bytes: [512]u8, arena: mem.Arena, list: [dynamic]Wide }
	old: Old
	mem.arena_init(&old.arena, old.bytes[:])
	old.list = make([dynamic]Wide, 0, 2, mem.arena_allocator(&old.arena))
	append(&old.list, Wide{42}, Wide{43})
	by_8: By_8
	stands, _ := carry.value(&by_8, &old, type_info_of(By_8), type_info_of(Old))
	testing.expect_value(t, stands, "list")
	by_64: By_64
	stands, _ = carry.value(&by_64, &old, type_info_of(By_64), type_info_of(Old))
	testing.expect_value(t, stands, "")
	testing.expect(t, uintptr(raw_data(by_64.list)) % 32 == 0 && by_64.list[1].n == 43 && raw_data(by_64.list) != raw_data(old.list))
}

// A tree has lists of itself, and both its type and its values change
@(test)
a_tree :: proc(t: ^testing.T) {
	A :: struct { n: i32, under: [dynamic]A }
	B :: struct { name: string, n: i64, under: [dynamic]B }
	a := A{n = 1}
	append(&a.under, A{n = 2}, A{n = 3})
	append(&a.under[1].under, A{n = 4})
	b: B
	testing.expect_value(t, carry.stuck(info(B), info(A)), "")
	testing.expect_value(t, stands(&b, &a, info(B), info(A)), "")
	testing.expect(t, b.n == 1 && len(b.under) == 2 && b.under[0].n == 2 && b.under[1].n == 3 && len(b.under[1].under) == 1 && b.under[1].under[0].n == 4)
	delete(a.under[1].under); delete(a.under)
	delete(b.under[1].under); delete(b.under)
}

// When something shows only at the end that's in the way, what was made until then is freed: the tests count what's left
@(test)
nothing_is_left_of_a_try :: proc(t: ^testing.T) {
	A :: struct { list: [dynamic]i32, gone: int, p: ^int }
	B :: struct { list: [dynamic]i64, p: ^int }
	a: A; b: B
	append(&a.list, 42)
	a.p = &a.gone
	testing.expect_value(t, stands(&b, &a, info(B), info(A)), "p")
	testing.expect(t, a.p == &a.gone && a.list[0] == 42)
	delete(a.list)
}

// Where a set's first bit is depends on what it's of, and whether its integer is named
@(test)
sets_of_all_kinds :: proc(t: ^testing.T) {
	F :: enum { A = 3, B = 5 }
	A :: struct { p: bit_set[3..=5], n: bit_set[F], e: bit_set[3..=5; u8], q: bit_set[F; u8], high: bit_set[8..=10], far: bit_set[8..=10; u8], after: u8 }
	B :: struct { p: bit_set[3..=5; u8], n: bit_set[F; u8], e: bit_set[2..=6; u16], q: bit_set[F], high: bit_set[8..=11; u8], far: bit_set[0..=15], after: u8, more: int }
	a := A{{3, 5}, {.A}, {3, 4}, {.A, .B}, {8, 10}, {9}, 7}
	b: B
	testing.expect_value(t, stands(&b, &a, info(B), info(A)), "")
	testing.expect_value(t, b, B{{3, 5}, {.A}, {3, 4}, {.A, .B}, {8, 10}, {9}, 7, 0})
}

// Two packages' types of one name, in a union that has them the other way round, and an enum that has no such number
@(test)
which_of_two :: proc(t: ^testing.T) {
	Way :: enum u8 { North, South }
	A :: struct { u: union { old.Piece, new.Piece }, way, way2: int, first: union #no_nil { int, bool } }
	B :: struct { u: union { new.Piece, old.Piece }, way, way2: Way, first: union #no_nil { string, bool } }
	a := A{old.Piece{42}, 1, 42, 0}
	b: B
	at, lost := carry.value(&b, &a, info(B), info(A))
	testing.expect_value(t, at, "")
	piece, is := b.u.(old.Piece)
	testing.expect(t, is && piece.n == 42)
	testing.expect(t, b.way == .South && b.way2 == .North)
	testing.expect_value(t, len(lost), 2)
	if len(lost) == 2 do testing.expect(t, lost[0] == "way2" && lost[1] == "first")
	testing.expect(t, carry.hash(matrix[2, 2]f32) != carry.hash(#row_major matrix[2, 2]f32))
}

// Thousands of lists that are made anew, with a pointer to each, take no time that anyone would notice
@(test)
many_lists :: proc(t: ^testing.T) {
	A :: struct { lists: [dynamic][dynamic]i32, to: [dynamic]^[dynamic]i32 }
	B :: struct { lists: [dynamic][dynamic]i64, to: [dynamic]^[dynamic]i64 }
	N :: 20000
	a: A; b: B
	a.lists = make([dynamic][dynamic]i32, N)
	for &l, i in a.lists do append(&l, i32(i))
	for &l in a.lists do append(&a.to, &l)
	start := time.tick_now()
	testing.expect_value(t, stands(&b, &a, info(B), info(A)), "")
	took := time.duration_seconds(time.tick_since(start))
	testing.expectf(t, took < 2, "it took %.2f s", took)
	testing.expect(t, len(b.lists) == N && b.lists[N - 1][0] == N - 1 && len(b.to) == N && b.to[N - 1] == &b.lists[N - 1])
	for l in a.lists do delete(l)
	for l in b.lists do delete(l)
	delete(a.lists); delete(b.lists); delete(a.to); delete(b.to)
}
