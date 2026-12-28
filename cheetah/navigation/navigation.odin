// Made by `cheetah bind navigation` from the package's own Purr sources: changes here are lost.
package navigation

import "cheetah:sim"

// Which package a match with this in it is built with
PURR_PACKAGE :: "navigation"

@(purr = "Navigation.PathStatus")
Path_Status :: enum i32 {
	Complete, // from the start to the end
	// the end can't be reached: to the reachable point nearest it
	Partial,
	Invalid, // no surface, or a point that isn't a number
}

@(purr = "Navigation.NavMesh")
Nav_Mesh :: struct {
	vertices:     [dynamic][3]f32,
	indices:      [dynamic]i32, // three a triangle
	areas:        [dynamic]i32, // one a triangle (0 to 31), or empty: all 0
	costs:        [dynamic]f32, // a metre's cost in each area, or empty: all 1
	// built: three a triangle, the one across edge i (corners i and i + 1), or -1
	neighbors:    [dynamic]i32,
	centers:      [dynamic][3]f32, // built
	// built: buckets seen from above, `gridCols` by `gridRows` cells of `gridCell` from (`gridX`, `gridZ`), each
	// holding the triangles whose bounds reach over it, in order (bucket b's are bucketItems[bucketStart[b]] up to
	// bucketStart[b + 1])
	grid_x:       f32,
	grid_z:       f32,
	grid_cell:    f32,
	grid_cols:    i32,
	grid_rows:    i32,
	bucket_start: [dynamic]i32,
	bucket_items: [dynamic]i32,
	built:        bool,
}

@(purr = "{0}.TriangleCount()", simulation)
triangle_count :: proc(nav_mesh: Nav_Mesh) -> i32 {sim.only_in_a_match()}

// Works out which triangles meet. False, and nothing to search, for indices out of range or not three a
// triangle, points that aren't finite, or areas not one a triangle.
@(purr = "{0}.Build()", simulation)
build :: proc(nav_mesh: ^Nav_Mesh) -> bool {sim.only_in_a_match()}

// Each vertex's point: the first vertex at the same place, within a ten-thousandth of a metre on every axis (a
// millionth of the farthest coordinate, past 100 m), so triangles that meet at a place meet whatever their
// vertices are: separate tiles of a grid, and vertices kept apart by their uvs or normals
@(purr = "{0}.SamePoints()", simulation)
same_points :: proc(nav_mesh: Nav_Mesh) -> [dynamic]i32 {sim.only_in_a_match()}

// The buckets: about two triangles a bucket, each triangle in every bucket its bounds (a little wider, so a
// point on its edge is in one of them) reach over
@(purr = "{0}.Bucket()", simulation)
bucket :: proc(nav_mesh: ^Nav_Mesh) {sim.only_in_a_match()}

@(purr = "{0}.BucketX({1})", simulation)
bucket_x :: proc(nav_mesh: Nav_Mesh, x: f32) -> i32 {sim.only_in_a_match()}

@(purr = "{0}.BucketZ({1})", simulation)
bucket_z :: proc(nav_mesh: Nav_Mesh, z: f32) -> i32 {sim.only_in_a_match()}

@(purr = "{0}.Corner({1}, {2})", simulation)
corner :: proc(nav_mesh: Nav_Mesh, triangle: i32, i: i32) -> [3]f32 {sim.only_in_a_match()}

@(purr = "{0}.AreaOf({1})", simulation)
area_of :: proc(nav_mesh: Nav_Mesh, triangle: i32) -> i32 {sim.only_in_a_match()}

@(purr = "{0}.Walkable({1}, {2})", simulation)
walkable :: proc(nav_mesh: Nav_Mesh, triangle: i32, mask: i32) -> bool {sim.only_in_a_match()}

@(purr = "{0}.CostOf({1})", simulation)
cost_of :: proc(nav_mesh: Nav_Mesh, triangle: i32) -> f32 {sim.only_in_a_match()}

// The point on a walkable triangle nearest `p`, and its triangle; -1 with no walkable triangle.
@(purr = "{0}.Nearest({1}, {2}, out {r0})", simulation)
nearest :: proc(nav_mesh: Nav_Mesh, p: [3]f32, mask: i32) -> (point: [3]f32, result: i32) {sim.only_in_a_match()}

