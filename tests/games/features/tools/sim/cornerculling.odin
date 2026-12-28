// cornerculling through the generated bindings.
package features
import "cheetah:cornerculling"
import "cheetah:sim"

@(on)
check_wall :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	world: cornerculling.Culling_World
	wall := cornerculling.OCCLUDER
	wall.bounds = {
		center  = {5, 0, 0},
		extents = {0.5, 5, 5},
	}
	cornerculling.rebuild(&world, []cornerculling.Occluder{wall})
	query := cornerculling.CULLING_QUERY
	query.target.center = {10, 0, 0}
	result := cornerculling.query(world, query)
}
