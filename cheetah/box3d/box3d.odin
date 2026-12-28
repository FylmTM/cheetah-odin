// Made by `cheetah bind box3d` from the package's own Purr sources: changes here are lost.
package box3d

import "cheetah:sim"

// Which package a match with this in it is built with
PURR_PACKAGE :: "box3d"

// Where the package's systems are in a tick: all of them are one stage, in
// the order of their explicit stage offsets. A system of a game's that has to write
// into this tick's step says so with [Before(PhysicsStages.Step)]: it then
// runs before any of these, so what it writes into a body is what this tick
// steps from. Any other runs after them, as a package's files compile before
// the game's, and what it writes is the next tick's: but for the ones written
// above a system that's before the stage, which the default order then has
// before it too. [After(PhysicsStages.Step)] holds a system after.
// A [Tick] system, which a front end writes of a developer's method, needs
// neither: the components below that say [Before(PhysicsStages.Step)] put one
// that changes them before the step, as Physics puts one that asks for it.
@(purr = "Box3D.PhysicsStages")
Physics_Stages :: enum i32 {
	Step,
}

@(purr = "Box3D.BodyType")
Body_Type :: enum i32 {
	Static,
	Kinematic,
	Dynamic,
}

// A rigid body. Its place and speeds are Box3D's after each step, and a system
// that writes them moves the body: the next step starts from what they say.
// How it's to be (its type, how gravity pulls on it, how it slows and whether
// it's a bullet) is what code says, when it's spawned or later: the next step
// has it that way.
//
// Whether it's asleep is Box3D's after each step too: at rest, and stepped no
// more until something wakes it. A system that writes `asleep` puts the body
// to sleep or wakes it, at the next step, and one spawned with it starts
// asleep. Box3D sleeps and wakes bodies an island at a time, the bodies that
// touch each other, so a body that's put to sleep takes what it touches with
// it, and one that's woken wakes what it fell asleep with. What code puts to
// sleep in a tick is asleep as that tick's step starts, whatever else it wrote
// into it or into the others that tick.
//
// Where it is and how it's turned are said to be that, for views: when the
// server corrects where this machine had a body, they see it get there over a
// few frames, turning the short way. It changes nothing of the match.
@(purr = "Box3D.Body", component)
Body :: struct {
	type:                     Body_Type,
	position:                 [3]f32, // Where it is: in a sharded world, which shard has it
	rotation:                 quaternion128,
	velocity:                 [3]f32,
	angular_velocity:         [3]f32, // Around each axis, in radians a second
	impulse:                  [3]f32, // Given to the body at the next step, once
	angular_impulse:          [3]f32, // The same, around
	gravity_scale:            f32,
	linear_damping:           f32,
	angular_damping:          f32,
	// The package's own: where the last step left the body, which is how
	// what's written since is told, without asking Box3D
	step_position:            [3]f32,
	step_rotation:            quaternion128,
	step_velocity:            [3]f32,
	step_angular_velocity:    [3]f32,
	bullet:                   bool,
	// The package's own: what Box3D has of how the body is to be, which is how
	// a type, a scale, a damping or a bullet that's written later is told
	step_bullet:              bool,
	// At rest, and not stepped until something wakes it: never so for a static body
	asleep:                   bool,
	// The package's own: whether the last step left it asleep, which is how
	// an `asleep` that code wrote since is told
	step_asleep:              bool,
	step_type:                Body_Type,
	step_gravity_scale:       f32,
	step_linear_damping:      f32,
	step_angular_damping:     f32,
	// Opt this body and all its shapes into bounded collider history
	rewind:                   bool,
	// Its weight is centered where its shapes put it, not at centerOfMass
	automatic_center_of_mass: bool,
	// The package's own: which of the two below Box3D has (Weigh)
	weighed:                  u8,
	// In kilograms, whatever its shapes' volumes: 0 is what their densities make it
	mass:                     f32,
	// From where the body is, in its own frame, where automaticCenterOfMass is false
	center_of_mass:           [3]f32,
	// The package's own: -1 before its first step, then time still (for projections)
	step_sleep_time:          f32,
}

// What a Body begins with. A literal without it is zero where it says nothing.
@(initial)
BODY :: Body {
	type                     = .Dynamic,
	rotation                 = 1,
	gravity_scale            = 1,
	step_rotation            = 1,
	step_type                = .Dynamic,
	step_gravity_scale       = 1,
	automatic_center_of_mass = true,
	step_sleep_time          = -1,
}

// A box on the entity's body, `size` wide, high and deep around `offset`, and
// turned by `rotation` around it.
@(purr = "Box3D.Box", component)
Box :: struct {
	size:     [3]f32,
	offset:   [3]f32,
	rotation: quaternion128,
	density:  f32, // Water's, in kilograms a cubic meter
	friction: f32,
	bounce:   f32,
	// Bodies pass through it, and it sends Touched and Parted for the ones in it
	sensor:   bool,
	// Nothing meets it, no query finds it and it's no part of what its body weighs, until it's false again
	off:      bool,
}

// What a Box begins with. A literal without it is zero where it says nothing.
@(initial)
BOX :: Box {
	size     = {1, 1, 1},
	rotation = 1,
	density  = 1000,
	friction = 0.6,
}

// A sphere on the entity's body.
@(purr = "Box3D.Sphere", component)
Sphere :: struct {
	radius:   f32,
	offset:   [3]f32,
	density:  f32,
	friction: f32,
	bounce:   f32,
	sensor:   bool,
	off:      bool,
}

// What a Sphere begins with. A literal without it is zero where it says nothing.
@(initial)
SPHERE :: Sphere {
	radius   = 0.5,
	density  = 1000,
	friction = 0.6,
}

// A capsule on the entity's body, standing along its y: `height` from end to
// end, round ends included, around `offset`, and turned by `rotation` around it
// (a quarter turn about z lays it along x, as Unity's Direction X does).
@(purr = "Box3D.Capsule", component)
Capsule :: struct {
	radius:   f32,
	height:   f32,
	offset:   [3]f32,
	rotation: quaternion128,
	density:  f32,
	friction: f32,
	bounce:   f32,
	sensor:   bool,
	off:      bool,
}

// What a Capsule begins with. A literal without it is zero where it says nothing.
@(initial)
CAPSULE :: Capsule {
	radius   = 0.5,
	height   = 2,
	rotation = 1,
	density  = 1000,
	friction = 0.6,
}

// Optional controls beyond Body's pose, speeds and impulses. Forces are world
// space, applied at the center of mass for one tick, and then cleared.
@(purr = "Box3D.BodySettings", component)
Body_Settings :: struct {
	force:             [3]f32,
	torque:            [3]f32,
	sleep_speed:       f32,
	safety_factor:     f32,
	enabled:           bool,
	sleeping:          bool,
	lock_position_x:   bool,
	lock_position_y:   bool,
	lock_position_z:   bool,
	lock_rotation_x:   bool,
	lock_rotation_y:   bool,
	lock_rotation_z:   bool,
	fast_rotation:     bool,
	contact_recycling: bool,
}

// What a Body_Settings begins with. A literal without it is zero where it says nothing.
@(initial)
BODY_SETTINGS :: Body_Settings {
	sleep_speed       = 0.05,
	safety_factor     = 0.5,
	enabled           = true,
	sleeping          = true,
	contact_recycling = true,
}

// An entity that is off (Unity's object turned off, `SetActive(false)`): its body is out of the world while it has
// this, as BodySettings.enabled false has it, and apart from that: out while either says so. Nothing meets it, no
// query finds it, nothing moves it, a Target sends it nowhere, and what it touched stops touching it. When it's in
// again it's where its component says, awake, with the speeds its component has (which Unity's 3D physics keeps
// through an object being off, a speed set while it was off among them), and what it touches starts touching it.
// On a Part, its own shapes are out of its body, which goes on without them (TakePartsOff).
// An entity that's never off pays nothing for it.
@(purr = "Box3D.Off", component, sparse)
Off :: struct {}

// Shared by the shapes on this entity, including a Part's shapes. Categories
// and masks are bit sets. Equal nonzero groups override the masks: positive
// groups collide and negative groups do not. Sensors never see other sensors.
@(purr = "Box3D.CollisionFilter", component)
Collision_Filter :: struct {
	category: i64,
	mask:     i64,
	group:    i32,
}

// What a Collision_Filter begins with. A literal without it is zero where it says nothing.
@(initial)
COLLISION_FILTER :: Collision_Filter {
	category = 1,
	mask     = -1,
}

// On a Part whose CollisionFilter is its body's (a host where the body has the layers, as Godot's, whose shapes have
// none): the step has it say what the body's entity's says. A part without this has a filter of its own. On a wheel's
// Part, the wheel's `category` and `mask` do, but for the ones code gave the wheel itself (SetWheelCategory, SetWheelMask).
@(purr = "Box3D.FiltersAsBody", component, sparse)
Filters_As_Body :: struct {}

// An indexed triangle surface on a static body: its points and triangles, or a mesh
// the engine's editor exported (`baked`), not both.
// Indices are zero-based triples, counterclockwise from the front. Scale, then
// rotation, then offset apply in body space. At most 1,048,576 points and as
// many triangles. Geometry and material changes apply at the next physics step.
//
// Another `moveScale` alone scales the mesh as it was cooked, about the body's own axes, without cooking it again: what
// code resizes as a match runs goes there. An axis nearer 0 than 0.01 counts as that.
@(purr = "Box3D.MeshCollider", component)
Mesh_Collider :: struct {
	vertices:   [dynamic][3]f32,
	indices:    [dynamic]i32,
	baked:      [dynamic]u8, // An asset's, whose ID is all a step compares
	scale:      [3]f32,
	offset:     [3]f32,
	rotation:   quaternion128,
	move_scale: [3]f32,
	friction:   f32,
	bounce:     f32,
	off:        bool,
}

// What a Mesh_Collider begins with. A literal without it is zero where it says nothing.
@(initial)
MESH_COLLIDER :: Mesh_Collider {
	scale      = {1, 1, 1},
	rotation   = 1,
	move_scale = {1, 1, 1},
	friction   = 0.6,
}

