// The build before. Its type table has others than the next one's, in another order
package carry_library

import "core:mem"
import "core:mem/virtual"
import "../parts"

Only_Here :: struct { a, b, c: [3]map[string]Only_Here_Too }
Only_Here_Too :: union { f64, ^Only_Here, [dynamic]string }
@(export) keeps_them: Only_Here

Color :: enum u8 { Red, Blue, Green }
Plain :: struct { n: i32, y: f32 }
Item :: struct { id: i32, at: ^int }
Thing :: struct { id: i32, at: ^int }
In_Union :: struct { x: int, u: union { f32, ^int, Item }, one: Maybe(^int), v: union { Plain, int }, w: union #no_nil { int, ^int } }
In_Map :: struct { x: int, m: map[string]^int, items: map[int]Item }
In_Enum :: struct { c: Color, by: [Color]i32, set: bit_set[Color], all: [dynamic]Color, big: i32, real: f32 }
In_Arena :: struct { arena: mem.Arena, buffer: [4096]u8, a, b: [dynamic]int, text: string }
In_Virtual :: struct { arena: virtual.Arena, a, b: [dynamic]int, m: map[int]int }
Map_In_Arena :: struct { arena: mem.Arena, buffer: [8192]u8, m: map[int]int }
Relaid_In_Arena :: struct { arena: mem.Arena, buffer: [4096]u8, items: [dynamic]Thing }
Relaid :: struct { x: int, items: [dynamic]Thing, chosen: ^Thing }
Token :: struct { n: i32 }
Hand :: struct { held: union { [2]Token, bool } }

nothing :: proc(s: ^$T) -> string { return "" }

@(export)
carry_parts :: proc() -> []parts.Part {
	@(static) all: [9]parts.Part
	all = {
		parts.part("union", In_Union, proc(s: ^In_Union) { s.x = 87; s.u = &s.x; s.one = &s.x; s.v = Plain{4, 5}; s.w = &s.x }, nothing),
		parts.part("map", In_Map, proc(s: ^In_Map) { s.x = 87; s.m = make(map[string]^int); s.items = make(map[int]Item); s.m["x"] = &s.x; for i in 0 ..< 40 do s.items[i] = {i32(i), &s.x if i % 2 == 0 else nil} }, nothing),
		parts.part("enum", In_Enum, proc(s: ^In_Enum) { s.c = .Blue; s.by = {.Red = 1, .Blue = 2, .Green = 3}; s.set = {.Blue, .Green}; s.all = make([dynamic]Color); append(&s.all, Color.Green, Color.Red); s.big = -5; s.real = 2.5 }, nothing),
		parts.part("arena", In_Arena, proc(s: ^In_Arena) {
			mem.arena_init(&s.arena, s.buffer[:])
			s.a, s.b = make([dynamic]int, mem.arena_allocator(&s.arena)), make([dynamic]int, mem.arena_allocator(&s.arena))
			append(&s.a, 1, 2, 3); append(&s.b, 4, 5, 6)
			text := make([]u8, 3, mem.arena_allocator(&s.arena)); copy(text, "abc"); s.text = string(text)
		}, nothing),
		parts.part("virtual arena", In_Virtual, proc(s: ^In_Virtual) {
			_ = virtual.arena_init_growing(&s.arena)
			s.a, s.b = make([dynamic]int, virtual.arena_allocator(&s.arena)), make([dynamic]int, virtual.arena_allocator(&s.arena))
			s.m = make(map[int]int, virtual.arena_allocator(&s.arena))
			append(&s.a, 1, 2, 3); append(&s.b, 4, 5, 6); s.m[7] = 8
		}, nothing),
		parts.part("map in an arena", Map_In_Arena, proc(s: ^Map_In_Arena) { mem.arena_init(&s.arena, s.buffer[:]); s.m = make(map[int]int, mem.arena_allocator(&s.arena)); s.m[7] = 8 }, nothing),
		parts.part("another list in an arena", Relaid_In_Arena, proc(s: ^Relaid_In_Arena) { mem.arena_init(&s.arena, s.buffer[:]); s.items = make([dynamic]Thing, mem.arena_allocator(&s.arena)); append(&s.items, Thing{1, nil}) }, nothing),
		parts.part("another list", Relaid, proc(s: ^Relaid) { s.x = 87; s.items = make([dynamic]Thing); append(&s.items, Thing{1, &s.x}, Thing{2, nil}, Thing{3, &s.x}); s.chosen = &s.items[2] }, nothing),
		parts.part("arrays of one name", Hand, proc(s: ^Hand) { s.held = [2]Token{{7}, {9}} }, nothing),
	}
	return all[:]
}
