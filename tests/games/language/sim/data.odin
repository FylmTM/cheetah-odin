#+feature dynamic-literals
// Lists, maps, structs, unions, enums and sets.
package language

import "cheetah:sim"

Item :: struct {
	id, count: i32,
	name:      string,
}

Bag :: struct {
	items: [dynamic]Item,
	gold:  i32,
	at:    [2]f32,
	marks: [3]bool,
	inner: struct {
		a: i32,
		b: f32,
	},
}

Shape :: union {
	f32,
	Item,
	[2]f32,
	i32,
}

Tree :: struct {
	value:    i32,
	children: [dynamic]i32,
}

lists :: proc(out: ^Out) {
	a: [dynamic]i32
	say(out, "empty", len(a))
	append(&a, 3, 1, 2)
	append(&a, 9)
	say(out, "append", a[:])
	ordered_remove(&a, 1)
	say(out, "ordered", a[:])
	append(&a, 5, 6)
	unordered_remove(&a, 0)
	say(out, "unordered", a[:])
	inject_at(&a, 1, 42)
	say(out, "inject", a[:])
	say(out, "pop", pop(&a))
	say(out, "popped", a[:])
	x, ok := pop_safe(&a)
	say(out, "pop safe", x)
	say(out, "ok", ok)
	a[0] += 100
	a[len(a) - 1] = 8
	say(out, "index", a[:])
	say(out, "front", pop_front(&a))
	resize(&a, 5)
	say(out, "resize", a[:])
	b := sim.clone(a)
	b[0] = 1234
	say(out, "clone", a[0])
	append(&b, ..a[:])
	say(out, "append all", b[:])
	clear(&a)
	say(out, "clear", len(a))
	_, ok = pop_safe(&a)
	say(out, "none", ok)
	c := make([dynamic]f32, 3)
	c[1] = 2.5
	say(out, "make", c[0] + c[1] + f32(len(c)))
	d := make([dynamic]i32, 0, 16)
	append(&d, 4)
	say(out, "make cap", d[:])
	delete(c)
	sim.sort(&b, proc(a, b: i32) -> bool {
		return a < b
	})
	say(out, "sort", b[:])
	sim.sort(&b, bigger)
	say(out, "sort down", b[:])
	e := [dynamic]i32{7, 8, n32(9)}
	say(out, "literal", e[:])
	say(out, "total", total(e[:]))
	double(e[:])
	say(out, "through a slice", e[:])
	arr := [4]i32{1, 2, 3, 4}
	double(arr[:])
	say(out, "array slice", arr[:])
	items: [dynamic]Item
	append(&items, Item{1, 10, "rope"}, Item{id = 2, name = "lamp"})
	items[1].count += 3
	for &it in items do it.id *= 10
	p := &items[0]
	p.count -= 1
	p^.id += 1
	say(out, "structs", items[0].id * 1000 + items[0].count * 10 + items[1].count)
	say(out, "name", items[1].name)
	pointed(&items[1])
	say(out, "element", items[1].count)
	pointed(p)
	say(out, "pointer", items[0].count)
	bags: [dynamic]Bag
	append(&bags, Bag{gold = 5})
	append(&bags[0].items, Item{id = 3})
	append(&bags[0].items, Item{id = 4})
	bags[0].items[1].count = 6
	bags[0].inner.b = 1.5
	bags[0].marks[n32(2)] = true
	bags[0].at.y = 3
	say(out, "deep", bags[0].items[1].count * 10 + i32(len(bags[0].items)))
	say(out, "deep 2", bags[0].inner.b + bags[0].at.y)
	say(out, "deep 3", bags[0].marks[2])
	fill(&bags[0])
	say(out, "deep 4", bags[0].items[2].id)
	i := n32(1)
	q := &items[i]
	i = 0
	q.count = 500
	say(out, "pinned", items[1].count)
	say(out, "slot", len(items))
	empty: [dynamic]i32
	for v in empty do say(out, "never", v)
	same: [dynamic]Item
	append(&same, items[0])
	same[0].id = -1
	say(out, "copied", items[0].id)
}

bigger :: proc(a, b: i32) -> bool {return a > b}
total :: proc(list: []i32) -> (sum: i32) {
	for x in list do sum += x
	return
}

double :: proc(list: []i32) {
	for &x in list do x *= 2
	if len(list) > 1 do list[1] += 1
}

pointed :: proc(item: ^Item) {
	item.count += 7
	item^ = Item{item.id, item.count * 2, "new"}
}

fill :: proc(bag: ^Bag) {
	append(&bag.items, Item{id = bag.gold})
	bag.gold = 0
}

