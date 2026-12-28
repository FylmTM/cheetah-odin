// Made by `cheetah bind statemachines` from the package's own Purr sources: changes here are lost.
package statemachines

import "cheetah:sim"

// Which package a match with this in it is built with
PURR_PACKAGE :: "statemachines"

@(purr = "StateMachines.Machine")
Machine :: struct {
	// the state last entered; -1 before the first run, and for a value no state is given for
	entered: i32,
	since:   i32, // the tick it was entered at
	// how many times a state has been entered: 0 before the first run
	changes: i32,
	// Restart(): enter the state again at the next run, even if it hasn't changed
	again:   bool,
}

// What a Machine begins with. A literal without it is zero where it says nothing.
@(initial)
MACHINE :: Machine {
	entered = -1,
}

// Whether the run enters a state: `wanted` is not the state entered last, or Restart() asked. `from` is the state
// to leave (-1: none). The state is entered here, so `entered` and `since` are the new state's after it.
@(purr = "{0}.Change({1}, {2}, out {r0})", simulation)
change :: proc(machine: ^Machine, wanted: i32, now: i32) -> (from: i32, ok: bool) {sim.only_in_a_match()}

// Enter the state again at the next run: its exit, then its enter, run though it hasn't changed
@(purr = "{0}.Restart()", simulation)
restart :: proc(machine: ^Machine) {sim.only_in_a_match()}

// Ticks since the state was entered: 0 at the tick it was
@(purr = "{0}.TicksIn({1})", simulation)
ticks_in :: proc(machine: Machine, now: i32) -> i32 {sim.only_in_a_match()}
