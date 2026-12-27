#+feature dynamic-literals
package refused

import "cheetah:sim"

// What a third look at the translator found: each of these once came out otherwise in a match, without a word
Layered :: struct { s: [dynamic]int }
put_layered :: proc(a: ^[dynamic]Layered) -> int { a^ = {{{7}}}; return 0 }

returned_and_changed :: proc() -> (r: [dynamic]int) { r = {2}; defer r[0] = 8; return [dynamic]int{7} } //! a defer changes r once it's given back
index_replaces_read :: proc() -> int { a := [dynamic]int{1}; return a[put_seven(&a)] } //! this changes a before
index_replaces_written :: proc() -> int { a := [dynamic]int{1}; a[put_seven(&a)] = 9; return a[0] } //! this changes a before
index_replaces_pointer :: proc() -> int { a := [dynamic]int{1}; p := &a[put_seven(&a)]; p^ = 9; return a[0] } //! this changes a before
index_replaces_around :: proc() -> int { a := [dynamic]Layered{{{1}}}; a[0].s[put_layered(&a)] = 9; return a[0].s[0] } //! this changes a before
index_replaces_added :: proc() -> int { a := [dynamic]int{1}; a[put_seven(&a)] += 9; return a[0] } //! this changes a before
index_of_an_array :: proc() -> int { a: [3]int; a[up_to(&a)] = 9; return a[1] }
up_to :: proc(a: ^[3]int) -> int { a^ = {}; return 1 }
slice_replaced :: proc() -> (s: int) { a := [dynamic]int{1, 2}; for v, i in a[:] { s += v; if i == 0 do a = {4, 9} }; return } //! the loop changes a
slice_cleared :: proc() -> (s: int) { a := [dynamic]int{1, 2}; for v, i in a[:] { s += v; if i == 0 do clear(&a) }; return } //! the loop changes a
slice_grown :: proc() -> (s: int) { a := [dynamic]int{1, 2}; for v, i in a[:] { s += v; if i == 0 do append(&a, 4) }; return } //! the loop changes a
slice_grown_and_left :: proc() -> (s: int) { a := [dynamic]int{1, 2}; for v in a[:] { s += v; append(&a, 4); break }; return s + len(a) }
nested_replaced :: proc() -> (s: int) { a := [dynamic]Layered{{{1, 2}}}; for v, i in a[0].s { s += v; if i == 0 do a = {{{4, 9}}} }; return } //! the loop changes a
nested_replaced_by_place :: proc() -> int { a := [dynamic]Layered{{{1, 2}}}; for &v, i in a[0].s { if i == 1 do v = 7; if i == 0 do a = {{{4, 9}}} }; return a[0].s[1] } //! the loop changes a
nested_in_a_map :: proc() -> (s: int) { a := map[int]Layered{0 = {{1, 2}}}; b := &a[0]; for v, i in b.s { s += v; if i == 0 do a = {} }; return } //! the loop changes a
clone_of_lists :: proc() -> int { a := [dynamic]Layered{{{1}}}; b := sim.clone(a); return len(b) } //! has lists of its own
clone_of_maps :: proc() -> int { a := map[int]Layered{0 = {{1}}}; b := sim.clone(a); return len(b) } //! has lists of its own
clone_of_numbers :: proc() -> int { a := map[int]int{0 = 1}; b := sim.clone(a); return len(b) }
one_for_all :: proc() -> int { a := [2]Layered{0 ..= 1 = {{1}}}; return len(a[1].s) } //! would share one list's memory
one_for_all_empty :: proc() -> int { a := [2]Layered{0 ..= 1 = {}}; return len(a[1].s) }
other_nan :: proc() -> bool { v := f32(0h7fc00001); return v == v } //! one value that isn't a number
least_infinite :: proc() -> f32 { return min(0h7f800000, 1.0) } //! can't be worked out when the game is built

far_set :: proc() -> int { Far_Off :: enum { A = 40, B = 63 }; S :: bit_set[Far_Off]; s := S{.A}; return card(s) } //! has its bits from 0 to 63

two_ways_a :: proc(x: i32, y: f32) -> int { return 1 }
two_ways_b :: proc(x: $T, y: i32) -> int { return 2 }
two_ways :: proc{two_ways_a, two_ways_b}
not_clear :: proc(x: $T) -> int { return two_ways(x, 1) }

@(system)
look_later :: proc(_: sim.With(Body)) {
	sum := index_replaces_read() + index_replaces_written() + index_replaces_pointer() + index_replaces_around() + index_replaces_added() + index_of_an_array() + returned_and_changed()[0]
	sum += slice_replaced() + slice_cleared() + slice_grown() + slice_grown_and_left() + nested_replaced() + nested_replaced_by_place() + nested_in_a_map() + clone_of_lists() + clone_of_maps() + clone_of_numbers()
	sum += one_for_all() + one_for_all_empty() + int(least_infinite()) + int(other_nan()) + far_set() + not_clear(i32(1)) + map_grown() + map_replaced() + map_grown_elsewhere() + map_grown_and_left() + map_changed()
	sim.print(sim.format("%d", sum))
}