maps :: proc(out: ^Out) {
	m: map[i32]i32
	m[5] = 50
	m[2] = 20
	m[5] += 5
	say(out, "get", m[5])
	say(out, "missing", m[77])
	say(out, "len", len(m))
	say(out, "in", 2 in m)
	say(out, "not in", 3 not_in m)
	if v, ok := m[2]; ok do say(out, "found", v)
	_, has := m[9]
	say(out, "has", has)
	delete_key(&m, 2)
	say(out, "deleted", 2 in m)
	say(out, "or else", m[2] or_else 71)
	say(out, "or else 2", m[5] or_else 71)
	names: map[string]Item
	names["a"] = Item {
		id = 1,
	}
	names["b"] = Item {
		id    = 2,
		count = 4,
	}
	say(out, "struct", names["b"].count)
	sum: i32
	for k, v in names {
		sum += v.id
		if k == "b" do sum += 100
	}
	say(out, "loop", sum)
	if it, ok := &names["a"]; ok {
		it.count = 9
	}
	say(out, "place", names["a"].count)
	pairs := map[Suit]i32 {
		.Clubs  = 3,
		.Spades = 4,
	}
	say(out, "literal", pairs[.Spades] * 10 + pairs[.Hearts])
	clear(&pairs)
	say(out, "clear", len(pairs))
	cells: map[[2]i32]i32
	cells[{1, 2}] = 3
	cells[{1, 2}] += 1
	say(out, "vector key", cells[{1, 2}])
	n := sim.clone(m)
	n[5] = 0
	say(out, "clone", m[5])
	set: sim.Set(i32)
	say(out, "set add", sim.set_add(&set, 4))
	say(out, "set again", sim.set_add(&set, 4))
	say(out, "set has", sim.set_has(set, 4))
	say(out, "set len", sim.set_len(set))
	say(out, "set remove", sim.set_remove(&set, 4))
	grid := sim.grid2(4, 3, i32)
	sim.set_cell(&grid, {1, 2}, 8)
	say(out, "grid", sim.cell(grid, {1, 2}))
	say(out, "grid outside", sim.cell(grid, {9, 9}))
}

structs :: proc(out: ^Out) {
	a := Item{1, 2, "x"}
	b := a
	b.count = 5
	say(out, "copy", a.count)
	say(out, "eq", a == b)
	b.count = 2
	say(out, "eq 2", a == b)
	say(out, "ne", a != b)
	c: Item
	say(out, "zero", c.id)
	say(out, "zero text", c.name)
	c = {
		name = "y",
		id   = 8,
	}
	say(out, "assign", c.id)
	c = {}
	say(out, "reset", c.id)
	t: struct {
		x, y: i32,
		tag:  Suit,
	}
	t.x = 4
	t.tag = .Hearts
	say(out, "anonymous", t.x * 10 + i32(t.tag))
	o := Outer {
		base = {id = 6, count = 1},
		extra = 2,
	}
	o.id += 1
	say(out, "using", o.id * 10 + o.base.count)
	say(out, "using copy", id_of(o.base))
	w := Wrap {
		item = a,
	}
	w.item.id = 30
	take(&w.item, &w.n)
	say(out, "two parts", w.item.id + w.n)
	k := i32(4)
	k2 := &k
	k2^ += 1
	say(out, "pointer", k)
	pick := &o.base
	pick.id = 99
	say(out, "pointer to a part", o.id)
	v := Outer {
		extra = 4,
	}
	o = v
	say(out, "whole", o.id + o.extra)
	Local :: struct {
		q: i32,
	}
	l := Local{3}
	l.q += 1
	say(out, "local type", l.q)
	LIMIT :: 12
	say(out, "local constant", LIMIT * l.q)
	helper :: proc(x: i32) -> i32 {
		return x * LIMIT_TOP
	}
	say(out, "local proc", helper(3))
	before := a
	say(out, "aliased", alias(before, &a))
	say(out, "aliased after", a.count)
}

LIMIT_TOP :: 100
Outer :: struct {
	using base: Item,
	extra:      i32,
}

Wrap :: struct {
	item: Item,
	n:    i32,
}

id_of :: proc(i: Item) -> i32 {return i.id}
take :: proc(i: ^Item, n: ^i32) {
	n^ = i.id
	i.id = 1
}

alias :: proc(before: Item, now: ^Item) -> i32 {
	now.count += 50
	return before.count
}

area :: proc(s: Shape) -> f32 {
	switch v in s {
	case f32:
		return v * v
	case Item:
		return f32(v.count)
	case [2]f32:
		return v.x * v.y
	case i32:
		return f32(v)
	case nil:
		return -1
	}
	return -2
}