// A convex hull of points, on any body: its own points, or those of a mesh the Unity editor exported (`baked`;
// its triangles aren't read), not both. Scale, then rotation, then offset apply in body
// space. Box3D keeps at most 128 corners, 128 faces and 128 edges, the furthest out.
//
// The hull cooked is then moved as a whole, without cooking it again: scaled by `moveScale`, turned by
// `moveRotation`, then moved by `moveOffset`. What changes every tick goes there (a collider on an animated bone:
// the hull cooked in the bone's frame, moved where the bone is), and costs a few numbers a corner and a face.
@(purr = "Box3D.HullCollider", component)
Hull_Collider :: struct {
	vertices:      [dynamic][3]f32,
	baked:         [dynamic]u8, // An asset's, whose ID is all a step compares
	scale:         [3]f32,
	offset:        [3]f32,
	rotation:      quaternion128,
	move_scale:    [3]f32,
	move_rotation: quaternion128,
	move_offset:   [3]f32,
	density:       f32,
	friction:      f32,
	bounce:        f32,
	sensor:        bool,
	off:           bool,
}

// What a Hull_Collider begins with. A literal without it is zero where it says nothing.
@(initial)
HULL_COLLIDER :: Hull_Collider {
	scale         = {1, 1, 1},
	rotation      = 1,
	move_scale    = {1, 1, 1},
	move_rotation = 1,
	density       = 1000,
	friction      = 0.6,
}

@(purr = "Box3D.HeightFieldCollider", component)
Height_Field_Collider :: struct {
	heights:        [dynamic]f32, // Row major: x + z * columns
	holes:          [dynamic]u8, // Optional: one byte per cell; nonzero means a hole
	// Or, not both, a terrain the engine's editor exported: its heights, holes, columns,
	// rows and the spacing of its grid, which `scale` multiplies
	baked:          [dynamic]u8,
	columns:        i32,
	rows:           i32,
	scale:          [3]f32,
	minimum_height: f32,
	maximum_height: f32,
	friction:       f32,
	bounce:         f32,
	off:            bool,
}

// What a Height_Field_Collider begins with. A literal without it is zero where it says nothing.
@(initial)
HEIGHT_FIELD_COLLIDER :: Height_Field_Collider {
	scale          = {1, 1, 1},
	maximum_height = 1,
	friction       = 0.6,
}

// The entity's shapes are on another entity's body: `of`'s. An entity has one
// shape of each kind at most, so a body of several boxes is a body and a part
// for each box past its first. A part is an entity of its own: destroying it
// takes its shapes off the body, and it's destroyed with the body. One whose
// `of` has no body when its shapes would be made is destroyed too.
@(purr = "Box3D.Part", component)
Part :: struct {
	of: sim.Entity, // The body it's part of
}

// Two bodies started touching, or stopped: sent to each, with the other, once
// for each pair of their shapes. `part` is whose shape of this entity's it
// was, and `otherPart` whose of the other's: the entity itself, for a shape of
// its own, or the part the shape is on.
//
// A shape that's a sensor stops nothing, and sends them for what comes into it
// and leaves it, to its own entity and to the other's; two sensors say nothing
// of each other. `other` is no entity when the other one was destroyed while
// they touched: its parting still comes, from `default`. A part that was
// destroyed, on a body that stays, still says its body: the part is `default`.
// `sensor` says it was a sensor's: one of the two shapes is a sensor, and the
// other came into it or left it.
@(purr = "Box3D.Touched", event)
Touched :: struct {
	other:      sim.Entity,
	part:       sim.Entity,
	other_part: sim.Entity,
	sensor:     bool,
}

@(purr = "Box3D.Parted", event)
Parted :: struct {
	other:      sim.Entity,
	part:       sim.Entity,
	other_part: sim.Entity,
	sensor:     bool,
}

// Two bodies met faster than Physics.hitSpeed: sent to each, with the other,
// once a step for each pair of their shapes, while they go on meeting that
// fast. `point` is where, `speed` how fast they closed on each other there,
// and `normal` the way this entity was pushed: from the other towards it.
@(purr = "Box3D.Hit", event)
Hit :: struct {
	other:  sim.Entity,
	point:  [3]f32,
	normal: [3]f32,
	speed:  f32,
}

// A point where an entity's body touches another's, as the last step left it
// (Physics.Touching): the other, which shape of each touches as Touched names
// them (the entity itself for a shape of its own, or its part), where in the
// world, the way this entity is pushed there (from the other towards it), how
// far apart the two surfaces are (negative where they overlap), and how hard
// the step pushed the two apart there, over all its substeps, in newton
// seconds.
@(purr = "Box3D.TouchPoint")
Touch_Point :: struct {
	other:      sim.Entity,
	part:       sim.Entity,
	other_part: sim.Entity,
	point:      [3]f32,
	normal:     [3]f32,
	separation: f32,
	impulse:    f32,
}

// What a ray or a shape that's cast met first: the body's entity, the part
// its shape is on (the entity itself, for a shape of its own), where, the
// shape's surface there, and how far along the way from 0 to 1.
@(purr = "Box3D.QueryFilter")
Query_Filter :: struct {
	category: i64, // -1, every category, asks nothing of a shape's own mask
	mask:     i64,
}

// What a Query_Filter begins with. A literal without it is zero where it says nothing.
@(initial)
QUERY_FILTER :: Query_Filter {
	category = 1,
	mask     = -1,
}

@(purr = "Box3D.RayHit")
Ray_Hit :: struct {
	entity:   sim.Entity,
	part:     sim.Entity,
	point:    [3]f32,
	normal:   [3]f32,
	fraction: f32,
}

@(purr = "Box3D.ShapeRecord")
Shape_Record :: struct {
	owner:  sim.Entity,
	body:   i64,
	shape:  i64,
	source: [dynamic]u8,
	kind:   i32,
}

@(purr = "Box3D.ShapeSlots")
Shape_Slots :: struct {
	box:          i32,
	sphere:       i32,
	capsule:      i32,
	mesh:         i32,
	hull:         i32,
	height_field: i32,
}

@(purr = "Box3D.ShapeChange")
Shape_Change :: struct {
	owner:  sim.Entity,
	body:   i64,
	before: i64,
	after:  i64,
	kind:   i32,
	sensor: bool,
}

// Box3D's world. In a sharded world each shard keeps its own ([Native]) of
// the bodies it owns, and a body that goes to another shard is made there anew
// from its Body; the settings are the world's, as a game sets them.
@(purr = "Box3D.Physics", singleton)
Physics :: struct {
	gravity:           [3]f32,
	substeps:          i32,
	// How the world steps, as Box3D has it unless a game says: how stiff two
	// bodies that touch are held apart, in cycles a second, how fast that
	// springing dies down (1 just stops it), and how fast two that overlap are
	// pushed apart at most, in meters a second
	contact_stiffness: f32,
	contact_damping:   f32,
	contact_speed:     f32,
	bounce_speed:      f32, // Slower than this, in meters a second, nothing bounces
	hit_speed:         f32, // Faster than this, two bodies that meet are sent Hit
	sleeping:          bool, // Bodies at rest fall asleep
}

// What a Physics begins with. A literal without it is zero where it says nothing.
@(initial)
PHYSICS :: Physics {
	gravity           = {0, -10, 0},
	substeps          = 4,
	contact_stiffness = 30,
	contact_damping   = 10,
	contact_speed     = 3,
	bounce_speed      = 1,
	hit_speed         = 1,
	sleeping          = true,
}

// The package's own: what its systems and its questions pass to C and back
@(purr = "Box3D.Contact")
Contact :: struct {
	a:       i64,
	b:       i64,
	shape_a: i64,
	shape_b: i64,
	began:   bool,
	sensor:  bool,
}

// A point where a body touches another, as C gives it (b3t_contacts)
@(purr = "Box3D.Contacted")
Contacted :: struct {
	other:       i64,
	shape:       i64,
	other_shape: i64,
	point:       [3]f32,
	normal:      [3]f32,
	separation:  f32,
	impulse:     f32,
}

@(purr = "Box3D.Strike")
Strike :: struct {
	a:      i64,
	b:      i64,
	point:  [3]f32,
	normal: [3]f32,
	speed:  f32,
}

@(purr = "Box3D.Found")
Found :: struct {
	body:     i64,
	shape:    i64,
	point:    [3]f32,
	normal:   [3]f32,
	fraction: f32,
}

// A box along the world's axes, from its lowest corner to its highest
@(purr = "Box3D.Extent")
Extent :: struct {
	low:  [3]f32,
	high: [3]f32,
}

// An entity's sensors: Box3D's handle to each of its shapes that is one
@(purr = "Box3D.Sensors")
Sensors :: struct {
	box:     i64,
	sphere:  i64,
	capsule: i64,
	hull:    i64,
}

// A copy of another shard's body near this one's border, and when it was last seen
@(purr = "Box3D.Copy")
Copy :: struct {
	body: i64,
	tick: i32,
}

// ...and a part whose shapes are on a copy, and when it was last seen
@(purr = "Box3D.CopyPart")
Copy_Part :: struct {
	of:   sim.Entity,
	body: i64,
	tick: i32,
}

// The box a body's shapes cover, by Box's handle
@(purr = "Box3D.Span")
Span :: struct {
	lo: [3]f32,
	hi: [3]f32,
}

// Immutable geometry records: local shape points and the body's pose.
@(purr = "Box3D.Collider")
Collider :: struct {
	body:     i64,
	shape:    i64,
	entity:   sim.Entity,
	part:     sim.Entity,
	snaps:    i32,
	position: [3]f32,
	rotation: quaternion128,
	points:   [8][3]f32,
	count:    i32,
	radius:   f32,
	sensor:   bool,
	// One-based index in the accompanying hull geometry list; -1 for a mesh or a terrain, which Box3D's world answers for
	geometry: i32,
	category: i64,
	mask:     i64,
}

@(purr = "Box3D.HullGeometry")
Hull_Geometry :: struct {
	points: [128][3]f32,
	planes: [128][4]f32,
	count:  i32,
	faces:  i32,
}

@(purr = "Box3D.HistoryFrame")
History_Frame :: struct {
	tick:      i32,
	colliders: [dynamic]Collider,
	hulls:     [dynamic]Hull_Geometry,
}

