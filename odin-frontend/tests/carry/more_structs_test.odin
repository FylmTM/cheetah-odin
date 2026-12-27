package carry_test

import "core:testing"
import "core:slice"
import "cheetah:carry"

@(test)
case_field_changes :: proc(t: ^testing.T) {
	A :: struct { top: i32, gone: string, before: i16, nested: struct { a: i32, b: i32, old_label: string } }
	B :: struct { nested: struct { b: i8, new_label: string, a: i64 }, after: i16, top: f32, added: [2]int }
	becomes(t, A{7,"gone",56,{8,-129,"old"}}, B{{0,"",8},0,7,{}}, {"nested.b"})
	becomes(t, A{-3,"gone",11,{18,127,"was"}}, B{{127,"",18},0,-3,{} })
}

@(test)
case_using_and_generic :: proc(t: ^testing.T) {
	A :: struct { using box: Box(i32), marker: bool }
	B :: struct { marker: bool, added: int, using box: Box(i64) }
	a := A{marker=true}
	a.n = -21
	becomes(t, a, B{true,0,{-21}})
	C :: struct { box: Box(i8), marker: bool }
	becomes(t, a, C{{-21},true})
	a.n = 128
	becomes(t, a, C{{0},true}, {"box.n"})
}

@(test)
case_fixed_arrays :: proc(t: ^testing.T) {
	A :: struct { grow: [2]i8, shrink: [4]i32, rows: [2][2]i32, last: u8 }
	B :: struct { grow: [4]i32, shrink: [2]u8, rows: [3][1]i16, last: u8 }
	becomes(t, A{{-8,3},{7,256,99,100},{{3,4},{7,8}},17},
		B{{-8,3,0,0},{7,0},{{3},{7},{0}},17}, {"shrink"})
}

@(test)
case_inline_lists :: proc(t: ^testing.T) {
	A :: struct { a, b: [dynamic; 4]i32 }
	B :: struct { a: [dynamic; 2]i16, b: [dynamic; 6]i64 }
	a: A
	append(&a.a, 7,8,9)
	append(&a.b, -1,2)
	b: B
	converts(t, &b, &a, {"a"})
	testing.expect(t, slice.equal(b.a[:], []i16{7,8}) && slice.equal(b.b[:], []i64{-1,2})) // The room there is, is used
}

@(test)
case_list_structs :: proc(t: ^testing.T) {
	Old_Row :: struct { name: string, score: i32, removed: int }
	New_Row :: struct { score: u8, added: i16, name: string }
	A :: struct { rows: [dynamic]Old_Row }
	B :: struct { rows: [dynamic]New_Row }
	a: A
	b: B
	append(&a.rows, Old_Row{"one",255,8}, Old_Row{"two",-1,7}, Old_Row{"three",6,4})
	defer { delete(a.rows); delete(b.rows) }
	converts(t, &b, &a, {"rows.score"})
	testing.expect(t, slice.equal(b.rows[:], []New_Row{{255,0,"one"},{0,0,"two"},{6,0,"three"}}))
	testing.expect(t, a.rows[1].score == -1)
}

@(test)
case_ragged_lists :: proc(t: ^testing.T) {
	A :: struct { rows: [dynamic][dynamic]i16 }
	B :: struct { rows: [dynamic][dynamic]u8 }
	a: A
	b: B
	a.rows = make([dynamic][dynamic]i16, 3)
	append(&a.rows[0], 4, -1, 255)
	append(&a.rows[2], 8)
	defer {
		for row in a.rows do delete(row)
		for row in b.rows do delete(row)
		delete(a.rows); delete(b.rows)
	}
	converts(t, &b, &a, {"rows"})
	if !testing.expect_value(t, len(b.rows), 3) do return
	testing.expect(t, slice.equal(b.rows[0][:], []u8{4,0,255}))
	testing.expect(t, len(b.rows[1]) == 0)
	testing.expect(t, slice.equal(b.rows[2][:], []u8{8}))
	append(&b.rows[1], 17)
	testing.expect(t, slice.equal(b.rows[1][:], []u8{17}) && len(a.rows[1]) == 0)
}

@(test)
case_branching_tree :: proc(t: ^testing.T) {
	A :: struct { children: [dynamic]A, n: i16 }
	B :: struct { n: u8, added: bool, children: [dynamic]B }
	free_a :: proc(a: A) { for child in a.children do free_a(child); delete(a.children) }
	free_b :: proc(b: B) { for child in b.children do free_b(child); delete(b.children) }
	a := A{n=1}
	b: B
	append(&a.children, A{n=2}, A{n=3})
	append(&a.children[0].children, A{n=4}, A{n=5})
	append(&a.children[1].children, A{n=6})
	append(&a.children[0].children[1].children, A{n=-1}, A{n=7})
	defer { free_a(a); free_b(b) }
	converts(t, &b, &a, {"children.children.children.n"})
	check :: proc(t: ^testing.T, a: A, b: B) {
		testing.expect_value(t, b.n, u8(a.n) if a.n >= 0 else u8(0))
		testing.expect(t, !b.added)
		if !testing.expect_value(t, len(b.children), len(a.children)) do return
		for child, i in a.children do check(t, child, b.children[i])
	}
	check(t, a, b)
}

@(test)
case_preflight_recursive_block :: proc(t: ^testing.T) {
	A :: struct { children: [dynamic]A, item: struct { text: string } }
	B :: struct { children: [dynamic]B, item: struct { text: int } }
	testing.expect_value(t, carry.stuck(info(B), info(A)), "item.text")
	testing.expect_value(t, carry.stuck(info(struct { rows: [dynamic]B }), info(struct { rows: [dynamic]A })), "rows[].item.text")
}

@(test)
case_repeated_loss :: proc(t: ^testing.T) {
	A :: struct { x: [3]i16 }
	B :: struct { x: [3]u8 }
	becomes(t, A{{-1,4,256}}, B{{0,4,0}}, {"x"})
}

@(test)
case_long_path :: proc(t: ^testing.T) {
	Layer :: struct($T: typeid) { saved_settings_for_the_previous_active_profile: T }
	A :: struct { configuration: Layer(Layer(Box(i16))) }
	B :: struct { configuration: Layer(Layer(Box(i8))) }
	becomes(t, A{{{{200}}}}, B{}, {"configuration.saved_settings_for_the_previous_active_profile.saved_settings_for_the_previous_active_profile...n"})
}
