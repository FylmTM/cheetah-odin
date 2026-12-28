// A guard that finds its way with a mesh, sees around no corners and thinks with a tree: four of Cheetah's packages
package rules

import "cheetah:behaviortrees"
import "cheetah:box2d"
import "cheetah:cornerculling"
import "cheetah:geometry"
import "cheetah:navigation"
import "cheetah:sim"
import "cheetah:statemachines"

Doing :: enum i32 {
	Resting,
	Walking,
	Hunting,
}

// Where it goes: to somebody, or to a place
Goal :: union {
	sim.Entity,
	[2]f32,
}

@(component)
Guard :: struct {
	at:      [2]f32 `purr:"position"`,
	doing:   Doing,
	machine: statemachines.Machine,
	mind:    behaviortrees.Mind,
	goal:    Goal,
	path:    [dynamic][2]f32,
	post:    i32,
	alarms:  i32,
}

@(singleton)
Ground :: struct {
	mesh:  navigation.Nav_Mesh,
	sight: cornerculling.Culling_World,
}

@(rodata)
POSTS := [?][2]f32{{-5.5, -3}, {5.5, -3}, {5.5, 3}, {-5.5, 3}}
@(rodata)
WALLS := [?][4]f32{{-2.5, 0, 1, 5}, {2.5, 0, 1, 5}} // Middle and size

// The packages think in 3D with y up. The floor is their x and z
flat :: proc(at: [2]f32) -> [3]f32 {return {at.x, 0, at.y}}

@(on)
make_guard :: proc(_: sim.Early_Spawned, _: sim.With(Main), ground: ^Ground) {
	middle := PLACES[.Guard]
	floor: geometry.Mesh
	geometry.add_grid(&floor, flat(middle), SIZE - 1, {13, 8}, {})
	ground.mesh.vertices = sim.clone(floor.vertices)
	// Without the triangles that a wall stands on
	for i := 0; i < len(floor.indices); i += 3 {
		a, b, c :=
			floor.vertices[floor.indices[i]],
			floor.vertices[floor.indices[i + 1]],
			floor.vertices[floor.indices[i + 2]]
		if in_wall((a.xz + b.xz + c.xz) / 3 - middle) do continue
		append(&ground.mesh.indices, floor.indices[i], floor.indices[i + 1], floor.indices[i + 2])
	}
	built := navigation.build(&ground.mesh)
	sim.ensure(built, "the guard has a floor")
	blocks: [dynamic]cornerculling.Occluder
	for wall in WALLS {
		sim.spawn(box2d.Body{position = middle + wall.xy}, box2d.Box{size = wall.zw})
		block := cornerculling.OCCLUDER
		block.bounds = {
			center  = flat(middle + wall.xy),
			extents = {wall.z / 2, 2, wall.w / 2},
		}
		append(&blocks, block)
	}
	cornerculling.rebuild(&ground.sight, blocks[:])
	sim.spawn(Guard{at = middle + POSTS[0], machine = statemachines.MACHINE, mind = behaviortrees.MIND})
}

in_wall :: proc(at: [2]f32) -> bool {
	for wall in WALLS {
		if sim.abs(at.x - wall.x) < wall.z / 2 + 0.3 && sim.abs(at.y - wall.y) < wall.w / 2 + 0.3 do return true
	}
	return false
}

sees :: proc(ground: Ground, from, to: [2]f32) -> bool {
	look := cornerculling.CULLING_QUERY
	look.observer.center, look.target.center = flat(from), flat(to)
	return cornerculling.is_visible(cornerculling.query(ground.sight, look))
}

// The tree's leaves, which the rules answer
Leaf :: enum i32 {
	See,
	Hunt,
	Walk,
}

@(system)
think :: proc(guard: ^Guard, ground: Ground, players: []Player_Row, time: sim.Time) {
	// Hunt whom it sees. Otherwise walk to the next post, and rest there
	TREE :: []behaviortrees.Node {
		{kind = .Selector, parent = -1, first = 1, next = -1},
		{kind = .Sequence, parent = 0, first = 2, next = 4},
		{kind = .Leaf, value = i32(Leaf.See), parent = 1, first = -1, next = 3},
		{kind = .Leaf, value = i32(Leaf.Hunt), parent = 1, first = -1, next = -1},
		{kind = .Sequence, parent = 0, first = 5, next = -1},
		{kind = .Leaf, value = i32(Leaf.Walk), parent = 4, first = -1, next = 6},
		{kind = .Wait, value = 45, parent = 4, first = -1, next = -1},
	}
	seen := sim.NONE
	for row in players {
		if is_at(row.body.position, .Guard) && sees(ground, guard.at, row.body.position) do seen = row.entity
	}
	if seen != sim.NONE && guard.doing != .Hunting do behaviortrees.reset(&guard.mind)
	guard.doing = .Resting
	for {
		leaf, more := behaviortrees.next(&guard.mind, TREE, time.tick)
		if !more do break
		answer := behaviortrees.Status.Failure
		switch Leaf(leaf) {
		case .See:
			if seen != sim.NONE do answer = .Success
		case .Hunt:
			guard.goal = seen
			if seen != sim.NONE {
				guard.doing = .Hunting
				answer = .Running
			}
		case .Walk:
			post := PLACES[.Guard] + POSTS[guard.post]
			guard.goal = post
			guard.doing = .Walking
			answer = .Running
			if sim.distance(guard.at, post) < 0.2 {
				guard.post = (guard.post + 1) % len(POSTS)
				answer = .Success
			}
		}
		behaviortrees.report(&guard.mind, answer)
	}
}

@(system, after = think)
go :: proc(guard: ^Guard, ground: Ground, world: sim.World, time: sim.Time) {
	if _, entered := statemachines.change(&guard.machine, i32(guard.doing), time.tick);
	   entered && guard.doing == .Hunting {
		guard.alarms += 1
	}
	to: [2]f32
	switch goal in guard.goal {
	case sim.Entity:
		to = sim.get(world, goal, box2d.Body).position
	case [2]f32:
		to = goal
	case nil:
		return
	}
	if guard.doing == .Resting do return
	corners: [dynamic][3]f32
	navigation.find_path(ground.mesh, flat(guard.at), flat(to), -1, &corners)
	clear(&guard.path)
	for corner in corners do append(&guard.path, corner.xz)
	if len(guard.path) < 2 do return
	way := guard.path[1] - guard.at
	step := (4 if guard.doing == .Hunting else 2) * time.dt
	guard.at = guard.path[1] if sim.length(way) <= step else guard.at + sim.normalize(way) * step
}