@(purr = "Box3D.SceneBounds")
Scene_Bounds :: struct {
	min:   [3]f32,
	max:   [3]f32,
	valid: bool,
}

@(purr = "Box3D.SceneNode")
Scene_Node :: struct {
	min:      [3]f32,
	max:      [3]f32,
	collider: i32,
	next:     i32,
}

// A read-only query scene, for the tick that prepared it. Preparing it never moves live bodies. All of it is its own
// but the triangles of meshes and terrains, which it asks Box3D's world for: kept longer, it still answers, and a mesh
// that's gone from the world since isn't met.
@(purr = "Box3D.Query")
Query :: struct {
	colliders: [dynamic]Collider,
	nodes:     [dynamic]Scene_Node,
	hulls:     [dynamic]Hull_Geometry,
}

// Temporary query results retain the collider key while sorting. Adjacent
// candidates of a mesh share that key, so only its nearest triangle is kept.
@(purr = "Box3D.SceneHit")
Scene_Hit :: struct {
	shape: i64,
	hit:   Ray_Hit,
}

@(purr = "Box3D.SceneLeaf")
Scene_Leaf :: struct {
	bounds:   Scene_Bounds,
	collider: i32,
	key:      f32,
}

@(purr = "Box3D.SceneBranch")
Scene_Branch :: struct {
	first: i32,
	count: i32,
}

// ---------------------------------------------------------------------------
// Joints are entities with Joint and exactly one type's settings component.
// Anchors and rotations are local to the corresponding body's origin.
@(purr = "Box3D.Joint", component)
Joint :: struct {
	// The bodies it joins, which in a sharded world are kept on one shard with it
	a:                        sim.Entity,
	b:                        sim.Entity,
	anchor_a:                 [3]f32,
	anchor_b:                 [3]f32,
	rotation_a:               quaternion128,
	rotation_b:               quaternion128,
	constraint_hertz:         f32,
	constraint_damping_ratio: f32,
	enabled:                  bool,
	collide_connected:        bool,
	force:                    [3]f32, // Read back after the step, in newtons
	torque:                   [3]f32, // Read back after the step, in newton meters
}

// What a Joint begins with. A literal without it is zero where it says nothing.
@(initial)
JOINT :: Joint {
	rotation_a               = 1,
	rotation_b               = 1,
	constraint_hertz         = 60,
	constraint_damping_ratio = 2,
	enabled                  = true,
}

@(purr = "Box3D.DistanceJoint", component)
Distance_Joint :: struct {
	length:             f32,
	lower_spring_force: f32,
	upper_spring_force: f32,
	hertz:              f32,
	damping_ratio:      f32,
	min_length:         f32,
	max_length:         f32,
	max_motor_force:    f32,
	motor_speed:        f32,
	enable_spring:      bool,
	enable_limit:       bool,
	enable_motor:       bool,
}

// What a Distance_Joint begins with. A literal without it is zero where it says nothing.
@(initial)
DISTANCE_JOINT :: Distance_Joint {
	length             = 1,
	lower_spring_force = -1e12,
	upper_spring_force = 1e12,
	max_length         = 1e6,
}

@(purr = "Box3D.MotorJoint", component)
Motor_Joint :: struct {
	linear_velocity:       [3]f32,
	angular_velocity:      [3]f32,
	max_velocity_force:    f32,
	max_velocity_torque:   f32,
	linear_hertz:          f32,
	linear_damping_ratio:  f32,
	max_spring_force:      f32,
	angular_hertz:         f32,
	angular_damping_ratio: f32,
	max_spring_torque:     f32,
}

@(purr = "Box3D.FilterJoint", component)
Filter_Joint :: struct {
	enabled: bool,
}

// What a Filter_Joint begins with. A literal without it is zero where it says nothing.
@(initial)
FILTER_JOINT :: Filter_Joint {
	enabled = true,
}

@(purr = "Box3D.ParallelJoint", component)
Parallel_Joint :: struct {
	hertz:         f32,
	damping_ratio: f32,
	max_torque:    f32,
}

// What a Parallel_Joint begins with. A literal without it is zero where it says nothing.
@(initial)
PARALLEL_JOINT :: Parallel_Joint {
	hertz         = 1,
	damping_ratio = 1,
	max_torque    = 1e12,
}

@(purr = "Box3D.PrismaticJoint", component)
Prismatic_Joint :: struct {
	hertz:              f32,
	damping_ratio:      f32,
	target_translation: f32,
	lower_translation:  f32,
	upper_translation:  f32,
	max_motor_force:    f32,
	motor_speed:        f32,
	enable_spring:      bool,
	enable_limit:       bool,
	enable_motor:       bool,
}

@(purr = "Box3D.RevoluteJoint", component)
Revolute_Joint :: struct {
	target_angle:     f32,
	hertz:            f32,
	damping_ratio:    f32,
	lower_angle:      f32,
	upper_angle:      f32,
	max_motor_torque: f32,
	motor_speed:      f32,
	enable_spring:    bool,
	enable_limit:     bool,
	enable_motor:     bool,
}

@(purr = "Box3D.SphericalJoint", component)
Spherical_Joint :: struct {
	hertz:              f32,
	damping_ratio:      f32,
	target_rotation:    quaternion128,
	cone_angle:         f32,
	lower_twist_angle:  f32,
	upper_twist_angle:  f32,
	max_motor_torque:   f32,
	motor_velocity:     [3]f32,
	enable_spring:      bool,
	enable_cone_limit:  bool,
	enable_twist_limit: bool,
	enable_motor:       bool,
}

// What a Spherical_Joint begins with. A literal without it is zero where it says nothing.
@(initial)
SPHERICAL_JOINT :: Spherical_Joint {
	target_rotation = 1,
}

@(purr = "Box3D.WeldJoint", component)
Weld_Joint :: struct {
	linear_hertz:          f32,
	angular_hertz:         f32,
	linear_damping_ratio:  f32,
	angular_damping_ratio: f32,
}

// A drive, beside a PrismaticJoint, a RevoluteJoint, a SphericalJoint or a DistanceJoint and in place of its spring, as
// PhysX's joints, Godot's and Unreal's constraints have them: it pulls to the joint's target (targetTranslation,
// targetAngle, targetRotation, length) by `stiffness` times how far that is, and to its speed by `damping` times how far
// that is, with `maxForce` at the most.
@(purr = "Box3D.JointDrive", component)
Joint_Drive :: struct {
	// Newtons a meter, or newton meters a radian; a ball's swing
	stiffness:       f32,
	damping:         f32, // Newton seconds a meter, or newton meter seconds a radian
	max_force:       f32,
	twist_stiffness: f32, // A ball's twist
	twist_damping:   f32,
	twist_max_force: f32,
	// A slider's and a distance's meters a second, a hinge's radians; a ball's of its twist, about b's own axis
	speed:           f32,
	velocity:        [3]f32, // A ball's radians a second beside that, in a's joint frame
	// Each of the numbers is for a kilogram (or kilogram square meter) of what it moves
	acceleration:    bool,
	// ...but maxForce and twistMaxForce, which are of force even so
	force_limit:     bool,
}

// What a Joint_Drive begins with. A literal without it is zero where it says nothing.
@(initial)
JOINT_DRIVE :: Joint_Drive {
	max_force       = 1e12,
	twist_max_force = 1e12,
}

@(purr = "Box3D.WheelJoint", component)
Wheel_Joint :: struct {
	suspension_hertz:         f32,
	suspension_damping_ratio: f32,
	lower_suspension_limit:   f32,
	upper_suspension_limit:   f32,
	max_spin_torque:          f32,
	spin_speed:               f32,
	steering_hertz:           f32,
	steering_damping_ratio:   f32,
	target_steering_angle:    f32,
	max_steering_torque:      f32,
	lower_steering_limit:     f32,
	upper_steering_limit:     f32,
	enable_suspension_spring: bool,
	enable_suspension_limit:  bool,
	enable_spin_motor:        bool,
	enable_steering:          bool,
	enable_steering_limit:    bool,
}

// What a Wheel_Joint begins with. A literal without it is zero where it says nothing.
@(initial)
WHEEL_JOINT :: Wheel_Joint {
	suspension_hertz         = 1,
	suspension_damping_ratio = 0.7,
	steering_hertz           = 1,
	steering_damping_ratio   = 0.7,
	enable_suspension_spring = true,
}

// A joint measured as PhysX measures one, over the whole step, and broken as Unity breaks one: Unity's
// currentForce, currentTorque, breakForce and breakTorque. `force`
// and `torque` are the mean, over the last step's substeps, of what the joint held `b` by after each (the torque
// about its anchor): the force the joint gave over the step, as a body stopped in one step from 1 m/s by a
// joint holding its kilogram reads 59.81 newtons, where Joint.force, the last substep's, reads 9.81. A step in
// which the joint isn't solved (its bodies asleep) leaves them as they were. Once its force is longer than
// `breakForce` newtons, or its torque than `breakTorque` newton meters, its bodies are sent JointBroke and the joint's
// entity is destroyed: the step it broke in held, as PhysX's does, and the next holds nothing. Not in the first
// SETTLE_STEPS steps of the joint the world made for it, while Box3D's joint settles: a hinge holding 9.81 newton
// meters reads 7.0, 13.2, 9.4 over its first steps and is within 1% from its sixth. A limit that isn't a number
// never breaks the joint; one below zero breaks it as soon as it's tested.
@(purr = "Box3D.Measured", component)
Measured :: struct {
	break_force:  f32,
	break_torque: f32,
	force:        [3]f32,
	torque:       [3]f32,
	// The world's joint those were measured of (Joint.id), whose steps `steps` counts
	joint:        i64,
	steps:        i32, // ...up to SETTLE_STEPS + 1
	// `b`'s own joint, as Unity has one on the object it holds: `b` alone is sent JointBroke
	own:          bool,
}

// What a Measured begins with. A literal without it is zero where it says nothing.
@(initial)
MEASURED :: Measured {
	break_force  = 3.4028235e38,
	break_torque = 3.4028235e38,
}

// The steps a joint the world made is measured in before it can break (Measured)
SETTLE_STEPS: i32 : 5