put_one :: proc(m: ^map[int]int) { m[9] = 1 }
map_grown :: proc() -> (s: int) { m := map[int]int{1 = 1}; for k, v in m { s += v; if k < 3 do m[k + 10] = 1 }; return } //! the loop puts something in m
map_replaced :: proc() -> (s: int) { m := map[int]int{1 = 1}; for _, v in m { s += v; m = {7 = 7} }; return } //! the loop puts something in m
map_grown_elsewhere :: proc() -> (s: int) { m := map[int]int{1 = 1}; for _, v in m { s += v; put_one(&m) }; return } //! the loop puts something in m
map_grown_and_left :: proc() -> (s: int) { m := map[int]int{1 = 1}; for k, v in m { s += v; if v == 1 { m[k + 1] = 2; break } }; return }
map_changed :: proc() -> (s: int) { m, other := map[int]int{1 = 1}, map[int]int{}; for k, &v in m { s += v; m[k] = 3; v += 1; other[k] = v; delete_key(&m, 5) }; return }

map_added_to :: proc() -> (s: int) { m := map[int]int{1 = 1}; for k in m { s += k; if k == 1 do m[k + 100] += 3 }; return } //! the loop puts something in m
map_grown_by_constant :: proc() -> (s: int) { m := map[int]int{1 = 1}; for k in m { s += k; if k == 1 do m[7] = 3 }; return } //! the loop puts something in m
map_grown_by_name :: proc() -> (s: int) { m := map[string]int{"a" = 1}; for _, v in m { s += v; if v == 1 do m["b]("] = 3 }; return } //! the loop puts something in m
map_put_back_by_place :: proc() -> (n: int) { m := map[int]int{1 = 1}; for k, &v in m { n += 1; delete_key(&m, k); v += 1 }; return } //! v points into m, which may be another one
map_one_or_other :: proc() -> (n: int) { m := map[int]int{1 = 1, 2 = 2}; for k, v in m { n += 1; if v == 1 { delete_key(&m, k) } else { m[k] = v + 1 } }; return n + len(m) }
map_in_array :: proc() -> (n: int) { a := [1]map[int]int{{1 = 1}}; i := 0; for k in a[i] { n += 1; if k == 1 { a[0][7] = 8 } }; return } //! which it may come to or not
map_in_array_too :: proc() -> (n: int) { a := [1]Mapped{{m = {1 = 1}}}; i := 0; for k in a[0].m { n += 1; if k == 1 { a[i].m[7] = 8 } }; return } //! which it may come to or not
Mapped :: struct { m: map[int]int }
map_beside :: proc() -> (n: int) { a := [2]map[int]int{{1 = 1}, {}}; for k in a[0] { n += 1; a[1][7] = 8 }; return n + len(a[1]) }
map_own_added_to :: proc() -> (s: int) { m := map[int]int{1 = 1}; for k in m do m[k] += 3; return m[1] }
big_quaternion :: proc() -> f32 { q := quaternion(x = 1, y = 0, z = 0, w = 0); return f32(q.x) } //! this is a quaternion256 in Odin
big_quaternion_of_f32 :: proc() -> f32 { q := quaternion(x = f32(1), y = 0, z = 0, w = 0); return f32(q.x) } //! this is a quaternion256 in Odin
big_quaternion_part :: proc() -> int { return int(quaternion(x = 16777217, y = 0, z = 0, w = 0).x) } //! this is a quaternion256 in Odin
Sized :: struct($F: f32) { x: int }
of_a_float :: proc() -> int { s: Sized(1.5); return s.x } //! takes types, whole numbers, bools and an enum's values
@(private="file") same_name :: proc(x: $T) -> int { return int(x) + 1 }
another_file :: proc() -> int { return same_name(1) + same_name_there() }