unions :: proc(out: ^Out) {
	s: Shape
	say(out, "nil", s == nil)
	say(out, "area nil", area(s))
	s = f32(3)
	say(out, "area f32", area(s))
	s = Item {
		count = 7,
	}
	say(out, "area item", area(s))
	say(out, "area vector", area([2]f32{2, 5}))
	s = i32(4)
	say(out, "area int", area(s))
	n, ok := s.(i32)
	say(out, "assert", n)
	say(out, "assert ok", ok)
	_, ok = s.(f32)
	say(out, "assert no", ok)
	say(out, "or else", s.(f32) or_else 2.5)
	if item, is := s.(Item); is do say(out, "never", item.id)
	s = Item {
		id = 5,
	}
	#partial switch &v in s {
	case Item:
		v.count = 44
	}
	say(out, "by place", area(s))
	s = nil
	say(out, "nil again", s == nil)
	s = Item{}
	switch v in s {
	case f32, i32:
		say(out, "many", false)
	case Item, [2]f32:
		say(out, "many", true)
	case:
		say(out, "many", false)
	}
	m: Maybe(i32)
	say(out, "maybe none", m == nil)
	m = 4
	say(out, "maybe some", m != nil)
	x, some := m.?
	say(out, "maybe value", x)
	say(out, "maybe ok", some)
	say(out, "maybe or", m.? or_else 9)
	m = nil
	say(out, "maybe or 2", m.? or_else 9)
	y, none := m.?
	say(out, "maybe zero", y)
	say(out, "maybe no", none)
	say(out, "first", first_even({3, 5, 6}).? or_else -1)
	say(out, "first none", first_even({3}) == nil)
	if e, fine := first_even({8}).?; fine do say(out, "if maybe", e)
	say(out, "or return", chained(5))
	say(out, "or return no", chained(-1))
	log: [dynamic]i32
	for i in i32(0) ..< 5 {
		v := half(i) or_continue
		append(&log, v)
	}
	say(out, "or continue", log[:])
	clear(&log)
	for i in i32(0) ..< 5 {
		v := half(i) or_break
		append(&log, v)
	}
	say(out, "or break", log[:])
	say(out, "error", i32(failing(3)))
	say(out, "error none", i32(failing(4)))
}

first_even :: proc(list: [dynamic]i32) -> Maybe(i32) {
	for x in list {
		if x % 2 == 0 do return x

	}
	return nil
}

half :: proc(x: i32) -> (i32, bool) {return x / 2, x % 2 == 0}
chained :: proc(x: i32) -> (r: i32, ok: bool) #optional_ok {
	if x < 0 do return
	a := half(x * 2) or_return
	b := half(a + 1) or_return
	return b * 100, true
}

Error :: enum {
	None,
	Odd,
	Big,
}

check :: proc(x: i32) -> Error {
	if x % 2 == 1 do return .Odd
	return .None
}

failing :: proc(x: i32) -> Error {
	check(x) or_return
	check(x + 2) or_return
	return .None
}

Flag :: enum {
	Fire,
	Ice,
	Wind,
	Stone = 9,
}

Flags :: bit_set[Flag]
Wide :: enum {
	A,
	B = 40,
	C = 63,
}

sets :: proc(out: ^Out) {
	f: Flags
	f += {.Fire, .Wind}
	say(out, "in", .Fire in f)
	say(out, "not in", .Ice not_in f)
	f -= {.Fire}
	say(out, "minus", .Fire in f)
	k := Flag.Stone
	f |= {k}
	say(out, "variable", k in f)
	say(out, "card", card(f))
	say(out, "union", card(f + {.Ice}))
	say(out, "both", f & {.Wind} == {.Wind})
	say(out, "subset", Flags{.Wind} <= f)
	say(out, "xor", card(f ~ {.Wind, .Ice}))
	say(out, "empty", f == {})
	n: i32
	for x in f do n = n * 20 + i32(x)
	say(out, "loop", n)
	say(out, "bits", i32(transmute(u16)f))
	w: bit_set[Wide;u64]
	w += {.C, .B}
	say(out, "wide", card(w))
	say(out, "wide in", .B in w)
	say(out, "wide not", .A in w)
	w -= {.C}
	say(out, "wide bits", transmute(u64)w)
	ALL :: Flags{.Fire, .Ice, .Wind, .Stone}
	say(out, "all", card(ALL - f))
	e := Suit(n32(2))
	say(out, "enum", e == .Hearts)
	say(out, "enum number", i32(e) + 1)
	say(out, "enum less", e < .Spades)
	say(out, "enum name", sim.format("%v", e))
	say(out, "enum max", i32(max(Suit)))
	say(out, "enum len", len(Suit))
}