// A joint broke (Measured): sent to both bodies it held, `b` and then `a`, in the tick it broke, while the joint's
// entity is still there; to `b` alone for one that's `own`. `other` is the body it was joined to (for a joint the
// Unity bake makes to the world, the static body of the joint's own entity), and `force` and `torque` are what it was
// held by over the step it broke in: for `b` as Measured has them, in world space, newtons, and newton meters about
// its anchor, and for `a` those turned round. Unity hands OnJointBreak the force's length, whichever of its limits the
// joint passed.
@(purr = "Box3D.JointBroke", event)
Joint_Broke :: struct {
	joint:  sim.Entity,
	other:  sim.Entity,
	force:  [3]f32,
	torque: [3]f32,
}

// What the step measured of a joint (b3t_read_measure)
@(purr = "Box3D.JointMeasure")
Joint_Measure :: struct {
	force:  [3]f32,
	torque: [3]f32,
	solved: bool,
}

// Where a body is to be after the next step, which takes it there (Unity's Rigidbody.MovePosition and MoveRotation):
// a kinematic body goes there over the step, as fast as that takes, so it carries what rides it and pushes what's in
// its way, and is left there, to the bit, with no speed; any other is put there as the step starts, as writing its
// place would. `moves` and `turns` say which of the two the code set, and the step spends them: one it doesn't say
// stays as it is. An entity that's to be moved this way is spawned with one, set when it's to move: an entity that
// has none pays nothing for any of it, and one that has one moves to no other archetype for it.
@(purr = "Box3D.Target", component)
Target :: struct {
	position:    [3]f32,
	rotation:    quaternion128,
	moves:       bool, // `position` is where the body is to be
	turns:       bool, // `rotation` is how it's to be turned
	sent:        [3]f32, // How fast the step takes a kinematic body there...
	// ...and the last one took it, by which the step found what it touches (Physics.TouchVelocity)
	sent_before: [3]f32,
}

// What a Target begins with. A literal without it is zero where it says nothing.
@(initial)
TARGET :: Target {
	rotation = 1,
}

// A mark for a host whose objects have bodies and colliders apart, as Unity's do: a collider with no Rigidbody is in the
// match on a Static body all the same, and a character on a kinematic one. An object whose own code asks whether it has
// a body and that has none of its own has this. Nothing here reads it.
@(purr = "Box3D.ColliderOnly", component, sparse)
Collider_Only :: struct {}

// A character moved by code, as Unity's CharacterController is: an upright capsule, the entity's Capsule on a kinematic
// Body, that Physics.Move takes along a motion through the world as the last step left it. It stops at what it meets
// and slides along it, climbs a step up to `stepOffset` high and ground up to `slopeLimit` steep, and is kept
// `skinWidth` from what it touches (mover.inc). The code that moves it places it where it got to, and its body there
// with a Target: in Unity, at its Transform at each step (unity.json). What it meets doesn't move it; what comes at it
// is stopped by its body, unless it's off or lets bodies through (`enabled`, `detectCollisions`), which its
// CollisionFilter says (ControllerApart).
@(purr = "Box3D.CharacterController", component)
Character_Controller :: struct {
	slope_limit:       f32, // In degrees: ground steeper than this is a wall
	step_offset:       f32, // A step up to this high is climbed
	skin_width:        f32, // How far the capsule is kept from what it touches
	min_move_distance: f32, // A shorter motion doesn't move it
	// Its object's in the world, which its Capsule was sized by where the host sizes it so
	scale:             [3]f32,
	velocity:          [3]f32, // The last Move's, in meters a second
	// What the last Move touched: 1 on its sides, 2 above, 4 below (Unity's CollisionFlags)
	collision_flags:   i32,
	// Off, a move doesn't move it, and nothing meets it or finds it
	enabled:           bool,
	// Off, bodies pass through it and queries don't find it; its own moves still meet them
	detect_collisions: bool,
	// SimpleMove's: how fast it falls, which gravity adds to and the ground it lands on stops
	fall_speed:        f32,
	// The package's own: whether its CollisionFilter is kept aside in `kept`, as nothing meets it (ControllerApart)
	apart:             bool,
	kept:              Kept_Filter,
}

// What a Character_Controller begins with. A literal without it is zero where it says nothing.
@(initial)
CHARACTER_CONTROLLER :: Character_Controller {
	slope_limit       = 45,
	step_offset       = 0.3,
	skin_width        = 0.08,
	min_move_distance = 0.001,
	scale             = {1, 1, 1},
	enabled           = true,
	detect_collisions = true,
}

// A CollisionFilter kept aside (ControllerApart)
@(purr = "Box3D.KeptFilter")
Kept_Filter :: struct {
	category: i64,
	mask:     i64,
	group:    i32,
}

// A part whose entity is off (Off) while its body isn't, until it's on again: its shapes are turned off by their own `off`,
// so nothing meets them, no query finds them and they weigh nothing in the body. Kept beside it with which of them were on,
// a bit each, so that one the game had off stays off, and a part that never is costs nothing. A part of a body that's off
// is out of the world with it, its shapes as they are
@(purr = "Box3D.PartOff", component, sparse)
Part_Off :: struct {
	shapes: i32,
}

// What a character's move did: where it ends, and what it touched (mover.inc)
@(purr = "Box3D.Moved")
Moved :: struct {
	position: [3]f32,
	flags:    i32,
}

// How a wheel's tire grips, along the way it rolls or across it, by how far it slips: more and more up to
// `extremumSlip`, where each newton it's pressed by is worth `extremumValue`, then less, down to `asymptoteValue` from
// `asymptoteSlip` on. All of it times `stiffness`. Unity's WheelFrictionCurve.
@(purr = "Box3D.WheelFriction")
Wheel_Friction :: struct {
	extremum_slip:   f32,
	extremum_value:  f32,
	asymptote_slip:  f32,
	asymptote_value: f32,
	stiffness:       f32,
}

// How far a wheel is turned, in radians, and how much of that is the last step's
@(purr = "Box3D.WheelTurn")
Wheel_Turn :: struct {
	angle: f32, // Less than half a turn either way
	by:    f32,
}

// How a wheel holds the ground: a tire that slips to grip, Unity's, or one that's Firm, Bullet's raycast vehicle's
@(purr = "Box3D.WheelTire")
Wheel_Tire :: enum i32 {
	Slips,
	Firm,
}

// A wheel, as Unity's WheelCollider is one: a ray down from a body, a spring that holds up the wheel's share of it,
// and a tire that a motor turns, a brake stops and the ground drags. It's on its body's own entity, or on a Part of it,
// one wheel an entity; a car is a body and four parts. Every tick each wheel finds the ground under it and gives its
// body what its spring and its tire do (wheels.inc, which is Unity's model): it has no shape, so nothing touches it and
// no query finds it. Its settings and what drives it are code's to write at any time. What the last step left it as is
// below them, and `Physics.GroundOf` and `WheelPose` read that.
//
// What's moved from outside a wheel's ground wakes it as another body would: a body at rest on its wheels sleeps, and
// is woken by a motor that's on, by anything written into a wheel, and by ground that moves, changes or goes.
@(purr = "Box3D.Wheel", component)
Wheel :: struct {
	// The top of its travel, from where its body is, in the body's own frame
	center:                   [3]f32,
	// Its frame in its body's: its suspension is along its y, and it rolls along its z
	rotation:                 quaternion128,
	radius:                   f32,
	// Only what it takes to spin it: the body weighs what the body weighs
	mass:                     f32,
	damping_rate:             f32, // How its spin dies down by itself
	suspension_distance:      f32, // How far it goes, from the top of its travel to hanging
	// How far above the bottom of the wheel, at rest, what it gives its body is given
	force_app_point_distance: f32,
	spring:                   f32, // Newtons a meter
	damper:                   f32,
	target_position:          f32, // Where it rests in its travel: 0 hanging, 1 at the top
	forward_friction:         Wheel_Friction,
	sideways_friction:        Wheel_Friction,
	// How much of its body it holds up, where code says: below 0, its share of the weight
	own_sprung_mass:          f32,
	// The step's wheels are taken in smaller steps: this many while the body goes slower than `substepSpeed` along
	// itself, and this many above it. All of a body's wheels have the same (ConfigureWheels)
	substep_speed:            f32,
	substeps_below:           i32,
	substeps_above:           i32,
	motor_torque:             f32, // Newton meters, forward where it's above 0
	brake_torque:             f32, // Newton meters, against the way it turns
	steer_angle:              f32, // Degrees about its y
	category:                 i64, // What its ray meets, as a QueryFilter says it
	mask:                     i64,
	enabled:                  bool, // Off, it finds no ground and holds nothing up
	// It falls away from its body no faster than its spring and its weight take it
	expansion_limited:        bool,
	// The package's own: what code asked of all its body's wheels (1, 2 and 4: ConfigureWheels, ShareWeight), which of
	// `category` (8) and `mask` (16) is the wheel's own, where it's FiltersAsBody, and what a Car says of it (32 and 64: DriveCars)
	asks:                     u8,
	// ...and whether its entity is (Off), which its wheel is then too
	off:                      bool,
	// A Firm wheel is Bullet's raycast vehicle's, which Godot's VehicleWheel3D is, and not Unity's. Its spring starts from
	// nothing where it hangs, so how far it sinks is what the body weighs. Its tire doesn't slip to grip: a motor pushes
	// the body itself, a brake stops the body and not the wheel, and it's held sideways, up to what its friction is worth
	// (extremumValue * stiffness, each way). Its forceAppPointDistance is how much of the way from the ground up to its
	// body's position it's held sideways at: 1 is level with that, where a turn doesn't lean the body. Of its slips it
	// says how much of what was asked of its friction it didn't give. packages/vehicles has a car of them
	tire:                     Wheel_Tire,
	rebound:                  f32, // Its damper while it falls away from its body
	most_force:               f32, // The most its spring and damper push with: 0 for any
	// How much of its body's momentum it's held sideways by in a step, from 0 to 1: less is softer
	sideways_grip:            f32,
	turned:                   Wheel_Turn, // As it's seen
	settled:                  i32, // The package's own, as are `rolled` and `holds`
	grounded:                 bool,
	rolled:                   bool, // It has a compression to go on from
	holds:                    u8,
	// How fast it turns, in radians a second, and code's to write
	spin:                     f32,
	// How far above where it rests it is, in meters: below 0 where it hangs lower
	compression:              f32,
	sprung_mass:              f32, // How much of its body it holds up
	// The package's own: how long its tire has stood still each way, and what's held against
	forward_still:            f32,
	sideways_still:           f32,
	forward_hold:             f32,
	sideways_hold:            f32,
	point:                    [3]f32, // Where on the ground, and the ground's normal there
	normal:                   [3]f32,
	forward:                  [3]f32, // The way it rolls along the ground
	force:                    f32, // How hard it presses on the ground, over the step
	forward_slip:             f32,
	sideways_slip:            f32,
	// The entity of what it stands on, or the part of it its shape is on
	ground:                   sim.Entity,
}

