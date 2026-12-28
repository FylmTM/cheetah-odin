// Made by `cheetah bind cornerculling` from the package's own Purr sources: changes here are lost.
package cornerculling

import "cheetah:sim"

// Which package a match with this in it is built with
PURR_PACKAGE :: "cornerculling"

// Bounds use half sizes. A zero extent is valid for an endpoint, including
// a point observer. Blockers must have positive extents on every axis.
@(purr = "CornerCulling.Bounds")
Bounds :: struct {
	center:  [3]f32,
	extents: [3]f32,
}

@(purr = "CornerCulling.OccluderShape")
Occluder_Shape :: enum i32 {
	Box,
	Ellipsoid,
}

@(purr = "CornerCulling.Occluder")
Occluder :: struct {
	bounds:   Bounds,
	rotation: quaternion128,
	shape:    Occluder_Shape,
	mask:     i32,
}

// What a Occluder begins with. A literal without it is zero where it says nothing.
@(initial)
OCCLUDER :: Occluder {
	rotation = 1,
	mask     = -1,
}

@(purr = "CornerCulling.CullingQuery")
Culling_Query :: struct {
	observer:         Bounds,
	target:           Bounds,
	mask:             i32,
	surface_margin:   f32,
	// Extra complete-envelope tests; exhaustion keeps the target visible.
	max_subdivisions: i32,
}

// What a Culling_Query begins with. A literal without it is zero where it says nothing.
@(initial)
CULLING_QUERY :: Culling_Query {
	mask             = -1,
	surface_margin   = 0.0001,
	max_subdivisions = 32,
}

@(purr = "CornerCulling.Status")
Status :: enum i32 {
	Unknown,
	Visible,
	Occluded,
}

@(purr = "CornerCulling.CullingResult")
Culling_Result :: struct {
	status:   Status,
	// Input-list index for a single blocker; -1 for combined/no certificate.
	occluder: i32,
}

// What a Culling_Result begins with. A literal without it is zero where it says nothing.
@(initial)
CULLING_RESULT :: Culling_Result {
	occluder = -1,
}

// Only a candidate, never a remembered answer. Safe after rebuild, update,
// rollback or reuse with a different world: the current box is always retested.
@(purr = "CornerCulling.CullingCache")
Culling_Cache :: struct {
	candidate: i32,
}

@(purr = "CornerCulling.Entry")
Entry :: struct {
	box:      Occluder,
	geometry: Geometry,
	source:   i32,
}

// What a Entry begins with. A literal without it is zero where it says nothing.
@(initial)
ENTRY :: Entry {
	box = OCCLUDER,
}

@(purr = "CornerCulling.SearchResult")
Search_Result :: struct {
	blocker:    i32,
	candidates: [16]i32,
	count:      i32,
	center_hit: bool,
	unknown:    bool,
}

// What a Search_Result begins with. A literal without it is zero where it says nothing.
@(initial)
SEARCH_RESULT :: Search_Result {
	blocker = -1,
}

@(purr = "CornerCulling.Location")
Location :: struct {
	entry: i32,
	leaf:  i32,
}

@(purr = "CornerCulling.Node")
Node :: struct {
	min:    [3]f64,
	max:    [3]f64,
	mask:   i32,
	first:  i32,
	count:  i32,
	escape: i32,
}

@(purr = "CornerCulling.PreparedQuery")
Prepared_Query :: struct {
	min:             [3]f64,
	max:             [3]f64,
	observer_min:    [3]f64,
	observer_max:    [3]f64,
	target_min:      [3]f64,
	target_max:      [3]f64,
	observer_center: [3]f64,
	target_center:   [3]f64,
	observers:       [8][3]f64,
	targets:         [8][3]f64,
	observer_count:  i32,
	target_count:    i32,
	mask:            i32,
	margin:          f64,
}

// Prepared once on rebuild/update. Rotation is normalized in binary64;
// axes are columns of its matrix. Identity retains the original fast path.
@(purr = "CornerCulling.Geometry")
Geometry :: struct {
	center:   [3]f64,
	extents:  [3]f64,
	rounding: [3]f64,
	x:        [3]f64,
	y:        [3]f64,
	z:        [3]f64,
	min:      [3]f64,
	max:      [3]f64,
	shape:    Occluder_Shape,
	mask:     i32,
	aligned:  bool,
	exact:    bool,
}

@(purr = "CornerCulling.CullingWorld")
Culling_World :: struct {
	// Implementation storage. Keep it intact; use Rebuild/Update/Clear.
	entries:   [dynamic]Entry,
	nodes:     [dynamic]Node,
	locations: [dynamic]Location,
	parents:   [dynamic]i32,
	ready:     bool,
}

