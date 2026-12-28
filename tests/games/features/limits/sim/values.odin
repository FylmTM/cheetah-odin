// Alternatives to shared storage, byte indexing and ambiguous evaluation in docs/LIMITS.md.
#+feature dynamic-literals
package features

import "cheetah:sim"

Item :: struct {
	name: string,
	xs:   [dynamic]i32,
}

copy_scores :: proc() -> i32 {
	a := [dynamic]i32{1}
	b := sim.clone(a)
	b[0] = 2
	return a[0] + b[0]
}

copy_items :: proc(items: []Item) -> [dynamic]Item {
	copies: [dynamic]Item
	for it in items {
		append(&copies, Item{name = it.name, xs = sim.clone(it.xs)})
	}
	return copies
}

sum_range :: proc(scores: []i32, first, past: int) -> (sum: i32) {
	for i in first ..< past do sum += scores[i]
	return
}

use_range :: proc() -> i32 {
	scores := [dynamic]i32{10, 20, 30}
	return sum_range(scores[:], 1, len(scores))
}

grow_map :: proc() -> int {
	m := map[int]int {
		1 = 1,
	}
	keys: [dynamic]int
	for k in m do append(&keys, k + 10)
	for k in keys do m[k] = 1
	return len(m)
}

text_size :: proc(text: string) -> i32 {
	return sim.char_count(text)
}

Saved_Score :: struct {
	points: i32,
}

read_score :: proc(text: string) -> i16 {
	if saved, ok := sim.read_json(text, Saved_Score).?; ok {
		return i16(clamp(saved.points, -32768, 32767))
	}
	return 0
}

raise :: proc(v: ^[2]f32) -> [2]f32 {
	v^ += 1
	return v^
}

ordered_sum :: proc() -> [2]f32 {
	v: [2]f32
	next := raise(&v)
	return v + next
}

add_both :: proc(a, b: ^i32) {
	a^ += 1
	b^ += 1
}

copy_argument :: proc() -> i32 {
	x: i32
	other := x
	add_both(&x, &other)
	return x + other
}

format_position :: proc(at: [2]i32) -> string {
	return sim.format("%d, %d", at.x, at.y)
}

append_empty :: proc() -> int {
	items: [dynamic]Item
	append(&items, Item{name = "sword"}, Item{})
	return len(items)
}

unwrap :: proc(value: Maybe(i32)) -> bool {
	if number, ok := value.?; ok do return number == 3
	return false
}

// A constant record with slices can hold text; a constant array of strings cannot.
Plan :: struct {
	name:  string,
	costs: []i32,
}

PLAN :: Plan {
	name  = "sword",
	costs = {10, 20},
}
