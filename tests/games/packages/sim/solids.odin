// Box3D by itself, geometry, corner culling and chunks: numbers that can be worked out by hand
package sim_packages

import "cheetah:box3d"
import "cheetah:chunks"
import "cheetah:cornerculling"
import "cheetah:geometry"
import "cheetah:sim"

@(component)
Marble :: struct {
	touches: i32,
}

@(singleton)
Solids :: struct {
	floor, marble: sim.Entity,
	islands:       i32,
	scene:         cornerculling.Culling_World,
}

@(on)
make_solids :: proc(_: sim.Early_Spawned, _: sim.With(Main), solids: ^Solids) {
	ground := box3d.BODY
	ground.type = .Static
	floor := box3d.BOX
	floor.size = {20, 1, 20}
	solids.floor = sim.spawn(ground, floor)
	marble := box3d.BODY
	marble.position = {1, 3, 2}
	viewer := chunks.VIEWER
	viewer.player = sim.player(0)
	solids.marble = sim.spawn(marble, box3d.SPHERE, Marble{}, viewer)

	turned, axle := box3d.wheel_pose(box3d.WHEEL, {3, 4, 5}, 1) // Two results and nothing else
	nodes := box3d.build_scene({}) // One
	sim.print(
		sim.format(
			"wheel at %d %d %d, turned %d; %d nodes",
			i32(turned.x),
			hundredth(turned.y),
			i32(turned.z),
			hundredth(axle.w),
			len(nodes),
		),
	)

	mesh: geometry.Mesh
	geometry.add_box(&mesh, {1, 2, 3}, {2, 4, 6})
	bounds := geometry.get_bounds(mesh)
	half := geometry.extents(bounds)
	sim.print(
		sim.format(
			"box %d triangles, valid %v, half %d %d %d",
			geometry.triangle_count(mesh),
			geometry.valid(mesh),
			i32(half.x),
			i32(half.y),
			i32(half.z),
		),
	)
	geometry.transform(&mesh, {10, 0, 0}, 1, {1, 1, 1})
	middle := geometry.center(geometry.get_bounds(mesh))
	sim.print(sim.format("box moved to %d %d %d", i32(middle.x), i32(middle.y), i32(middle.z)))

	wall := cornerculling.OCCLUDER
	wall.bounds = {
		center  = {5, 0, 0},
		extents = {0.5, 5, 5},
	}
	cornerculling.rebuild(&solids.scene, []cornerculling.Occluder{wall})
	look := cornerculling.CULLING_QUERY
	look.target.center = {10, 0, 0}
	behind := cornerculling.query(solids.scene, look)
	look.target.center = {0, 0, 10}
	beside := cornerculling.query(solids.scene, look)
	sim.print(
		sim.format(
			"behind the wall %v by %d, beside it %v",
			behind.status == .Occluded,
			behind.occluder,
			cornerculling.is_visible(beside),
		),
	)
	sim.print(
		sim.format(
			"chunk %s, of a point %s",
			chunks.key([3]i32{1, -2, 3}, 0),
			chunks.key(chunks.chunk_at({17, -1, 0}, 16), 4),
		),
	)
}

@(on)
marble_touches :: proc(touch: box3d.Touched, marble: ^Marble) {marble.touches += 1}
@(on)
fill :: proc(_: chunks.Loading, chunk: chunks.Chunk, solids: ^Solids) {
	solids.islands += 1
	if chunk.at == {} do sim.print("the chunk around the marble is made")
}

@(system, after = box3d.Physics_Stages.Step)
look_at_solids :: proc(_: sim.With(Main), solids: Solids, physics: box3d.Physics, world: sim.World, time: sim.Time) {
	if time.tick != 150 do return
	body := sim.get(world, solids.marble, box3d.Body)
	sim.print(
		sim.format(
			"marble rests at %d, touched the floor %v",
			hundredth(body.position.y),
			sim.get(world, solids.marble, Marble).touches > 0,
		),
	)
	hit, met := box3d.raycast(physics, {1, 10, 2}, {1, -10, 2})
	sim.print(
		sim.format(
			"ray from above met the marble %v %v at %d",
			met,
			hit.entity == solids.marble,
			hundredth(hit.point.y),
		),
	)
	sim.print(sim.format("%d chunks", solids.islands))
}
