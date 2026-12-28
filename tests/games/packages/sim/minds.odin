// State machines, behavior trees and navigation, through the bindings that `cheetah bind` makes.
package sim_packages

import "cheetah:behaviortrees"
import "cheetah:navigation"
import "cheetah:sim"
import "cheetah:statemachines"

Mood :: enum i32 {
	Idle,
	Chase,
	Flee,
}

@(component)
Guard :: struct {
	mood:    Mood,
	machine: statemachines.Machine,
	seen:    i32,
}

@(component)
Thinker :: struct {
	mind:  behaviortrees.Mind,
	asked: i32,
}

@(component)
Map_Holder :: struct {
	mesh: navigation.Nav_Mesh,
}

@(on)
minds :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	sim.spawn(Guard{machine = statemachines.MACHINE})
	sim.spawn(Guard{seen = 7}) // Its machine is all zeros, as in Odin
	sim.spawn(Thinker{mind = behaviortrees.MIND})
	holder: Map_Holder
	// Two squares side by side, and one above the second
	for v in ([8][3]f32{{0, 0, 0}, {1, 0, 0}, {2, 0, 0}, {0, 0, 1}, {1, 0, 1}, {2, 0, 1}, {1, 0, 2}, {2, 0, 2}}) {
		append(&holder.mesh.vertices, v)
	}
	for i in ([18]i32{0, 3, 1, 1, 3, 4, 1, 4, 2, 2, 4, 5, 4, 6, 5, 5, 6, 7}) do append(&holder.mesh.indices, i)
	built := navigation.build(&holder.mesh)
	sim.print(sim.format("mesh built %v, %d triangles", built, navigation.triangle_count(holder.mesh)))
	corners: [dynamic][3]f32
	status := navigation.find_path(holder.mesh, {0.1, 0, 0.5}, {1.5, 0, 1.9}, -1, &corners)
	sim.print(
		sim.format(
			"path complete %v, %d corners, the middle one at %d %d",
			status == .Complete,
			len(corners),
			i32(corners[1].x),
			i32(corners[1].z),
		),
	)
	at, triangle := navigation.nearest(holder.mesh, {5, 3, 0.5}, -1)
	sim.print(sim.format("nearest %d %d, on a triangle %v", hundredth(at.x), hundredth(at.y), triangle >= 0))
	sim.spawn(holder)
	kind := behaviortrees.Node{kind = .Wait}.kind // A word of Purr that's a member of Cheetah's own
	sim.print(sim.format("waits %v", kind == .Wait))
}

@(system)
guards :: proc(guard: ^Guard, time: sim.Time) {
	if time.tick > 6 do return
	if time.tick == 3 do guard.mood = .Chase
	if time.tick == 5 do statemachines.restart(&guard.machine)
	if from, entered := statemachines.change(&guard.machine, i32(guard.mood), time.tick); entered {
		sim.print(sim.format("guard %d entered %v from %d at %d", guard.seen, guard.mood, from, time.tick))
	}
}

LOOK, STEP :: 0, 1

@(system)
think :: proc(thinker: ^Thinker, time: sim.Time) {
	if time.tick > 6 do return
	// Look, and when it fails step three times
	NODES :: []behaviortrees.Node {
		{kind = .Selector, parent = -1, first = 1, next = -1},
		{kind = .Leaf, value = LOOK, parent = 0, first = -1, next = 2},
		{kind = .Repeat, value = 3, parent = 0, first = 3, next = -1},
		{kind = .Leaf, value = STEP, parent = 2, first = -1, next = -1},
	}
	for {
		leaf, more := behaviortrees.next(&thinker.mind, NODES, time.tick)
		if !more do break
		thinker.asked += 1
		sim.print(sim.format("tick %d leaf %d", time.tick, leaf))
		behaviortrees.report(&thinker.mind, .Failure if leaf == LOOK else .Success)
	}
}