// What a Wheel begins with. A literal without it is zero where it says nothing.
@(initial)
WHEEL :: Wheel {
	rotation = 1,
	radius = 0.5,
	mass = 20,
	damping_rate = 0.25,
	suspension_distance = 0.3,
	spring = 35000,
	damper = 4500,
	target_position = 0.5,
	forward_friction = {
		extremum_slip   = 0.4,
		extremum_value  = 1,
		asymptote_slip  = 0.8,
		asymptote_value = 0.5,
		stiffness       = 1,
	},
	sideways_friction = {
		extremum_slip   = 0.2,
		extremum_value  = 1,
		asymptote_slip  = 0.5,
		asymptote_value = 0.75,
		stiffness       = 1,
	},
	own_sprung_mass = -1,
	substep_speed = 5,
	substeps_below = 5,
	substeps_above = 1,
	category = -1,
	mask = -1,
	enabled = true,
	rebound = 4500,
	sideways_grip = 0.4,
}

// What a wheel stands on (Physics.GroundOf): Unity's WheelHit
@(purr = "Box3D.WheelGround")
Wheel_Ground :: struct {
	// The body, and the part its shape is on: the entity itself, for a shape of its own
	entity:        sim.Entity,
	part:          sim.Entity,
	point:         [3]f32,
	normal:        [3]f32,
	// The way the wheel rolls, and the way across it, along the ground
	forward:       [3]f32,
	sideways:      [3]f32,
	force:         f32,
	forward_slip:  f32,
	sideways_slip: f32,
}

// A wheel whose entity is off, until it's on again: it's out of its car as a body that's off is out of the world, and
// what holds the car up is the others. Kept beside it, so that a wheel that never is costs nothing
@(purr = "Box3D.WheelOff", component, sparse)
Wheel_Off :: struct {}

// Which of a car's wheels its engine turns
@(purr = "Box3D.CarDrive")
Car_Drive :: enum i32 {
	Rear,
	Front,
	All,
}

// On a car's body, whose wheels are Parts of it: code says what the pedals and the steering wheel do, and before every
// step each wheel is given its motor, its brake and its angle, worked out of the car's mass and its wheels' radius
// (DriveCars). The wheels ahead of the middle of the car's are its front ones, which steer; the handbrake holds the
// others. What a car's wheels were given by anything else is overwritten.
//
//     Entity car = Spawn(Body { mass = 1500 }, Box { size = float3(1.6, 0.4, 3.6) }, Car { topSpeed = 50 });
//     ...
//     car.throttle = gas; car.steer = turn;
@(purr = "Box3D.Car", component)
Car :: struct {
	// 1 forward, -1 backward. Against the way the car goes it brakes, and then goes that way
	throttle:  f32,
	steer:     f32, // 1 all the way to the right, -1 to the left
	brake:     f32, // 0 to 1
	handbrake: bool,
	drive:     Car_Drive, // How the car is

	top_speed:                f32, // Meters a second
	reverse_speed:            f32,
	// Meters a second, each second, while its tires hold. Less and less near its top speed
	acceleration:             f32,
	brake_force:              f32, // The same, of the brakes at 1
	steer_angle:              f32, // Degrees, standing still
	steer_angle_at_top_speed: f32, // ...and at its top speed: in between, by how fast it goes
	steer_speed:              f32, // Degrees a second its wheels are turned by
	// How much stiffer than its springs it is against leaning: 0 for its springs alone
	anti_roll:                f32,
	// How much heavier it's pressed on the road at its top speed: 0.3 is by three tenths of its weight
	downforce:                f32,
	speed:                    f32, // Meters a second along itself: below 0 backward
	steered:                  f32, // Degrees its front wheels are turned by
	// How many of the game's units a meter is, as UseLengthUnits has it: 100 in Unreal
	meter:                    f32,
	// Its right is the other way about its up: +x is a car's left that faces +z (Three.js)
	right_handed:             bool,
}

// What a Car begins with. A literal without it is zero where it says nothing.
@(initial)
CAR :: Car {
	top_speed                = 40,
	reverse_speed            = 10,
	acceleration             = 6,
	brake_force              = 9,
	steer_angle              = 35,
	steer_angle_at_top_speed = 8,
	steer_speed              = 120,
	anti_roll                = 0.5,
	downforce                = 0.3,
	meter                    = 1,
}

// What a car does in a step, worked out of its pedals: every wheel's share is for who asked to work out
@(purr = "Box3D.CarStep")
Car_Step :: struct {
	// Newtons its driven wheels push it with together: forward where it's above 0
	push:  f32,
	stop:  f32, // Newtons its brakes hold it with, all its wheels together
	angle: f32, // Degrees its front wheels are turned by
}

// What its wheels are, gathered before it's worked out
@(purr = "Box3D.CarWheels")
Car_Wheels :: struct {
	drive:     Car_Drive,
	handbrake: bool,
	count:     i32,
	pushing:   i32, // How many share the car's push
	// The farthest ahead of the body one is, and the farthest back
	ahead:     f32,
	behind:    f32,
	forward:   [3]f32, // The way they roll, in the body's frame
	down:      [3]f32, // ...and the way their suspension presses
	// How much the springs' lean turns it back about that way, in newton meters
	leaning:   f32,
	grounded:  bool,
	moving:    bool,
	step:      Car_Step,
	// Newtons the handbrake holds each of its wheels with: more than its tire can
	locked:    f32,
}

// The scale in the world an entity's shapes were sized by. `unreal`: by Unreal's rules (ScaleOf, SizeSphere)
@(purr = "Box3D.MadeAt", component)
Made_At :: struct {
	scale:  [3]f32,
	unreal: bool,
}

// What a Made_At begins with. A literal without it is zero where it says nothing.
@(initial)
MADE_AT :: Made_At {
	scale = {1, 1, 1},
}

// The scale in the world an entity's shapes are sized by now: the one they were made at, then each it's given. A size is
// worked out from the last, so one that code sets itself stands, and grows with the rest. `of`: whose scale that is where
// it isn't its own, as an Unreal Actor's is that of a shape of its on a Part. `unreal` as MadeAt's. Not of a Wheel, which
// an engine's own code sizes
@(purr = "Box3D.FollowsScale", component)
Follows_Scale :: struct {
	scale:  [3]f32,
	of:     sim.Entity,
	unreal: bool,
}

// What a Follows_Scale begins with. A literal without it is zero where it says nothing.
@(initial)
FOLLOWS_SCALE :: Follows_Scale {
	scale = {1, 1, 1},
}

@(purr = "{0}.Accepts({1})", simulation)
accepts :: proc(query_filter: Query_Filter, collider: Collider) -> bool {sim.only_in_a_match()}

// A prepared, read-only scene: opted-in bodies at the presented time,
// all other geometry at the current physics step. Invalid times fail.
@(purr = "{0}.Rewind({1}, out {r0})", simulation)
rewind :: proc(physics: Physics, time: sim.View_Time) -> (query: Query, ok: bool) {sim.only_in_a_match()}

// Whether C has the match's world to ask: its resident pages are restored
// when it doesn't, as before a tick. False for a match no step was taken in.
@(purr = "{0}.Ready()", simulation)
ready :: proc(physics: Physics) -> bool {sim.only_in_a_match()}

// Where a body's weight is centered, in its own frame: where code put it (`centerOfMass`, with
// `automaticCenterOfMass` false), or where Box3D worked it out of its shapes at the last step. The body's origin
// where Box3D has no such body yet (Unity's Rigidbody.centerOfMass, read)
@(purr = "{0}.LocalCenterOf({1})", simulation)
local_center_of :: proc(physics: Physics, body: Body) -> [3]f32 {sim.only_in_a_match()}

// The same in the world, where the body's component has it now (Unity's Rigidbody.worldCenterOfMass)
@(purr = "{0}.CenterOf({1})", simulation)
center_of :: proc(physics: Physics, body: Body) -> [3]f32 {sim.only_in_a_match()}

// How heavy a body is, as Box3D worked it out of its shapes and `mass` at the last step: 0 for one no force moves
// (kinematic, static) and where Box3D has no such body yet
@(purr = "{0}.MassOf({1})", simulation)
mass_of :: proc(physics: Physics, body: Body) -> f32 {sim.only_in_a_match()}

// The box along the world's axes around a body's shapes, its parts' too, where its component has it now: what
// Unity calls a Rigidbody's bounds (ClosestPointOnBounds, AddExplosionForce). A point at the body where Box3D has
// no such body yet, or no shape on it
@(purr = "{0}.ExtentOf({1})", simulation)
extent_of :: proc(physics: Physics, body: Body) -> Extent {sim.only_in_a_match()}

