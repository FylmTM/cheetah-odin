#+feature dynamic-literals
// Where a pointer, a place or a loop's own variable would go on with a list that is no longer the one the program has
package refused

import "cheetah:sim"

put_seven :: proc(a: ^[dynamic]int) -> int { a^ = {7}; return 0 }
put_pair :: proc(a: ^[dynamic]int) -> (int, int) { a^ = {7}; return 4, 0 }
Held :: struct { s: [dynamic]int }
put_held :: proc(a: ^[dynamic]Held) -> int { a^ = {{{2}}}; return 7 }

around_by_continue :: proc() -> int {
	a := [dynamic]int{1}
	p := &a[0]
	for i in 0 ..< 2 {
		n := p^ //! p points into a
		if i == 0 { a = {7}; continue }
		return n
	}
	return -1
}
after_break :: proc() -> int {
	a := [dynamic]int{1}
	p := &a[0]
	for i in 0 ..< 2 {
		if i == 0 { a = {7}; break }
		return -1
	}
	return p^ //! p points into a
}
around_by_defer :: proc() -> int {
	a := [dynamic]int{1}
	p := &a[0]
	for i in 0 ..< 2 {
		n := p^ //! p points into a
		if i == 0 { defer a = {7}; continue }
		return n
	}
	return -1
}
out_of_two_loops :: proc() -> int {
	a := [dynamic]int{1}
	p := &a[0]
	outer: for i in 0 ..< 2 do for j in 0 ..< 2 {
		if j == 1 { a = {i}; break outer }
	}
	return p^ //! p points into a
}
loop_and_return :: proc() -> int { b := [dynamic]Held{{{1}}}; for x in b { b[0].s[0] = 8; return x.s[0] }; return 0 } //! this has the memory of b's own lists

to_the_old_list :: proc() -> int { a := [dynamic]int{1}; a[0] = put_seven(&a); return a[0] } //! this changes a before
adds_to_the_old_list :: proc() -> int { a := [dynamic]int{1}; a[0] += put_seven(&a); return a[0] } //! this changes a before
two_at_once :: proc() -> int { a := [dynamic]int{1}; a, a[0] = [dynamic]int{2}, 7; return a[0] } //! this changes a before
from_two_results :: proc() -> int { a := [dynamic]int{1}; n := 0; a[0], n = put_pair(&a); return a[0] + n } //! this changes a before
appends_to_the_old :: proc() -> int { a := [dynamic]Held{{{1}}}; append(&a[0].s, put_held(&a)); return len(a[0].s) } //! this changes a before
removes_from_the_old :: proc() { a := [dynamic]Held{{{1}}}; ordered_remove(&a[0].s, put_held(&a) - 7) } //! this changes a before
beside_its_pointer :: proc() -> int { a := [dynamic]int{1}; p, n := &a[0], put_seven(&a); return p^ + n } //! p points into a
beside_an_alias :: proc() -> int { a := [dynamic]int{1}; q := &a[0]; r, n := q, put_seven(&a); return r^ + n } //! r points into a
element_of_the_old :: proc() -> int { a := [dynamic]int{1, 2}; for &x in a { a = {3, 4}; x = 7; break }; return a[0] } //! x points into a
value_of_the_old :: proc() -> int { m := map[int]int{0 = 1}; for _, &x in m { m = {0 = 3}; x = 7; break }; return m[0] } //! x points into m
named_and_deferred :: proc() -> (a: [dynamic]int) { a = {1}; defer a[0] = 8; return } //! a defer changes a once

Either :: union { Held, int }
case_shares :: proc() -> int { //
	u: Either = Held{{1}}
	#partial switch v in u { //! this has the memory of u's own lists
	case Held:
		#partial switch &y in u { case Held: y.s[0] = 7 }
		return v.s[0]
	}
	return 0
}

moves :: proc(log: ^Log) {
	log.n += int(around_by_continue() + after_break() + around_by_defer() + out_of_two_loops() + loop_and_return())
	log.n += int(to_the_old_list() + adds_to_the_old_list() + two_at_once() + from_two_results() + appends_to_the_old())
	removes_from_the_old()
	log.n += int(beside_its_pointer() + beside_an_alias() + element_of_the_old() + value_of_the_old() + case_shares())
	list := named_and_deferred()
	log.n += int(len(list))
	_ = sim.Entity{}
}

@(private="file") same_name :: proc(x: $T) -> int { return int(x) + 2 } //! Odin takes this for the same_name of later.odin
same_name_there :: proc() -> int { return same_name(1) }
