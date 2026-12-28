#+feature dynamic-literals
// What pointers and lists come to on each way through a procedure, and what a generic procedure's own procedures are
package language

import "cheetah:sim"

paths :: proc(out: ^Out) {
	say(out, "break", left_by_break())
	say(out, "continue", pointer_each_turn())
	say(out, "variant", variants_apart())
	say(out, "returned", returns_apart(true) * 10 + returns_apart(false))
	say(out, "switched", switched(0) * 100 + switched(1) * 10 + switched(2))
	say(out, "given back", or_out(false) * 10 + or_out(true))

	say(out, "where direct", choose_sizes(i32(4), i16(7)))
	say(out, "where wrapped", wrap_sizes(i32(4), i16(7)))
	say(out, "where reverse", wrap_sizes(i16(4), i32(7)))
	say(out, "literal i32", kind_by_literal(i32(1)))
	say(out, "literal i16", kind_by_literal(i16(1)))
	say(out, "literal constant", constant_in_literal(i16(1)) + constant_in_literal(i32(1)))

	five := [5]int{1, 2, 3, 4, 5}
	each_of(five[:], adds_nine)
	each_of(five[:], reads_first)
	say(out, "callback", five[0])

	action := Verb.Action
	say(out, "names", sim.format("%v %s %v", action, Verb.Time, Verb.Blue))
	action = Verb(7)
	say(out, "no name", sim.format("%v %s", action, action))

	high := Wide_Set{.C}
	say(out, "set high", transmute(u64)high)
	say(out, "set count", card(high))
	say(out, "set sum", transmute(u64)(high + {.A, .B}))
	say(out, "set flipped", transmute(u64)~high)
	raw := transmute(Wide_Set)(u64(1) << 50)
	say(out, "set raw", transmute(u64)raw)
	say(out, "set raw count", card(raw))

	slot: i32 = 5
	bits: i32 = 0b100000
	say(out, "shift or", bits | 1 << u32(slot + 1))
	say(out, "shift and", bits & (1 << u32(slot)) != 0)
	say(out, "shift alone", 0 == 1 << u32(slot))
	say(out, "shift long", i64(1 << u32(slot + 30)))
	say(out, "shift most", max(bits, 1 << u32(slot + 2)))
	say(out, "shift chosen", bits | (1 << u32(slot) if slot > 3 else 2))
}

@(private = "file")
left_by_break :: proc() -> int {
	a := [dynamic]int{1}
	p := &a[0]
	for i in 0 ..< 4 {
		if i == 2 {
			a = {3}
			break
		}
		p^ += 1
	}
	return a[0]
}

@(private = "file")
pointer_each_turn :: proc() -> int {
	c := [dynamic]int{1}
	n := 0
	for i in 0 ..< 3 {
		z := &c[0]
		z^ += 1
		n += c[0]
		if i == 1 {
			append(&c, 5)
			continue
		}
		c = {3}
	}
	return n
}

@(private = "file")
Whole :: union {
	int,
	i32,
}

@(private = "file")
variants_apart :: proc() -> int {
	b := [dynamic]int{1}
	q := &b[0]
	u: Whole = i32(1)
	switch x in u {
	case int:
		b = {2}
	case i32:
		q^ += int(x)
	case nil:
	}
	return b[0]
}

@(private = "file")
returns_apart :: proc(early: bool) -> int {
	a := [dynamic]int{1}
	p := &a[0]
	if early {
		a = {7}
		return a[0]
	}
	return p^
}

@(private = "file")
switched :: proc(which: int) -> int {
	a := [dynamic]int{1}
	p := &a[0]
	switch which {
	case 0:
		a = {5}
		return a[0]
	case 1:
		p^ = 4
	case:
		p^ = 2
	}
	return p^
}

@(private = "file")
gives :: proc(ok: bool) -> (value: int, fine: bool) {return 3, ok}
@(private = "file")
or_out :: proc(ok: bool) -> (result: int, fine: bool) #optional_ok {
	a := [dynamic]int{1}
	p := &a[0]
	defer result += 0
	result = gives(ok) or_return
	return result + p^, true
}

@(private = "file")
choose_sizes :: proc {
	small_first,
	big_first,
}

@(private = "file")
small_first :: proc(a: $A, b: $B) -> int where A == i16,
	B == i32 {return 1}
@(private = "file")
big_first :: proc(a: $A, b: $B) -> int where A == i32,
	B == i16 {return 2}
@(private = "file")
wrap_sizes :: proc(a: $A, b: $B) -> int {return choose_sizes(a, b)}

@(private = "file")
called :: proc(f: proc() -> int) -> int {return f()}
@(private = "file")
kind_by_literal :: proc(a: $T) -> int {return called(proc() -> int {
		when T == i16 {
			return 1
		} else {
			return 2
		}
	})}
@(private = "file")
constant_in_literal :: proc(a: $T) -> int {
	K :: 4 when T == i16 else 7
	return called(proc() -> int {return K})
}

@(private = "file")
each_of :: proc(x: []int, f: proc(x: []int)) {f(x)}
@(private = "file")
adds_nine :: proc(x: []int) {x[0] += 9}
@(private = "file")
reads_first :: proc(x: []int) {_ = x[0]}

@(private = "file")
Verb :: enum {
	Action,
	Time,
	Blue,
}

@(private = "file")
Far :: enum {
	A,
	B = 2,
	C = 31,
}

@(private = "file")
Wide_Set :: bit_set[Far;u64]
