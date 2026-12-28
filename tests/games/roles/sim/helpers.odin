// Rows, tasks and edits as procedures pass them on
package roles

import "cheetah:sim"

// Another library's tags are its own
Tagged :: struct {
	points: i32 `notpurr:"something" json:"p"`,
}

armor_of :: proc(row: Armored_Row) -> i32 {return row.armor.points * 100 + row.body.health}
armor_twice :: proc(row: Armored_Row) -> i32 {return armor_of(row) * 2}
total :: proc(rows: []Armored_Row, count: proc(row: Armored_Row) -> i32) -> (sum: i32) {
	for row in rows do sum += count(row)
	return
}

@(system, after = edits)
rows_passed :: proc(_: sim.With(Main), rows: []Armored_Row, time: sim.Time) {
	if time.tick != 1 do return
	say(time, sim.format("rows passed %d %d %d", total(rows, armor_of), total(rows, armor_twice), Tagged{3}.points))
}

@(task)
say_later :: proc(ticks, value: i32) {
	sim.wait_ticks(ticks)
	sim.print(sim.format("later %d", value))
}

@(on)
start_named :: proc(_: sim.Spawned, _: sim.With(Main)) {sim.start(task = say_later, b = i32(5), a = i32(2))}

// What one branch does to a list is nothing to the other
@(system, after = rows_passed)
branches :: proc(world: ^sim.World, log: Log, time: sim.Time, _: sim.With(Main)) {
	if time.tick != 1 do return
	numbers: [dynamic]i32
	append(&numbers, 6)
	p := &numbers[0]
	if body, ok := sim.edit(world, log.second, Body); ok && body.health > 1000 {
		clear(&numbers)
		body.health = 1
	} else {
		say(time, sim.format("branch %d", p^))
	}
}
