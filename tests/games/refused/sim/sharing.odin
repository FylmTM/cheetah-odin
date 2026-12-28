#+feature dynamic-literals
// What Odin shares and a match keeps apart, or the other way round
package refused

import "cheetah:sim"

Box :: struct {
	s: [dynamic]int,
}

both_of :: proc(a: []int, b: ^int) -> int {
	b^ += 9
	return a[0]
}

read_all :: proc(a: []int, n: int) -> int {return a[0] + n}
read_five :: proc(a: [5]int, n: int) -> int {return a[0] + n}
read_box :: proc(a: Box, n: int) -> int {return a.s[0] + n}
read_map :: proc(a: map[int]int, n: int) -> int {return a[0] + n}
bump_all :: proc(a: ^[5]int) -> int {
	a[0] += 1
	return 1
}

replace :: proc(a: ^[dynamic]int) -> int {
	a^ = {3, 4}
	return 5
}

add_int :: proc(a: ^int, b: int) {a^ += b}
truth :: proc(n: ^int) -> bool {
	n^ += 1
	return n^ == 1
}

named_overlap :: proc() -> int {
	a: [5]int
	return both_of(b = &a[0], a = a[:]) //! this call changes a variable that another argument gives it whole
}

later_list :: proc() -> int {
	a: [5]int
	return read_all(a[:], next(&a[0])) //! a later argument changes this
}

later_array :: proc() -> int {
	a: [5]int
	return read_five(a, next(&a[0])) //! a later argument changes this
}

later_box :: proc() -> int {
	a := Box{{1}}
	return read_box(a, next(&a.s[0])) //! a later argument changes this
}

later_map :: proc() -> int {
	a := map[int]int {
		0 = 1,
	}
	return read_map(a, next(&a[0])) //! a later argument changes this
}

later_whole :: proc() -> int {
	a: [5]int
	return read_all(a[:], bump_all(&a)) //! a later argument changes this
}

later_other :: proc() -> int {
	a, b: [5]int
	return read_all(a[:], next(&b[0]))
}

pointer_replaced :: proc() -> int {
	a := [dynamic]int{1, 2}
	p := &a[0]
	a = {3, 4}
	p^ = 9 //! p points into a, which may be another one
	return a[0]
}

pointer_grown :: proc() -> int {
	a := [dynamic]int{1, 2}
	p := &a[0]
	append(&a, 3)
	return p^ //! p points into a, which may be another one
}

pointer_map :: proc() -> int {
	a := map[int]int {
		0 = 1,
	}
	if p, ok := &a[0]; ok {
		a[1] = 2
		a = {
			0 = 4,
		}
		p^ = 9 //! p points into a, which may be another one
	}
	return a[0]
}

pointer_argument :: proc() -> int {
	a := [dynamic]int{1, 2}
	add_int(&a[0], replace(&a)) //! a later argument changes this
	return a[0]
}

pointer_in_loop :: proc() -> int {
	a := [dynamic]int{1, 2}
	p := &a[0]
	for i in 0 ..< 3 {
		p^ += i //! p points into a, which may be another one
		append(&a, i)
	}
	return a[0]
}

pointer_kept :: proc() -> int {
	a := [dynamic]int{1, 2}
	p := &a[0]
	if len(a) == 9 {
		append(&a, 3)
		return 0
	}
	if len(a) == 2 {
		append(&a, 1)
	} else {
		p^ = 4
	}
	return a[0]
}

spread_shares :: proc() -> int {
	a := [dynamic]Box{{{1}}}
	b: [dynamic]Box
	append(&b, ..a[:]) //! would share its memory
	a[0].s[0] = 7
	return b[0].s[0]
}

loop_shares :: proc() -> (n: int) {
	a := [dynamic]Box{{{1}}}
	for x in a { 	//! which the loop changes
		a[0].s[0] = 7
		n += x.s[0]
	}
	return
}

loop_shares_map :: proc() -> (n: int) {
	a := map[int]Box {
		0 = {{1}},
	}
	for _, x in a { 	//! which the loop changes
		a[0].s[0] = 7
		n += x.s[0]
	}
	return
}

defer_alias :: proc() -> [dynamic]int {
	a := [dynamic]int{1}
	p := &a[0]
	defer p^ = 7
	return a //! a defer changes a once it's given back
}

or_place :: proc() {
	a: [5]bool
	n := 0
	a[next(&n)] ||= true //! Odin works this place out twice
}

or_index :: proc() {
	a: [5]bool
	n := 0
	a[n] ||= truth(&n) //! what's on the right could change which place this is
}

map_literal :: proc() -> int {
	n := 0
	m := map[int]int {
		n = next(&n), //! the key could be changed before the element is put there
	}
	return m[0]
}

@(system)
all_shared :: proc(world: ^sim.World) {
	_ = named_overlap()
	_ = later_list()
	_ = later_array()
	_ = later_box()
	_ = later_map()
	_ = later_whole()
	_ = later_other()
	_ = pointer_replaced()
	_ = pointer_grown()
	_ = pointer_map()
	_ = pointer_argument()
	_ = pointer_in_loop()
	_ = pointer_kept()
	_ = spread_shares()
	_ = loop_shares()
	_ = loop_shares_map()
	_ = defer_alias()
	or_place()
	or_index()
	_ = map_literal()
}

