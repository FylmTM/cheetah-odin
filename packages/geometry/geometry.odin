// Made by `cheetah bind geometry` from the package's own Purr sources: changes here are lost.
package geometry

import "cheetah:sim"

// Which package a match with this in it is built with
PURR_PACKAGE :: "geometry"

// An axis-aligned box: its least and greatest corner. `empty` when no point was in it.
@(purr = "Geometry.Bounds")
Bounds :: struct {
	min:   [3]f32,
	max:   [3]f32,
	empty: bool,
}

// What a Bounds begins with. A literal without it is zero where it says nothing.
@(initial)
BOUNDS :: Bounds {
	empty = true,
}

// A mesh: a point each vertex, and for each the attributes the lists that aren't empty hold (one per vertex where
// a list has any). `indices` are triangles, three a triangle.
@(purr = "Geometry.Mesh")
Mesh :: struct {
	vertices: [dynamic][3]f32,
	normals:  [dynamic][3]f32,
	// xyz along the u of `uvs`; w is 1 or -1, which way v runs (bitangent = cross(n, t) * w)
	tangents: [dynamic][4]f32,
	uvs:      [dynamic][2]f32,
	indices:  [dynamic]i32,
}

@(purr = "{0}.Center()", simulation)
center :: proc(bounds: Bounds) -> [3]f32 {sim.only_in_a_match()}

@(purr = "{0}.Extents()", simulation)
extents :: proc(bounds: Bounds) -> [3]f32 {sim.only_in_a_match()}

@(purr = "{0}.TriangleCount()", simulation)
triangle_count :: proc(mesh: Mesh) -> i32 {sim.only_in_a_match()}

@(purr = "{0}.Clear()", simulation)
clear :: proc(mesh: ^Mesh) {sim.only_in_a_match()}

// The smallest box around every vertex.
@(purr = "{0}.GetBounds()", simulation)
get_bounds :: proc(mesh: Mesh) -> Bounds {sim.only_in_a_match()}

// Whether every list is one a vertex (or empty), every index is a vertex, and every point is finite.
@(purr = "{0}.Valid()", simulation)
valid :: proc(mesh: Mesh) -> bool {sim.only_in_a_match()}

// Another mesh's vertices and triangles added after this one's. An attribute one of the two has and the other
// hasn't is filled with zeros for the other's vertices, so the lists stay one a vertex.
@(purr = "{0}.Append({1})", simulation)
append :: proc(mesh: ^Mesh, other: Mesh) {sim.only_in_a_match()}

// Every vertex moved: scaled, then turned, then moved by `offset`. Normals and tangents turn with it (a scale
// that isn't the same on each axis bends them: `RecalculateNormals` after). A scale with an odd number of
// negative axes turns each triangle over too, so its front stays outside.
@(purr = "{0}.Transform({1}, {2}, {3})", simulation)
transform :: proc(mesh: ^Mesh, offset: [3]f32, rotation: quaternion128, scale: [3]f32) {sim.only_in_a_match()}

// Each triangle turned over: its front becomes its back. Normals are turned round too.
@(purr = "{0}.FlipWinding()", simulation)
flip_winding :: proc(mesh: ^Mesh) {sim.only_in_a_match()}

@(purr = "{0}.TurnTriangles()", simulation)
turn_triangles :: proc(mesh: ^Mesh) {sim.only_in_a_match()}

// Vertices whose points are within `tolerance` on every axis (on the same multiple of it, rounded) and whose
// normals and uvs are the same made one, the first of them kept; triangles that then have a corner twice are
// dropped. 0 welds only points that are equal. Gives how many vertices were removed.
@(purr = "{0}.Weld({1})", simulation)
weld :: proc(mesh: ^Mesh, tolerance: f32) -> i32 {sim.only_in_a_match()}

// Each vertex's normal: its triangles' faces, each weighted by the angle of the triangle's corner at the vertex
// (so how a surface is cut into triangles doesn't lean it: a cube's welded corner points straight out), made one
// long. A vertex that is in no triangle, or only in ones with no area, gets (0, 0, 0). Seams (vertices at one
// point that weren't welded) keep their sides apart: a hard edge.
@(purr = "{0}.RecalculateNormals()", simulation)
recalculate_normals :: proc(mesh: ^Mesh) {sim.only_in_a_match()}

// Each vertex's tangent from its triangles' uvs, made at right angles to its normal: what a normal map needs.
// False, and nothing changed, without a uv and a normal each vertex.
@(purr = "{0}.RecalculateTangents()", simulation)
recalculate_tangents :: proc(mesh: ^Mesh) -> bool {sim.only_in_a_match()}

