// When a change of what there is shows: at the end of its tick, for everybody. Only that a new entity is there is known
// at once
package roles

import "cheetah:sim"

@(component)
Timed :: struct {
	n: i32,
}

@(component)
Timed_Mark :: struct {
	n: i32,
}

@(singleton)
Timing :: struct {
	it: sim.Entity,
}

@(row)
Timed_Row :: struct {
	timed: Timed,
}

@(row)
Timed_Mark_Row :: struct {
	mark: Timed_Mark,
}

@(system)
change_timed :: proc(timing: ^Timing, time: sim.Time) {
	switch time.tick {
	case 2:
		timing.it = sim.spawn(Timed{1})
	case 4:
		sim.add(timing.it, Timed_Mark{2})
	case 6:
		sim.remove(timing.it, Timed_Mark)
	case 8:
		sim.destroy(timing.it)
	}
}

@(system, after = change_timed)
see_timed :: proc(world: sim.World, timing: Timing, time: sim.Time, timed: []Timed_Row, marked: []Timed_Mark_Row) {
	if time.tick < 2 || time.tick > 9 do return
	sim.print(
		sim.format(
			"timing %d there %v marked %v rows %d %d",
			time.tick,
			sim.exists(world, timing.it),
			sim.has(world, timing.it, Timed_Mark),
			len(timed),
			len(marked),
		),
	)
}
