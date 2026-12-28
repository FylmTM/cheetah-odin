#+feature dynamic-literals
// Loops whose bodies change what they go through. Each case gives in a match what it gives natively, or, where Odin
// would go on with what's left in the memory of something that's gone (`// stops`), the match stops at that line. The
// case is the mouse's place.
package loops

import "cheetah:sim"

@(settings)
SETTINGS :: sim.Settings {
	title = "Loops",
}

@(scene)
Main :: struct {}
@(input)
Choice :: struct {
	number: i32,
}

@(sample)
choose :: proc(choice: ^Choice, devices: sim.Devices) {choice.number = i32(devices.mouse.position.x)}
@(component)
Chooser :: struct {}
@(on)
come :: proc(joined: sim.Player_Joined) {sim.spawn(Chooser{}, sim.Owner{joined.player})}
@(system)
run_chosen :: proc(_: ^Chooser, choice: Choice, time: sim.Time) {
	if choice.number > 0 && time.tick == 10 do sim.print(sim.format("%d = %d", choice.number, one(choice.number)))
}

one :: proc(number: i32) -> int {
	switch number {
	case 1:
		return back_cleared()
	case 2:
		return back_replaced()
	case 3:
		return back_cleared_and_left()
	case 4:
		return back_beside_told()
	case 5:
		return back_two()
	case 6:
		return back_two_ways()
	case 7:
		return back_one_or_other()
	case 8:
		return back_inner()
	case 9:
		return back_inner_once()
	case 10:
		return back_wiped()
	case 11:
		return back_taken_by_one()
	case 12:
		return back_taken_deeper()
	case 13:
		return back_taken_by_both()
	case 14:
		return back_taken_and_left()
	case 15:
		return back_only_told()
	case 16:
		return back_in_store()
	case 17:
		return back_in_store_twice()
	case 18:
		return back_in_store_reset()
	case 19:
		return back_in_two()
	case 20:
		return back_in_itself()
	case 21:
		return map_put_back_or_not()
	case 22:
		return map_put_back_after_continue()
	case 23:
		return map_taken_in_turns()
	case 24:
		return map_put_back_in_turns()
	case 25:
		return back_condition()
	case 26:
		return back_post()
	case 27:
		return back_range()
	case 28:
		return back_joined()
	case 29:
		return back_iterator()
	case 30:
		return back_by_place()
	case 31:
		return back_resized_up()
	case 32:
		return back_replaced_alike()
	case 33:
		return back_other_index()
	case 34:
		return back_other_index_too()
	case 35:
		return back_inner_lists()
	case 36:
		return back_both()
	case 37:
		return map_post()
	case 38:
		return map_continue_outside()
	case 39:
		return map_break_block()
	case 40:
		return map_put_back_and_left()
	case 41:
		return map_nested()
	case 42:
		return map_put_back()
	case 43:
		return map_put_back_after_clear()
	}
	return -1
}

CASES :: 43

// stops
back_cleared :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v, i in x {
		s += v
		if i == 2 do clear(&x)
	}
	return
}

// stops
back_replaced :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v, i in x {
		s += v
		if i == 2 do x = {}
	}
	return
}

back_cleared_and_left :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v, i in x {
		s += v
		if i == 1 {
			clear(&x)
			break
		}
		if v == 3 do unordered_remove(&x, i)
	}
	return
}

wipe :: proc(x: ^[dynamic]int) {clear(x)}
take_one :: proc(x: ^[dynamic]int, i: int) {
	if i < len(x) {
		unordered_remove(x, i)
	} else {
		pop_safe(x)
	}
}

take_twice :: proc(x: ^[dynamic]int) {
	for _ in 0 ..< 2 do take_one(x, 0)
}

put_three :: proc(x: ^[dynamic]int) {
	if len(x) < 3 do append(x, 3)
}

Store :: struct {
	items, prices: [dynamic]int,
}

drop :: proc(w: ^Store, i: int) {
	unordered_remove(&w.items, i)
	unordered_remove(&w.prices, i)
}

drop_told :: proc(w: ^Store, i: int) {
	tell(&w.prices)
	tell(&w.prices)
	unordered_remove(&w.prices, 0)
	unordered_remove(&w.items, i)
}

tell :: proc(x: ^[dynamic]int) {
	if len(x) > 9 do pop(x)
}

back_beside_told :: proc() -> (s: int) {
	w := Store {
		items  = {1, 2, 3},
		prices = {4, 5, 6},
	}
	#reverse for v, i in w.items {
		s += v
		drop_told(&w, i)
	}
	return
}

