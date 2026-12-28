// Made by `cheetah bind behaviortrees` from the package's own Purr sources: changes here are lost.
package behaviortrees

import "cheetah:sim"

// Which package a match with this in it is built with
PURR_PACKAGE :: "behaviortrees"

@(purr = "BehaviorTrees.Status")
Status :: enum i32 {
	Running,
	Success,
	Failure,
}

@(purr = "BehaviorTrees.Kind")
Kind :: enum i32 {
	Leaf, // the game's: `value` says which
	// its children in turn while they succeed: Success when all have, Failure at the first that fails
	Sequence,
	// its children in turn while they fail: Success at the first that succeeds, Failure when all have failed
	Selector,
	Inverter, // its child's Success is Failure and Failure Success
	Succeeder, // Success whatever its child gives
	// its child again, `value` times (0: for ever), one a tick at most; Failure at the child's first
	Repeat,
	Wait, // Running for `value` ticks, then Success
	// its child, then Failure without running it for `value` ticks after it finished
	Cooldown,
}

@(purr = "BehaviorTrees.Node")
Node :: struct {
	kind:   Kind,
	value:  i32,
	parent: i32,
	first:  i32, // first child
	next:   i32, // next sibling
}

// What a Node begins with. A literal without it is zero where it says nothing.
@(initial)
NODE :: Node {
	parent = -1,
	first  = -1,
	next   = -1,
}

// What the tree's walk is doing: going down into the node on top, or handing `returned` up to it
@(purr = "BehaviorTrees.Walk")
Walk :: enum i32 {
	Down,
	Up,
	Leaf,
	Over,
}

// A place in a tree. A component has one for each tree it runs
@(purr = "BehaviorTrees.Mind")
Mind :: struct {
	path:     [dynamic]i32, // the nodes from the root to the one running
	// each node's: a composite's child, a Repeat's count, a Wait's or Cooldown's tick
	memory:   [dynamic]i32,
	walk:     Walk,
	returned: Status,
	last:     Status, // what the root gave when it last finished
	tick:     i32, // the tick the walk is of
	// nodes gone through this tick: a tree that would go round for ever stops
	steps:    i32,
}

// What a Mind begins with. A literal without it is zero where it says nothing.
@(initial)
MIND :: Mind {
	tick = -1,
}

// The next leaf to run this tick, true; or false: nothing more runs this tick.
@(purr = "{0}.Next({1}, {2}, out {r0})", simulation)
next :: proc(mind: ^Mind, nodes: []Node, now: i32) -> (leaf: i32, ok: bool) {sim.only_in_a_match()}

// What the leaf `Next` gave did: Running asks it again next tick; Success or Failure goes on up the tree.
@(purr = "{0}.Report({1})", simulation)
report :: proc(mind: ^Mind, status: Status) {sim.only_in_a_match()}

// The tree from its root again, at the next tick's walk.
@(purr = "{0}.Reset()", simulation)
reset :: proc(mind: ^Mind) {sim.only_in_a_match()}

@(purr = "{0}.Enter({1}, {2}, {3})", simulation)
enter :: proc(mind: ^Mind, nodes: []Node, node: i32, now: i32) {sim.only_in_a_match()}

@(purr = "{0}.Finish({1})", simulation)
finish :: proc(mind: ^Mind, status: Status) {sim.only_in_a_match()}

@(purr = "{0}.Down({1}, {2})", simulation)
down :: proc(mind: ^Mind, nodes: []Node, now: i32) {sim.only_in_a_match()}

@(purr = "{0}.Up({1}, {2})", simulation)
up :: proc(mind: ^Mind, nodes: []Node, now: i32) {sim.only_in_a_match()}

@(purr = "{0}.Child({1}, {2}, {3})", simulation)
child :: proc(mind: Mind, nodes: []Node, node: i32, index: i32) -> i32 {sim.only_in_a_match()}
