package carry_library

import "core:fmt"
import "core:mem"
import "core:mem/virtual"
import "../parts"

Color :: enum u16 { Black, Green, Red, Blue }
Plain :: struct { more: i64, y: f32, n: i32 }
Item :: struct { id: i32, at: ^int }
In_Union :: struct { more: [3]f32, x: int, u: union { f32, ^int, Item }, one: Maybe(^int), v: union { int, f32, Plain }, w: union #no_nil { int, ^int } }
In_Map :: struct { more: int, x: int, m: map[string]^int, items: map[int]Item }
In_Enum :: struct { more: int, c: Color, by: [Color]i32, set: bit_set[Color], all: [dynamic]Color, big: i64, real: f64 }
In_Arena :: struct { more: [5]int, arena: mem.Arena, buffer: [4096]u8, a, b: [dynamic]int, text: string }
In_Virtual :: struct { more: [5]int, arena: virtual.Arena, a, b: [dynamic]int, m: map[int]int }
Map_In_Arena :: struct { more: int, arena: mem.Arena, buffer: [8192]u8, m: map[int]int }
Thing :: struct { id: i32, more: f32, at: ^int }
Relaid_In_Arena :: struct { arena: mem.Arena, buffer: [4096]u8, items: [dynamic]Thing }
Relaid :: struct { more: int, x: int, items: [dynamic]Thing, chosen: ^Thing }

@(private) told: [512]u8
expect :: proc(ok: bool, format: string, args: ..any) -> string { return "" if ok else fmt.bprintf(told[:], format, ..args) }

// Both go on taking memory, and neither writes over the other
grow :: proc(a, b: ^[dynamic]int) -> string {
	for i in 0 ..< 20 { append(a, 100 + i); append(b, 200 + i) }
	if a[0] != 1 || a[1] != 2 || a[2] != 3 || b[0] != 4 || b[1] != 5 || b[2] != 6 do return expect(false, "it began %v and %v", a[:3], b[:3])
	for i in 0 ..< 20 do if a[3 + i] != 100 + i || b[3 + i] != 200 + i do return expect(false, "it has %v and %v", a[:], b[:])
	return ""
}
Token :: struct { n: i64 }
Hand :: struct { held: union { [1]Token, [2]Token, bool } }

@(export)
carry_parts :: proc() -> []parts.Part {
	@(static) all: [9]parts.Part
	all = {
		parts.part("union", In_Union, nil, proc(s: ^In_Union) -> string {
			u, a := s.u.(^int); v, b := s.v.(Plain); w, c := s.w.(^int)
			return expect(s.x == 87 && a && u == &s.x && s.one == &s.x && b && v.n == 4 && v.y == 5 && c && w == &s.x, "it's %v, and x is at %p", s^, &s.x)
		}),
		parts.part("map", In_Map, nil, proc(s: ^In_Map) -> string {
			for i in 0 ..< 40 do if item, has := s.items[i]; !has || item.id != i32(i) || item.at != (&s.x if i % 2 == 0 else nil) do return expect(false, "%d is %v", i, item)
			s.items[99] = {}
			return expect(s.x == 87 && len(s.m) == 1 && s.m["x"] == &s.x && len(s.items) == 41, "it's %v, and x is at %p", s^, &s.x)
		}),
		parts.part("enum", In_Enum, nil, proc(s: ^In_Enum) -> string {
			return expect(s.c == .Blue && s.by == {.Black = 0, .Green = 3, .Red = 1, .Blue = 2} && s.set == {.Blue, .Green} && len(s.all) == 2 && s.all[0] == .Green && s.all[1] == .Red && s.big == -5 && s.real == 2.5, "it's %v", s^)
		}),
		parts.part("arena", In_Arena, nil, proc(s: ^In_Arena) -> string {
			if why := grow(&s.a, &s.b); why != "" do return why
			begin, end := uintptr(&s.buffer), uintptr(&s.buffer) + len(s.buffer)
			for p in ([]rawptr{raw_data(s.a), raw_data(s.b), raw_data(s.text), raw_data(s.arena.data)}) do if uintptr(p) < begin || uintptr(p) >= end do return expect(false, "%p isn't in %x to %x", p, begin, end)
			return expect(s.text == "abc" && s.a.allocator.data == &s.arena, "it's %q", s.text)
		}),
		parts.part("virtual arena", In_Virtual, nil, check_virtual),
		parts.part("map in an arena", Map_In_Arena, nil, proc(s: ^Map_In_Arena) -> string { return "it should have been refused" }),
		parts.part("another list in an arena", Relaid_In_Arena, nil, proc(s: ^Relaid_In_Arena) -> string { return "it should have been refused" }),
		parts.part("another list", Relaid, nil, proc(s: ^Relaid) -> string {
			return expect(len(s.items) == 3 && s.items[0] == {1, 0, &s.x} && s.items[1] == {2, 0, nil} && s.chosen == &s.items[2] && s.chosen.at == &s.x, "it's %v, and x is at %p", s^, &s.x)
		}),
		parts.part("arrays of one name", Hand, nil, proc(s: ^Hand) -> string { return expect(s.held == [2]Token{{7}, {9}}, "it's %v", s^) }),
	}
	return all[:]
}
check_virtual :: proc(s: ^In_Virtual) -> string {
	if why := grow(&s.a, &s.b); why != "" do return why
	for i in 0 ..< 50 do s.m[i] = i
	if why := expect(s.m[7] == 7 && len(s.m) == 50 && (^mem.Raw_Map)(&s.m).allocator.data == &s.arena && s.a.allocator.data == &s.arena, "it has %v", s.m); why != "" do return why
	virtual.arena_destroy(&s.arena)
	return ""
}
