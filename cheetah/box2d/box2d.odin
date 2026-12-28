// Made by `cheetah bind box2d` from the package's own Purr sources: changes here are lost.
package box2d

import "cheetah:sim"

// Which package a match with this in it is built with
PURR_PACKAGE :: "box2d"

// Where the package's systems are in a tick: all of them are one stage, in
// the order they're written in here. A system of a game's that has to write
// into this tick's step says so with [Before(PhysicsStages.Step)]: it then
// runs before any of these, so what it writes into a body is what this tick
// steps from. Any other runs after them, as a package's files compile before
// the game's, and what it writes is the next tick's: but for the ones written
// above a system that's before the stage, which the default order then has
// before it too. [After(PhysicsStages.Step)] holds a system after.
// A [Tick] system, which a front end writes of a developer's method, needs
// neither: the components below that say [Before(PhysicsStages.Step)] put one
// that changes them before the step, as Physics puts one that asks for it.
@(purr = "Box2D.PhysicsStages")
Physics_Stages :: enum i32 {
	Step,
}

@(purr = "Box2D.BodyType")
Body_Type :: enum i32 {
	Static,
	Kinematic,
	Dynamic,
}

// A rigid body. Its place and speeds are Box2D's after each step, and a system
// that writes them moves the body: the next step starts from what they say.
// What it is can be written too: a body that's `Dynamic` and is made
// `Kinematic` is that from the next step on, with the shapes it had.
//
// Whether it's asleep is Box2D's after each step too: at rest, and stepped no
// more until something wakes it. A system that writes `asleep` puts the body
// to sleep or wakes it, at the next step, and one spawned with it starts
// asleep. Box2D sleeps and wakes bodies an island at a time, the bodies that
// touch each other, so a body that's put to sleep takes what it touches with
// it, and one that's woken wakes what it fell asleep with. What code puts to
// sleep in a tick is asleep as that tick's step starts, whatever else it wrote
// into it or into the others that tick.
//
// Where it is and how it's turned are said to be that, for views: they see a
// body turn the short way between two ticks, as its angle goes from pi to -pi
// at half a turn, and when the server corrects where this machine had it, they
// see it get there over a few frames. Neither changes anything of the match.
//
// A body that's `paused` (Unity's Rigidbody2D.simulated false) is out of the
// world as an entity's that's off is (Off): nothing meets it, no query finds
// it, nothing moves it, and what it touched stops touching it. It keeps its
// speeds, which a speed written then sets, and when it's in again (`paused`
// false, its entity not off) it goes on from where its component says at
// them. An entity that's on again doesn't bring a paused body back.
@(purr = "Box2D.Body", component)
Body :: struct {
	type:            Body_Type,
	position:        [2]f32, // Where it is: in a sharded world, which shard has it
	angle:           f32, // In radians, from -pi to pi
	velocity:        [2]f32,
	spin:            f32, // In radians a second
	impulse:         [2]f32, // Given to the body at the next step, once
	turn:            f32, // The same, around
	gravity_scale:   f32,
	linear_damping:  f32,
	angular_damping: f32,
	// It falls asleep once it has been slower than this for a while, in meters a second
	sleep_speed:     f32,
	// The package's own: where the last step left the body, which is how
	// what's written since is told, without asking Box2D
	step_position:   [2]f32,
	step_angle:      f32,
	step_velocity:   [2]f32,
	step_spin:       f32,
	fixed_rotation:  bool,
	bullet:          bool,
	// At rest, and not stepped until something wakes it: never so for a static body
	asleep:          bool,
	// The package's own: whether the last step left it asleep, which is how
	// an `asleep` that code wrote since is told
	step_asleep:     bool,
	// Opt this body and all its shapes into bounded collider history
	rewind:          bool,
	// It doesn't move along x, whatever pushes it: Unity's Freeze Position X
	lock_position_x: bool,
	lock_position_y: bool, // ...nor along y
	// Out of the world, keeping its speeds (above): Unity's Rigidbody2D.simulated false
	paused:          bool,
	// The package's own: how long Box2D has seen the body still (for projections)
	step_sleep_time: f32,
}

// What a Body begins with. A literal without it is zero where it says nothing.
@(initial)
BODY :: Body {
	type          = .Dynamic,
	gravity_scale = 1,
	sleep_speed   = 0.05,
}

// A box on the entity's body, `size` wide and high around `offset`.
@(purr = "Box2D.Box", component)
Box :: struct {
	size:     [2]f32,
	offset:   [2]f32,
	density:  f32,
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
	size     = {1, 1},
	density  = 1,
	friction = 0.6,
}

// A circle on the entity's body.
@(purr = "Box2D.Circle", component)
Circle :: struct {
	radius:   f32,
	offset:   [2]f32,
	density:  f32,
	friction: f32,
	bounce:   f32,
	sensor:   bool,
	off:      bool,
}

// What a Circle begins with. A literal without it is zero where it says nothing.
@(initial)
CIRCLE :: Circle {
	radius   = 0.5,
	density  = 1,
	friction = 0.6,
}

// A shape on another entity's body. An entity has one Box and one Circle at
// the most, so a body of more shapes than that has the others as entities of
// their own, each with its Box or its Circle and this, which names the entity
// whose Body it's on: Spawn(Box { offset = float2(0, 1) }, Part { of = brick }).
// The shape is on the body from the next step, like any shape. Destroying the
// part's entity takes that one shape off, and destroying the body's takes its
// parts with it. A part whose entity names none with a Body is destroyed.
@(purr = "Box2D.Part", component)
Part :: struct {
	of: sim.Entity, // The body it's part of
}

// Preserve the established ECS traversal order as bodies acquire shapes.
// Reconciliation reads the actual shape components even after a marker exists.
@(purr = "Box2D.BoxMade", component, sparse)
Box_Made :: struct {}

@(purr = "Box2D.CircleMade", component, sparse)
Circle_Made :: struct {}

// Marks for a host whose objects have bodies and colliders apart, as Unity's do: a collider with no Rigidbody2D is in the
// match on a Static body all the same. Nothing here reads them. An object whose own code asks whether it has a body and
// that has none, only a collider, has a ColliderOnly; and one with a body of its own that is Static, or may be made so,
// has an OwnBody in a game whose code asks other objects, which tells it from scenery's.
@(purr = "Box2D.ColliderOnly", component, sparse)
Collider_Only :: struct {}

@(purr = "Box2D.OwnBody", component, sparse)
Own_Body :: struct {}

// An entity that is off (Unity's object turned off, `SetActive(false)`): its body is out of the world while it has
// this. Nothing meets it, no query finds it, nothing moves it, and what it touched stops touching it, which sends
// Parted. When it's in again it's where its component says, awake and still, as Unity's 2D physics has it, and what it
// touches starts touching it. While it's out its component says no speed, as Unity's reads none, and a speed written
// into it then is gone at the step. A body that's `paused` stays out when its entity is on again, until it isn't. On a
// Part, its own shapes are out of its body, which goes on without them (TakePartsOff). An entity that's never off pays
// nothing for it.
@(purr = "Box2D.Off", component, sparse)
Off :: struct {}

// Two bodies started touching, or stopped: sent to each body's entity, with
// the other's, once for each pair of their shapes. A shape that's a sensor
// stops nothing, and sends them for what comes into it and leaves it, to its
// own body's entity and to the other's; two sensors say nothing of each other.
//
// `part` is which of this body's shapes it was, and `otherPart` which of the
// other's: the body's own entity for a shape that's on it, and the part's
// entity for a part.
//
// `other` is no entity when the other one was destroyed while they touched:
// its parting still comes, from `default`. A part that was destroyed while it
// touched is `default` too, but its body still says whose it was.
//
// `sensor` says it was a sensor's: one of the two shapes is a sensor, and the
// other came into it or left it.
@(purr = "Box2D.Touched", event)
Touched :: struct {
	other:      sim.Entity,
	part:       sim.Entity,
	other_part: sim.Entity,
	sensor:     bool,
}

@(purr = "Box2D.Parted", event)
Parted :: struct {
	other:      sim.Entity,
	part:       sim.Entity,
	other_part: sim.Entity,
	sensor:     bool,
}

// A point where an entity's body touches another's, as the last step left it
// (Physics.Touching): the other, which shape of each touches as Touched names
// them (the entity itself for a shape of its own, or its part), where in the
// world, the way this entity is pushed there (from the other towards it), how
// far apart the two surfaces are (negative where they overlap), and how hard
// the step pushed the two apart there, over all its substeps, in newton
// seconds.
@(purr = "Box2D.TouchPoint")
Touch_Point :: struct {
	other:      sim.Entity,
	part:       sim.Entity,
	other_part: sim.Entity,
	point:      [2]f32,
	normal:     [2]f32,
	separation: f32,
	impulse:    f32,
}

