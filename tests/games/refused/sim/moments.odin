#+feature dynamic-literals
// Loops on several threads, what prepares a scene, and JSON
package refused

import "cheetah:sim"

@(singleton)
Wave :: struct {
	values, others: [dynamic]i32,
	grid:           sim.Grid2(i32),
	n:              i32,
}

@(system)
by_a_variable :: proc(wave: ^Wave) {
	for i in sim.parallel_places(wave.values, by = wave.n) do wave.values[i] = 1 //! how many places a block has is known when the game is built
}

@(system)
by_nothing :: proc(wave: ^Wave) {
	for i in sim.parallel_places(wave.values, by = 0) do wave.values[i] = 1 //! a block has at least one place
}

@(system)
numbered :: proc(wave: ^Wave) {
	for i, k in sim.parallel_places(wave.values) do wave.values[i] = i32(k) //! gives places, in no order
}

@(system)
by_pointer :: proc(wave: ^Wave) {
	for &i in sim.parallel_places(wave.values) do i = 1 //! gives places, in no order
}

@(system)
rows_numbered :: proc(rows: []Body_Row, wave: ^Wave) {
	for row, k in sim.parallel(rows) do wave.n = i32(k) + row.body.health //! a query's rows have no numbers
}

@(system)
kept_places :: proc(wave: ^Wave) {
	places := sim.parallel_places(wave.values) //! goes in the head of a loop
	_ = places
}

@(system)
odd_dev :: proc(wave: ^Wave) {wave.n = 1}
@(component, dev)
For_Tools :: struct {
	//! @(dev) says nothing on a component
	n: i32,
}

@(dev)
tools :: proc() {} 	//! @(dev) says nothing by itself
Lines :: enum {
	Game,
	Chat,
}

@(command, channel = Lines.Chat, unordered)
in_no_order :: proc(_: sim.Sender, wave: ^Wave) {wave.n = 1} 	//! no channel puts it in an order

@(scene)
Cave :: struct {
	size: i32,
}

@(scene)
Pit :: struct {
	size: i32,
}

@(scene)
Hall :: struct {
	size: i32,
}

@(scene)
Loft :: struct {
	size: i32,
}

@(scene)
Attic :: struct {
	size: i32,
}

@(prepare)
prepares_nothing :: proc(wave: ^Wave) {wave.n = 1} 	//! the first parameter of a @(prepare) procedure is the scene
@(prepare)
prepares_cave :: proc(cave: Cave, wave: ^Wave) {wave.n = cave.size}
@(prepare)
prepares_again :: proc(cave: Cave, wave: ^Wave) {wave.n = cave.size + 1} 	//! Cave has its @(prepare) procedure already
@(prepare)
prepares_by_pointer :: proc(pit: ^Pit, wave: ^Wave) {wave.n = pit.size} 	//! what the scene was loaded with is there already
@(component)
Dug_Up :: struct {
	n: i32,
}

@(event)
Dug_Deep :: struct {
	n: i32,
}

@(task)
dug_later :: proc(n: i32) {sim.wait_ticks(n)}
digs_up :: proc(n: i32) {sim.spawn(Dug_Up{n = n})}
digs_on :: proc(n: i32) {
	if n > 0 do digs_up(n - 1)
}

@(prepare)
prepares_attic :: proc(attic: Attic, wave: ^Wave) {
	digs_on(attic.size)
	sim.send(Dug_Deep{n = 1})
	sim.start(dug_later, 3)
}

@(prepare)
prepares_owned :: proc(loft: Loft, _: sim.Owned, wave: ^Wave) {wave.n = 1} 	//! only a command knows who sent it

Odd_Key :: struct {
	x: map[[2]f32]i32,
}

Has_Set :: struct {
	x: bit_set[Lines],
}

Has_Pointer :: struct {
	x: u64,
}

Small :: struct {
	x: i16,
}

to_json :: proc() -> string {return sim.write_json(Has_Set{})} 	//! JSON can't hold bit_set[Lines]
from_json :: proc() -> int {
	v := sim.read_json("{}", Small).? or_else {} //! JSON could have a number here that a i16
	return int(v.x)
}

wide_json :: proc() -> string {return sim.write_json(Has_Pointer{})} 	//! JSON can't hold a u64
no_pointer :: proc(body: ^Body) -> bool {
	p := body
	if p == nil do return true //! a pointer in a simulation always points at something
	return takes_body(nil) //! a pointer in a simulation always points at something
}

takes_body :: proc(body: ^Body) -> bool {return body.health == 1}


// Another review's
cloned_over :: proc() -> int {
	a := [dynamic]int{1}
	p := &a[0]
	a = sim.clone(a)
	p^ = 9 //! p points into a, which may be another one
	return a[0]
}

bump :: proc(p: ^[dynamic]int) -> int {
	p[0] += 1
	return p[0]
}