// A list's element and a T? are changed as a copy that's put back, so nothing else may lead to the same one meanwhile
Shared_Part :: struct {
	m, other: Maybe(i32),
	l:        [dynamic]Shared_Slot,
	n:        i32,
}

Shared_Slot :: struct {
	x: i32,
}

@(singleton)
Shared_Sum :: struct {
	n: i32,
}

@(component)
Shared_C :: struct {
	part: Shared_Part,
	m:    Maybe(i32),
	n:    i32,
}

@(component)
Shared_D :: struct {
	n: i32,
}

@(row)
Shared_Row :: struct {
	entity: sim.Entity,
	c:      Shared_C,
}

@(row)
Shared_Other :: struct {
	entity: sim.Entity,
	_:      sim.With(Shared_C),
	d:      Shared_D,
}

shared_both :: proc(p: ^Maybe(i32), q: ^Shared_C) -> i32 {
	p^ = 5
	q.m = 3
	return p^.? or_else -1
}

shared_two :: proc(p, q: ^Maybe(i32)) {
	p^ = 5
	q^ = 3
}

shared_slot :: proc(p: ^Shared_Slot, q: ^Shared_Part) {
	p.x = 5
	q.n += p.x
}

shared_count :: proc(p: ^Maybe(i32), n: ^i32) {
	p^ = n^
	n^ += 1
}

shared_rows :: proc(p: ^Maybe(i32), rows: []Shared_Row) {
	p^ = i32(5)
	for r in rows do p^ = r.c.n
}

shared_others :: proc(p: ^Maybe(i32), rows: []Shared_Other) {
	p^ = i32(5)
	for r in rows do p^ = r.d.n
}

shared_deeper :: proc(world: ^sim.World, who: sim.Entity) {
	if q, ok := sim.edit(world, who, Shared_C); ok do q.m = 3
}

shared_world :: proc(p: ^Maybe(i32), world: ^sim.World, who: sim.Entity) {
	p^ = 5
	shared_deeper(world, who)
}

shared_elsewhere :: proc(p: ^Maybe(i32), world: ^sim.World, who: sim.Entity) {
	p^ = 5
	if q, ok := sim.edit(world, who, Shared_D); ok do q.n = 3
}

shared_first :: proc(p: ^Shared_Slot, list: []Shared_Slot) -> i32 {
	p.x = 5
	return list[0].x
}

shared_whole :: proc(p: ^Shared_C, list: []Shared_Slot) -> i32 {
	p.part.l[0].x = 5
	return list[0].x
}

shared_all :: proc(p: ^Shared_C, list: ..Shared_Slot) -> i32 {
	p.part.l[0].x = 5
	return list[0].x
}

shared_reads :: proc(list: []Shared_Slot, world: ^sim.World, who: sim.Entity) -> i32 {
	return list[0].x + sim.get(world^, who, Shared_C).n
}

shared_edits :: proc(list: []Shared_Slot, world: ^sim.World, who: sim.Entity) -> i32 {
	shared_deeper(world, who)
	return list[0].x
}

shared_asks :: proc(p: ^Maybe(i32), world: ^sim.World, who: sim.Entity) {
	p^ = 5
	if sim.has(world^, who, Shared_C) do p^ = 6
}

shared_helper :: proc(h, k: ^Shared_Part, c: ^Shared_C, n: ^i32) {
	shared_slot(&h.l[0], k) //! can be the same variable, by two ways to it
	shared_both(&h.m, c) //! can be the same variable, by two ways to it
	shared_count(&h.m, n)
	shared_two(&h.m, &k.other)
	shared_two(&h.m, &k.m) //! can be the same variable, by two ways to it
}

@(system)
shares_a_part :: proc(
	c: ^Shared_C,
	me: sim.Self,
	world: ^sim.World,
	rows: []Shared_Row,
	others: []Shared_Other,
	sum: ^Shared_Sum,
) {
	own, another: Shared_C
	shared_both(&own.m, c)
	shared_both(&c.m, &own)
	shared_count(&c.m, &c.n)
	shared_count(&c.m, &sum.n)
	shared_others(&c.m, others)
	shared_elsewhere(&c.m, world, me)
	shared_asks(&c.m, world, me)
	shared_rows(&c.m, rows) //! this leads to a Shared_C too
	shared_world(&c.m, world, me) //! gets a Shared_C from the World
	shared_world(&own.m, world, me)
	if q, ok := sim.edit(world, me, Shared_C); ok {
		_ = shared_both(&c.m, q) //! can be the same variable, by two ways to it
		shared_two(&c.m, &q.m) //! can be the same variable, by two ways to it
		shared_count(&c.m, &q.n)
		_ = shared_first(&c.part.l[0], q.part.l[:]) //! another argument can lead to this list too
		_ = shared_whole(c, q.part.l[:]) //! another argument can lead to this list too
		_ = shared_all(c, ..q.part.l[:]) //! another argument can lead to this list too
		_ = shared_whole(c, own.part.l[:])
		_ = shared_reads(q.part.l[:], world, me)
		_ = shared_edits(q.part.l[:], world, me) //! gets a Shared_C from the World
	}
	shared_helper(&c.part, &own.part, &another, &sum.n)
}
