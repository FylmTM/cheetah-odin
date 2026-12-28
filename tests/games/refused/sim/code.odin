#+feature dynamic-literals
package refused

import "cheetah:sim"
import "core:fmt"
import "core:math"
import "core:math/rand"
import "core:slice"
import "core:strings"
import "core:time"

// Odin takes every line here, and a simulation takes none of those with `//!`: each has to be refused at that line,
// with that text. The rest has to be fine.

counter := 0
Cell :: struct {
	at:   [2]i32,
	list: [dynamic]i32,
}

Shape :: union {
	i32,
	f32,
}

Tone :: enum {
	Low,
	High,
}

Tones :: bit_set[Tone]
add_both :: proc(a, b: ^i32) {
	a^ += 1
	b^ += 1
}

next :: proc(n: ^int) -> int {
	n^ += 1
	return n^
}

next32 :: proc(n: ^i32) -> i32 {
	n^ += 1
	return n^
}

first_and :: proc(list: []i32, p: ^i32) -> i32 {
	p^ += 1
	return list[0]
}

fill :: proc(list: []i32, p: ^i32) {
	list[0] = p^
	p^ = 0
}

whole_and :: proc(c: Cell, p: ^i32) -> i32 {
	p^ += 1
	return c.at.x
}

make_cell :: proc() -> Cell {return {list = {1, 2}}}
tones_of :: proc(n: ^int) -> Tones {
	n^ += 1
	return {.Low}
}

apply :: proc(f: proc(x: i32) -> i32) -> i32 {return f(1)}
same :: proc(x: i32) -> i32 {return x}

outside :: proc() -> int {return counter} 	//! counter is a variable of the program
outside_2 :: proc() {counter += 1} 	//! counter is a variable of the program
allocates :: proc() -> i32 {
	p := new(i32) //! a simulation can't allocate by hand
	return p^
}

context_ :: proc() {
	a := context.allocator //! a simulation has no context
	_ = a
}

random :: proc() -> f32 {return rand.float32()} 	//! rand.float32 can't run in a match
maths :: proc(x: f32) -> f32 {return math.sin(x)} 	//! math.sin can't run in a match
clock :: proc() -> i64 {return time.now()._nsec} 	//! time.now can't run in a match
writes :: proc() {fmt.println("hello")} 	//! fmt.println can't run in a match
texts :: proc(a: string) -> string {return strings.to_upper(a)} 	//! strings.to_upper can't run in a match
sorts :: proc(list: ^[dynamic]i32) {slice.sort(list[:])} 	//! slice.sort can't run in a match

two_elements :: proc(a: ^[5]i32, i, j: int) {add_both(&a[i], &a[j])} 	//! can be the same variable
twice :: proc() {
	x: i32
	add_both(&x, &x) //! can be the same variable
}

part_and_whole :: proc() {
	c: Cell
	fill(c.list[:], &c.list[0]) //! can be the same variable
}

reads_and_changes :: proc(a: ^[5]i32) -> i32 {return first_and(a[:], &a[2])} 	//! this call changes a variable that another argument gives it whole
gives_and_changes :: proc() -> i32 {
	c := make_cell()
	return whole_and(c, &c.at.x) //! this call changes a variable that another argument gives it whole
}

apart :: proc(a: ^[5]i32) {
	add_both(&a[1], &a[2])
	v := [2]i32{1, 2}
	add_both(&v.x, &v.y)
}

shares :: proc() -> i32 {
	a := [dynamic]i32{1}
	b := a //! this list would share its memory
	b[0] = 2
	return a[0]
}

shares_in_struct :: proc(c: ^Cell) {
	d := c^ //! would share its memory
	d.list[0] = 1
}

shares_twice :: proc() -> ([dynamic]i32, [dynamic]i32) {
	x := [dynamic]i32{1}
	return x, x //! both results would have the memory of x
}

shares_later :: proc() -> [dynamic]i32 {
	x := [dynamic]i32{1}
	defer x[0] = 2
	return x //! a defer changes x once
}

shares_in_list :: proc(all: ^[dynamic][dynamic]i32) {
	one := [dynamic]i32{1}
	append(all, one) //! this list would share its memory
	one[0] = 5
}

map_key :: proc() -> i32 {
	m: map[int]i32
	i := 0
	m[i] = i32(next(&i)) //! the key could be changed before the element is put there
	return m[0]
}

map_key_2 :: proc() -> i32 {
	m: map[int]i32
	i := 0
	m[i] += i32(next(&i)) //! the key could be changed before the element is put there
	return m[0]
}

map_missing :: proc() {
	m: map[int][2]i32
	m[1] = {1, 2}
	fresh := m //! this map would share its memory
	_ = fresh
}

clamps :: proc() -> i32 {
	n: i32
	return clamp(next32(&n), next32(&n), 5) //! Odin works these out in an order of its own
}

not_utf8 :: proc() -> string {return "\xff"} 	//! text in a simulation is UTF-8
bell :: proc() -> string {return "\a"} 	//! can't hold this control character
indexes_text :: proc(s: string) -> u8 {return s[0]} 	//! Odin indexes a text by bytes
length_of_text :: proc(s: string) -> int {return len(s)} 	//! Odin's len counts a text's bytes
counts_in_text :: proc(s: string) -> (n: int) {
	for _, i in s do n = i //! Odin counts a text's bytes here
	return
}