// A box of `size` about `center`: 24 vertices (4 a side, so its edges are hard), 12 triangles, normals and uvs
// (0 to 1 across each side). False, and nothing added, for a size that isn't finite or is below 0.
@(purr = "{0}.AddBox({1}, {2})", simulation)
add_box :: proc(mesh: ^Mesh, center: [3]f32, size: [3]f32) -> bool {sim.only_in_a_match()}

// A flat grid facing up (+y) of `size` (x by z) about `center`, `cells` squares each way: (cells.x + 1) by
// (cells.y + 1) vertices with normals and uvs. With `heights` (one a vertex, row by row along x, then z; empty
// for flat) each vertex is raised by its height, and normals follow the surface: a terrain's chunk. False, and
// nothing added, for fewer than one cell, more than 1,024 a side, a size below 0 or heights of another count.
@(purr = "{0}.AddGrid({1}, {2}, {3}, {4})", simulation)
add_grid :: proc(mesh: ^Mesh, center: [3]f32, size: [2]f32, cells: [2]i32, heights: []f32) -> bool {
	sim.only_in_a_match()
}

// A sphere of `radius` about `center`: `segments` around (at least 3) by `rings` from pole to pole (at least 2),
// with normals and uvs; the seam at u = 0 and 1 has a vertex each side. False, and nothing added, past 1,024
// either way, or for a radius below 0 or not finite.
@(purr = "{0}.AddSphere({1}, {2}, {3}, {4})", simulation)
add_sphere :: proc(mesh: ^Mesh, center: [3]f32, radius: f32, segments: i32, rings: i32) -> bool {
	sim.only_in_a_match()
}

// A cylinder along y of `radius` and `height` about `center`, `segments` around (3 to 1,024), capped at both
// ends: the side's normals point out, each cap's along y (hard edges). False, and nothing added, for a radius
// or height below 0 or not finite.
@(purr = "{0}.AddCylinder({1}, {2}, {3}, {4})", simulation)
add_cylinder :: proc(mesh: ^Mesh, center: [3]f32, radius: f32, height: f32, segments: i32) -> bool {
	sim.only_in_a_match()
}

// The attributes a shape adds are filled for the vertices before it that had none, so lists stay one a vertex.
@(purr = "{0}.Prepare()", simulation)
prepare :: proc(mesh: ^Mesh) {sim.only_in_a_match()}

@(purr = "{0}.Vertex({1}, {2}, {3})", simulation)
vertex :: proc(mesh: ^Mesh, at: [3]f32, normal: [3]f32, uv: [2]f32) {sim.only_in_a_match()}

@(purr = "{0}.Triangle({1}, {2}, {3})", simulation)
triangle :: proc(mesh: ^Mesh, a: i32, b: i32, c: i32) {sim.only_in_a_match()}

// One side of a box: facing `normal`, `right` and `up` across it, `away` from the center, half `w` by `h`.
@(purr = "{0}.Side({1}, {2}, {3}, {4}, {5}, {6}, {7})", simulation)
side :: proc(mesh: ^Mesh, center: [3]f32, normal: [3]f32, right: [3]f32, up: [3]f32, away: f32, w: f32, h: f32) {
	sim.only_in_a_match()
}

// Normals of the vertices from `start` on, from the triangles from `triangles` on (those that use them alone),
// each face weighted by its corner's angle.
@(purr = "{0}.SmoothNormals({1}, {2})", simulation)
smooth_normals :: proc(mesh: ^Mesh, start: i32, triangles: i32) {sim.only_in_a_match()}

@(purr = "{0}.Same({1}, {2}, {3})", simulation)
same :: proc(mesh: Mesh, a: i32, b: i32, step: f32) -> bool {sim.only_in_a_match()}

finite :: proc {
	finite_1,
	finite_2,
}

@(purr = "Geometry.Finite({0})", simulation)
finite_1 :: proc(v: f32) -> bool {sim.only_in_a_match()}
@(purr = "Geometry.Finite({0})", simulation)
finite_2 :: proc(v: [3]f32) -> bool {sim.only_in_a_match()}

// The angle at `at` between the edges to `b` and `c`, in radians; 0 where an edge has no length.
@(purr = "Geometry.Corner({0}, {1}, {2})", simulation)
corner :: proc(at: [3]f32, b: [3]f32, c: [3]f32) -> f32 {sim.only_in_a_match()}

// The multiple of `step` a point rounds to, each axis; with no step, the point's own bits (equal points only).
@(purr = "Geometry.Cell({0}, {1})", simulation)
cell :: proc(p: [3]f32, step: f32) -> [3]i32 {sim.only_in_a_match()}