// Unity's Rigidbody.AddExplosionForce, as Unity 6 gives it:
// the push of a blast of `force` at `at` that reaches `radius` (0: as far as there is), and the point it's
// given at, which turns the body about its center of mass; false, and none, where the body's box is farther than
// the radius. The push is `force` less the fraction of the radius the box is from the blast, along the way from
// the blast, seen `upwards` lower, to the nearest point of the box, and given there. From a blast inside the box
// (seen lower), it's along the way from the blast to the center of mass, as long as that is, and straight up from
// the center itself.
@(purr = "{0}.Explosion({1}, {2}, {3}, {4}, {5}, out {r0}, out {r1})", simulation)
explosion :: proc(
	physics: Physics,
	body: Body,
	force: f32,
	at: [3]f32,
	radius: f32,
	upwards: f32,
) -> (
	push: [3]f32,
	point: [3]f32,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Met({1})", simulation)
met :: proc(physics: Physics, found: Found) -> Ray_Hit {sim.only_in_a_match()}

// All-hit queries return each collider's first hit, nearest first. Sensors
// are optional; the ignored body includes every shape attached to it.
@(purr = "{0}.AllHits({1}, out {r0})", simulation)
all_hits :: proc(physics: Physics, found: []Found) -> (hits: [dynamic]Ray_Hit, ok: bool) {sim.only_in_a_match()}

raycast_all :: proc {
	raycast_all_1,
	raycast_all_2,
	raycast_all_3,
	raycast_all_4,
}

@(purr = "{0}.RaycastAll({1}, {2}, out {r0}, {3}, {4})", simulation)
raycast_all_1 :: proc(
	physics: Physics,
	from: [3]f32,
	to: [3]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.RaycastAll({1}, {2}, out {r0}, {3}, {4}, {5})", simulation)
raycast_all_2 :: proc(
	physics: Physics,
	from: [3]f32,
	to: [3]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.RaycastAll({1}, {2}, out {r0}, {3}, {4})", simulation)
raycast_all_3 :: proc(
	query: Query,
	from: [3]f32,
	to: [3]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.RaycastAll({1}, {2}, out {r0}, {3}, {4}, {5})", simulation)
raycast_all_4 :: proc(
	query: Query,
	from: [3]f32,
	to: [3]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

cast_all :: proc {
	cast_all_1,
	cast_all_2,
	cast_all_3,
	cast_all_4,
	cast_all_5,
	cast_all_6,
	cast_all_7,
	cast_all_8,
	cast_all_9,
	cast_all_10,
	cast_all_11,
	cast_all_12,
	cast_all_13,
	cast_all_14,
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast_all_1 :: proc(
	physics: Physics,
	shape: Box,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast_all_2 :: proc(
	physics: Physics,
	shape: Box,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast_all_3 :: proc(
	physics: Physics,
	shape: Sphere,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast_all_4 :: proc(
	physics: Physics,
	shape: Sphere,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast_all_5 :: proc(
	physics: Physics,
	shape: Capsule,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast_all_6 :: proc(
	physics: Physics,
	shape: Capsule,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

// ...and everything on the way, nearest first: each of the body's shapes' first touch of each other shape, so what
// two of them meet is there twice (Unity's Rigidbody.SweepTestAll)
@(purr = "{0}.CastAll({1}, {2}, out {r0}, {3}, {4}, {5})", simulation)
cast_all_7 :: proc(
	physics: Physics,
	body: Body,
	way: [3]f32,
	include_sensors: bool = false,
	include_start: bool = true,
	cast_sensors: bool = false,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, out {r0}, {3}, {4}, {5}, {6})", simulation)
cast_all_8 :: proc(
	physics: Physics,
	body: Body,
	way: [3]f32,
	filter: Query_Filter,
	include_sensors: bool = false,
	include_start: bool = true,
	cast_sensors: bool = false,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast_all_9 :: proc(
	query: Query,
	shape: Box,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast_all_10 :: proc(
	query: Query,
	shape: Box,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast_all_11 :: proc(
	query: Query,
	shape: Sphere,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast_all_12 :: proc(
	query: Query,
	shape: Sphere,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast_all_13 :: proc(
	query: Query,
	shape: Capsule,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast_all_14 :: proc(
	query: Query,
	shape: Capsule,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

raycast :: proc {
	raycast_1,
	raycast_2,
	raycast_3,
	raycast_4,
	raycast_5,
	raycast_6,
}

// The first thing on the way from one point to another: whether there's any,
// and what. A ray says nothing of a shape it starts inside, and passes
// through sensors unless `includeSensors`.
@(purr = "{0}.Raycast({1}, {2}, out {r0}, {3})", simulation)
raycast_1 :: proc(
	physics: Physics,
	from: [3]f32,
	to: [3]f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Raycast({1}, {2}, out {r0}, {3}, {4})", simulation)
raycast_2 :: proc(
	physics: Physics,
	from: [3]f32,
	to: [3]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Raycast({1}, {2}, out {r0}, {3}, {4}, {5})", simulation)
raycast_3 :: proc(
	physics: Physics,
	from: [3]f32,
	to: [3]f32,
	ignore: Body,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Raycast({1}, {2}, out {r0}, {3})", simulation)
raycast_4 :: proc(
	query: Query,
	from: [3]f32,
	to: [3]f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Raycast({1}, {2}, out {r0}, {3}, {4})", simulation)
raycast_5 :: proc(
	query: Query,
	from: [3]f32,
	to: [3]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Raycast({1}, {2}, out {r0}, {3}, {4}, {5})", simulation)
raycast_6 :: proc(
	query: Query,
	from: [3]f32,
	to: [3]f32,
	ignore: Body,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

cast_ :: proc {
	cast__1,
	cast__2,
	cast__3,
	cast__4,
	cast__5,
	cast__6,
	cast__7,
	cast__8,
	cast__9,
	cast__10,
	cast__11,
	cast__12,
	cast__13,
	cast__14,
	cast__15,
	cast__16,
	cast__17,
	cast__18,
	cast__19,
	cast__20,
}

// The first thing a shape meets that's moved from one place to another,
// turned by `rotation` all the way: a box, a sphere or a capsule as one on a
// body is, with its size and its offset. `hit.point` is where the two touch.
// What the shape is in at `from` is met there, with a fraction of 0 and no
// normal; or, with `includeStart` false, passed by as a ray passes what it
// starts inside. Sensors are passed by unless `includeSensors`.
@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5})", simulation)
cast__1 :: proc(
	physics: Physics,
	shape: Box,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast__2 :: proc(
	physics: Physics,
	shape: Box,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast__3 :: proc(
	physics: Physics,
	shape: Box,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	include_sensors: bool,
	include_start: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5})", simulation)
cast__4 :: proc(
	physics: Physics,
	shape: Sphere,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast__5 :: proc(
	physics: Physics,
	shape: Sphere,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast__6 :: proc(
	physics: Physics,
	shape: Sphere,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	include_sensors: bool,
	include_start: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5})", simulation)
cast__7 :: proc(
	physics: Physics,
	shape: Capsule,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast__8 :: proc(
	physics: Physics,
	shape: Capsule,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast__9 :: proc(
	physics: Physics,
	shape: Capsule,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	include_sensors: bool,
	include_start: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

// The first thing a body meets moved along `way` from where its component has it now, without turning: every shape
// it has is cast, its parts' too, and its own are passed over (Unity's Rigidbody.SweepTest). Each shape meets what
// it collides with, by its own layers, or what a `filter` says. Sensors are passed by unless `includeSensors`, and
// the body's own sensors aren't cast unless `castSensors`. What it's in where it starts is met there, with a
// fraction of 0 and no normal, or passed by with `includeStart` false. A mesh or a height field on the body isn't
// cast. Nothing for a body no step has made in Box3D yet. To ask from elsewhere, ask with a copy of the Body whose
// `position` and `rotation` are there.
@(purr = "{0}.Cast({1}, {2}, out {r0}, {3}, {4}, {5})", simulation)
cast__10 :: proc(
	physics: Physics,
	body: Body,
	way: [3]f32,
	include_sensors: bool = false,
	include_start: bool = true,
	cast_sensors: bool = false,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, out {r0}, {3}, {4}, {5}, {6})", simulation)
cast__11 :: proc(
	physics: Physics,
	body: Body,
	way: [3]f32,
	filter: Query_Filter,
	include_sensors: bool = false,
	include_start: bool = true,
	cast_sensors: bool = false,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5})", simulation)
cast__12 :: proc(
	query: Query,
	shape: Box,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast__13 :: proc(
	query: Query,
	shape: Box,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast__14 :: proc(
	query: Query,
	shape: Box,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	include_sensors: bool,
	include_start: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5})", simulation)
cast__15 :: proc(
	query: Query,
	shape: Sphere,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast__16 :: proc(
	query: Query,
	shape: Sphere,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast__17 :: proc(
	query: Query,
	shape: Sphere,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	include_sensors: bool,
	include_start: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5})", simulation)
cast__18 :: proc(
	query: Query,
	shape: Capsule,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast__19 :: proc(
	query: Query,
	shape: Capsule,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast__20 :: proc(
	query: Query,
	shape: Capsule,
	from: [3]f32,
	rotation: quaternion128,
	to: [3]f32,
	ignore: Body,
	include_sensors: bool,
	include_start: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Swept({1}, {2}, out {r0}, {3}, {4}, {5}, {6}, {7})", simulation)
swept :: proc(
	physics: Physics,
	body: Body,
	way: [3]f32,
	include_sensors: bool,
	include_start: bool,
	cast_sensors: bool,
	filtered: bool,
	filter: Query_Filter,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.SweptAll({1}, {2}, out {r0}, {3}, {4}, {5}, {6}, {7})", simulation)
swept_all :: proc(
	physics: Physics,
	body: Body,
	way: [3]f32,
	include_sensors: bool,
	include_start: bool,
	cast_sensors: bool,
	filtered: bool,
	filter: Query_Filter,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

// The entities of the bodies C found, in its order: their bodies' ids'.
@(purr = "{0}.Owners({1}, out {r0})", simulation)
owners :: proc(physics: Physics, bodies: []i64) -> (found: [dynamic]sim.Entity) {sim.only_in_a_match()}

overlap :: proc {
	overlap_1,
	overlap_2,
	overlap_3,
	overlap_4,
	overlap_5,
	overlap_6,
	overlap_7,
	overlap_8,
	overlap_9,
	overlap_10,
	overlap_11,
	overlap_12,
}

// The entities whose bodies a shape at a place overlaps or touches: whether
// there's any, and which, each once, in the order of their bodies' ids. A
// sensor's body is one only with `includeSensors`.
@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4})", simulation)
overlap_1 :: proc(
	physics: Physics,
	shape: Box,
	at: [3]f32,
	rotation: quaternion128,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_2 :: proc(
	physics: Physics,
	shape: Box,
	at: [3]f32,
	rotation: quaternion128,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4})", simulation)
overlap_3 :: proc(
	physics: Physics,
	shape: Sphere,
	at: [3]f32,
	rotation: quaternion128,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_4 :: proc(
	physics: Physics,
	shape: Sphere,
	at: [3]f32,
	rotation: quaternion128,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4})", simulation)
overlap_5 :: proc(
	physics: Physics,
	shape: Capsule,
	at: [3]f32,
	rotation: quaternion128,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_6 :: proc(
	physics: Physics,
	shape: Capsule,
	at: [3]f32,
	rotation: quaternion128,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4})", simulation)
overlap_7 :: proc(
	query: Query,
	shape: Box,
	at: [3]f32,
	rotation: quaternion128,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_8 :: proc(
	query: Query,
	shape: Box,
	at: [3]f32,
	rotation: quaternion128,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4})", simulation)
overlap_9 :: proc(
	query: Query,
	shape: Sphere,
	at: [3]f32,
	rotation: quaternion128,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_10 :: proc(
	query: Query,
	shape: Sphere,
	at: [3]f32,
	rotation: quaternion128,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4})", simulation)
overlap_11 :: proc(
	query: Query,
	shape: Capsule,
	at: [3]f32,
	rotation: quaternion128,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_12 :: proc(
	query: Query,
	shape: Capsule,
	at: [3]f32,
	rotation: quaternion128,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

// The entities of the shapes C found, each with its body, in its order: a
// part's for a part's shape, the body's for its own (PartOf), each once.
@(purr = "{0}.PartsFound({1}, out {r0})", simulation)
parts_found :: proc(physics: Physics, met: []i64) -> (found: [dynamic]sim.Entity) {sim.only_in_a_match()}

overlap_parts :: proc {
	overlap_parts_1,
	overlap_parts_2,
	overlap_parts_3,
	overlap_parts_4,
	overlap_parts_5,
	overlap_parts_6,
}

@(purr = "{0}.OverlapParts({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_parts_1 :: proc(
	physics: Physics,
	shape: Box,
	at: [3]f32,
	rotation: quaternion128,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.OverlapParts({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_parts_2 :: proc(
	physics: Physics,
	shape: Sphere,
	at: [3]f32,
	rotation: quaternion128,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.OverlapParts({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_parts_3 :: proc(
	physics: Physics,
	shape: Capsule,
	at: [3]f32,
	rotation: quaternion128,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

// ...the entities of the shapes met: a part's for a part's shape, as Physics.OverlapParts gives
@(purr = "{0}.OverlapParts({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_parts_4 :: proc(
	query: Query,
	shape: Box,
	at: [3]f32,
	rotation: quaternion128,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

// ...the entities of the shapes met: a part's for a part's shape, as Physics.OverlapParts gives
@(purr = "{0}.OverlapParts({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_parts_5 :: proc(
	query: Query,
	shape: Sphere,
	at: [3]f32,
	rotation: quaternion128,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

// ...the entities of the shapes met: a part's for a part's shape, as Physics.OverlapParts gives
@(purr = "{0}.OverlapParts({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_parts_6 :: proc(
	query: Query,
	shape: Capsule,
	at: [3]f32,
	rotation: quaternion128,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

inside :: proc {
	inside_1,
	inside_2,
}

// The entities whose bodies have a shape in an entity's sensors, as the last
// step found them: whether there's any, and which, each once, in the order of
// their bodies' ids. `sensor` is the entity the sensor shape is a component
// of: a body's, or a part's. None, for an entity with no sensor.
@(purr = "{0}.Inside({1}, out {r0})", simulation)
inside_1 :: proc(physics: Physics, sensor: sim.Entity) -> (found: [dynamic]sim.Entity, ok: bool) {
	sim.only_in_a_match()
}

@(purr = "{0}.Inside({1}, out {r0})", simulation)
inside_2 :: proc(query: Query, sensor: sim.Entity) -> (found: [dynamic]sim.Entity, ok: bool) {sim.only_in_a_match()}

// Where a body touches others, as the last step left them: whether it
// touches any, and each point of each pair of shapes that touch, in the
// order of the other's shape and then its own (their ids), each pair's
// points as Box3D has them. A sensor touches nothing. Nothing is worked out
// for it until it's asked; what it gives is what Touched told of, so the
// points of a Touched are there to ask for in its handler.
@(purr = "{0}.Touching({1}, out {r0})", simulation)
touching :: proc(physics: Physics, body: Body) -> (points: [dynamic]Touch_Point, ok: bool) {sim.only_in_a_match()}

// How fast another entity's body came at an entity's own where the two touch: its center's velocity less this one's,
// each as the step that found them touching had it (SpeedAtTouch; Unity's Collision.relativeVelocity)
@(purr = "{0}.TouchVelocity({1}, {2}, {3})", simulation)
touch_velocity :: proc(physics: Physics, world: sim.World, self: sim.Entity, other: sim.Entity) -> [3]f32 {
	sim.only_in_a_match()
}

// Whose a body is: its entity's, or for a copy of another shard's body, the
// entity it copies; none for one that's neither
@(purr = "{0}.OwnerOf({1})", simulation)
owner_of :: proc(physics: Physics, body: i64) -> sim.Entity {sim.only_in_a_match()}

// What a wheel stands on, as the last step left it: false in the air (Unity's WheelCollider.GetGroundHit)
@(purr = "{0}.GroundOf({1}, out {r0})", simulation)
ground_of :: proc(physics: Physics, wheel: Wheel) -> (ground: Wheel_Ground, ok: bool) {sim.only_in_a_match()}

// A character's capsule (`capsule`, upright, on its entity's body) taken from `from` along `motion` through the
// world as the last step left it, as Unity's CharacterController.Move takes one: where it gets to. `controller`
// gets what the move touched (collisionFlags) and its velocity, the way it went over `dt`. Before the match's first
// step there's nothing to meet. What's in `filter` is met; its own body, sensors and what's destroyed are passed
// by (mover.inc). One that's off (`enabled`) isn't moved, and keeps what it last touched.
// With `zUp` the capsule stands along z, and up is +z, as Unreal's is, and collisionFlags has 8 too where what it
// touched on its sides is a dynamic body. With `across`, the normal of an upright plane, it goes along that plane alone.
@(purr = "{0}.Move({1}, {2}, {3}, {4}, {5}, {6}, {7}, {8})", simulation)
move :: proc(
	physics: Physics,
	controller: ^Character_Controller,
	capsule: Capsule,
	from: [3]f32,
	motion: [3]f32,
	dt: f32,
	filter: Query_Filter = QUERY_FILTER,
	z_up: bool = false,
	across: [3]f32 = {0, 0, 0},
) -> [3]f32 {
	sim.only_in_a_match()
}

// As Unity's CharacterController.SimpleMove: along `speed` over the ground, in meters a second, its y passed by,
// falling as `gravity` takes it from the speed it was falling at (`fallSpeed`), which the ground it stood on at
// the last move stops. Whether it's on the ground is the move's Below.
@(purr = "{0}.SimpleMove({1}, {2}, {3}, {4}, {5}, {6})", simulation)
simple_move :: proc(
	physics: Physics,
	controller: ^Character_Controller,
	capsule: Capsule,
	from: [3]f32,
	speed: [3]f32,
	dt: f32,
	filter: Query_Filter = QUERY_FILTER,
) -> [3]f32 {
	sim.only_in_a_match()
}

@(purr = "Box3D.ColliderBody({0}, {1})", simulation)
collider_body :: proc(world: sim.World, entity: sim.Entity) -> i64 {sim.only_in_a_match()}

// The shapes an entity has, on a copy
@(purr = "Box3D.CopyShapes({0}, {1}, {2})", simulation)
copy_shapes :: proc(world: sim.World, entity: sim.Entity, body: i64) {sim.only_in_a_match()}

// Whose a body is: its entity's, or for a copy of another shard's body (in a
// sharded world), the entity it copies
@(purr = "Box3D.BodyOwner({0}, {1})", simulation)
body_owner :: proc(physics: Physics, body: i64) -> sim.Entity {sim.only_in_a_match()}

// The entity a shape is on: a part's, or else its body's own, and none for a
// shape that's gone.
@(purr = "Box3D.PartOf({0}, {1}, {2})", simulation)
part_of :: proc(parts: map[i64]sim.Entity, shape: i64, owner: sim.Entity) -> sim.Entity {sim.only_in_a_match()}

// Whether two bodies push each other: both dynamic. A sharded world keeps the two
// on one shard while they touch, so each has its weight against the other; a
// copy of a static or kinematic body pushes as the body itself does
@(purr = "Box3D.Pushing({0}, {1}, {2})", simulation)
pushing :: proc(world: sim.World, a: sim.Entity, b: sim.Entity) -> bool {sim.only_in_a_match()}

@(purr = "{0}.Candidates({1})", simulation)
candidates :: proc(query: Query, bounds: Scene_Bounds) -> [dynamic]i32 {sim.only_in_a_match()}

@(purr = "Box3D.AddSceneHit({0}, {1}, {2})", simulation)
add_scene_hit :: proc(found: ^[dynamic]Scene_Hit, collider: Collider, met: Found) {sim.only_in_a_match()}

@(purr = "Box3D.FinishSceneHits({0}, out {r0})", simulation)
finish_scene_hits :: proc(found: ^[dynamic]Scene_Hit) -> (hits: [dynamic]Ray_Hit, ok: bool) {sim.only_in_a_match()}

@(purr = "Box3D.BuildScene({0}, out {r0})", simulation)
build_scene :: proc(colliders: []Collider) -> (nodes: [dynamic]Scene_Node) {sim.only_in_a_match()}

@(purr = "Box3D.SortCandidates({0})", simulation)
sort_candidates :: proc(candidates: ^[dynamic]i32) {sim.only_in_a_match()}

@(purr = "Box3D.SortScene({0})", simulation)
sort_scene :: proc(scene: ^[dynamic]Collider) {sim.only_in_a_match()}

// A level box moving sideways or turning into an upright capsule. In box space the
// segment against the box is a point against a box extended by the segment half length.
// Only pay back distance lost to the box this tick, never eject a pre-existing overlap.
@(purr = "Box3D.IncomingCapsulePush({0}, {1}, {2}, {3}, {4}, {5}, {6}, {7})", simulation)
incoming_capsule_push :: proc(
	world: sim.World,
	entity: sim.Entity,
	obstacle: Body,
	box: Box,
	center: [3]f32,
	radius: f32,
	height: f32,
	filter: Query_Filter,
) -> [3]f32 {
	sim.only_in_a_match()
}

// How fast the body an entity's touches are of (its own, or the one it's a part of) was as the step found it:
// what the step before left, with what the tick's code wrote in it (starts.inc), and of a kinematic one a Target sends,
// how fast the last step took it, which the touch was found by. Nothing for a collider that never moves, nor for a
// character, however it's moved: Unity's own from 6000.3 on counts one as still (6000.0's counts its Move).
@(purr = "Box3D.SpeedAtTouch({0}, {1})", simulation)
speed_at_touch :: proc(world: sim.World, entity: sim.Entity) -> [3]f32 {sim.only_in_a_match()}

// How many small steps all the wheels of this one's body are taken in, from the next step on (Unity's
// WheelCollider.ConfigureVehicleSubsteps)
@(purr = "Box3D.ConfigureWheels({0}, {1}, {2}, {3})", simulation)
configure_wheels :: proc(wheel: ^Wheel, speed: f32, below: i32, above: i32) {sim.only_in_a_match()}

// Each wheel of this one's body has its share of the weight again, whatever code said of it (Unity's
// WheelCollider.ResetSprungMasses)
@(purr = "Box3D.ShareWeight({0})", simulation)
share_weight :: proc(wheel: ^Wheel) {sim.only_in_a_match()}

// How much of its body a wheel holds up, from the next step on (Unity's WheelCollider.sprungMass set)
@(purr = "Box3D.SetSprungMass({0}, {1})", simulation)
set_sprung_mass :: proc(wheel: ^Wheel, mass: f32) {sim.only_in_a_match()}

// What its ray meets, its own from now on, whatever its body's CollisionFilter says after (FiltersAsBody)
@(purr = "Box3D.SetWheelCategory({0}, {1})", simulation)
set_wheel_category :: proc(wheel: ^Wheel, category: i64) {sim.only_in_a_match()}

@(purr = "Box3D.SetWheelMask({0}, {1})", simulation)
set_wheel_mask :: proc(wheel: ^Wheel, mask: i64) {sim.only_in_a_match()}

// Where a wheel is and how it's turned, with its body at `position` and `rotation`: its center, on its suspension as the
// last step left it, steered and rolled as it's seen (Unity's WheelCollider.GetWorldPose)
@(purr = "Box3D.WheelPose({0}, {1}, {2}, out {r0}, out {r1})", simulation)
wheel_pose :: proc(wheel: Wheel, position: [3]f32, rotation: quaternion128) -> (at: [3]f32, turned: quaternion128) {
	sim.only_in_a_match()
}

// From `from` toward `to`, by no more than `by`
@(purr = "Box3D.Toward({0}, {1}, {2})", simulation)
toward :: proc(from: f32, to: f32, by: f32) -> f32 {sim.only_in_a_match()}

// A pedal's number, held to what one can be: 0 where it's no number
@(purr = "Box3D.Pedal({0}, {1})", simulation)
pedal :: proc(said: f32, least: f32) -> f32 {sim.only_in_a_match()}

// A setting held to one the step can use: at least `least`, and that where it's no number
@(purr = "Box3D.Setting({0}, {1})", simulation)
setting :: proc(said: f32, least: f32) -> f32 {sim.only_in_a_match()}

// How far its wheels are to turn, about its up
@(purr = "Box3D.SteerOf({0})", simulation)
steer_of :: proc(car: Car) -> f32 {sim.only_in_a_match()}

// One that sleeps with its wheels as they're to be has nothing to do until it's driven, or something else wakes it
@(purr = "Box3D.IsParked({0}, {1})", simulation)
is_parked :: proc(car: Car, body: Body) -> bool {sim.only_in_a_match()}

@(purr = "Box3D.StepOf({0}, {1}, {2}, {3})", simulation)
step_of :: proc(car: ^Car, speed: f32, mass: f32, dt: f32) -> Car_Step {sim.only_in_a_match()}

// How far ahead of its body a wheel is, along the way it rolls
@(purr = "Box3D.AlongOf({0})", simulation)
along_of :: proc(wheel: Wheel) -> f32 {sim.only_in_a_match()}

// Whether a wheel so far ahead is one of its car's front ones, and one of its rear ones: both, where all are side by side
@(purr = "Box3D.IsFront({0}, {1})", simulation)
is_front :: proc(wheels: Car_Wheels, along: f32) -> bool {sim.only_in_a_match()}

@(purr = "Box3D.IsRear({0}, {1})", simulation)
is_rear :: proc(wheels: Car_Wheels, along: f32) -> bool {sim.only_in_a_match()}

// Whether the car's engine turns it: not one the handbrake holds
@(purr = "Box3D.Pushes({0}, {1})", simulation)
pushes :: proc(wheels: Car_Wheels, along: f32) -> bool {sim.only_in_a_match()}

@(purr = "Box3D.AddWheel({0}, {1})", simulation)
add_wheel :: proc(to: ^Car_Wheels, wheel: Wheel) {sim.only_in_a_match()}

// What holds a car upright, about its own way by how much its springs lean, and down, along its own down by how fast it
// goes: as impulses. Neither standing still, where it would be pushed for ever and never sleep
@(purr = "Box3D.HoldCar({0}, {1}, {2}, {3}, {4}, {5}, out {r0}, out {r1})", simulation)
hold_car :: proc(
	wheels: Car_Wheels,
	car: Car,
	body: Body,
	mass: f32,
	weight: f32,
	dt: f32,
) -> (
	turn: [3]f32,
	press: [3]f32,
	ok: bool,
) {
	sim.only_in_a_match()
}

point_on :: proc {
	point_on_1,
	point_on_2,
}

// Where a point of the world is on what stands at `position`, turned by `rotation`: a joint's anchor on it
@(purr = "Box3D.PointOn({0}, {1}, {2})", simulation)
point_on_1 :: proc(position: [3]f32, rotation: quaternion128, point: [3]f32) -> [3]f32 {sim.only_in_a_match()}
@(purr = "Box3D.PointOn({0}, {1})", simulation)
point_on_2 :: proc(body: Body, point: [3]f32) -> [3]f32 {sim.only_in_a_match()}

// How far `to` is turned from `from` about an axis of theirs, in degrees from -180 to 180: a hinge's angle, from where the
// joint's frame is on each of its two ends
@(purr = "Box3D.TurnAbout({0}, {1}, {2})", simulation)
turn_about :: proc(from: quaternion128, to: quaternion128, axis: [3]f32) -> f32 {sim.only_in_a_match()}

// An entity's scale in the world: its own where nothing is above it, and else that of its matrix there with its turn
// taken out (Unity's lossyScale), or by Unreal's rules its own times those above it, axis by axis. No axis is nearer 0
// than a thousandth, where a shape is as good as gone and still has a size to be made larger again from
@(purr = "Box3D.ScaleOf({0}, {1}, {2}, {3})", simulation)
scale_of :: proc(world: sim.World, of: sim.Entity, transform: sim.Transform, unreal: bool = false) -> [3]f32 {
	sim.only_in_a_match()
}

@(purr = "Box3D.ScalableAxis({0})", simulation)
scalable_axis :: proc(scale: f32) -> f32 {sim.only_in_a_match()}

@(purr = "Box3D.Scalable({0})", simulation)
scalable :: proc(scale: [3]f32) -> [3]f32 {sim.only_in_a_match()}

// How much longer a length is that was made at a scale of `was` (an axis', or the largest of several) and is at `now`:
// as it was where it had none, which no size can be made again from
@(purr = "Box3D.Rescaled({0}, {1})", simulation)
rescaled :: proc(now: f32, was: f32) -> f32 {sim.only_in_a_match()}

// A place on the body made at the scale `was`, at `now`: with its sign, so that a mirrored object's is mirrored
@(purr = "Box3D.RescaledPlace({0}, {1}, {2})", simulation)
rescaled_place :: proc(at: [3]f32, now: [3]f32, was: [3]f32) -> [3]f32 {sim.only_in_a_match()}

// A turned entity under another is sized by its own axes and placed by them: an uneven scale isn't sheared into it
@(purr = "Box3D.SizeBox({0}, {1}, {2})", simulation)
size_box :: proc(box: ^Box, now: [3]f32, was: [3]f32) {sim.only_in_a_match()}

// By the longest axis, as Unity's, or by the shortest, as Unreal's
@(purr = "Box3D.SizeSphere({0}, {1}, {2}, {3})", simulation)
size_sphere :: proc(sphere: ^Sphere, now: [3]f32, was: [3]f32, unreal: bool) {sim.only_in_a_match()}

// A capsule stands along its y, turned onto the axis it's along: its height by that axis, its radius by the larger of
// the two across it
@(purr = "Box3D.SizeCapsule({0}, {1}, {2})", simulation)
size_capsule :: proc(capsule: ^Capsule, now: [3]f32, was: [3]f32) {sim.only_in_a_match()}

// A character's stands along the world's y however its object is turned, and it keeps the scale it was sized by
@(purr = "Box3D.SizeCharacter({0}, {1}, {2}, {3})", simulation)
size_character :: proc(capsule: ^Capsule, controller: ^Character_Controller, now: [3]f32, was: [3]f32) {
	sim.only_in_a_match()
}

@(purr = "Box3D.FollowScaleTo({0}, {1}, {2})", simulation)
follow_scale_to :: proc(world: ^sim.World, entity: sim.Entity, follows: ^Follows_Scale) {sim.only_in_a_match()}

// But for what turning under another costs a float
@(purr = "Box3D.SameScale({0}, {1})", simulation)
same_scale :: proc(now: [3]f32, was: [3]f32) -> bool {sim.only_in_a_match()}

@(purr = "Box3D.KeepsCooked({0}, {1})", simulation)
keeps_cooked :: proc(rotation: quaternion128, by: [3]f32) -> bool {sim.only_in_a_match()}

// What there is no way to say in Odin yet:
//	Interpolate, which only a view can call
