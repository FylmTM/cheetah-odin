package state_new

Team :: enum { Blue, Black, Red, Green }
Item :: struct { weight: f32, id: i32, name: string }
Node :: struct { next: ^Node, item: ^Item, n: int }

State :: struct {
	added:   [3]f64,
	count:   f64,
	team:    Team,
	by_team: [Team]int,
	buffer:  [8]u8,
	text:    string,
	first:   Item,
	items:   [dynamic]Item,
	chosen, link: ^Item,
	nodes:   Node,
	part:    []u8,
	place:   rawptr,
}
Same :: struct { p: ^Same, act: proc(n: i32) -> i32, m: map[string]int }
Other_Proc :: struct { act: proc(n: i64) -> i32 }
Other_Target :: struct { p: ^Item }
Proc_Of_State :: struct { n: i32, more: i32, act: proc(s: ^Proc_Of_State) }
