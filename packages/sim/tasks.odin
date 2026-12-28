// Tasks: procedures that wait and go on in a later tick.
package sim

// A procedure marked `@(task)` can wait inside and go on in a later tick. What it keeps is part of the match, so it
// rolls back like everything else. Start one with sim.start(it, its arguments...).
@(purr = "Task")
Task :: struct {
	id: i64,
	_:  [2]i32,
}

start :: proc {
	start0,
	start1,
	start2,
	start3,
	start4,
	start5,
	start6,
}

@(purr = "start", simulation)
start0 :: proc(task: proc()) -> Task {only_in_a_match()}
@(purr = "start", simulation)
start1 :: proc(task: proc(a: $A), a: A) -> Task {only_in_a_match()}
@(purr = "start", simulation)
start2 :: proc(task: proc(a: $A, b: $B), a: A, b: B) -> Task {only_in_a_match()}
@(purr = "start", simulation)
start3 :: proc(task: proc(a: $A, b: $B, c: $C), a: A, b: B, c: C) -> Task {only_in_a_match()}
@(purr = "start", simulation)
start4 :: proc(task: proc(a: $A, b: $B, c: $C, d: $D), a: A, b: B, c: C, d: D) -> Task {only_in_a_match()}
@(purr = "start", simulation)
start5 :: proc(task: proc(a: $A, b: $B, c: $C, d: $D, e: $E), a: A, b: B, c: C, d: D, e: E) -> Task {
	only_in_a_match()
}

@(purr = "start", simulation)
start6 :: proc(task: proc(a: $A, b: $B, c: $C, d: $D, e: $E, f: $F), a: A, b: B, c: C, d: D, e: E, f: F) -> Task {
	only_in_a_match()
}

@(purr = "await Wait.Ticks({0})", simulation, waits)
wait_ticks :: proc(ticks: i32) {only_in_a_match()}
@(purr = "await Wait.Seconds({0})", simulation, waits)
wait_seconds :: proc(seconds: f32) {only_in_a_match()}
// Seconds that sim.Time_Scale doesn't stretch.
@(purr = "await Wait.UnscaledSeconds({0})", simulation, waits)
wait_unscaled_seconds :: proc(seconds: f32) {only_in_a_match()}
// Until the fixed step has run this many times: what follows runs as `@(system, fixed)` do.
@(purr = "await Wait.Steps({0})", simulation, waits)
wait_steps :: proc(steps: i32) {only_in_a_match()}
// Until the other task ends.
@(purr = "await {0}", simulation, waits)
await :: proc(task: Task) {only_in_a_match()}
@(purr = "{0}.Cancel()", simulation)
cancel :: proc(task: ^Task) {only_in_a_match()}
@(purr = "{0}.isRunning", simulation, reads)
is_running :: proc(task: Task) -> bool {only_in_a_match()}
@(purr = "{0}.isCompleted", simulation, reads)
is_completed :: proc(task: Task) -> bool {only_in_a_match()}
@(purr = "{0}.isCancelled", simulation, reads)
is_cancelled :: proc(task: Task) -> bool {only_in_a_match()}

// An entity's tasks, all of them or those of one procedure: `sim.count_tasks(enemy, burn)`.
count_tasks :: proc {
	count_all_tasks,
	count_tasks_of,
}

@(purr = "Task.Count({0})", simulation, reads)
count_all_tasks :: proc(entity: Entity) -> i32 {only_in_a_match()}
@(purr = "tasks_of", simulation, reads)
count_tasks_of :: proc(entity: Entity, task: $P) -> i32 {only_in_a_match()}
cancel_tasks :: proc {
	cancel_all_tasks,
	cancel_tasks_of,
}

@(purr = "Task.CancelAll({0})", simulation)
cancel_all_tasks :: proc(entity: Entity) {only_in_a_match()}
@(purr = "tasks_of", simulation)
cancel_tasks_of :: proc(entity: Entity, task: $P) {only_in_a_match()}
