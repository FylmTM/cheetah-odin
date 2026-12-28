// What the frontend passes on and Cheetah's own compiler refuses: it's told where the Odin is, too
package rejected

import "cheetah:sim"

@(settings)
SETTINGS :: sim.Settings {
	title     = "Rejected",
	tick_rate = 60,
}

@(scene)
Main :: struct {}
@(component)
Body :: struct {
	health: i32,
	at:     [2]f32,
}

@(row)
Body_Row :: struct {
	entity: sim.Entity,
	body:   Body,
}

@(singleton)
Wave :: struct {
	values, others: [dynamic]i32,
	grid:           sim.Grid2(i32),
	n:              i32,
}

@(scene)
Hall :: struct {
	size: i32,
}

@(scene)
Attic :: struct {
	size: i32,
}

@(prepare)
prepares_with_rows :: proc(hall: Hall, rows: []Body_Row, wave: ^Wave) {
	for row in rows do wave.n += row.body.health
}

@(scene)
Loft :: struct {
	size: i32,
}

@(task)
later :: proc(n: i32) {sim.wait_ticks(n)}
starts_later :: proc(n: i32) {sim.start(later, n)}
@(prepare)
prepares_by_starting :: proc(loft: Loft, wave: ^Wave) { 	//! prepare can't start async tasks
	starts_later(loft.size)
	wave.n = 1
}

@(prepare)
prepares_by_loading :: proc(attic: Attic, wave: ^Wave) { 	//! prepare can't load a scene
	sim.load_scene(Hall{1})
	wave.n = attic.size
}

@(system)
other_place :: proc(wave: ^Wave) {
	for i in sim.parallel_places(wave.values) {
		wave.values[i + 1] = 1 //! can only change its own element
	}
}

@(system)
other_list :: proc(wave: ^Wave) {
	for i in sim.parallel_places(wave.values) {
		wave.others[i] = 1 //! can only change its own place
	}
}

@(system)
grows :: proc(wave: ^Wave) {
	for i in sim.parallel_places(wave.values) {
		append(&wave.values, i) //! can only change its own place
	}
}

@(system)
last_of_rows :: proc(rows: []Body_Row, wave: ^Wave) {
	for row in sim.parallel(rows) {
		wave.n = row.body.health //! can only change its own place
	}
}

@(system)
spawns_in_parallel :: proc(rows: []Body_Row) {
	for row in sim.parallel(rows) {
		sim.destroy(row.entity) //! can't add, remove or destroy
	}
}

second :: proc(values: ^[dynamic]i32) {
	for i in sim.parallel_places(values^) do values[i] = 1 //! must be in a system, view or handler
}

@(system)
in_a_procedure :: proc(wave: ^Wave) {second(&wave.values)}
