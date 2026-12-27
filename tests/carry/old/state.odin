// The state of a program's view in one build. `../new` is the next.
package state_old

Team :: enum { Red, Green, Blue }
Item :: struct { id: i32, name: string }
Node :: struct { next: ^Node, item: ^Item, n: int }

State :: struct {
	count:   i32,
	gone:    string,
	team:    Team,
	by_team: [Team]int,
	buffer:  [8]u8,
	text:    string, // Of `buffer`
	chosen:  ^Item,  // Of `items`
	first:   Item,
	link:    ^Item,  // `first`
	items:   [dynamic]Item,
	nodes:   Node,   // A ring through `nodes` itself
	part:    []u8,   // Of `buffer`
	place:   rawptr, // `count`
	names:   map[int]^i32, // To `count`
	either:  union { ^i32, int }, // To `count`
	act:     proc(n: i32) -> i32,
}
Same :: struct { p: ^Same, act: proc(n: i32) -> i32, m: map[string]int }
Other_Proc :: struct { act: proc(n: i32) -> i32 }
Other_Target :: struct { p: ^Item }
Proc_Of_State :: struct { n: i32, act: proc(s: ^Proc_Of_State) }