// The path from `from` to `to` as its corners (both ends included, each on the surface), through the triangles
// `mask` lets it walk, cheapest by the areas' costs.
@(purr = "{0}.FindPath({1}, {2}, {3}, {4})", simulation)
find_path :: proc(nav_mesh: Nav_Mesh, from: [3]f32, to: [3]f32, mask: i32, corners: ^[dynamic][3]f32) -> Path_Status {
	sim.only_in_a_match()
}

// The funnel's line is the shortest in the triangles A* went through, which may bend where a straight line fits
// (a grid's diagonals all one way): each corner the surface lets one see past is dropped.
@(purr = "{0}.Straighten({1}, {2})", simulation)
straighten :: proc(nav_mesh: Nav_Mesh, corners: ^[dynamic][3]f32, mask: i32) {sim.only_in_a_match()}

// A* over the triangles: their order from start to goal (or to the reachable one nearest the goal) in `route`.
@(purr = "{0}.Search({1}, {2}, {3}, {4}, {5}, {6})", simulation)
search :: proc(
	nav_mesh: Nav_Mesh,
	start: i32,
	goal: i32,
	from: [3]f32,
	to: [3]f32,
	mask: i32,
	route: ^[dynamic]i32,
) -> bool {
	sim.only_in_a_match()
}

// The corners of the straightest line through the triangles of `route` (the simple stupid funnel)
@(purr = "{0}.Funnel({1}, {2}, {3}, {4})", simulation)
funnel :: proc(nav_mesh: Nav_Mesh, route: []i32, from: [3]f32, to: [3]f32, corners: ^[dynamic][3]f32) {
	sim.only_in_a_match()
}

// How far along the surface from `from` toward `to` one can walk in a straight line: true and where, where an
// edge with nothing walkable across it is met first; false where `to` is reached (`hit` is then `to`, on the
// surface).
@(purr = "{0}.Raycast({1}, {2}, {3}, out {r0})", simulation)
raycast :: proc(nav_mesh: Nav_Mesh, from: [3]f32, to: [3]f32, mask: i32) -> (hit: [3]f32, ok: bool) {
	sim.only_in_a_match()
}

// Whether a point seen from above is in a triangle (its edges included)
@(purr = "{0}.Inside({1}, {2})", simulation)
inside :: proc(nav_mesh: Nav_Mesh, t: i32, p: [2]f32) -> bool {sim.only_in_a_match()}

// A point seen from above, put on a triangle's plane (its height there)
@(purr = "{0}.OnTriangle({1}, {2})", simulation)
on_triangle :: proc(nav_mesh: Nav_Mesh, t: i32, p: [2]f32) -> [3]f32 {sim.only_in_a_match()}

// Twice the area of a, b, c seen from above, above 0 for a triangle facing up (cross(b - a, c - a).y > 0): c is on
// the right of a to b, walking on the surface
@(purr = "Navigation.Side({0}, {1}, {2})", simulation)
side :: proc(a: [3]f32, b: [3]f32, c: [3]f32) -> f32 {sim.only_in_a_match()}

@(purr = "Navigation.Same({0}, {1})", simulation)
same :: proc(a: [3]f32, b: [3]f32) -> bool {sim.only_in_a_match()}

@(purr = "Navigation.Add({0}, {1})", simulation)
add :: proc(corners: ^[dynamic][3]f32, p: [3]f32) {sim.only_in_a_match()}

finite :: proc {
	finite_1,
	finite_2,
}

@(purr = "Navigation.Finite({0})", simulation)
finite_1 :: proc(v: f32) -> bool {sim.only_in_a_match()}
@(purr = "Navigation.Finite({0})", simulation)
finite_2 :: proc(v: [3]f32) -> bool {sim.only_in_a_match()}

// Where segment a to b crosses segment p to q, as a fraction of a to b
@(purr = "Navigation.Crosses({0}, {1}, {2}, {3}, out {r0})", simulation)
crosses :: proc(a: [2]f32, b: [2]f32, p: [2]f32, q: [2]f32) -> (along: f32, ok: bool) {sim.only_in_a_match()}

// The point of triangle a, b, c nearest p (Ericson, Real-Time Collision Detection, 5.1.5)
@(purr = "Navigation.ClosestOnTriangle({0}, {1}, {2}, {3})", simulation)
closest_on_triangle :: proc(p: [3]f32, a: [3]f32, b: [3]f32, c: [3]f32) -> [3]f32 {sim.only_in_a_match()}