reset_store :: proc(w: ^Store) {w^ = {}}
// stops
back_two :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v, i in x {
		s += v
		if i == 2 {
			pop(&x)
			pop(&x)
		}
	}
	return
}

back_two_ways :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v, i in x {
		s += v
		if v == 2 do unordered_remove(&x, i)
		if v < 3 do pop(&x)
	}
	return
}

back_one_or_other :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v, i in x {
		s += v
		if v == 2 {
			unordered_remove(&x, i)
		} else if v == 3 {
			pop(&x)
		} else {
			switch s {
			case 1:
				ordered_remove(&x, 0)
			case:
				pop(&x)
			}
		}
	}
	return
}

// stops
back_inner :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v in x {
		s += v
		for _ in 0 ..< 2 do pop_safe(&x)
	}
	return
}

back_inner_once :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v in x {
		s += v
		for i in 0 ..< len(x) {
			if x[i] == v {
				unordered_remove(&x, i)
				break
			}
		}
	}
	return
}

// stops
back_wiped :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v in x {
		s += v
		wipe(&x)
	}
	return
}

back_taken_by_one :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v, i in x {
		s += v
		if v > 1 do take_one(&x, i)
	}
	return
}

// stops
back_taken_deeper :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v in x {
		s += v
		take_twice(&x)
	}
	return
}

// stops
back_taken_by_both :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v, i in x {
		s += v
		take_one(&x, i)
		pop_safe(&x)
	}
	return
}

back_taken_and_left :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v in x {
		s += v
		if v == 2 {
			wipe(&x)
			break
		}
	}
	return
}

back_only_told :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v, i in x {
		s += v
		put_three(&x)
		unordered_remove(&x, i)
	}
	return
}

back_in_store :: proc() -> (s: int) {
	w := Store {
		items  = {1, 2, 3},
		prices = {4, 5, 6},
	}
	#reverse for v, i in w.items {
		s += v
		drop(&w, i)
	}
	return
}

// stops
back_in_store_twice :: proc() -> (s: int) {
	w := Store {
		items  = {1, 2, 3},
		prices = {4, 5, 6},
	}
	#reverse for v, i in w.items {
		s += v
		for _ in 0 ..< 2 do drop(&w, i)
	}
	return
}

// stops
back_in_store_reset :: proc() -> (s: int) {
	w := Store {
		items  = {1, 2, 3},
		prices = {4, 5, 6},
	}
	#reverse for v in w.items {
		s += v
		reset_store(&w)
	}
	return
}

back_in_two :: proc() -> (s: int) {
	x, y := [dynamic]int{1, 2, 3}, [dynamic]int{1, 3}
	#reverse for v, i in x {
		s += v
		#reverse for u, k in y {
			s += u
			if u == v do unordered_remove(&y, k)
		}
		if v == 2 do unordered_remove(&x, i)
	}
	return
}

back_in_itself :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v in x {
		s += v
		#reverse for u, k in x {
			if u == v do unordered_remove(&x, k)
		}
	}
	return
}

// stops
map_put_back_or_not :: proc() -> (s: int) {
	m := map[int]int {
		1 = 1,
	}
	for k in m {
		s += 1
		if s == 1 {
			for i in 0 ..< 2 {
				if i == 0 {
					delete_key(&m, k)
				} else {
					m[k] = 10
				}
			}
		}
	}
	return
}

// stops
map_put_back_after_continue :: proc() -> (s: int) {
	m := map[int]int {
		1 = 1,
	}
	for k in m {
		s += 1
		for i in 0 ..< 2 {
			if i == 0 {
				delete_key(&m, k)
				continue
			}
			if s == 1 {
				m[k] = 10
				break
			}
		}
	}
	return
}

map_taken_in_turns :: proc() -> (s: int) {
	m := map[int]int {
		1 = 1,
	}
	for k in m {
		s += 1
		for i in 0 ..< 2 {
			if i == s {
				delete_key(&m, k)
			} else {
				s += m[k]
			}
		}
	}
	return
}

// stops
map_put_back_in_turns :: proc() -> (n: int) {
	m := map[int]int {
		1 = 1,
	}
	for k in m {
		n += 1
		for i in 0 ..< 2 {
			if i == 1 && n == 1 do m[k] = 3
			if i == 0 do delete_key(&m, k)
		}
	}
	return
}

// Conditions, posts and jumps of inner loops
// stops
back_condition :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v, i in x {
		s = 10 * s + v
		if i == 2 {
			for pop(&x) > 2 {}
		}
	}
	return
}

// stops
back_post :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v, i in x {
		s = 10 * s + v
		if i == 2 {
			for ; len(x) > 1; _ = pop(&x) {}
		}
	}
	return
}