// A shape that touches a collider or a body, as the last step left them
// (Physics.Touches): the other's body's entity, which of the shapes asked
// about touches it (as Touched names them: the entity itself for a shape of
// its own, or its part), which of the other's it is, that shape's category
// bits (its CollisionFilter's, the layer of a Unity collider's), and whether
// one of the two is a sensor the other is in.
@(purr = "Box2D.Touch")
Touch :: struct {
	other:      sim.Entity,
	part:       sim.Entity,
	other_part: sim.Entity,
	layers:     i64,
	sensor:     bool,
}

// How far two colliders, or a body and a collider, are as the last step left
// them (Physics.Distance; Unity's ColliderDistance2D): `distance` between
// their nearest points, less than nothing by how deep they overlap; `pointA`
// on the first and `pointB` on the second; `normal` the way from pointB to
// pointA (where they overlap, from the first into the second); `valid` false
// where either has no shape on a body yet. Two that overlap as deep on either
// side have opposite normals, asked one way around and the other.
@(purr = "Box2D.Separation")
Separation :: struct {
	point_a:    [2]f32,
	point_b:    [2]f32,
	normal:     [2]f32,
	distance:   f32,
	overlapped: bool,
	valid:      bool,
}

// Two bodies met faster than Physics.hitSpeed: sent to each body's entity,
// with the other's, in the tick whose step they met in. `point` is where,
// `normal` the way from this body into the other, and `speed` how fast they
// closed, in meters a second. For what shows and sounds of a collision: how
// hard it was, and where.
@(purr = "Box2D.Hit", event)
Hit :: struct {
	other:      sim.Entity,
	part:       sim.Entity,
	other_part: sim.Entity,
	point:      [2]f32,
	normal:     [2]f32,
	speed:      f32,
}

// What a ray or a shape that's cast met first (Raycast, Cast).
@(purr = "Box2D.RayHit")
Ray_Hit :: struct {
	entity:   sim.Entity, // Whose body it met
	// ...and which of its shapes: that entity for a shape on it, a part's for a part
	part:     sim.Entity,
	point:    [2]f32, // Where
	// The way out of what was met, there: towards where the ray came from
	normal:   [2]f32,
	// How far along the way that was, from 0 at its start to 1 at its end
	fraction: f32,
}

// Box2D's world. In a sharded world each shard keeps its own ([Native]) of
// the bodies it owns, and a body that goes to another shard is made there anew
// from its Body; the settings are the world's, as a game sets them.
@(purr = "Box2D.Physics", singleton)
Physics :: struct {
	gravity:           [2]f32,
	substeps:          i32,
	// How stiff contacts are, in cycles a second: no more than an eighth of the substeps a second count
	contact_stiffness: f32,
	contact_damping:   f32, // ...and how little they spring back: under 1 they bounce
	// The fastest bodies that overlap are pushed apart, in meters a second
	contact_speed:     f32,
	// Shapes with `bounce` only bounce when they meet faster than this
	bounce_speed:      f32,
	hit_speed:         f32, // Bodies that meet faster than this send Hit
	// Bodies at rest fall asleep, and cost nothing until something wakes them
	sleeping:          bool,
}

// What a Physics begins with. A literal without it is zero where it says nothing.
@(initial)
PHYSICS :: Physics {
	gravity           = {0, -10},
	substeps          = 4,
	contact_stiffness = 30,
	contact_damping   = 10,
	contact_speed     = 3,
	bounce_speed      = 1,
	hit_speed         = 1,
	sleeping          = true,
}

// An entity's sensors: Box2D's handle to each of its shapes that is one
@(purr = "Box2D.Sensors")
Sensors :: struct {
	shapes: [dynamic]i64,
}

@(purr = "Box2D.Contact")
Contact :: struct {
	a:       i64,
	b:       i64,
	shape_a: i64,
	shape_b: i64,
	began:   bool,
	sensor:  bool,
}

// A point where a body touches another, as C gives it (b2t_contacts)
@(purr = "Box2D.Contacted")
Contacted :: struct {
	other:       i64,
	shape:       i64,
	other_shape: i64,
	point:       [2]f32,
	normal:      [2]f32,
	separation:  f32,
	impulse:     f32,
}

// What touches a collider or a body, as C gives it (b2t_touches_of)
@(purr = "Box2D.TouchedShape")
Touched_Shape :: struct {
	other:       i64,
	shape:       i64,
	other_shape: i64,
	layers:      i64,
	sensor:      bool,
}

@(purr = "Box2D.Blow")
Blow :: struct {
	a:       i64,
	b:       i64,
	shape_a: i64,
	shape_b: i64,
	point:   [2]f32,
	normal:  [2]f32,
	speed:   f32,
}

// What a query found in C's world, by Box2D's own handles
@(purr = "Box2D.Met")
Met :: struct {
	body:     i64,
	shape:    i64,
	point:    [2]f32,
	normal:   [2]f32,
	fraction: f32,
	any:      bool,
}

// A contact of two bodies: the shapes that meet, and where from each body's center (starts.inc)
@(purr = "Box2D.Meeting")
Meeting :: struct {
	shape:       i64,
	other_shape: i64,
	arm:         [2]f32,
	other_arm:   [2]f32,
}

// The body an entity's touches are of, and how fast it was as the step found them (SpeedAtTouch)
@(purr = "Box2D.AtTouch")
At_Touch :: struct {
	entity: sim.Entity,
	body:   i64,
	speed:  [3]f32, // Its velocity, and its spin last
}

// A copy of another shard's body near this one's border, and when it was last seen
@(purr = "Box2D.Copy")
Copy :: struct {
	body: i64,
	tick: i32,
}

// The box a body's shapes cover, by Box's handle
@(purr = "Box2D.Span")
Span :: struct {
	lo: [2]f32,
	hi: [2]f32,
}

// ...and a part whose shapes are on a copy, and when it was last seen
@(purr = "Box2D.CopyPart")
Copy_Part :: struct {
	of:   sim.Entity,
	body: i64,
	tick: i32,
}

// A part whose entity is off (Off) while its body isn't, until it's on again: its shapes are turned off by their own `off`,
// so nothing meets them, no query finds them and they weigh nothing in the body. Kept beside it with which of them were on,
// a bit each, so that one the game had off stays off, and a part that never is costs nothing. A part of a body that's off
// is out of the world with it, its shapes as they are
@(purr = "Box2D.PartOff", component, sparse)
Part_Off :: struct {
	shapes: i32,
}

// Immutable geometry records: local shape points and the body's pose.
@(purr = "Box2D.Collider")
Collider :: struct {
	body:     i64,
	shape:    i64,
	entity:   sim.Entity,
	part:     sim.Entity,
	snaps:    i32,
	position: [2]f32,
	angle:    f32,
	points:   [8][2]f32,
	count:    i32,
	radius:   f32,
	sensor:   bool,
	kind:     i32,
	category: i64,
	mask:     i64,
	group:    i32,
}

@(purr = "Box2D.HistoryFrame")
History_Frame :: struct {
	tick:      i32,
	colliders: [dynamic]Collider,
}

@(purr = "Box2D.SceneBounds")
Scene_Bounds :: struct {
	min:   [2]f32,
	max:   [2]f32,
	valid: bool,
}

@(purr = "Box2D.SceneNode")
Scene_Node :: struct {
	min:      [2]f32,
	max:      [2]f32,
	collider: i32,
	next:     i32,
}

// A detached read-only query scene. Preparing it never moves live bodies.
@(purr = "Box2D.Query")
Query :: struct {
	colliders: [dynamic]Collider,
	nodes:     [dynamic]Scene_Node,
}

// Temporary query results retain the collider key while sorting.
@(purr = "Box2D.SceneHit")
Scene_Hit :: struct {
	shape: i64,
	hit:   Ray_Hit,
}

@(purr = "Box2D.SceneLeaf")
Scene_Leaf :: struct {
	bounds:   Scene_Bounds,
	collider: i32,
	key:      f32,
}

@(purr = "Box2D.SceneBranch")
Scene_Branch :: struct {
	first: i32,
	count: i32,
}

// Joints are entities with Joint and exactly one type's settings component.
// Anchors and rotations are local to the corresponding body's origin.
@(purr = "Box2D.Joint", component)
Joint :: struct {
	// The bodies it joins, which in a sharded world are kept on one shard with it
	a:                        sim.Entity,
	b:                        sim.Entity,
	anchor_a:                 [2]f32,
	anchor_b:                 [2]f32,
	angle_a:                  f32,
	angle_b:                  f32,
	constraint_hertz:         f32,
	constraint_damping_ratio: f32,
	enabled:                  bool,
	collide_connected:        bool,
	force:                    [2]f32, // Read back after the step, in newtons
	torque:                   f32, // Read back after the step, in newton meters
}

// What a Joint begins with. A literal without it is zero where it says nothing.
@(initial)
JOINT :: Joint {
	constraint_hertz         = 60,
	constraint_damping_ratio = 2,
	enabled                  = true,
}