@(purr = "{0}.IsVisible()", simulation)
is_visible :: proc(culling_result: Culling_Result) -> bool {sim.only_in_a_match()}

finite :: proc {
	finite_1,
	finite_2,
}

@(purr = "CornerCulling.Finite({0})", simulation)
finite_1 :: proc(v: f32) -> bool {sim.only_in_a_match()}
@(purr = "CornerCulling.Finite({0})", simulation)
finite_2 :: proc(v: [3]f32) -> bool {sim.only_in_a_match()}

@(purr = "CornerCulling.Valid({0})", simulation)
valid :: proc(bounds: Bounds) -> bool {sim.only_in_a_match()}

@(purr = "CornerCulling.Solid({0})", simulation)
solid :: proc(box: Occluder) -> bool {sim.only_in_a_match()}

@(purr = "CornerCulling.Overlaps({0}, {1}, {2}, {3})", simulation)
overlaps :: proc(a_min: [3]f64, a_max: [3]f64, b_min: [3]f64, b_max: [3]f64) -> bool {sim.only_in_a_match()}

@(purr = "CornerCulling.Corner({0}, {1}, {2})", simulation)
corner :: proc(min: [3]f64, max: [3]f64, i: i32) -> [3]f64 {sim.only_in_a_match()}

// Binary32 inputs widen before any arithmetic. Outward endpoint padding and
// inward blocker padding deliberately dominate binary64 rounding, including
// cancellation at large coordinates. Tiny/uncertain geometry fails open.
@(purr = "CornerCulling.Roundoff({0})", simulation)
roundoff :: proc(bounds: Bounds) -> [3]f64 {sim.only_in_a_match()}

@(purr = "CornerCulling.Prepare({0})", simulation)
prepare :: proc(query: Culling_Query) -> Prepared_Query {sim.only_in_a_match()}

@(purr = "CornerCulling.Slab({0}, {1}, {2}, {3}, {4}, {5})", simulation)
slab :: proc(start: f64, end: f64, min: f64, max: f64, enter: ^f64, exit: ^f64) -> bool {sim.only_in_a_match()}

@(purr = "CornerCulling.Intersects({0}, {1}, {2}, {3})", simulation)
intersects :: proc(start: [3]f64, end: [3]f64, min: [3]f64, max: [3]f64) -> bool {sim.only_in_a_match()}

@(purr = "CornerCulling.ExactAdd({0}, {1})", simulation)
exact_add :: proc(a: f64, b: f64) -> bool {sim.only_in_a_match()}

@(purr = "CornerCulling.GeometryFor({0})", simulation)
geometry_for :: proc(box: Occluder) -> Geometry {sim.only_in_a_match()}

@(purr = "CornerCulling.Local({0}, {1})", simulation)
local :: proc(g: Geometry, p: [3]f64) -> [3]f64 {sim.only_in_a_match()}

@(purr = "CornerCulling.UnitSphereHits({0}, {1})", simulation)
unit_sphere_hits :: proc(a: [3]f64, b: [3]f64) -> bool {sim.only_in_a_match()}

@(purr = "CornerCulling.Eligible({0}, {1})", simulation)
eligible :: proc(g: Geometry, query: Prepared_Query) -> bool {sim.only_in_a_match()}

// 0: center misses; 1: center hits but full coverage fails; 2: full coverage.
// Search needs both outcomes; compute the center ray only once. Arithmetic and
// corner order match the scalar kernel, including division (not reciprocals).
@(purr = "CornerCulling.Coverage({0}, {1})", simulation)
coverage :: proc(g: Geometry, query: Prepared_Query) -> i32 {sim.only_in_a_match()}

blocks :: proc {
	blocks_1,
	blocks_2,
}

@(purr = "CornerCulling.Blocks({0}, {1})", simulation)
blocks_1 :: proc(g: Geometry, query: Prepared_Query) -> bool {sim.only_in_a_match()}
@(purr = "CornerCulling.Blocks({0}, {1})", simulation)
blocks_2 :: proc(box: Occluder, query: Prepared_Query) -> bool {sim.only_in_a_match()}

// An inscribed rectangular prism in the union of two axis-aligned boxes.
// Intersect the other two axes: NEVER use their enclosing AABB. Only exact
// binary64 bounds may join at equality; uncertain contacts need real overlap.
@(purr = "CornerCulling.Join({0}, {1}, {2})", simulation)
join :: proc(a: Geometry, b: Geometry, axis: i32) -> Geometry {sim.only_in_a_match()}

@(purr = "CornerCulling.Contains({0}, {1})", simulation)
contains :: proc(outer: Geometry, inner: Geometry) -> bool {sim.only_in_a_match()}