take :: proc(x: ^[dynamic]int) -> int {return pop(x)}
// stops
back_range :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v, i in x {
		s = 10 * s + v
		if i == 2 {
			for _ in 1 ..< take(&x) {}
		}
	}
	return
}

back_joined :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v, i in x {
		s = 10 * s + v
		if v == 2 {
			pop(&x)
		} else {
			ordered_remove(&x, i)
		}
		put_three(&x)
	}
	return
}

back_iterator :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v in x {
		s = 10 * s + v
		for _ in pop_safe(&x) {
			break
		}
	}
	return
}

// stops
back_by_place :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for &v, i in x {
		v += 1
		s = 10 * s + v
		if i == 2 do resize(&x, 1)
	}
	return
}

back_resized_up :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v, i in x {
		s = 10 * s + v
		if i == 1 do resize(&x, 5)
	}
	return s + len(x)
}

back_replaced_alike :: proc() -> (s: int) {
	x := [dynamic]int{1, 2, 3}
	#reverse for v, i in x {
		s = 10 * s + v
		if i == 2 do x = {7, 8, 9}
	}
	return
}

// The same list by another index, and lists inside of the list
Bag :: struct {
	a: [dynamic]int,
}

cut :: proc(bag: ^Bag) {clear(&bag.a)}
// stops
back_other_index :: proc() -> (s: int) {
	w := [1]Bag{{{1, 2, 3}}}
	i := 0
	#reverse for v, k in w[i].a {
		s = 10 * s + v
		if k == 2 {
			cut(&w[0])
		}
	}
	return
}

back_other_index_too :: proc() -> (s: int) {
	w := [2]Bag{{{1, 2, 3}}, {{4, 5, 6}}}
	i := 1
	#reverse for v, k in w[0].a {
		s = 10 * s + v
		if k == 2 {
			cut(&w[i])
		}
	}
	return
}

back_inner_lists :: proc() -> (s: int) {
	w := [dynamic]Bag{{{1, 2}}, {{3, 4}}}
	#reverse for &v in w {
		s += pop(&v.a)
		s = 10 * s + pop(&v.a)
	}
	return
}

cut_first :: proc(w: ^Store) {pop(&w.items)}
cut_both :: proc(w: ^Store) {
	pop(&w.prices)
	cut_first(w)
}

back_both :: proc() -> (s: int) {
	w := Store {
		items  = {1, 2, 3},
		prices = {4, 5, 6},
	}
	#reverse for v in w.items {
		s = 10 * s + v
		cut_both(&w)
	}
	return
}

// A map's key that's taken out and put back
// stops
map_post :: proc() -> (s: int) {
	m := map[int]int {
		1 = 1,
	}
	for k in m {
		s += 1
		if s == 1 {
			j := 0
			for ; j < 1; m[k] = 10 {
				delete_key(&m, k)
				j += 1
			}
		}
	}
	return
}

// stops
map_continue_outside :: proc() -> (s: int) {
	m := map[int]int {
		1 = 1,
	}
	outer: for k in m {
		s += 1
		if s == 1 {
			for j in 0 ..< 2 {
				if j == 0 {
					delete_key(&m, k)
					continue
				}
				m[k] = 10
				continue outer
			}
		}
	}
	return
}

// stops
map_break_block :: proc() -> (s: int) {
	m := map[int]int {
		1 = 1,
	}
	for k in m {
		s += 1
		block: {
			if s == 1 {
				for j in 0 ..< 2 {
					if j == 0 {
						delete_key(&m, k)
						continue
					}
					m[k] = 10
					break block
				}
			}
		}
	}
	return
}

map_put_back_and_left :: proc() -> (s: int) {
	m := map[int]int {
		1 = 1,
	}
	for k in m {
		s += 1
		for j in 0 ..< 2 {
			if j == 0 {
				delete_key(&m, k)
			} else {
				m[k] = 10
			}
		}
		break
	}
	return s + len(m)
}

map_nested :: proc() -> (s: int) {
	m := map[int]int {
		1 = 1,
	}
	for k in m {
		for j in m {
			s += 1
			if s == 9 do delete_key(&m, j)
		}
		m[k] = 3
	}
	return s + m[1]
}

// stops
map_put_back :: proc() -> (n: int) {
	m := map[int]int {
		1 = 1,
	}
	for k in m {
		n += 1
		if n == 1 {
			delete_key(&m, k)
			m[k] = 10
		}
	}
	return
}

// stops
map_put_back_after_clear :: proc() -> (n: int) {
	m := map[int]int {
		1 = 1,
	}
	for k in m {
		n += 1
		if n == 1 {
			clear(&m)
			m[k] = 10
		}
	}
	return
}