@(purr = "Box2D.DistanceJoint", component)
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

@(purr = "Box2D.MotorJoint", component)
Motor_Joint :: struct {
	linear_velocity:       [2]f32,
	angular_velocity:      f32,
	max_velocity_force:    f32,
	max_velocity_torque:   f32,
	linear_hertz:          f32,
	linear_damping_ratio:  f32,
	max_spring_force:      f32,
	angular_hertz:         f32,
	angular_damping_ratio: f32,
	max_spring_torque:     f32,
}

@(purr = "Box2D.FilterJoint", component)
Filter_Joint :: struct {
	enabled: bool,
}

// What a Filter_Joint begins with. A literal without it is zero where it says nothing.
@(initial)
FILTER_JOINT :: Filter_Joint {
	enabled = true,
}

@(purr = "Box2D.PrismaticJoint", component)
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

@(purr = "Box2D.RevoluteJoint", component)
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

@(purr = "Box2D.WeldJoint", component)
Weld_Joint :: struct {
	linear_hertz:          f32,
	angular_hertz:         f32,
	linear_damping_ratio:  f32,
	angular_damping_ratio: f32,
}

// A joint that breaks: once the step has held its bodies by more than `breakForce` newtons, or by a torque of more
// than `breakTorque` newton meters (Joint.force and torque, read back above), its entity is destroyed, or with
// `disable` the joint is turned off (Joint.enabled). The step it broke in held, and the next holds nothing, as Unity's
// 2D joint breaks (its Break Force and Break Torque, its Break Action Destroy or Disable). A joint without it never
// breaks, and costs this nothing.
@(purr = "Box2D.Breakable", component)
Breakable :: struct {
	break_force:  f32,
	break_torque: f32,
	disable:      bool,
}

// What a Breakable begins with. A literal without it is zero where it says nothing.
@(initial)
BREAKABLE :: Breakable {
	break_force  = 3.4028235e38,
	break_torque = 3.4028235e38,
}

@(purr = "Box2D.WheelJoint", component)
Wheel_Joint :: struct {
	hertz:             f32,
	damping_ratio:     f32,
	lower_translation: f32,
	upper_translation: f32,
	max_motor_torque:  f32,
	motor_speed:       f32,
	enable_spring:     bool,
	enable_limit:      bool,
	enable_motor:      bool,
}

// What a Wheel_Joint begins with. A literal without it is zero where it says nothing.
@(initial)
WHEEL_JOINT :: Wheel_Joint {
	hertz         = 1,
	damping_ratio = 0.7,
	enable_spring = true,
}

@(purr = "Box2D.MoverJoint", component)
Mover_Joint :: struct {
	linear_velocity:    [2]f32,
	max_velocity_force: [2]f32,
}

@(purr = "Box2D.PogoJoint", component)
Pogo_Joint :: struct {
	normal:                [2]f32,
	hertz:                 f32,
	damping_ratio:         f32,
	rest_length:           f32,
	max_tension_force:     f32,
	max_compression_force: f32,
	impulse:               f32,
	velocity:              f32,
}

// What a Pogo_Joint begins with. A literal without it is zero where it says nothing.
@(initial)
POGO_JOINT :: Pogo_Joint {
	normal                = {0, 1},
	hertz                 = 1,
	damping_ratio         = 0.7,
	rest_length           = 1,
	max_compression_force = 1e12,
}

// Additional native shapes. Polygon computes the convex hull of up to eight
// local vertices. A chain is one-sided, with its front to each edge's right.
@(purr = "Box2D.Capsule", component)
Capsule :: struct {
	a:        [2]f32,
	b:        [2]f32,
	radius:   f32,
	density:  f32,
	friction: f32,
	bounce:   f32,
	sensor:   bool,
	off:      bool,
}

// What a Capsule begins with. A literal without it is zero where it says nothing.
@(initial)
CAPSULE :: Capsule {
	a        = {0, -0.5},
	b        = {0, 0.5},
	radius   = 0.5,
	density  = 1,
	friction = 0.6,
}

@(purr = "Box2D.Polygon", component)
Polygon :: struct {
	points:   [dynamic][2]f32,
	radius:   f32,
	density:  f32,
	friction: f32,
	bounce:   f32,
	sensor:   bool,
	off:      bool,
}

// What a Polygon begins with. A literal without it is zero where it says nothing.
@(initial)
POLYGON :: Polygon {
	density  = 1,
	friction = 0.6,
}

@(purr = "Box2D.Segment", component)
Segment :: struct {
	a:        [2]f32,
	b:        [2]f32,
	friction: f32,
	bounce:   f32,
	sensor:   bool,
	off:      bool,
}

// What a Segment begins with. A literal without it is zero where it says nothing.
@(initial)
SEGMENT :: Segment {
	a        = {-0.5, 0},
	b        = {0.5, 0},
	friction = 0.6,
}

@(purr = "Box2D.Chain", component)
Chain :: struct {
	points:   [dynamic][2]f32,
	friction: f32,
	bounce:   f32,
	loop:     bool,
	off:      bool,
}

// What a Chain begins with. A literal without it is zero where it says nothing.
@(initial)
CHAIN :: Chain {
	friction = 0.6,
}

// What the entity's shapes meet: each category meets the other's mask, and equal nonzero groups override the masks
// (positive meet, negative don't). `off` turns its shapes off whatever the rest says: they meet nothing and no query
// finds them, until it is false again (Unity's Collider2D.enabled; a change of category or mask meanwhile keeps them off).
// `layered` has a pair of its shapes, where each category is one of Unity's 32 layers' bits, also meet as the game's
// own layer matrix says (UseLayerMatrix: Unity's Physics2D.IgnoreLayerCollision as the game runs)
@(purr = "Box2D.CollisionFilter", component)
Collision_Filter :: struct {
	category: i64,
	mask:     i64,
	group:    i32,
	off:      bool,
	layered:  bool,
}

// What a Collision_Filter begins with. A literal without it is zero where it says nothing.
@(initial)
COLLISION_FILTER :: Collision_Filter {
	category = 1,
	mask     = -1,
}

// On a Part whose CollisionFilter is its body's (a host where the body has the layers, as Godot's, whose shapes have
// none): the step has it say what the body's entity's says. A part without this has a filter of its own.
@(purr = "Box2D.FiltersAsBody", component, sparse)
Filters_As_Body :: struct {}

// A one-way platform (Unity's PlatformEffector2D): the entity's shapes are solid to a shape that touches them from
// within `arc` about their up, which is their body's up turned `angle` (both in radians, counterclockwise), edges
// included; one that comes at them from anywhere else passes through, and goes on passing through for as long as it
// still touches them, so a body that jumps up into a platform and falls back goes back down through it (Box2D keeps
// that of the touch, in the world's image). A touch within `sideArc` of their left or right, turned as their up, has
// no friction unless `sideFriction` and no bounce unless `sideBounce`. An arc of a whole turn is solid from everywhere.
// The shapes have it from the step it's given in; a shape already touching something takes it from that touch's end.
// `group`, where it isn't 0, has the shapes of every OneWay of one body with that number let another body through as one:
// while any shape of it passes through any of them, so do all of its shapes (Unity's Use One Way Grouping), from the step
// after the first passes
@(purr = "Box2D.OneWay", component)
One_Way :: struct {
	angle:         f32,
	arc:           f32,
	side_arc:      f32,
	side_friction: bool,
	side_bounce:   bool,
	group:         i32,
}

// What a One_Way begins with. A literal without it is zero where it says nothing.
@(initial)
ONE_WAY :: One_Way {
	arc           = 3.14159265,
	side_friction = true,
	side_bounce   = true,
}

@(purr = "Box2D.FixtureKey")
Fixture_Key :: struct {
	entity: sim.Entity,
	kind:   i32,
}

@(purr = "Box2D.FixtureState")
Fixture_State :: struct {
	id:        i64,
	body:      i64,
	signature: i64,
	kind:      i32,
}

@(purr = "Box2D.Fixture")
Fixture :: struct {
	state:  Fixture_State,
	shapes: [dynamic]i64,
	source: [dynamic]u8,
}

// A checked inline convex polygon at the C boundary; container handles never
// cross it inside records. Invalid counts remain invalid, rather than truncating.
@(purr = "Box2D.Hull")
Hull :: struct {
	points:   [8][2]f32,
	count:    i32,
	radius:   f32,
	density:  f32,
	friction: f32,
	bounce:   f32,
	sensor:   bool,
	off:      bool,
}

@(purr = "Box2D.Fixtures")
Fixtures :: struct {
	shapes: [dynamic]Fixture,
}

// `oneWay`: a ray or a cast goes through a OneWay's shapes from where they let bodies through, and through one it starts
// in, as a body moved by casts needs; otherwise it meets them from anywhere. Overlaps, and the rewound Query's, don't ask.
@(purr = "Box2D.QueryFilter")
Query_Filter :: struct {
	category: i64, // -1, every category, asks nothing of a shape's own mask
	mask:     i64,
	one_way:  bool,
}

