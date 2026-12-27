// Lists and pointers of the state that share memory, and what's said of what a new type can't hold
package carry_test

import "core:mem"
import "core:slice"
import "core:testing"
import "cheetah:carry"
import "old"
import "new"

@(test)
empty_soa :: proc(t: ^testing.T) {
	Dot :: struct { x,y: i32 }
	A :: struct { buf: [1024]u8, arena: mem.Arena, dots: #soa[dynamic]Dot }
	B :: struct { more: [2]int, buf: [1024]u8, arena: mem.Arena, dots: #soa[dynamic]Dot }
	a: A
	b: B
	mem.arena_init(&a.arena, a.buf[:])
	a.dots = make_soa(#soa[dynamic]Dot,0,4,mem.arena_allocator(&a.arena))
	if !testing.expect(t, cap(a.dots)==4 && a.dots.x!=nil && a.dots.y!=nil) do return
	converts(t,&b,&a)
	testing.expectf(t, cap(b.dots)==0 || b.dots.x!=nil && b.dots.y!=nil, "cap=%d x=%p y=%p",cap(b.dots),b.dots.x,b.dots.y)
}

@(test)
live_soa :: proc(t: ^testing.T) {
	Dot :: struct { x,y: i32 }
	A :: struct { buf: [1024]u8, arena: mem.Arena, dots: #soa[dynamic]Dot }
	B :: struct { more: [2]int, buf: [1024]u8, arena: mem.Arena, dots: #soa[dynamic]Dot }
	a: A
	b: B
	mem.arena_init(&a.arena, a.buf[:])
	a.dots = make_soa(#soa[dynamic]Dot,1,4,mem.arena_allocator(&a.arena))
	a.dots[0] = {23,41}
	converts(t,&b,&a)
	testing.expect(t, b.dots.allocator.data==&b.arena)
	if !testing.expect(t, cap(b.dots)==4 && raw_data(b.dots.x)!=nil && raw_data(b.dots.y)!=nil && raw_data(b.dots.x)!=raw_data(a.dots.x) && raw_data(b.dots.y)!=raw_data(a.dots.y)) do return
	append_soa(&b.dots,Dot{6,7})
	testing.expect(t, b.dots[0].x==23 && b.dots[0].y==41 && b.dots[1].x==6 && b.dots[1].y==7)
}

@(test)
removed_first :: proc(t: ^testing.T) {
	Unit :: struct { hp: int }
	A :: struct { player: struct { pet: Unit, hp: int }, selected: ^Unit }
	B :: struct { player: Unit, selected: ^Unit }
	a := A{player={{7},91}}
	a.selected = &a.player.pet
	b: B
	if !testing.expect_value(t, carry.stuck(info(B),info(A)), "") do return
	at,lost := carry.value(&b,&a,info(B),info(A))
	testing.expectf(t,at=="selected","expected blocked at selected, got at=%q lost=%v selected==player=%v player.hp=%d",at,lost,b.selected==&b.player,b.player.hp)
}

@(test)
removed_second :: proc(t: ^testing.T) {
	Unit :: struct { hp: int }
	A :: struct { player: struct { hp: int, pet: Unit }, selected: ^Unit }
	B :: struct { player: Unit, selected: ^Unit }
	a := A{player={91,{7}}}
	a.selected = &a.player.pet
	b: B
	if !testing.expect_value(t, carry.stuck(info(B),info(A)), "") do return
	at,lost := carry.value(&b,&a,info(B),info(A))
	testing.expect(t,at=="selected" && len(lost)==0)
}

@(test)
cleared_alias :: proc(t: ^testing.T) {
	A :: struct { all, scratch: [dynamic]i32 }
	B :: struct { all, scratch: [dynamic]i64 }
	a: A
	b: B
	append(&a.all, 6, 8)
	a.scratch = a.all
	clear(&a.scratch)
	defer { delete(a.all); delete(b.all) }
	converts(t, &b, &a)
	testing.expectf(t, len(b.scratch)==0 && cap(b.scratch)>=2 && raw_data(b.scratch)==raw_data(b.all),
		"all=%p scratch=%p scratch.cap=%d", raw_data(b.all),raw_data(b.scratch),cap(b.scratch))
}

@(test)
lost_alias :: proc(t: ^testing.T) {
	A :: struct { a,b: [dynamic]i32 }
	B :: struct { a,b: [dynamic]u8 }
	a: A
	b: B
	append(&a.a, 7,-1)
	a.b = a.a
	defer { delete(a.a); delete(b.a) }
	converts(t, &b, &a, {"a","b"})
	testing.expect(t, b.a[1]==0 && b.b[1]==0)
}

@(test)
fixed_shrink :: proc(t: ^testing.T) {
	A :: struct { counts: [3]i32 }
	B :: struct { counts: [2]i32 }
	becomes(t,A{{4,5,6}},B{{4,5}}) // It has no place any more, and isn't said
}

@(test)
removed_index :: proc(t: ^testing.T) {
	E :: enum { A,B,C }
	F :: enum { A,C }
	A :: struct { points: [E]int }
	B :: struct { points: [F]int }
	becomes(t,A{{.A=2,.B=41,.C=7}},B{{.A=2,.C=7}})
}

@(test)
moved_struct :: proc(t: ^testing.T) {
	Hud :: struct { coins: int }
	A :: struct { hud: Hud, level: int }
	B :: struct { ui: struct { hud: Hud }, level: int }
	becomes(t,A{{18},3},B{{},3})
}

@(test)
inline_rows :: proc(t: ^testing.T) {
	A :: struct { rows: [dynamic;2]struct { text: string, n: i32 } }
	B :: struct { rows: [dynamic;3]struct { text: string, n: i64 } }
	a: A
	b: B
	resize(&a.rows,1)
	a.rows[0] = {"abc",32}
	converts(t,&b,&a)
	testing.expect(t,len(b.rows)==1 && b.rows[0].text=="abc" && b.rows[0].n==32)
}

// A view with one of these begins anew when its elements' type changes
@(test)
maps_and_slices_of_changed_types :: proc(t: ^testing.T) {
	testing.expect_value(t, carry.stuck(info(struct { zoom: int, rows: map[int]struct { n: i64 } }), info(struct { zoom: int, rows: map[int]struct { n: i32 } })), "rows")
	testing.expect_value(t, carry.stuck(info(struct { items: [dynamic]i64, span: []i64 }), info(struct { items: [dynamic]i32, span: []i32 })), "span")
}

@(test)
renamed :: proc(t: ^testing.T) {
	A :: struct { gold: int, level: int }
	B :: struct { coins: int, level: int }
	becomes(t,A{17,3},B{0,3})
}

@(test)
three_aliases :: proc(t: ^testing.T) {
	A :: struct { a,b,c: [dynamic]i16 }
	B :: struct { c,b,a: [dynamic]i64 }
	a: A
	b: B
	append(&a.a, 2,7,9)
	a.b, a.c = a.a, a.a
	defer { delete(a.a); delete(b.a) }
	converts(t, &b, &a)
	if !testing.expect(t, raw_data(b.a) == raw_data(b.b) && raw_data(b.a) == raw_data(b.c) && len(b.b)==3) do return
	b.b[1] = -4
	testing.expect(t, b.c[1] == -4 && b.a[1] == -4 && a.a[1] == 7)
}

@(test)
selected :: proc(t: ^testing.T) {
	A :: struct { items: [dynamic]old.Item, chosen: ^old.Item, n: ^i32 }
	B :: struct { chosen: ^new.Item, items: [dynamic]new.Item, n: ^i32 }
	a: A
	b: B
	append(&a.items,old.Item{12,"iron"},old.Item{31,"gold"})
	a.chosen, a.n = &a.items[1], &a.items[1].id
	defer { delete(a.items); delete(b.items) }
	converts(t,&b,&a)
	if !testing.expect_value(t,len(b.items),2) do return
	testing.expect(t,b.chosen==&b.items[1] && b.n==&b.items[1].id && b.chosen.name=="gold" && b.n^==31)
}

@(test)
slice_of_rows :: proc(t: ^testing.T) {
	A :: struct { data: [dynamic]i32, span: []i32, selected: ^i32 }
	B :: struct { selected: ^i32, span: []i32, data: [dynamic]i32 }
	a: A
	b: B
	append(&a.data, 6,7,8,9)
	defer delete(a.data)
	a.span, a.selected = a.data[1:3], &a.data[2]
	converts(t,&b,&a)
	testing.expect(t, raw_data(b.span) == &b.data[1] && b.selected==&b.span[1] && slice.equal(b.span, []i32{7,8}))
}

@(test)
map_values :: proc(t: ^testing.T) {
	Row :: struct { list: [dynamic]^int, part: []int }
	A :: struct { data: [3]int, rows: map[int]Row }
	B :: struct { rows: map[int]Row, added: int, data: [4]int }
	a := A{data={4,5,6}}
	b: B
	row := Row{part=a.data[1:]}
	append(&row.list, &a.data[2], &a.data[0])
	a.rows[1] = row
	a.rows[2] = row
	defer { delete(row.list); delete(a.rows) }
	converts(t,&b,&a)
	for i in 1..=2 {
		r := b.rows[i]
		testing.expect(t, len(r.list)==2 && r.list[0]==&b.data[2] && r.list[1]==&b.data[0] && raw_data(r.part)==&b.data[1])
	}
}

@(test)
enum_edit :: proc(t: ^testing.T) {
	E :: enum { Idle,Run,Fly }
	F :: enum { Idle,Walk,Run,Jump }
	A :: struct { mode: E, keys: bit_set[E], times: [E]i32 }
	B :: struct { mode: F, keys: bit_set[F], times: [F]u8 }
	becomes(t,A{.Run,{.Run,.Fly},{.Idle=2,.Run=9,.Fly=0}},B{.Run,{.Run},{.Idle=2,.Walk=0,.Run=9,.Jump=0}},{"keys"})
}

@(test)
union_edit :: proc(t: ^testing.T) {
	A :: struct { selected, other: union { i32,old.Pair } }
	B :: struct { selected, other: union { new.Pair,f32,i32 } }
	becomes(t,A{old.Pair{3,5},i32(0)},B{new.Pair{3,5},i32(0)})
}

@(test)
empty_list :: proc(t: ^testing.T) {
	A :: struct { rows: [dynamic]i32 }
	B :: struct { rows: [dynamic]i64 }
	a: A
	b: B
	converts(t,&b,&a)
	defer delete(b.rows)
	testing.expect_value(t,len(b.rows),0)
	append(&b.rows, 8)
	testing.expect(t,len(b.rows)==1 && b.rows[0]==8)
}

@(test)
numbers :: proc(t: ^testing.T) {
	A :: struct { n: [5]i32, u: [3]i32, real: [3]f64 }
	B :: struct { n: [6]i8, u: [3]u8, real: [3]i8 }
	becomes(t,A{{-129,-128,0,127,128},{-1,255,256},{-128.75,127.5,128}},
		B{{0,-128,0,127,0,0},{0,255,0},{-128,127,0}},{"n","u","real"})
}

@(test)
inserted_flag :: proc(t: ^testing.T) {
	E :: enum { Ready, Running, Paused }
	F :: enum { Ready, Loading, Running, Paused }
	A :: struct { state: E, show: bit_set[E], timers: [E]i32 }
	B :: struct { state: F, show: bit_set[F], timers: [F]i32 }
	becomes(t,A{.Running,{.Running,.Paused},{.Ready=3,.Running=5,.Paused=7}},
		B{.Running,{.Running,.Paused},{.Ready=3,.Loading=0,.Running=5,.Paused=7}})
}