@(purr = "CornerCulling.Slice({0}, {1}, {2}, {3})", simulation)
slice :: proc(query: Prepared_Query, observer: bool, axis: i32, upper: bool) -> Prepared_Query {sim.only_in_a_match()}

axis :: proc {
	axis_1,
	axis_2,
}

@(purr = "CornerCulling.Axis({0}, {1})", simulation)
axis_1 :: proc(value: [3]f64, axis: i32) -> f64 {sim.only_in_a_match()}
@(purr = "CornerCulling.Axis({0}, {1})", simulation)
axis_2 :: proc(value: [3]f32, axis: i32) -> f32 {sim.only_in_a_match()}

@(purr = "CornerCulling.SetAxis({0}, {1}, {2})", simulation)
set_axis :: proc(value: ^[3]f64, axis: i32, scalar: f64) {sim.only_in_a_match()}

@(purr = "CornerCulling.Swap({0}, {1}, {2})", simulation)
swap :: proc(entries: ^[dynamic]Entry, a: i32, b: i32) {sim.only_in_a_match()}

// Three-way median selection avoids repeated-centroid degeneration. Invalid
// boxes have a finite zero key and stay in the tree, so Update can enable them.
@(purr = "CornerCulling.Key({0}, {1})", simulation)
key :: proc(entry: Entry, axis: i32) -> f32 {sim.only_in_a_match()}

@(purr = "CornerCulling.Partition({0}, {1}, {2}, {3}, {4})", simulation)
partition :: proc(entries: ^[dynamic]Entry, first: i32, end: i32, middle: i32, axis: i32) {sim.only_in_a_match()}

@(purr = "{0}.Leaf({1}, {2}, {3})", simulation)
leaf :: proc(culling_world: Culling_World, first: i32, count: i32, escape: i32) -> Node {sim.only_in_a_match()}

@(purr = "{0}.BuildBranch({1}, {2})", simulation)
build_branch :: proc(culling_world: ^Culling_World, first: i32, count: i32) {sim.only_in_a_match()}

@(purr = "{0}.Rebuild({1})", simulation)
rebuild :: proc(culling_world: ^Culling_World, boxes: []Occluder) {sim.only_in_a_match()}

// Also recovers the new lookup lists after hot reload of an older layout.
// Preorder escape indices let us recover parents without a separate stack.
@(purr = "{0}.IndexLocations()", simulation)
index_locations :: proc(culling_world: ^Culling_World) {sim.only_in_a_match()}

@(purr = "{0}.Clear()", simulation)
clear :: proc(culling_world: ^Culling_World) {sim.only_in_a_match()}

// Source indices stay stable until the next Rebuild. Updating mask to zero
// disables a door immediately. Refit is synchronous; no stale tree window.
@(purr = "{0}.Update({1}, {2})", simulation)
update :: proc(culling_world: ^Culling_World, source: i32, box: Occluder) -> bool {sim.only_in_a_match()}

query :: proc {
	query_1,
	query_2,
}

@(purr = "{0}.Query({1}, {2})", simulation)
query_1 :: proc(culling_world: Culling_World, query: Culling_Query, cache: ^Culling_Cache) -> Culling_Result {
	sim.only_in_a_match()
}

@(purr = "{0}.Query({1})", simulation)
query_2 :: proc(culling_world: Culling_World, query: Culling_Query) -> Culling_Result {sim.only_in_a_match()}

// Fixed candidate storage and bounded recursion: incomplete proof is visible.
// Every child must be certified, never merely its sampled rays collectively.
@(purr = "{0}.Search({1})", simulation)
search :: proc(culling_world: Culling_World, query: Prepared_Query) -> Search_Result {sim.only_in_a_match()}

@(purr = "{0}.Covered({1}, {2}, {3})", simulation)
covered :: proc(culling_world: Culling_World, query: Prepared_Query, budget: ^i32, depth: i32) -> bool {
	sim.only_in_a_match()
}

@(purr = "{0}.FinishCoverage({1}, {2}, {3}, {4})", simulation)
finish_coverage :: proc(
	culling_world: Culling_World,
	query: Prepared_Query,
	search: Search_Result,
	budget: ^i32,
	depth: i32,
) -> bool {
	sim.only_in_a_match()
}

// Keep this workspace in a separate call so recursive envelopes do not
// retain it on the stack. Closure is bounded; only full rectangular unions
// are retained for another join (inscribed pair prisms may still certify).
@(purr = "{0}.JoinedCoverage({1}, {2}, {3})", simulation)
joined_coverage :: proc(
	culling_world: Culling_World,
	query: Prepared_Query,
	candidates: [16]i32,
	candidate_count: i32,
) -> bool {
	sim.only_in_a_match()
}