// What a Query_Filter begins with. A literal without it is zero where it says nothing.
@(initial)
QUERY_FILTER :: Query_Filter {
	category = 1,
	mask     = -1,
}

// Two entities whose shapes never meet, sensors' too (Unity's Physics2D.IgnoreCollision): one of a list of a game's
// own, which IgnorePairs keeps, and which the game's code changes and reads as it likes, either way round.
@(purr = "Box2D.IgnoredPair")
Ignored_Pair :: struct {
	a: sim.Entity,
	b: sim.Entity,
}

// What a body weighs, of its own (Unity's Rigidbody2D.mass and inertia, set and read): Box2D works a body's mass out of
// its shapes' densities whenever a shape comes, goes or changes, or its type or locks do, and a Weight outlives that.
// Its center is its shapes' whatever its mass. Only an entity that needs one has one: one that has none weighs what its
// shapes do and pays nothing for it (Weigh, below MoveTargets, finds no row).
@(purr = "Box2D.Weight", component, sparse)
Weight :: struct {
	// In kilograms. 0 (or less, or not a number): what its shapes weigh
	mass:                 f32,
	// About its center of mass, in kilogram square meters. 0 (or less, or not a number): its shapes', made as heavy as
	// the body (a box of 1 kg set to weigh 4 turns as one of 4), or 1 where nothing solid weighs anything (a body of
	// sensors alone, or of no shape that weighs), as Unity's 2D physics has it. None where its turn is locked
	inertia:              f32,
	// Its shapes' inertia for each kilogram, in square meters, as the body is made (the Unity bake's): what's read of
	// the inertia before Box2D has the body, its mass times this; 0, 1 whatever its mass
	inertia_per_kilogram: f32,
	// It weighs what its shapes do (Unity's Use Auto Mass), `mass` being what they did as it was made
	automatic:            bool,
}

@(purr = "Box2D.FixtureChange")
Fixture_Change :: struct {
	entity: sim.Entity,
	state:  Fixture_State,
	kind:   i32,
	sensor: bool,
}

// Where a body is to be after the next step, which takes it there (Unity's Rigidbody2D.MovePosition and MoveRotation),
// as Unity's 2D does: the body is given the speeds that take it from where it is to there over the step, whatever its
// type, and gets the ones it had back once the step has taken it. A kinematic body goes there pushing what's in its
// way and carrying what rides it, and is put there to the bit after the step; a dynamic one goes as the step takes
// it, pulled by gravity and stopped by what's in its way (targets.inc). `moves` and `turns` say which of the two the
// code set, and the step spends them: what it doesn't say goes on as it was, a body only turned keeping its speed and
// one only moved its spin. An entity that's to be moved this way is spawned with one, set when it's to move: an entity
// that has none pays nothing for any of it, and one that has one moves to no other archetype for it.
@(purr = "Box2D.Target", component)
Target :: struct {
	position: [2]f32,
	angle:    f32, // In radians
	moves:    bool, // `position` is where the body is to be
	turns:    bool, // `angle` is how it's to be turned
}

// The scale in the world an entity's shapes were sized by
@(purr = "Box2D.MadeAt", component)
Made_At :: struct {
	scale: [3]f32,
}

// What a Made_At begins with. A literal without it is zero where it says nothing.
@(initial)
MADE_AT :: Made_At {
	scale = {1, 1, 1},
}

// The scale in the world an entity's shapes are sized by now: the one they were made at, then each it's given. A size is
// worked out from the last, so one that code sets itself stands, and grows with the rest. `of`: whose scale that is where
// it isn't its own, as a Part's is its body's
@(purr = "Box2D.FollowsScale", component)
Follows_Scale :: struct {
	scale: [3]f32,
	of:    sim.Entity,
	// The package's own: how far its Capsule reaches, which one that's squashed until it's round no longer says
	tip:   [2]f32,
}

// What a Follows_Scale begins with. A literal without it is zero where it says nothing.
@(initial)
FOLLOWS_SCALE :: Follows_Scale {
	scale = {1, 1, 1},
}

// A prepared, read-only scene: opted-in bodies at the presented time,
// all other geometry at the current physics step. Invalid times fail.
@(purr = "{0}.Rewind({1}, out {r0})", simulation)
rewind :: proc(physics: Physics, time: sim.View_Time) -> (query: Query, ok: bool) {sim.only_in_a_match()}

// C's world as this Physics has it, for the questions that follow: the one
// that's there, or one made from the image. False for a world nothing stepped
// yet, where there's nothing to find.
@(purr = "{0}.Ask()", simulation)
ask :: proc(physics: Physics) -> bool {sim.only_in_a_match()}

// What C found, by the entities the match knows it as.
@(purr = "{0}.Told({1}, out {r0})", simulation)
told :: proc(physics: Physics, met: Met) -> (hit: Ray_Hit, ok: bool) {sim.only_in_a_match()}

// All-hit queries return each collider's first hit, nearest first. Sensors
// are optional; the ignored body includes every shape attached to it.
@(purr = "{0}.AllHits({1}, out {r0})", simulation)
all_hits :: proc(physics: Physics, found: []Met) -> (hits: [dynamic]Ray_Hit, ok: bool) {sim.only_in_a_match()}

raycast_all :: proc {
	raycast_all_1,
	raycast_all_2,
	raycast_all_3,
	raycast_all_4,
	raycast_all_5,
}