by_rows :: proc() -> f32 { a := #row_major matrix[2, 2]f32{1, 2, 3, 4}; return a[1, 0] } //! a simulation has no #row_major
By_Rows :: #row_major matrix[2, 2]f32 //! a simulation has no #row_major
by_rows_too :: proc() -> f32 { a: By_Rows; return a[1, 0] }
only_the_number :: proc() -> f32 { m := matrix[2, 2]f32{1, 2, 3, 4}; n := f32(2)*m; return n[0, 1] } //! Odin gives a matrix with only this number in it
by_columns :: proc() -> f32 { a := #column_major matrix[2, 2]f32{1, 2, 3, 4}; return a[1, 0] }
shared_in_a_map :: proc() -> int { a := [dynamic]int{1}; m := map[int][dynamic]int{0 = a}; return len(m) } //! would share its memory
shared_or_else :: proc() -> int { a := [dynamic]int{1}; u: Maybe([dynamic]int); m := map[int][dynamic]int{0 = u.? or_else a}; return len(m) } //! would share its memory

@(system)
look_last :: proc(_: sim.With(Body)) {
	sim.print(sim.format("%d", map_added_to() + map_grown_by_constant() + map_grown_by_name() + map_put_back_by_place() + map_one_or_other() + map_in_array() + map_in_array_too() + map_beside() + map_own_added_to() + int(big_quaternion() + big_quaternion_of_f32()) + big_quaternion_part() + of_a_float() + another_file() + int(only_the_number() + by_rows() + by_rows_too() + by_columns()) + shared_in_a_map() + shared_or_else()))
}

Named_Seat :: struct { name: string }
Named_Line :: struct { line: string }
Line :: struct { line, x: i32 }
Mixed :: union { i32, f32 }
Named_Or_Not :: union { string, i32 }
@(command) says_any :: proc(said: [1]Named_Or_Not, _: sim.Sender) {} //! Cheetah loses those on a command's way
@(command) says_grid :: proc(said: [1][1]string, _: sim.Sender) {} //! Cheetah loses those on a command's way
@(command) says_lists :: proc(said: [1][dynamic]i32, _: sim.Sender) {} //! Cheetah loses those on a command's way
@(command) says_few :: proc(said: [2]string, more: Maybe([2]string), each: [2][2]i32, _: sim.Sender) {}
Aimed :: struct { x: i32 }
@(singleton) Aims :: struct { who: Maybe(sim.Entity), five: Maybe([5]i32) }
@(initial) AIMS :: Aims{
	who = sim.Entity{}, //! a Maybe can't start with a zero Entity in it
	five = [5]i32{}, //! a Maybe can't start with a zero [5]i32 in it
}
@(system) appends_a_place :: proc(aims: ^Aims) {
	any: [dynamic]Named_Or_Not
	named_lines: [dynamic]Named_Line
	lines: [dynamic]Line
	append(&any, i32(3), {}) //! Odin takes this for the source location
	aimed: [dynamic]Aimed
	append(&aimed, Aimed{1}, {2})
	append(&aimed, Aimed{1}, {}) //! Odin takes this for the source location
	aims.five = [5]i32{}
	n: i32
	half: Maybe(f32)
	half = 3 / 2 //! number by number, and that isn't what it is by itself
	other: Mixed = 1 + 2.0 //! number by number, and that isn't what it is by itself
	same: Mixed = 6 / 2
	same = 1 / 2.0 when true else 3.0 //! number by number, and that isn't what it is by itself
	same = (1 / 2.0 when true else 3.0) + 1.0 //! number by number, and that isn't what it is by itself
	z := f32(1)
	half = 1 / 2 + z //! number by number, and that isn't what it is by itself
	half = 1 + z * 2
	same = 6 / 2 when true else 3.0
	_, _, _ = half, other, same
	append(&named_lines, Named_Line{}, {line = "hello"})
	append(&lines, Line{}, {line = 1} when true else {x = 2}) //! Odin takes this for the source location
	append(&aimed, Aimed{1}, {} if n == 0 else {}) //! Odin takes this for the source location
	append_elem(&aimed, Aimed{1}, {}) //! take no source location
	resize(&aimed, 1, {line = place_of(&n)}) //! take no source location
	ordered_remove(&aimed, 0, loc = {}) //! take no source location
	pop(&aimed, {}) //! take no source location
	delete(aimed, {}) //! take no source location
	assert(n == 0, "text", {}) //! take no source location
}
place_of :: proc(n: ^i32) -> i32 { n^ += 1; return n^ }
@(command) seats_people :: proc(seats: [2]Named_Seat, _: sim.Sender) {} //! Cheetah loses those on a command's way
Never_Nil :: union #no_nil { i32, f32 } //! can't be #no_nil or #shared_nil
@(component) Always :: struct { it: Never_Nil }
Pointing :: union { ^Body, i32 } //! a union of a simulation can't hold a pointer
@(component) Points_At :: struct { it: Pointing }
@(system) switches_inside :: proc(log: ^Log) {
	maybe: Maybe(i32) = 3
	switch &v in maybe { //! holds has no place of its own
	case i32: v += 1; log.n += int(v)
	}
}
raised :: proc(n: ^i32) -> i32 { n^ += 1; return n^ }
Order :: enum i32 { First, Second }
later_order :: proc(n: ^i32) -> Order { n^ += 1; return .Second }
@(system) least_of_two :: proc(log: ^Log) {
	n: i32 = 2
	log.n += int(min(n, raised(&n))) //! Odin works these out in an order of its own
	log.n += int(max(raised(&n), raised(&n))) //! Odin works these out in an order of its own
	log.n += int(min(raised(&n), raised(&n), raised(&n)) + max(4, raised(&n)))
	log.n += int(max(later_order(&n), later_order(&n))) //! Odin works these out in an order of its own
}