both_ways :: proc() -> ([dynamic]int, int) {
	a := [dynamic]int{1}
	return a, bump(&a) //! what comes after this changes it
}

Four :: struct {
	a: [2]i32,
	b: i32,
}

more :: proc(of: ^Four) -> Four {
	of.b += 1
	return of^
}

same_after :: proc() -> bool {
	v: Four
	return v == more(&v) //! what comes after this changes it, and Odin may read it before or after
}

far :: proc(at: ^[2]f32) -> [2]f32 {
	at^ += 1
	return at^
}

sum_after :: proc() -> [2]f32 {
	at: [2]f32
	return at + far(&at) //! what comes after this changes it, and Odin may read it before or after
}

sum_apart :: proc() -> [2]f32 {
	at: [2]f32
	next := far(&at)
	return at + next
}

sum_other_way :: proc() -> [2]f32 {
	at: [2]f32
	return far(&at) + at
}

retitled :: proc(name: ^string) -> string {
	name^ = "b"
	return name^
}

kept_after :: proc() -> bool {
	name := "a"
	first, second := name, retitled(&name) //! what comes after this changes it, and Odin may read it before or after
	return first == second
}

switched :: proc() -> i32 {
	at: [2]f32
	switch at {
	case far(&at):
		//! this changes what the switch is about


		return 1
	}
	return 0
}

switched_later :: proc() -> i32 {
	name := "a"
	switch name {
	case "c":
		return 2
	case "d", retitled(&name):
		//! this changes what the switch is about


		return 1
	}
	return 0
}

of_two :: proc(a, b: string) -> bool {return a == b}
given_after :: proc() -> bool {
	name := "a"
	return of_two(name, retitled(&name)) //! a later argument changes this
}

number_after :: proc() -> i32 {
	v := Four {
		b = 1,
	}
	return v.b * 10 + more(&v).b
}

Gap :: struct {
	a: i32,
	_: i32,
}

same_gap :: proc() -> bool {
	a, b: Gap
	return a == b //! Odin compares the field without a name too
}

both_apart :: proc() -> ([dynamic]int, int) {
	a := [dynamic]int{1}
	return sim.clone(a), bump(&a)
}

count_shifted :: proc(n: uint) -> u8 {
	x := u8(3)
	return x << (1 << n) //! works this count out in the type of what's shifted
}

count_shifted_in :: proc(n: uint) -> u8 {
	x := u8(3)
	x >>= (1 << n) + 1 //! works this count out in the type of what's shifted
	return x
}

count_typed :: proc(n: uint) -> u8 {
	x := u8(3)
	return x << (uint(1) << n)
}

shifted_within :: proc(n: uint) -> u8 {return u8(min(1 << n, 5))} 	//! what type Odin shifts this in
too_whole :: proc() -> f64 {return 1e39} 	//! bigger than those that can be worked with here
with_a_point :: proc() -> f64 {return 1.0e39}
a_float_of :: proc($F: f32) -> f32 {return F}
of_two_floats :: proc() -> f32 {return a_float_of(3) + a_float_of(3.0)} 	//! Odin doesn't tell this constant from the one

@(task)
keeps_place :: proc(wave: ^Wave) {
	p, q := &wave.values[0], &wave.n
	q^ = p^
	sim.wait_ticks(1)
	q^ = 1
	p^ = 2 //! p points into wave.values, which may be another one
}

@(task)
keeps_place_over_files :: proc(wave: ^Wave) {
	p := &wave.values[0]
	if sim.wait_load("a").found do p^ = 2 //! p points into wave.values, which may be another one
}

@(task)
keeps_devices :: proc(event: ^sim.Loaded) {event.found = false} 	//! what a task is given has to last while it waits
@(on)
starts_these :: proc(_: sim.Early_Spawned, _: sim.With(Cave), wave: ^Wave) {
	sim.start(keeps_place, wave)
	sim.start(keeps_place_over_files, wave)
	a: sim.Loaded
	sim.start(keeps_devices, &a)
}

@(system)
look_at_reviews :: proc(wave: ^Wave) {
	l, z := both_ways()
	m, y := both_apart()
	sim.print(
		sim.format(
			"%v %v %v %v %v %v %d %v",
			same_after(),
			sum_after().x,
			sum_apart().x,
			sum_other_way().x,
			kept_after(),
			given_after(),
			number_after(),
			same_gap(),
		),
	)
	sim.print(sim.format("%d %d", switched(), switched_later()))
	wave.n =
		i32(cloned_over() + l[0] + z + m[0] + y) +
		i32(count_shifted(3)) +
		i32(count_shifted_in(3)) +
		i32(count_typed(3)) +
		i32(shifted_within(8)) +
		i32(too_whole()) +
		i32(with_a_point()) +
		i32(of_two_floats())
}

@(system)
look_at_moments :: proc(body: ^Body) {
	sim.print(sim.format("%s %d %s %v", to_json(), from_json(), wide_json(), no_pointer(body)))
}