@(purr = "{0}.RaycastAll({1}, {2}, out {r0}, {3}, {4})", simulation)
raycast_all_1 :: proc(
	physics: Physics,
	from: [2]f32,
	to: [2]f32,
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
	from: [2]f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

// Every collider a ray from a collider's middle (the middle of its own shapes'
// bounds, MiddleOf) meets going along `way`, passing over its own shapes, nearest
// first (Unity's Collider2D.Raycast): one the ray starts in is met there, at no
// fraction. Nothing for an entity with no shape on a body yet.
@(purr = "{0}.RaycastAll({1}, {2}, out {r0}, {3}, {4})", simulation)
raycast_all_3 :: proc(
	physics: Physics,
	collider: sim.Entity,
	way: [2]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.RaycastAll({1}, {2}, out {r0}, {3}, {4})", simulation)
raycast_all_4 :: proc(
	query: Query,
	from: [2]f32,
	to: [2]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.RaycastAll({1}, {2}, out {r0}, {3}, {4}, {5})", simulation)
raycast_all_5 :: proc(
	query: Query,
	from: [2]f32,
	to: [2]f32,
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
	cast_all_15,
	cast_all_16,
	cast_all_17,
	cast_all_18,
	cast_all_19,
	cast_all_20,
	cast_all_21,
	cast_all_22,
	cast_all_23,
	cast_all_24,
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast_all_1 :: proc(
	physics: Physics,
	shape: Box,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast_all_2 :: proc(
	physics: Physics,
	shape: Box,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast_all_3 :: proc(
	physics: Physics,
	shape: Circle,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast_all_4 :: proc(
	physics: Physics,
	shape: Circle,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast_all_5 :: proc(
	physics: Physics,
	shape: Capsule,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast_all_6 :: proc(
	physics: Physics,
	shape: Capsule,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast_all_7 :: proc(
	physics: Physics,
	shape: Polygon,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast_all_8 :: proc(
	physics: Physics,
	shape: Polygon,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast_all_9 :: proc(
	physics: Physics,
	shape: Segment,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast_all_10 :: proc(
	physics: Physics,
	shape: Segment,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

// Every collider a collider meets, its own shapes moved along `way` from where they
// are, as the last step left them (Unity's Collider2D.Cast): each shape's first touch
// of each other, nearest first, the fraction of `way`. Its own body's other shapes
// are passed over unless `siblings` (Unity's ignoreSiblingColliders false), sensors
// met where `includeSensors`. Nothing for an entity with no shape on a body yet.
// Each point is the middle of where the two meet, polygons and segments grown by
// `skin` there, as a shape's Cast has it.
@(purr = "{0}.CastAll({1}, {2}, out {r0}, {3}, {4}, {5}, {6})", simulation)
cast_all_11 :: proc(
	physics: Physics,
	collider: sim.Entity,
	way: [2]f32,
	siblings: bool = false,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

// ...and of every shape of a body, passing over its own (Rigidbody2D.Cast)
@(purr = "{0}.CastAll({1}, {2}, out {r0}, {3}, {4}, {5})", simulation)
cast_all_12 :: proc(
	physics: Physics,
	body: Body,
	way: [2]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

// ...from anywhere: as if the body were at `at`, turned by `angle`, moved along `way` from there. Each shape meets
// what it collides with, by its own layers, or what a `filter` says. The body's own sensors aren't cast unless
// `castSensors`. What it's in where it starts is met there, with a fraction of 0 and no normal, or passed by with
// `includeStart` false. A chain or an edge on the body is cast as a line.
@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast_all_13 :: proc(
	physics: Physics,
	body: Body,
	at: [2]f32,
	angle: f32,
	way: [2]f32,
	include_sensors: bool = false,
	include_start: bool = true,
	cast_sensors: bool = false,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast_all_14 :: proc(
	physics: Physics,
	body: Body,
	at: [2]f32,
	angle: f32,
	way: [2]f32,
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

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast_all_15 :: proc(
	query: Query,
	shape: Box,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast_all_16 :: proc(
	query: Query,
	shape: Box,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast_all_17 :: proc(
	query: Query,
	shape: Circle,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast_all_18 :: proc(
	query: Query,
	shape: Circle,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast_all_19 :: proc(
	query: Query,
	shape: Capsule,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast_all_20 :: proc(
	query: Query,
	shape: Capsule,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast_all_21 :: proc(
	query: Query,
	shape: Polygon,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast_all_22 :: proc(
	query: Query,
	shape: Polygon,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast_all_23 :: proc(
	query: Query,
	shape: Segment,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hits: [dynamic]Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.CastAll({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast_all_24 :: proc(
	query: Query,
	shape: Segment,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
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

// The first thing a ray from one place to another meets, if anything. Sensors
// aren't met. A ray that starts inside a shape meets it there, at fraction 0,
// with no normal.
@(purr = "{0}.Raycast({1}, {2}, out {r0}, {3})", simulation)
raycast_1 :: proc(
	physics: Physics,
	from: [2]f32,
	to: [2]f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

// ...leaving out one body: its own, for a ray from inside it.
@(purr = "{0}.Raycast({1}, {2}, out {r0}, {3}, {4})", simulation)
raycast_2 :: proc(
	physics: Physics,
	from: [2]f32,
	to: [2]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

// ...meeting sensors too where `includeSensors`: as Unity's 2D queries meet
// triggers (Physics2D.queriesHitTriggers, on in a new project).
@(purr = "{0}.Raycast({1}, {2}, out {r0}, {3}, {4}, {5})", simulation)
raycast_3 :: proc(
	physics: Physics,
	from: [2]f32,
	to: [2]f32,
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
	from: [2]f32,
	to: [2]f32,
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
	from: [2]f32,
	to: [2]f32,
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
	from: [2]f32,
	to: [2]f32,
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
	cast__21,
	cast__22,
	cast__23,
	cast__24,
	cast__25,
	cast__26,
	cast__27,
	cast__28,
	cast__29,
	cast__30,
	cast__31,
	cast__32,
}

// A shape moved from one place to another, turned by `angle` all the way:
// where it first touches something. The shape is around `from` as it would be
// around a body's place there, by its `offset`, so a body's own box, cast from
// where the body is, is the box where it is. `fraction` is how much of the way
// it went before it touched. A shape that touches something where it starts
// meets it at fraction 0, with no normal. `point` is the middle of where the
// two meet there, so faces that meet flat meet at the middle of where they're
// across, a polygon's and a segment's outline grown by `skin` (Unity's 2D has
// 0.01, its Default Contact Offset); and so of every cast and CastAll below.
@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast__1 :: proc(
	physics: Physics,
	shape: Box,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast__2 :: proc(
	physics: Physics,
	shape: Box,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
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
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast__4 :: proc(
	physics: Physics,
	shape: Circle,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast__5 :: proc(
	physics: Physics,
	shape: Circle,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast__6 :: proc(
	physics: Physics,
	shape: Circle,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast__7 :: proc(
	physics: Physics,
	shape: Capsule,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast__8 :: proc(
	physics: Physics,
	shape: Capsule,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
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
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast__10 :: proc(
	physics: Physics,
	shape: Polygon,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast__11 :: proc(
	physics: Physics,
	shape: Polygon,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast__12 :: proc(
	physics: Physics,
	shape: Polygon,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast__13 :: proc(
	physics: Physics,
	shape: Segment,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast__14 :: proc(
	physics: Physics,
	shape: Segment,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast__15 :: proc(
	physics: Physics,
	shape: Segment,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

// ...and the first of them alone
@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast__16 :: proc(
	physics: Physics,
	body: Body,
	at: [2]f32,
	angle: f32,
	way: [2]f32,
	include_sensors: bool = false,
	include_start: bool = true,
	cast_sensors: bool = false,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast__17 :: proc(
	physics: Physics,
	body: Body,
	at: [2]f32,
	angle: f32,
	way: [2]f32,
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

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast__18 :: proc(
	query: Query,
	shape: Box,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast__19 :: proc(
	query: Query,
	shape: Box,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast__20 :: proc(
	query: Query,
	shape: Box,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast__21 :: proc(
	query: Query,
	shape: Circle,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast__22 :: proc(
	query: Query,
	shape: Circle,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast__23 :: proc(
	query: Query,
	shape: Circle,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast__24 :: proc(
	query: Query,
	shape: Capsule,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast__25 :: proc(
	query: Query,
	shape: Capsule,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast__26 :: proc(
	query: Query,
	shape: Capsule,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast__27 :: proc(
	query: Query,
	shape: Polygon,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast__28 :: proc(
	query: Query,
	shape: Polygon,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast__29 :: proc(
	query: Query,
	shape: Polygon,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6})", simulation)
cast__30 :: proc(
	query: Query,
	shape: Segment,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7})", simulation)
cast__31 :: proc(
	query: Query,
	shape: Segment,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Cast({1}, {2}, {3}, {4}, out {r0}, {5}, {6}, {7}, {8})", simulation)
cast__32 :: proc(
	query: Query,
	shape: Segment,
	from: [2]f32,
	angle: f32,
	to: [2]f32,
	ignore: Body,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
	skin: f32 = 0,
) -> (
	hit: Ray_Hit,
	ok: bool,
) {
	sim.only_in_a_match()
}

// The entities C found by their bodies, in its order, less the ones that are
// gone since: whether there are any.
@(purr = "{0}.Owners({1}, out {r0})", simulation)
owners :: proc(physics: Physics, bodies: []i64) -> (found: [dynamic]sim.Entity, ok: bool) {sim.only_in_a_match()}

// The entities of the shapes C found, each with its body, in its order: a
// part's for a part's shape, the body's for its own (PartOf), each once, less
// the ones that are gone since. Whether there are any.
@(purr = "{0}.PartsFound({1}, out {r0})", simulation)
parts_found :: proc(physics: Physics, met: []i64) -> (found: [dynamic]sim.Entity, ok: bool) {sim.only_in_a_match()}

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
	overlap_13,
	overlap_14,
	overlap_15,
	overlap_16,
	overlap_17,
	overlap_18,
	overlap_19,
	overlap_20,
}

// The entities whose bodies have a shape in a shape at a place, or touching
// it, each once, in an order that's the same on every machine. Sensors aren't
// found.
@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4})", simulation)
overlap_1 :: proc(
	physics: Physics,
	shape: Box,
	at: [2]f32,
	angle: f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

// ...those of sensors too where `includeSensors`
@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_2 :: proc(
	physics: Physics,
	shape: Box,
	at: [2]f32,
	angle: f32,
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
	shape: Circle,
	at: [2]f32,
	angle: f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

// ...those of sensors too where `includeSensors`
@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_4 :: proc(
	physics: Physics,
	shape: Circle,
	at: [2]f32,
	angle: f32,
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
	at: [2]f32,
	angle: f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

// ...those of sensors too where `includeSensors`
@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_6 :: proc(
	physics: Physics,
	shape: Capsule,
	at: [2]f32,
	angle: f32,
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
	physics: Physics,
	shape: Polygon,
	at: [2]f32,
	angle: f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

// ...those of sensors too where `includeSensors`
@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_8 :: proc(
	physics: Physics,
	shape: Polygon,
	at: [2]f32,
	angle: f32,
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
	physics: Physics,
	shape: Segment,
	at: [2]f32,
	angle: f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

// ...those of sensors too where `includeSensors`
@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_10 :: proc(
	physics: Physics,
	shape: Segment,
	at: [2]f32,
	angle: f32,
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
	shape: Box,
	at: [2]f32,
	angle: f32,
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
	shape: Box,
	at: [2]f32,
	angle: f32,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4})", simulation)
overlap_13 :: proc(
	query: Query,
	shape: Circle,
	at: [2]f32,
	angle: f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_14 :: proc(
	query: Query,
	shape: Circle,
	at: [2]f32,
	angle: f32,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4})", simulation)
overlap_15 :: proc(
	query: Query,
	shape: Capsule,
	at: [2]f32,
	angle: f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_16 :: proc(
	query: Query,
	shape: Capsule,
	at: [2]f32,
	angle: f32,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4})", simulation)
overlap_17 :: proc(
	query: Query,
	shape: Polygon,
	at: [2]f32,
	angle: f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_18 :: proc(
	query: Query,
	shape: Polygon,
	at: [2]f32,
	angle: f32,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4})", simulation)
overlap_19 :: proc(
	query: Query,
	shape: Segment,
	at: [2]f32,
	angle: f32,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.Overlap({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_20 :: proc(
	query: Query,
	shape: Segment,
	at: [2]f32,
	angle: f32,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

overlap_point :: proc {
	overlap_point_1,
	overlap_point_2,
}

// The entities whose bodies have a shape a point is in, or whose edge it is
// on (within half a millimeter), each once, in an order that's the
// same on every machine; those of sensors too where `includeSensors`.
@(purr = "{0}.OverlapPoint({1}, out {r0}, {2}, {3})", simulation)
overlap_point_1 :: proc(
	physics: Physics,
	at: [2]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.OverlapPoint({1}, out {r0}, {2}, {3})", simulation)
overlap_point_2 :: proc(
	query: Query,
	at: [2]f32,
	include_sensors: bool = false,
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
// step found them, each once. `sensor` is the entity the sensor shape is a
// component of: a body's, or a part's. Nobody, for an entity with no sensor.
// Touched and Parted say who comes and goes; this says who's there.
@(purr = "{0}.Inside({1}, out {r0})", simulation)
inside_1 :: proc(physics: Physics, sensor: sim.Entity) -> (found: [dynamic]sim.Entity, ok: bool) {
	sim.only_in_a_match()
}

@(purr = "{0}.Inside({1}, out {r0})", simulation)
inside_2 :: proc(query: Query, sensor: sim.Entity) -> (found: [dynamic]sim.Entity, ok: bool) {sim.only_in_a_match()}

overlap_parts :: proc {
	overlap_parts_1,
	overlap_parts_2,
	overlap_parts_3,
	overlap_parts_4,
	overlap_parts_5,
	overlap_parts_6,
	overlap_parts_7,
	overlap_parts_8,
	overlap_parts_9,
	overlap_parts_10,
}

// As Overlap, the entities of the shapes met rather than of their bodies: a
// part's for a shape of a part (a child collider in Unity), the body's for a
// shape of its own, each once (Unity's Physics2D.OverlapCircleAll and the
// others, which give the colliders met).
@(purr = "{0}.OverlapParts({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_parts_1 :: proc(
	physics: Physics,
	shape: Box,
	at: [2]f32,
	angle: f32,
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
	shape: Circle,
	at: [2]f32,
	angle: f32,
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
	at: [2]f32,
	angle: f32,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.OverlapParts({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_parts_4 :: proc(
	physics: Physics,
	shape: Polygon,
	at: [2]f32,
	angle: f32,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

@(purr = "{0}.OverlapParts({1}, {2}, {3}, out {r0}, {4}, {5})", simulation)
overlap_parts_5 :: proc(
	physics: Physics,
	shape: Segment,
	at: [2]f32,
	angle: f32,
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
	shape: Box,
	at: [2]f32,
	angle: f32,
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
overlap_parts_7 :: proc(
	query: Query,
	shape: Circle,
	at: [2]f32,
	angle: f32,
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
overlap_parts_8 :: proc(
	query: Query,
	shape: Capsule,
	at: [2]f32,
	angle: f32,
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
overlap_parts_9 :: proc(
	query: Query,
	shape: Polygon,
	at: [2]f32,
	angle: f32,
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
overlap_parts_10 :: proc(
	query: Query,
	shape: Segment,
	at: [2]f32,
	angle: f32,
	include_sensors: bool,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

overlap_point_parts :: proc {
	overlap_point_parts_1,
	overlap_point_parts_2,
}

@(purr = "{0}.OverlapPointParts({1}, out {r0}, {2}, {3})", simulation)
overlap_point_parts_1 :: proc(
	physics: Physics,
	at: [2]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

// ...the entities of the shapes met: a part's for a part's shape, as Physics.OverlapParts gives
@(purr = "{0}.OverlapPointParts({1}, out {r0}, {2}, {3})", simulation)
overlap_point_parts_2 :: proc(
	query: Query,
	at: [2]f32,
	include_sensors: bool = false,
	filter: Query_Filter = QUERY_FILTER,
) -> (
	found: [dynamic]sim.Entity,
	ok: bool,
) {
	sim.only_in_a_match()
}

touching :: proc {
	touching_1,
	touching_2,
}

// Where a body touches others, as the last step left them: whether it
// touches any, and each point of each pair of shapes that touch, in the
// order of the other's shape and then its own (their handles), each pair's
// points as Box2D has them. A sensor touches nothing. Nothing is worked out
// for it until it's asked; what it gives is what Touched told of, so the
// points of a Touched are there to ask for in its handler.
@(purr = "{0}.Touching({1}, out {r0})", simulation)
touching_1 :: proc(physics: Physics, body: Body) -> (points: [dynamic]Touch_Point, ok: bool) {sim.only_in_a_match()}
// ...and where a collider touches others: the points of its body's that
// are of one of the entity's own shapes (its Box, its Circle and the rest,
// not its parts'), as Touching gives them (Unity's Collider2D.GetContacts
// of points). Nothing, for an entity with no shape on a body yet.
@(purr = "{0}.Touching({1}, out {r0})", simulation)
touching_2 :: proc(physics: Physics, collider: sim.Entity) -> (points: [dynamic]Touch_Point, ok: bool) {
	sim.only_in_a_match()
}

// How fast another entity's body came at an entity's own where the two touch, `part` and `otherPart` the shapes
// that do, as Touched names them: its velocity there less this one's, each as the step that found them touching had
// it, with its spin about its center (SpeedAtTouch; Unity's Collision2D.relativeVelocity, which is the first point's).
// Of two that don't touch, a sensor's or two that parted, it's their centers'.
@(purr = "{0}.TouchVelocity({1}, {2}, {3}, {4}, {5})", simulation)
touch_velocity :: proc(
	physics: Physics,
	world: sim.World,
	self: sim.Entity,
	part: sim.Entity,
	other: sim.Entity,
	other_part: sim.Entity,
) -> [2]f32 {
	sim.only_in_a_match()
}

touches :: proc {
	touches_1,
	touches_2,
}

// What touches a collider, as the last step left it: each other shape that
// one of the entity's own shapes (its Box, its Circle and the rest, not its
// parts') touches, has in it where it's a sensor, or is in where the other
// is one, once each, in the order of the other shape's handle. Unlike
// Touching, a sensor touches what is in it (Unity's Collider2D.IsTouching,
// IsTouchingLayers and GetContacts of colliders, which count a trigger's).
// A sensor never has another sensor in it. Nothing, for an entity with no
// shape on a body yet; nothing is worked out for it until it's asked.
@(purr = "{0}.Touches({1}, out {r0})", simulation)
touches_1 :: proc(physics: Physics, collider: sim.Entity) -> (touches: [dynamic]Touch, ok: bool) {
	sim.only_in_a_match()
}

// ...and a body, by every shape it has, its parts' too (Unity's
// Rigidbody2D.IsTouching, IsTouchingLayers and GetContacts of colliders):
// `part` is which of its shapes touches each, the first by its handle
// where two do.
@(purr = "{0}.Touches({1}, out {r0})", simulation)
touches_2 :: proc(physics: Physics, body: Body) -> (touches: [dynamic]Touch, ok: bool) {sim.only_in_a_match()}

overlaps :: proc {
	overlaps_1,
	overlaps_2,
}

// What overlaps a collider, as the last step left it: each other shape one
// of the entity's own shapes (its Box, its Circle and the rest, not its
// parts') is in, has in it or touches, once each, in the order of the other
// shape's handle, sensors too (`sensor` says the other is one), but none of
// its own body's. A polygon's and an edge's outline count `skin` out, on
// both sides, a circle's and a capsule's none (Unity's Collider2D.Overlap,
// with its Default Contact Offset). Nothing, for an entity with no shape on
// a body yet; nothing is worked out for it until it's asked.
@(purr = "{0}.Overlaps({1}, out {r0}, {2})", simulation)
overlaps_1 :: proc(physics: Physics, collider: sim.Entity, skin: f32 = 0) -> (touches: [dynamic]Touch, ok: bool) {
	sim.only_in_a_match()
}

// ...and a body, by every shape it has, its parts' too (Unity's
// Rigidbody2D.Overlap): `part` is which of its shapes meets each, the first
// by its handle where two do.
@(purr = "{0}.Overlaps({1}, out {r0}, {2})", simulation)
overlaps_2 :: proc(physics: Physics, body: Body, skin: f32 = 0) -> (touches: [dynamic]Touch, ok: bool) {
	sim.only_in_a_match()
}

// The shapes that are an entity's own (its Box, its Circle and the rest, not
// its parts'), by their handles: none for an entity with none on a body yet.
@(purr = "{0}.ShapesOf({1})", simulation)
shapes_of :: proc(physics: Physics, collider: sim.Entity) -> [dynamic]i64 {sim.only_in_a_match()}

contains :: proc {
	contains_1,
	contains_2,
}

// Whether a point is in a collider, one of an entity's own shapes, or on its
// edge, as the last step left it, with no skin (Unity's
// Collider2D.OverlapPoint). False for an entity with no shape on a body yet.
@(purr = "{0}.Contains({1}, {2})", simulation)
contains_1 :: proc(physics: Physics, collider: sim.Entity, point: [2]f32) -> bool {sim.only_in_a_match()}
// ...and in any of a body's shapes, its parts' too (Rigidbody2D.OverlapPoint)
@(purr = "{0}.Contains({1}, {2})", simulation)
contains_2 :: proc(physics: Physics, body: Body, point: [2]f32) -> bool {sim.only_in_a_match()}

closest_point :: proc {
	closest_point_1,
	closest_point_2,
}

// The point of a collider nearest a point, as the last step left it: the
// point itself where it's in one of the entity's own shapes, or the nearest
// on their outlines, a polygon's and a segment's grown by `skin` (Unity's
// Collider2D.ClosestPoint grows them by its Default Contact Offset, 0.01).
// The point itself for an entity with no shape on a body yet.
@(purr = "{0}.ClosestPoint({1}, {2}, {3})", simulation)
closest_point_1 :: proc(physics: Physics, collider: sim.Entity, point: [2]f32, skin: f32 = 0) -> [2]f32 {
	sim.only_in_a_match()
}

// ...and of a body, by every shape it has (Rigidbody2D.ClosestPoint)
@(purr = "{0}.ClosestPoint({1}, {2}, {3})", simulation)
closest_point_2 :: proc(physics: Physics, body: Body, point: [2]f32, skin: f32 = 0) -> [2]f32 {sim.only_in_a_match()}

distance :: proc {
	distance_1,
	distance_2,
	distance_3,
}

// How far two colliders are, by their own shapes, as the last step left
// them: the nearest two shapes', or the deepest two's where they overlap,
// polygons and segments grown by `skin` (Unity's Collider2D.Distance and
// Physics2D.Distance). Not valid where either has no shape on a body yet.
@(purr = "{0}.Distance({1}, {2}, {3})", simulation)
distance_1 :: proc(physics: Physics, a: sim.Entity, b: sim.Entity, skin: f32 = 0) -> Separation {
	sim.only_in_a_match()
}

// ...and a body's, by every shape it has, from a collider (Rigidbody2D.Distance)
@(purr = "{0}.Distance({1}, {2}, {3})", simulation)
distance_2 :: proc(physics: Physics, a: Body, b: sim.Entity, skin: f32 = 0) -> Separation {sim.only_in_a_match()}
// ...and as if the body were at `at`, turned by `angle`: where code put it since that step
@(purr = "{0}.Distance({1}, {2}, {3}, {4}, {5})", simulation)
distance_3 :: proc(physics: Physics, a: Body, at: [2]f32, angle: f32, b: sim.Entity, skin: f32 = 0) -> Separation {
	sim.only_in_a_match()
}

place_of :: proc {
	place_of_1,
	place_of_2,
}

// Where the body a collider's own shapes are on is, as the last step left it: where
// its CastAll starts (Unity's centroid of a collider's or a body's cast is it moved
// along). Nothing for an entity with no shape on a body yet.
@(purr = "{0}.PlaceOf({1})", simulation)
place_of_1 :: proc(physics: Physics, collider: sim.Entity) -> [2]f32 {sim.only_in_a_match()}
// ...and where a body is, as the last step left it: where its CastAll starts. Its
// Body's place for one Box2D has no body of yet (its first tick).
@(purr = "{0}.PlaceOf({1})", simulation)
place_of_2 :: proc(physics: Physics, body: Body) -> [2]f32 {sim.only_in_a_match()}

// The middle of a collider's own shapes' bounds, as the last step left them: where
// its RaycastAll starts. Nothing for an entity with no shape on a body yet.
@(purr = "{0}.MiddleOf({1})", simulation)
middle_of :: proc(physics: Physics, collider: sim.Entity) -> [2]f32 {sim.only_in_a_match()}

// Where Box2D centers a body's weight, in the body's own frame, as the last
// step left it: where its shapes' densities and areas put it (Unity's
// Rigidbody2D.centerOfMass, read). A kinematic or static body's is its
// place, about which Box2D turns one; so is that of a body Box2D has no such
// body of yet (its first tick), or whose entity was destroyed since the step.
// Nothing is worked out for it until it's asked.
@(purr = "{0}.LocalCenterOf({1})", simulation)
local_center_of :: proc(physics: Physics, body: Body) -> [2]f32 {sim.only_in_a_match()}

// The mass and the inertia about its center Box2D has of a body, as the last step left them: its Weight's
// where it has one, its shapes' where it hasn't, and nothing of the inertia where its turn is locked. Nothing
// (0, 0) for a body Box2D has no such body of yet (its first tick), or whose entity was destroyed since the step.
@(purr = "{0}.WeightOf({1})", simulation)
weight_of :: proc(physics: Physics, body: Body) -> [2]f32 {sim.only_in_a_match()}

// What a body's shapes weigh as Box2D works it out of their densities, as the last step left them, whatever the
// body was given: their mass, their inertia about their center (0 where nothing solid weighs anything: a body of
// sensors, of edges or of no shape), and 1. Nothing (0, 0, 0) where WeightOf has nothing. Unity's
// Rigidbody2D.inertia read where it isn't set is this inertia made as heavy as the body, or 1 where it's 0
@(purr = "{0}.ShapesWeightOf({1})", simulation)
shapes_weight_of :: proc(physics: Physics, body: Body) -> [3]f32 {sim.only_in_a_match()}

// The same in the world, where the body's component has it now (Unity's
// Rigidbody2D.worldCenterOfMass)
@(purr = "{0}.CenterOf({1})", simulation)
center_of :: proc(physics: Physics, body: Body) -> [2]f32 {sim.only_in_a_match()}

// Whose a body is: its entity's, or for a copy of another shard's body, the
// entity it copies; none for one that's neither
@(purr = "{0}.OwnerOf({1})", simulation)
owner_of :: proc(physics: Physics, body: i64) -> sim.Entity {sim.only_in_a_match()}

// The body an entity's touches are of, its own or the one it's a part of, as the step found it: what the
// step before left, with what the tick's code wrote, pushed and sent in it (starts.inc). A collider that never moves is still.
@(purr = "Box2D.SpeedAtTouch({0}, {1})", simulation)
speed_at_touch :: proc(world: sim.World, entity: sim.Entity) -> At_Touch {sim.only_in_a_match()}

// The shapes an entity has, on a copy
@(purr = "Box2D.CopyShapes({0}, {1}, {2})", simulation)
copy_shapes :: proc(world: sim.World, entity: sim.Entity, body: i64) {sim.only_in_a_match()}

// Whose a body is: its entity's, or for a copy of another shard's body (in a
// sharded world), the entity it copies
@(purr = "Box2D.BodyOwner({0}, {1})", simulation)
body_owner :: proc(physics: Physics, body: i64) -> sim.Entity {sim.only_in_a_match()}

// Every look that's owed of the kinds before `kind`, a kind at a time, and of `kind` the ones whose entities come
// before `before` (every one for no entity)
@(purr = "Box2D.AttachOwedBefore({0}, {1}, {2}, {3})", simulation)
attach_owed_before :: proc(kind: i32, before: sim.Entity, world: sim.World, physics: ^Physics) {sim.only_in_a_match()}

@(purr = "Box2D.AttachOwedCapsule({0}, {1}, {2})", simulation)
attach_owed_capsule :: proc(entity: sim.Entity, world: sim.World, physics: ^Physics) {sim.only_in_a_match()}

@(purr = "Box2D.AttachOwedPolygon({0}, {1}, {2})", simulation)
attach_owed_polygon :: proc(entity: sim.Entity, world: sim.World, physics: ^Physics) {sim.only_in_a_match()}

@(purr = "Box2D.AttachOwedSegment({0}, {1}, {2})", simulation)
attach_owed_segment :: proc(entity: sim.Entity, world: sim.World, physics: ^Physics) {sim.only_in_a_match()}

@(purr = "Box2D.AttachOwedChain({0}, {1}, {2})", simulation)
attach_owed_chain :: proc(entity: sim.Entity, world: sim.World, physics: ^Physics) {sim.only_in_a_match()}

// Which of a body's shapes one is, as an entity: the part it's the shape of,
// or the body's own entity. A shape that's gone is no entity's.
@(purr = "Box2D.PartOf({0}, {1}, {2})", simulation)
part_of :: proc(parts: map[i64]sim.Entity, shape: i64, body: sim.Entity) -> sim.Entity {sim.only_in_a_match()}

// Whether two bodies push each other: both dynamic. A sharded world keeps the two
// on one shard while they touch, so each has its weight against the other; a
// copy of a static or kinematic body pushes as the body itself does
@(purr = "Box2D.Pushing({0}, {1}, {2})", simulation)
pushing :: proc(world: sim.World, a: sim.Entity, b: sim.Entity) -> bool {sim.only_in_a_match()}

@(purr = "{0}.Candidates({1})", simulation)
candidates :: proc(query: Query, bounds: Scene_Bounds) -> [dynamic]i32 {sim.only_in_a_match()}

@(purr = "Box2D.AddSceneHit({0}, {1}, {2})", simulation)
add_scene_hit :: proc(found: ^[dynamic]Scene_Hit, collider: Collider, met: Met) {sim.only_in_a_match()}

@(purr = "Box2D.FinishSceneHits({0}, out {r0})", simulation)
finish_scene_hits :: proc(found: ^[dynamic]Scene_Hit) -> (hits: [dynamic]Ray_Hit, ok: bool) {sim.only_in_a_match()}

@(purr = "Box2D.BuildScene({0}, out {r0})", simulation)
build_scene :: proc(colliders: []Collider) -> (nodes: [dynamic]Scene_Node) {sim.only_in_a_match()}

@(purr = "Box2D.SortCandidates({0})", simulation)
sort_candidates :: proc(candidates: ^[dynamic]i32) {sim.only_in_a_match()}

@(purr = "Box2D.SortScene({0})", simulation)
sort_scene :: proc(scene: ^[dynamic]Collider) {sim.only_in_a_match()}

@(purr = "Box2D.FixtureOwner({0}, {1})", simulation)
fixture_owner :: proc(world: sim.World, entity: sim.Entity) -> sim.Entity {sim.only_in_a_match()}

@(purr = "Box2D.HasFixture({0}, {1})", simulation)
has_fixture :: proc(world: sim.World, key: Fixture_Key) -> bool {sim.only_in_a_match()}

@(purr = "Box2D.ForgetFixture({0}, {1}, {2})", simulation)
forget_fixture :: proc(fixture: Fixture, entity: sim.Entity, physics: ^Physics) {sim.only_in_a_match()}

@(purr = "Box2D.PolygonShape({0})", simulation)
polygon_shape :: proc(shape: Polygon) -> Hull {sim.only_in_a_match()}

@(purr = "{0}.Matches({1})", simulation)
matches :: proc(query_filter: Query_Filter, collider: Collider) -> bool {sim.only_in_a_match()}

// Whether `pairs` has the pair of `a` and `b`, either way round
@(purr = "Box2D.HasIgnoredPair({0}, {1}, {2})", simulation)
has_ignored_pair :: proc(pairs: []Ignored_Pair, a: sim.Entity, b: sim.Entity) -> bool {sim.only_in_a_match()}

// The pairs `ignored` holds never meet in this tick's step: each of one entity's own shapes (its Box, its Circle and
// the rest, not its parts', each of which is an entity of its own) and each of the other's, a sensor's too, so neither
// touches nor overlaps the other, while every other pair of theirs meets as it would. Called once a tick by a system
// of the game's at PhysicsStages.Step 19, after every shape is on its body and before the step, which a game that
// never ignores a pair hasn't (the Unity glue declares the system and the lists only for a game whose code does), with
// `applied`, the pairs the last step had; both are the game's, and so the match's, which a rollback and a joining
// client have as every machine does. A pair new since then ends its shapes' touches before the step, each said as
// ended, as a pair's shape that's made anew is ready for it; one no longer ignored meets from this step, where its
// shapes overlap. A pair whose entity is gone (it has no Body and no Part) goes; one whose entity has no shape now (its
// collider is off, or its entity is) stays, for when it has one.
@(purr = "Box2D.IgnorePairs({0}, {1}, {2}, {3})", simulation)
ignore_pairs :: proc(
	physics: ^Physics,
	world: sim.World,
	ignored: ^[dynamic]Ignored_Pair,
	applied: ^[dynamic]Ignored_Pair,
) {
	sim.only_in_a_match()
}

// Unity's Layer Collision Matrix as the game's code has it (Physics2D.IgnoreLayerCollision, SetLayerCollisionMask):
// `rows[i]` has bit j where layer i meets layer j, as Physics2D.GetLayerCollisionMask(i) has it. A pair of shapes whose
// filters are `layered`, either of them, each on one layer's category bit, meets in this tick's step only where each
// layer's row has the other's bit, besides the masks (which such a game bakes as every layer, so the matrix alone says). Called once
// a tick by a system of the game's at PhysicsStages.Step 19, after every shape is on its body and before the step,
// which a game whose code never changes the matrix hasn't (the Unity glue declares the system and the lists only for a
// game whose code does), with `applied`, the rows the last step had; both are the game's, and so the match's, which a
// rollback and a joining client have. Where a row changed since then, each layered shape on that row's layer is asked
// of again before the step: a touch now refused ends, said as ended, and one now let be is found by this step. A row
// past the list's end meets every layer.
@(purr = "Box2D.UseLayerMatrix({0}, {1}, {2})", simulation)
use_layer_matrix :: proc(physics: ^Physics, rows: []i32, applied: ^[dynamic]i32) {sim.only_in_a_match()}

// An entity's scale in the world: its own where nothing is above it, and else that of its matrix there with its turn
// taken out (Unity's lossyScale). No axis is nearer 0 than a thousandth, where a shape is as good as gone and still has a
// size to be made larger again from
@(purr = "Box2D.ScaleOf({0}, {1}, {2})", simulation)
scale_of :: proc(world: sim.World, of: sim.Entity, transform: sim.Transform) -> [3]f32 {sim.only_in_a_match()}

@(purr = "Box2D.ScalableAxis({0})", simulation)
scalable_axis :: proc(scale: f32) -> f32 {sim.only_in_a_match()}

@(purr = "Box2D.Scalable({0})", simulation)
scalable :: proc(scale: [3]f32) -> [3]f32 {sim.only_in_a_match()}

// How much longer a length is that was made at a scale of `was` and is at `now`: as it was where it had none, which no
// size can be made again from
@(purr = "Box2D.Rescaled({0}, {1})", simulation)
rescaled :: proc(now: f32, was: f32) -> f32 {sim.only_in_a_match()}

// A point on the body made at the scale `was`, at `now`: with its sign, so that a mirrored object's is mirrored
@(purr = "Box2D.RescaledPlace({0}, {1}, {2})", simulation)
rescaled_place :: proc(at: [2]f32, now: [3]f32, was: [3]f32) -> [2]f32 {sim.only_in_a_match()}

@(purr = "Box2D.SizeBox({0}, {1}, {2})", simulation)
size_box :: proc(box: ^Box, now: [3]f32, was: [3]f32) {sim.only_in_a_match()}

// By the larger axis
@(purr = "Box2D.SizeCircle({0}, {1}, {2})", simulation)
size_circle :: proc(circle: ^Circle, now: [3]f32, was: [3]f32) {sim.only_in_a_match()}

// How far a capsule reaches from its middle, the round end `b` is in and all
@(purr = "Box2D.TipOf({0})", simulation)
tip_of :: proc(capsule: Capsule) -> [2]f32 {sim.only_in_a_match()}

// Where that end's middle is from the capsule's: at it, where the capsule is wider than it's long
@(purr = "Box2D.EndOf({0}, {1})", simulation)
end_of :: proc(tip: [2]f32, radius: f32) -> [2]f32 {sim.only_in_a_match()}

// Its radius by the axis across it, and its length, from one round end to the other, by the one along it
@(purr = "Box2D.SizeCapsule({0}, {1}, {2}, {3})", simulation)
size_capsule :: proc(capsule: ^Capsule, tip: ^[2]f32, now: [3]f32, was: [3]f32) {sim.only_in_a_match()}

// What rounds its corners stays (Unity's Edge Radius): that's no scale's
@(purr = "Box2D.SizePolygon({0}, {1}, {2})", simulation)
size_polygon :: proc(polygon: ^Polygon, now: [3]f32, was: [3]f32) {sim.only_in_a_match()}

@(purr = "Box2D.SizeSegment({0}, {1}, {2})", simulation)
size_segment :: proc(segment: ^Segment, now: [3]f32, was: [3]f32) {sim.only_in_a_match()}

@(purr = "Box2D.FollowScaleTo({0}, {1}, {2})", simulation)
follow_scale_to :: proc(world: ^sim.World, entity: sim.Entity, follows: ^Follows_Scale) {sim.only_in_a_match()}

// But for what turning under another costs a float
@(purr = "Box2D.SameScale({0}, {1})", simulation)
same_scale :: proc(now: [3]f32, was: [3]f32) -> bool {sim.only_in_a_match()}