pads :: proc(x: i32) -> string {return sim.format("%8d", x)} 	//! a match pads whole numbers with zeros alone
pads_hex :: proc(x: i32) -> string {return sim.format("%8x", x)} 	//! a match pads whole numbers with zeros alone
whole_struct :: proc(c: [2]i32) -> string {return sim.format("%v", c)} 	//! a match can't write a whole
too_few :: proc(x: i32) -> string {return sim.format("%d %d", x)} 	//! the format asks for more
too_many :: proc(x: i32) -> string {return sim.format("%d", x, x)} 	//! the format doesn't write this
huge :: proc() -> i64 {return ((1 << 80) << 60) >> 100} 	//! this can't be worked out

part_of_list :: proc(list: [dynamic]i32) -> i32 {return same_first(list[1:])} 	//! a simulation passes a list whole
same_first :: proc(list: []i32) -> i32 {return list[0]}
undefined :: proc() -> i32 {
	x: i32 = --- //! a simulation can't leave memory uninitialized
	x = 1
	return x
}

jump_table :: proc(which: bool) -> i32 {
	f := same //! a procedure
	if which do f = same
	return f(1)
}

callback_api :: proc() -> i32 {
	list := [dynamic]f32{1}
	return i32(len(list)) + apply(same)
}

raw :: proc(x: ^i32) -> uintptr {return uintptr(x)} 	//! a simulation has no type uintptr
size :: proc() -> int {return size_of(Cell)} 	//! a match has no size_of
moving_pointer :: proc() {
	a, b: i32
	p := &a //! a pointer in a simulation names one place for good
	p = &b
	p^ = 1
}

chosen_pointer :: proc(which: bool) {
	a, b: i32
	p := &a if which else &b //! a pointer in a simulation names one place
	p^ = 1
}

returned_pointer :: proc(a: ^[5]i32) -> ^i32 {return &a[0]} 	//! a simulation's procedure can't return a pointer
uses_it :: proc(a: ^[5]i32) {returned_pointer(a)^ = 1}
kept_slice :: proc(a: ^[5]i32) -> i32 {
	s := a[:] //! a simulation keeps no slices
	return s[0]
}

no_bits :: proc(x: f64) -> i64 {return transmute(i64)x} 	//! a simulation can't read a f64 as a i64
set_order :: proc() -> bool {
	n := 0
	return Tone.Low in tones_of(&n) //! this has to be a variable or a constant here
}

edits_or :: proc(world: ^sim.World, e: sim.Entity, x: bool) {
	if _, ok := sim.edit(world, e, Body); ok || x { 	//! the test of sim.edit begins with
		sim.print("here")
	}
}

edits_other_way :: proc(world: ^sim.World, e: sim.Entity, x: bool) {
	if _, ok := sim.edit(world, e, Body); x && ok { 	//! the test of sim.edit begins with whether the component is there
		sim.print("here")
	}
}

edits_loose :: proc(world: ^sim.World, e: sim.Entity) {
	body, ok := sim.edit(world, e, Body) //! sim.edit goes in the head of an `if`
	if ok do body.health = 1
}

edits_reading :: proc(world: sim.World, e: sim.Entity) {
	world := world //! there is one World
	if body, ok := sim.edit(&world, e, Body); ok do body.health = 1
}

edits_fine :: proc(world: ^sim.World, e: sim.Entity) {
	if body, ok := sim.edit(world, e, Body); ok && body.health > 0 {
		body.health = 0
	} else {
		sim.print("no")

	}
	if _, ok := sim.edit(world, e, Body); !ok do sim.print("none")
}

waits :: proc() {sim.wait_ticks(1)} 	//! sim.wait_ticks waits, and only a @(task) procedure can
spawns_what :: proc() {sim.spawn(Cell{})} 	//! isn't a component
spawns_twice :: proc() {sim.spawn(Body{}, Body{})} 	//! an entity has one
sends_what :: proc() {sim.send(Body{})} 	//! isn't an event
gets_what :: proc(world: sim.World, e: sim.Entity) -> Cell {return sim.get(world, e, Cell)} 	//! isn't a component
calls_system :: proc(log: ^Log) {everything({}, log)} 	//! everything runs by itself

// Reached from a system, so that all of the above is looked at
@(system)
everything :: proc(world: ^sim.World, log: ^Log) {
	a: [5]i32
	c: Cell
	list, two := [dynamic]i32{1}, [dynamic][dynamic]i32{}
	e: sim.Entity
	moves(log)
	log.n += outside()
	outside_2()
	_ = allocates()
	context_()
	_ = random()
	_ = maths(1)
	_ = clock()
	writes()
	_ = texts("a")
	sorts(&list)
	two_elements(&a, 1, 2)
	twice()
	part_and_whole()
	_ = reads_and_changes(&a)
	_ = gives_and_changes()
	apart(&a)
	_ = shares()
	shares_in_struct(&c)
	g, h := shares_twice()
	_ = len(g) + len(h)
	_ = shares_later()
	shares_in_list(&two)
	_ = map_key()
	_ = map_key_2()
	map_missing()
	_ = clamps()
	_ = not_utf8()
	_ = bell()
	_ = indexes_text("a")
	_ = length_of_text("a")
	_ = counts_in_text("a")
	_ = pads(1)
	_ = pads_hex(1)
	_ = whole_struct({})
	_ = too_few(1)
	_ = too_many(1)
	_ = huge()
	_ = part_of_list(list)
	_ = undefined()
	_ = jump_table(true)
	_ = callback_api()
	_ = raw(&a[0])
	_ = size()
	moving_pointer()
	chosen_pointer(true)
	uses_it(&a)
	_ = kept_slice(&a)
	_ = no_bits(1)
	_ = set_order()
	edits_or(world, e, true)
	edits_other_way(world, e, true)
	edits_loose(world, e)
	edits_reading(world^, e)
	edits_fine(world, e)
	waits()
	spawns_what()
	spawns_twice()
	sends_what()
	_ = gets_what(world^, e)
	calls_system(log)
}
