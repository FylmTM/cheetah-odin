// Made by `cheetah bind animator` from the package's own Purr sources: changes here are lost.
package animator

import "cheetah:sim"

// Which package a match with this in it is built with
PURR_PACKAGE :: "animator"

// Where the package's systems are in a tick. A game's system that sets a
// parameter for this tick's step says [Before(AnimatorStages.Step)]; one that
// reads what it played, [After(AnimatorStages.Step)]. A [Tick] system, which a
// front end writes of a developer's method, needs neither: Animated says both,
// so one that changes it is before the step and one that only reads it after.
@(purr = "Animator.AnimatorStages")
Animator_Stages :: enum i32 {
	Step,
}

@(purr = "Animator.ParameterKind")
Parameter_Kind :: enum i32 {
	Float,
	Int,
	Bool,
	Trigger,
}

@(purr = "Animator.Parameter")
Parameter :: struct {
	kind:  Parameter_Kind,
	value: f32, // its default: a bool's and a trigger's are 0 or 1
	hash:  i32, // Unity's Animator.StringToHash of its name
}

@(purr = "Animator.ConditionMode")
Condition_Mode :: enum i32 {
	If,
	IfNot,
	Greater,
	Less,
	Equals,
	NotEqual,
	GreaterOrEqual,
	LessOrEqual,
}

// What a condition compares: a parameter, or how far the state a transition is from has played. A loop's seconds and
// parts are its own round's. Ending is Left, and 0 in the step a loop starts over
@(purr = "Animator.Measure")
Measure :: enum i32 {
	Parameter,
	Seconds,
	Part,
	Left,
	PartLeft,
	Ending,
	InState,
}

@(purr = "Animator.Condition")
Condition :: struct {
	mode:      Condition_Mode,
	parameter: i32,
	threshold: f32,
	of:        Measure,
	against:   i32, // a parameter it's compared with, in the threshold's place
}

// What a Condition begins with. A literal without it is zero where it says nothing.
@(initial)
CONDITION :: Condition {
	against = -1,
}

@(purr = "Animator.Interruption")
Interruption :: enum i32 {
	None,
	Source,
	Destination,
	SourceThenDestination,
	DestinationThenSource,
}

// A transition from a state, from Any State, from a state machine's Entry, or
// from a sub-state machine's node to where its parent goes on
@(purr = "Animator.Transition")
Transition :: struct {
	destination:            i32, // a state
	destination_machine:    i32, // or a state machine, entered through its Entry
	exit:                   bool, // or the Exit of the machine it's from
	first_condition:        i32,
	conditions:             i32,
	has_exit_time:          bool,
	exit_time:              f32,
	fixed_duration:         bool,
	duration:               f32, // seconds, or the source state's length times it
	offset:                 f32, // normalized, into the destination
	interruption:           Interruption,
	ordered_interruption:   bool,
	can_transition_to_self: bool,
	hash:                   i32, // its name's hash, 0 for none
	// how its blend goes, a curve of the controller's: -1 is evenly
	ease:                   i32,
	takes:                  Takes, // how long it is where its destination shows already
	// it's done when its first condition's time is, however late it was taken
	early:                  bool,
	stops:                  bool, // it stays as far as it was once it's interrupted
}

// What a Transition begins with. A literal without it is zero where it says nothing.
@(initial)
TRANSITION :: Transition {
	destination            = -1,
	destination_machine    = -1,
	fixed_duration         = true,
	ordered_interruption   = true,
	can_transition_to_self = true,
	ease                   = -1,
}

// How long a transition is by what's left of its destination to show: that part of its time, all of it, or what Unreal
// makes of that part for its Hermite Cubic blends
@(purr = "Animator.Takes")
Takes :: enum i32 {
	Part,
	Whole,
	Cubic,
}

// How many weights each of the controller's curves has, from 0 at its start to 1 at its end
EASE_POINTS: i32 : 33

@(purr = "Animator.Machine")
Machine :: struct {
	parent:        i32,
	default_state: i32,
	first_entry:   i32, // its Entry's transitions
	entries:       i32,
	first_out:     i32, // the transitions from its node in its parent, for its Exit
	outs:          i32,
	starts_over:   bool, // entered from its start even where it shows still
	waits:         bool, // the states in it that wait do where it's left too
}

// What a Machine begins with. A literal without it is zero where it says nothing.
@(initial)
MACHINE :: Machine {
	parent        = -1,
	default_state = -1,
}

@(purr = "Animator.State")
State :: struct {
	machine:                i32,
	motion:                 i32,
	speed:                  f32,
	speed_parameter:        i32,
	cycle_offset:           f32,
	cycle_offset_parameter: i32,
	mirror:                 bool,
	mirror_parameter:       i32,
	time_parameter:         i32, // Motion Time: the normalized time is this parameter...
	// ...times this, which is one over its length for a parameter in seconds
	time_scale:             f32,
	first_transition:       i32,
	transitions:            i32,
	hash:                   i32, // Animator.StringToHash of its name
	path_hash:              i32, // ...of its full path, "Base Layer.Jab"
	tag_hash:               i32,
	// a motion that is how far already, put on the state's pose as a layer AdditiveOnParent puts its own,
	added:                  i32,
	// ...or one AdditiveOnMesh. A state with this and no motion puts it on the pose under the layer
	added_on_mesh:          bool,
	// a sync group: its states are as far through theirs as one of them is, the one Leads says
	group:                  i32,
	leads:                  Leads,
	joins_late:             bool, // out of its group until it's wholly entered
	// where the controller goes on: entered from its start even where it shows still
	starts_over:            bool,
	waits:                  bool, // ...and one that's left for good is entered where it was
}

// What a State begins with. A literal without it is zero where it says nothing.
@(initial)
STATE :: State {
	motion                 = -1,
	speed                  = 1,
	speed_parameter        = -1,
	cycle_offset_parameter = -1,
	mirror_parameter       = -1,
	time_parameter         = -1,
	time_scale             = 1,
	added                  = -1,
	group                  = -1,
}

// Which state of a sync group the others follow, its events alone fired: the one shown most, before it one that Always
// leads, after it one that Never does. One Alone leads too, and where another does, goes on by itself
@(purr = "Animator.Leads")
Leads :: enum i32 {
	ByWeight,
	Always,
	Never,
	Alone,
}

// What a layer does to the pose under it. Additive puts on how far its clips are from their first frame, each bone on
// its own side, as Unity's. The clips of a layer AdditiveOnParent or AdditiveOnMesh are how far already, as Unreal's
// additive sequences: a turn on the bone's parent's side, or on the object's, where a bone it leaves be keeps how it's
// turned in the object. OverrideOnMesh blends to how its bones are turned in the object, not on their parents
@(purr = "Animator.LayerBlending")
Layer_Blending :: enum i32 {
	Override,
	Additive,
	AdditiveOnParent,
	AdditiveOnMesh,
	OverrideOnMesh,
}

@(purr = "Animator.Layer")
Layer :: struct {
	weight:              f32,
	blending:            Layer_Blending,
	machine:             i32, // its root state machine
	first_any:           i32, // its Any State's transitions
	anys:                i32,
	first_mask:          i32, // bones.count bools in masks from here; -1 is every bone
	// bones.count parts of its weight in shares from here, from 0 to 1; -1 is all of it
	first_share:         i32,
	synced:              i32, // a synced layer plays this layer's states...
	// ...and with this, their lengths are its motions' by its weight
	synced_timing:       bool,
	// a synced layer's motion for each of the controller's states, in syncedMotions
	first_synced_motion: i32,
	hash:                i32,
	weight_parameter:    i32, // its weight is this parameter's value
	// a synced layer that plays its source's own motions, whose events the source fires
	quiet:               bool,
	steps:               i32, // how many transitions it takes in a step at most
	jumps:               bool, // ...with no blend in its first
	// it's at its start when it shows again, and else where it was
	starts_over:         bool,
	ticks:               bool, // it goes on where it shows nowhere too
	// the first of the layers under it that wait while it shows whole
	hides:               i32,
}

// What a Layer begins with. A literal without it is zero where it says nothing.
@(initial)
LAYER :: Layer {
	weight           = 1,
	first_mask       = -1,
	first_share      = -1,
	synced           = -1,
	weight_parameter = -1,
	steps            = 3,
	hides            = -1,
}

@(purr = "Animator.MotionKind")
Motion_Kind :: enum i32 {
	Clip,
	Blend1D,
	SimpleDirectional2D,
	FreeformDirectional2D,
	FreeformCartesian2D,
	Direct,
	Triangles2D,
}

@(purr = "Animator.MotionNode")
Motion_Node :: struct {
	kind:        Motion_Kind,
	clip:        Clip,
	parameter_x: i32,
	parameter_y: i32,
	first_child: i32, // a 1D tree's children in their thresholds' order
	children:    i32,
	normalized:  bool, // a Direct tree's weights made to add up to 1
	// a Triangles2D tree's, and a 1D one's whose parameter has ends
	plane:       i32,
	// a clip's in step with others by its marks, in marks from here: one round, and the first again
	first_mark:  i32,
	marks:       i32, // how many a round has
	// a tree that goes at the pace of its clip shown most of those with marks, not at their average length's
	led:         bool,
}

// What a Motion_Node begins with. A literal without it is zero where it says nothing.
@(initial)
MOTION_NODE :: Motion_Node {
	parameter_x = -1,
	parameter_y = -1,
	plane       = -1,
	first_mark  = -1,
}

// Where a clip is (its normalized time) as what it's in step with is somewhere: both evenly between two marks
@(purr = "Animator.Mark")
Mark :: struct {
	time: f32,
	own:  f32,
}

// Where a tree's parameters go: held between their ends, or around from one to the other. A Triangles2D tree blends the
// three children of the triangle they're in, or of the nearest where they're in none
@(purr = "Animator.Plane")
Plane :: struct {
	low:            [2]f32,
	high:           [2]f32,
	wrap_x:         bool,
	wrap_y:         bool,
	first_triangle: i32, // three children each, by their places in the tree
	triangles:      i32,
}

// What a Plane begins with. A literal without it is zero where it says nothing.
@(initial)
PLANE :: Plane {
	high = {1, 1},
}

@(purr = "Animator.Child")
Child :: struct {
	motion:           i32,
	position:         [2]f32, // a 1D tree's threshold is x
	time_scale:       f32,
	cycle_offset:     f32,
	direct_parameter: i32,
	mirror:           bool,
}

// What a Child begins with. A literal without it is zero where it says nothing.
@(initial)
CHILD :: Child {
	time_scale       = 1,
	direct_parameter = -1,
}

@(purr = "Animator.Bone")
Bone :: struct {
	parent:     i32,
	position:   [3]f32,
	rotation:   quaternion128,
	scale:      [3]f32,
	// the bone on the other side, itself in the middle; -1 where a mirror leaves it be
	mirror:     i32,
	mirror_fix: quaternion128, // the other side's rest, reflected, to its own
}

// What a Bone begins with. A literal without it is zero where it says nothing.
@(initial)
BONE :: Bone {
	parent     = -1,
	rotation   = 1,
	scale      = {1, 1, 1},
	mirror     = -1,
	mirror_fix = 1,
}

@(purr = "Animator.Controller", data)
Controller :: struct {
	parameters:      []Parameter,
	parameter_names: []string,
	layers:          []Layer,
	layer_names:     []string,
	machines:        []Machine,
	states:          []State,
	state_names:     []string,
	state_paths:     []string,
	state_tags:      []string,
	transitions:     []Transition,
	conditions:      []Condition,
	motions:         []Motion_Node,
	children:        []Child,
	planes:          []Plane,
	triangles:       []i32,
	eases:           []f32, // EASE_POINTS a curve
	marks:           []Mark,
	// Whether states play as Unreal's: a transition that's interrupted goes on under the one that did it, a state that
	// shows still is gone back to where it is, transitions are taken before a step's time is, and a layer that doesn't
	// show waits. Else as Unity's: what was interrupted is held where it was, and every layer goes on
	goes_on:         bool,
	groups:          i32, // ...and how many sync groups its states are in
	synced_motions:  []i32, // -1 where a synced layer has no motion for a state
	bones:           []Bone, // parents before children
	bone_names:      []string,
	masks:           []bool,
	shares:          []f32,
	// a bone for each of Unity's HumanBodyBones, -1 where the avatar has none
	human:           []i32,
	// each bone's name's hash, for a host whose code names bones by it (BoneOfHash)
	bone_hashes:     []i32,
	// whether Show tells the clips it shows (Animated.shownClips), for a host that plays what's in them
	tells_clips:     bool,
	// whether a layer over every bone is in the place of those under it, by its weight: it moves the object
	stacked:         bool,
	// where the object faces: a knee bends that way, an elbow the other, and a head looks
	forward:         [3]f32,
}

// What a Controller begins with. A literal without it is zero where it says nothing.
@(initial)
CONTROLLER :: Controller {
	forward = {0, 0, 1},
}

@(purr = "Animator.ClipEvent")
Clip_Event :: struct {
	time:            f32,
	// which of the game's events it is: the hash of its Function
	kind:            i32,
	float_parameter: f32,
	int_parameter:   i32,
}

// A clip as the editor sampled it on the model: `frames` samples, `rate` a
// second, of every bone it moves, and of its root motion.
@(purr = "Animator.Clip", data)
Clip :: struct {
	length:          f32,
	loop:            bool,
	rate:            f32,
	frames:          i32, // samples of each track: the last is at length
	tracks:          i32,
	track_of:        []i32, // a controller bone's track, -1 for a bone it doesn't move
	samples:         []u8, // PURRCLIP: animator_bridge.c says what's in it
	rooted:          bool, // whether it has root motion
	events:          []Clip_Event, // in their times' order
	event_functions: []string, // an event's Function each
	event_strings:   []string, // and its String
	hash:            i32, // Animator.StringToHash of its name
}

// What a Clip begins with. A literal without it is zero where it says nothing.
@(initial)
CLIP :: Clip {
	rate = 60,
}

@(purr = "Animator.LayerPlay")
Layer_Play :: struct {
	state:          i32,
	time:           f32, // normalized, into the state
	last:           f32, // and before this tick's step
	time_error:     f32, // rounding from the last advance
	next:           i32, // where a transition goes
	next_time:      f32,
	next_last:      f32,
	next_error:     f32,
	transition:     i32, // -1 for a CrossFade's
	elapsed_error:  f32,
	elapsed:        f32, // seconds into the transition
	duration:       f32,
	// A transition that was interrupted: what it showed, held where it was
	held:           bool,
	fresh:          bool, // entered in this step: an event at its very start fires
	next_fresh:     bool,
	from_any:       bool,
	held_from:      i32,
	held_from_time: f32,
	held_to:        i32,
	held_to_time:   f32,
	held_weight:    f32,
	// seconds in the state, counted where the controller goes on
	since:          f32,
	hidden:         bool, // a layer that waits
}

// What a Layer_Play begins with. A literal without it is zero where it says nothing.
@(initial)
LAYER_PLAY :: Layer_Play {
	state      = -1,
	next       = -1,
	transition = -1,
	held_from  = -1,
	held_to    = -1,
}

// A state under a layer's own two, the longest there first, and its transition to the one over it (Controller.goesOn).
// One that was left and waits has its layer as -1 - layer
@(purr = "Animator.Under")
Under :: struct {
	layer:         i32,
	state:         i32,
	time:          f32,
	last:          f32,
	time_error:    f32,
	transition:    i32,
	elapsed:       f32,
	elapsed_error: f32,
	duration:      f32,
}

// An event of a clip, passed in this tick's step
@(purr = "Animator.Fired")
Fired :: struct {
	clip:            Clip,
	index:           i32,
	kind:            i32,
	layer:           i32,
	weight:          f32,
	float_parameter: f32,
	int_parameter:   i32,
}

// A state entered or left in this tick's step
@(purr = "Animator.StateChange")
State_Change :: struct {
	layer:   i32,
	state:   i32,
	entered: bool,
}

@(purr = "Animator.BonePose")
Bone_Pose :: struct {
	position: [3]f32,
	rotation: quaternion128,
	scale:    [3]f32,
}

// What a Bone_Pose begins with. A literal without it is zero where it says nothing.
@(initial)
BONE_POSE :: Bone_Pose {
	rotation = 1,
	scale    = {1, 1, 1},
}

@(purr = "Animator.StateInfo")
State_Info :: struct {
	state:            i32,
	full_path_hash:   i32,
	short_name_hash:  i32,
	tag_hash:         i32,
	normalized_time:  f32,
	length:           f32,
	speed:            f32,
	speed_multiplier: f32,
	loop:             bool,
}

// What a State_Info begins with. A literal without it is zero where it says nothing.
@(initial)
STATE_INFO :: State_Info {
	state            = -1,
	speed_multiplier = 1,
}

@(purr = "Animator.TransitionInfo")
Transition_Info :: struct {
	transition:      i32,
	name_hash:       i32,
	normalized_time: f32,
	duration:        f32,
	any_state:       bool,
}

// What a Transition_Info begins with. A literal without it is zero where it says nothing.
@(initial)
TRANSITION_INFO :: Transition_Info {
	transition = -1,
}

// A clip this machine shows: its seconds go on over a loop's rounds
@(purr = "Animator.ShownClip")
Shown_Clip :: struct {
	hash:   i32,
	layer:  i32,
	weight: f32,
	time:   f32,
}

@(purr = "Animator.Animated", component)
Animated :: struct {
	controller:        Controller,
	speed:             f32,
	apply_root_motion: bool,
	values:            [dynamic]f32, // a parameter each
	weights:           [dynamic]f32, // a layer each
	layers:            [dynamic]Layer_Play,
	under:             [dynamic]Under,
	fired:             [dynamic]Fired, // this tick's
	changes:           [dynamic]State_Change, // this tick's
	// how far root motion moved this tick, in the object's space
	root_position:     [3]f32,
	root_rotation:     quaternion128,
	// the match's goals: LocalPose, ModelPose and Poses are the pose with them solved
	ik:                IK,
}

// What a Animated begins with. A literal without it is zero where it says nothing.
@(initial)
ANIMATED :: Animated {
	speed         = 1,
	root_rotation = 1,
	ik            = IK_START,
}

// A humanoid's limb, by its end: Unity's AvatarIKGoal, in its order, under a name of its own (C# with both namespaces
// in hand names either alone)
@(purr = "Animator.HumanLimb")
Human_Limb :: enum i32 {
	LeftFoot,
	RightFoot,
	LeftHand,
	RightHand,
}

// The middle of a humanoid's limb: Unity's AvatarIKHint, in its order
@(purr = "Animator.HumanHint")
Human_Hint :: enum i32 {
	LeftKnee,
	RightKnee,
	LeftElbow,
	RightElbow,
}

// A limb's goal: its end bone reaching for a position and turned to a rotation, each by its weight, its middle bent
// toward a hint by the hint's weight. Positions and rotations are in the animated object's space, as ModelPose's.
@(purr = "Animator.IKGoal")
IK_Goal :: struct {
	// the end: a humanoid's foot or hand bends its leg or arm, as its avatar has them; another bone
	bone:     i32,
	position: [3]f32, // bends its parent and its parent's parent

	position_weight: f32,
	rotation:        quaternion128,
	rotation_weight: f32,
	hint:            [3]f32, // where the knee or elbow points
	hint_weight:     f32,
}

// What a IK_Goal begins with. A literal without it is zero where it says nothing.
@(initial)
IK_GOAL :: IK_Goal {
	bone     = -1,
	rotation = 1,
}

// What the head looks at, as Unity's SetLookAtPosition and SetLookAtWeight
@(purr = "Animator.LookAt")
Look_At :: struct {
	position:     [3]f32,
	weight:       f32,
	body_weight:  f32,
	head_weight:  f32,
	eyes_weight:  f32,
	clamp_weight: f32,
	// the bone that looks: -1 is a humanoid's Head, with its spine, chest and eyes
	head:         i32,
}

// What a Look_At begins with. A literal without it is zero where it says nothing.
@(initial)
LOOK_AT :: Look_At {
	head_weight  = 1,
	clamp_weight = 0.5,
	head         = -1,
}

@(purr = "Animator.IK")
IK :: struct {
	goals: [dynamic]IK_Goal, // solved in their order, after the look
	look:  Look_At,
	tick:  i32, // the tick they were set in: the match's goals are a tick's
}

// What a IK begins with. A literal without it is zero where it says nothing.
@(initial)
IK_START :: IK {
	look = LOOK_AT,
	tick = -1,
}

// The bones a goal bends
@(purr = "Animator.Limb")
Limb :: struct {
	upper: i32,
	lower: i32,
	end:   i32,
	// where a straight limb's middle goes with no hint: a knee forward, an elbow back
	bend:  [3]f32,
}

// What a Limb begins with. A literal without it is zero where it says nothing.
@(initial)
LIMB :: Limb {
	upper = -1,
	lower = -1,
	end   = -1,
}

// A state of the controller as a host looks it up: its hashes and its layer
@(purr = "Animator.ShownState")
Shown_State :: struct {
	hash:      i32,
	path_hash: i32,
	layer:     i32,
}

// One clip of what a layer plays, with its weight and times
@(purr = "Animator.Leaf")
Leaf :: struct {
	clip:   Clip,
	weight: f32,
	time:   f32, // seconds into the clip
	last:   f32,
	fresh:  bool,
	mirror: bool,
}

// What a layer plays: its states' clips, those they put on their pose, and how much of the layer each kind is
@(purr = "Animator.Playing")
Playing :: struct {
	leaves:        [dynamic]Leaf,
	added:         [dynamic]Leaf,
	added_on_mesh: [dynamic]Leaf,
	shows:         f32,
	adds:          f32,
	adds_on_mesh:  f32,
}

// A state's normalized time before a step and after it, and its seconds
@(purr = "Animator.Passed")
Passed :: struct {
	last:  f32,
	now:   f32,
	since: f32,
}

// A bool set until a transition takes it (SetTrigger), as a trigger is
TRIGGERED: f32 : 2

// A source removed before the event pass. Synced layers need the same interval with their own motions.
@(purr = "Animator.ExitInterval")
Exit_Interval :: struct {
	layer:    i32,
	state:    i32,
	last:     f32,
	boundary: f32,
	fresh:    bool,
}

// The least weight Unreal plays anything at
LEAST: f32 : 0.00001

// The states a layer plays, as a sync group has them: its own at 0, and at 1 the one a transition goes to
@(purr = "Animator.InGroup")
In_Group :: struct {
	state:  i32,
	weight: f32, // whose highest leads
}

@(purr = "Animator.ParameterIndex({0}, {1})", simulation)
parameter_index :: proc(c: Controller, name: string) -> i32 {sim.only_in_a_match()}

@(purr = "Animator.ParameterOfHash({0}, {1})", simulation)
parameter_of_hash :: proc(c: Controller, hash: i32) -> i32 {sim.only_in_a_match()}

@(purr = "Animator.LayerIndex({0}, {1})", simulation)
layer_index :: proc(c: Controller, name: string) -> i32 {sim.only_in_a_match()}

@(purr = "Animator.BoneIndex({0}, {1})", simulation)
bone_index :: proc(c: Controller, name: string) -> i32 {sim.only_in_a_match()}

@(purr = "Animator.BoneOfHash({0}, {1})", simulation)
bone_of_hash :: proc(c: Controller, hash: i32) -> i32 {sim.only_in_a_match()}

// A bone by Unity's HumanBodyBones, -1 where the avatar has none
@(purr = "Animator.HumanBone({0}, {1})", simulation)
human_bone :: proc(c: Controller, human_body_bone: i32) -> i32 {sim.only_in_a_match()}

@(purr = "Animator.LayerOfMachine({0}, {1})", simulation)
layer_of_machine :: proc(c: Controller, machine: i32) -> i32 {sim.only_in_a_match()}

// A state by its name or its full path, in a layer (-1: any)
@(purr = "Animator.StateIndex({0}, {1}, {2})", simulation)
state_index :: proc(c: Controller, name: string, layer: i32) -> i32 {sim.only_in_a_match()}

// A state by Animator.StringToHash of its name or its full path, in a layer (-1: any)
@(purr = "Animator.StateOfHash({0}, {1}, {2})", simulation)
state_of_hash :: proc(c: Controller, hash: i32, layer: i32) -> i32 {sim.only_in_a_match()}

@(purr = "Animator.Start({0})", simulation)
start :: proc(a: ^Animated) {sim.only_in_a_match()}

@(purr = "Animator.ClipLength({0})", simulation)
clip_length :: proc(clip: Clip) -> f32 {sim.only_in_a_match()}

// A motion's length: a tree's is its children's, each by its weight
@(purr = "Animator.MotionLength({0}, {1}, {2}, {3})", simulation)
motion_length :: proc(c: Controller, values: []f32, motion: i32, depth: i32) -> f32 {sim.only_in_a_match()}

@(purr = "Animator.SignedAngle({0}, {1})", simulation)
signed_angle :: proc(from: [2]f32, to: [2]f32) -> f32 {sim.only_in_a_match()}

@(purr = "Animator.Along({0}, {1}, {2}, {3})", simulation)
along :: proc(value: f32, low: f32, high: f32, wraps: bool) -> f32 {sim.only_in_a_match()}

// The nearest point of a triangle to `p`, as each of its corners' part of it
@(purr = "Animator.NearestParts({0}, {1}, {2}, {3})", simulation)
nearest_parts :: proc(p: [2]f32, a: [2]f32, b: [2]f32, c: [2]f32) -> [3]f32 {sim.only_in_a_match()}

// A Triangles2D tree's weights, measured with each parameter's ends 0 and 1
@(purr = "Animator.PlaneWeights({0}, {1}, {2}, {3}, {4})", simulation)
plane_weights :: proc(c: Controller, m: Motion_Node, x: f32, y: f32, w: ^[dynamic]f32) {sim.only_in_a_match()}

// A tree's children's weights
@(purr = "Animator.ChildWeights({0}, {1}, {2}, {3})", simulation)
child_weights :: proc(c: Controller, values: []f32, m: Motion_Node, w: ^[dynamic]f32) {sim.only_in_a_match()}

// Where a clip with marks is as what it's in step with is somewhere, and `back` the other way round
@(purr = "Animator.Marked({0}, {1}, {2}, {3})", simulation)
marked :: proc(c: Controller, m: Motion_Node, at: f32, back: bool) -> f32 {sim.only_in_a_match()}

// The clip with marks whose pace a motion goes at, a child of its tree or itself, with its rate there: -1 where it goes
// by its length
@(purr = "Animator.Paced({0}, {1}, {2}, {3})", simulation)
paced :: proc(c: Controller, values: []f32, motion: i32, rate: ^f32) -> i32 {sim.only_in_a_match()}

// Every clip a motion plays, at a weight, with a normalized time a tree's children share
@(purr = "Animator.Leaves({0}, {1}, {2}, {3}, {4}, {5}, {6}, {7}, {8}, {9})", simulation)
leaves :: proc(
	c: Controller,
	values: []f32,
	motion: i32,
	weight: f32,
	normalized: f32,
	last_normalized: f32,
	fresh: bool,
	mirror: bool,
	depth: i32,
	leaves: ^[dynamic]Leaf,
) {
	sim.only_in_a_match()
}

@(purr = "Animator.StateSpeed({0}, {1}, {2})", simulation)
state_speed :: proc(c: Controller, values: []f32, state: i32) -> f32 {sim.only_in_a_match()}

@(purr = "Animator.StateMirror({0}, {1}, {2})", simulation)
state_mirror :: proc(c: Controller, values: []f32, state: i32) -> bool {sim.only_in_a_match()}

@(purr = "Animator.SyncedMotion({0}, {1}, {2})", simulation)
synced_motion :: proc(c: Controller, l: Layer, state: i32) -> i32 {sim.only_in_a_match()}

// A layer's motion for a state: a synced layer has its own for each of its source's states
@(purr = "Animator.MotionOf({0}, {1}, {2})", simulation)
motion_of :: proc(c: Controller, layer: i32, state: i32) -> i32 {sim.only_in_a_match()}

// The motion whose length is the state's
@(purr = "Animator.Timed({0})", simulation)
timed :: proc(s: State) -> i32 {sim.only_in_a_match()}

// A state's length in a layer: a synced layer that affects timing has its motion's in, by its weight
@(purr = "Animator.StateLength({0}, {1}, {2}, {3})", simulation)
state_length :: proc(c: Controller, a: Animated, layer: i32, state: i32) -> f32 {sim.only_in_a_match()}

@(purr = "Animator.Entered({0}, {1}, {2}, {3})", simulation)
entered :: proc(c: Controller, a: Animated, state: i32, normalized_offset: f32) -> Layer_Play {sim.only_in_a_match()}

// How far a state has played. No state is at its start
@(purr = "Animator.Played({0}, {1}, {2}, {3}, {4})", simulation)
played :: proc(c: Controller, values: []f32, what: Measure, state: i32, by: Passed) -> f32 {sim.only_in_a_match()}

@(purr = "Animator.ConditionHolds({0}, {1}, {2})", simulation)
condition_holds :: proc(condition: Condition, v: f32, threshold: f32) -> bool {sim.only_in_a_match()}

// Whether a transition from a state, -1 for none, may be taken
@(purr = "Animator.ConditionsHold({0}, {1}, {2}, {3}, {4})", simulation)
conditions_hold :: proc(c: Controller, values: []f32, t: Transition, state: i32, by: Passed) -> bool {
	sim.only_in_a_match()
}

// The loop immediately before the first eligible exit, including an exit right at entry.
@(purr = "Animator.BeforeExit({0}, {1}, {2})", simulation)
before_exit :: proc(last: f32, exit_time: f32, fresh: bool) -> f32 {sim.only_in_a_match()}

// Whether a normalized time passed the exit time in this step: each loop's, for one under 1
@(purr = "Animator.PassedExit({0}, {1}, {2}, {3})", simulation)
passed_exit :: proc(exit_time: f32, last: f32, now: f32, fresh: bool) -> bool {sim.only_in_a_match()}

// The first of a list of transitions that holds, or -1
@(purr = "Animator.Choose({0}, {1}, {2}, {3}, {4}, {5}, {6}, {7})", simulation)
choose :: proc(
	c: Controller,
	values: []f32,
	first: i32,
	count: i32,
	state: i32,
	by: Passed,
	fresh: bool,
	any: bool,
) -> i32 {
	sim.only_in_a_match()
}

@(purr = "Animator.ConsumeTriggers({0}, {1}, {2})", simulation)
consume_triggers :: proc(c: Controller, values: ^[dynamic]f32, t: Transition) {sim.only_in_a_match()}

// Into a state machine through its Entry: its first transition that holds, else its default state
@(purr = "Animator.Enter({0}, {1}, {2}, {3})", simulation)
enter :: proc(c: Controller, values: ^[dynamic]f32, machine: i32, depth: i32) -> i32 {sim.only_in_a_match()}

// Out of a state machine through its Exit: its node's transitions in its parent, else on up; the root's Exit is
// its Entry again
@(purr = "Animator.Exit({0}, {1}, {2}, {3})", simulation)
exit :: proc(c: Controller, values: ^[dynamic]f32, machine: i32, depth: i32) -> i32 {sim.only_in_a_match()}

// The state a transition goes to, from the machine it's in
@(purr = "Animator.Target({0}, {1}, {2}, {3}, {4})", simulation)
target :: proc(c: Controller, values: ^[dynamic]f32, t: Transition, machine: i32, depth: i32) -> i32 {
	sim.only_in_a_match()
}

@(purr = "Animator.Change({0}, {1}, {2}, {3})", simulation)
change :: proc(a: ^Animated, layer: i32, state: i32, entered: bool) {sim.only_in_a_match()}

@(purr = "Animator.Begin({0}, {1}, {2}, {3}, {4}, {5}, {6}, {7})", simulation)
begin :: proc(
	c: Controller,
	a: ^Animated,
	layer: i32,
	l: ^Layer_Play,
	index: i32,
	from_any: bool,
	scale: f32,
	exits: ^[dynamic]Exit_Interval,
) {
	sim.only_in_a_match()
}

@(purr = "Animator.Finish({0}, {1}, {2})", simulation)
finish :: proc(a: ^Animated, layer: i32, l: ^Layer_Play) {sim.only_in_a_match()}

// How much of its destination a transition shows, that far into it
@(purr = "Animator.Eased({0}, {1}, {2})", simulation)
eased :: proc(c: Controller, transition: i32, part: f32) -> f32 {sim.only_in_a_match()}

// A transition interrupted: what it showed is held, and the new one goes from there. `bySource` says whether the
// interrupting transition came from the source state (so it stays current, and the cancelled destination is left) or
// from the destination (which becomes current, and the source is left).
@(purr = "Animator.Interrupt({0}, {1}, {2}, {3}, {4}, {5}, {6}, {7})", simulation)
interrupt :: proc(
	c: Controller,
	a: ^Animated,
	layer: i32,
	l: ^Layer_Play,
	index: i32,
	by_source: bool,
	scale: f32,
	exits: ^[dynamic]Exit_Interval,
) {
	sim.only_in_a_match()
}

@(purr = "Animator.Passes({0})", simulation)
passes :: proc(l: Layer_Play) -> Passed {sim.only_in_a_match()}

@(purr = "Animator.ChooseInterruption({0}, {1}, {2}, {3}, {4})", simulation)
choose_interruption :: proc(c: Controller, values: []f32, l: Layer_Play, active: Transition, by_source: ^bool) -> i32 {
	sim.only_in_a_match()
}

// Compensated addition: carry the rounding error into the next moving tick.
// A zero step must leave both the time and its remainder alone.
@(purr = "Animator.AdvanceClock({0}, {1}, {2})", simulation)
advance_clock :: proc(time: f32, step: f32, error: ^f32) -> f32 {sim.only_in_a_match()}

// How far a state goes in a step: its speed over its length, or its Motion Time parameter
@(purr = "Animator.Advanced({0}, {1}, {2}, {3}, {4}, {5}, {6})", simulation)
advanced :: proc(c: Controller, a: Animated, layer: i32, state: i32, time: f32, scale: f32, error: ^f32) -> f32 {
	sim.only_in_a_match()
}

@(purr = "Animator.StepLayer({0}, {1}, {2}, {3}, {4})", simulation)
step_layer :: proc(c: Controller, a: ^Animated, index: i32, dt: f32, exits: ^[dynamic]Exit_Interval) {
	sim.only_in_a_match()
}

part_of :: proc {
	part_of_1,
	part_of_2,
}

// How much of what's over it an interrupted transition shows
@(purr = "Animator.PartOf({0}, {1})", simulation)
part_of_1 :: proc(c: Controller, u: Under) -> f32 {sim.only_in_a_match()}
@(purr = "Animator.PartOf({0}, {1})", simulation)
part_of_2 :: proc(c: Controller, l: Layer_Play) -> f32 {sim.only_in_a_match()}

// Whether a state is this one, or with -1 in this machine or one inside it
@(purr = "Animator.IsIn({0}, {1}, {2}, {3})", simulation)
is_in :: proc(c: Controller, state: i32, which: i32, machine: i32) -> bool {sim.only_in_a_match()}

// How much of a layer a state is, or a machine's states, wherever it's there
@(purr = "Animator.ShowsOf({0}, {1}, {2}, {3}, {4}, {5})", simulation)
shows_of :: proc(c: Controller, a: Animated, source: i32, l: Layer_Play, which: i32, machine: i32) -> f32 {
	sim.only_in_a_match()
}

// Whether a state that's under is there again over it, where it's told of
@(purr = "Animator.IsOver({0}, {1}, {2})", simulation)
is_over :: proc(a: Animated, at: i32, l: Layer_Play) -> bool {sim.only_in_a_match()}

@(purr = "Animator.AnyUnder({0}, {1})", simulation)
any_under :: proc(a: Animated, source: i32) -> bool {sim.only_in_a_match()}

// The state of a machine that shows still, the last entered: -1 for none
@(purr = "Animator.StillIn({0}, {1}, {2}, {3}, {4})", simulation)
still_in :: proc(c: Controller, a: Animated, layer: i32, l: Layer_Play, machine: i32) -> i32 {sim.only_in_a_match()}

// A state's time is one, wherever in its layer it is
@(purr = "Animator.PutAll({0}, {1}, {2}, {3}, {4})", simulation)
put_all :: proc(a: ^Animated, layer: i32, l: ^Layer_Play, state: i32, at: Layer_Play) {sim.only_in_a_match()}

// Where a state plays from: where it is, for one that shows, where it was, for one that waits, or its start
@(purr = "Animator.Resumed({0}, {1}, {2}, {3}, {4}, {5}, {6})", simulation)
resumed :: proc(
	c: Controller,
	a: ^Animated,
	layer: i32,
	l: Layer_Play,
	state: i32,
	shows: f32,
	offset: f32,
) -> Layer_Play {
	sim.only_in_a_match()
}

// Off to a state from the one a layer is in or on its way to, whose own transition goes on under this one
@(purr = "Animator.GoTo({0}, {1}, {2}, {3}, {4}, {5}, {6}, {7})", simulation)
go_to :: proc(
	c: Controller,
	a: ^Animated,
	layer: i32,
	l: ^Layer_Play,
	state: i32,
	duration: f32,
	transition: i32,
	from: Layer_Play,
) {
	sim.only_in_a_match()
}

// Takes the first transition that holds, of the state a layer is in or on its way to. False for none
@(purr = "Animator.Take({0}, {1}, {2}, {3}, {4})", simulation)
take :: proc(c: Controller, a: ^Animated, index: i32, l: ^Layer_Play, jumps: bool) -> bool {sim.only_in_a_match()}

// What's done is over with the transitions under it, and a state that waits is kept as it's left
@(purr = "Animator.Arrive({0}, {1}, {2}, {3})", simulation)
arrive :: proc(c: Controller, a: ^Animated, layer: i32, l: ^Layer_Play) {sim.only_in_a_match()}

// Whether a layer is played in this step: it shows, or goes on where it doesn't, and nothing over it hides it
@(purr = "Animator.Plays({0}, {1}, {2})", simulation)
plays :: proc(c: Controller, a: Animated, index: i32) -> bool {sim.only_in_a_match()}

// Whether a layer waits in this step: it isn't played, and nothing shows its states again
@(purr = "Animator.Waits({0}, {1}, {2})", simulation)
waits :: proc(c: Controller, a: Animated, index: i32) -> bool {sim.only_in_a_match()}

// Whether a layer hides others by its states, so that theirs wait for its step
@(purr = "Animator.HidesByStates({0})", simulation)
hides_by_states :: proc(layer: Layer) -> bool {sim.only_in_a_match()}

// A step of a layer: its transitions, then its states' time
@(purr = "Animator.GoOnFrom({0}, {1}, {2}, {3}, {4})", simulation)
go_on_from :: proc(c: Controller, a: ^Animated, index: i32, l: ^Layer_Play, scale: f32) {sim.only_in_a_match()}

@(purr = "Animator.StepGoingOn({0}, {1}, {2}, {3})", simulation)
step_going_on :: proc(c: Controller, a: ^Animated, scale: f32, led: ^[dynamic]bool) {sim.only_in_a_match()}

// What a layer plays with states under its own two, each once
@(purr = "Animator.LeavesOver({0}, {1}, {2}, {3}, {4}, {5})", simulation)
leaves_over :: proc(c: Controller, a: Animated, index: i32, source: i32, l: Layer_Play, p: ^Playing) {
	sim.only_in_a_match()
}

@(purr = "Animator.OfGroup({0}, {1}, {2}, {3})", simulation)
of_group :: proc(c: Controller, a: Animated, at: i32, group: i32) -> In_Group {sim.only_in_a_match()}

// Each sync group's states as far through theirs as its leader is. `led` says which don't lead, two a layer, then those
// under them
@(purr = "Animator.Synchronize({0}, {1}, {2})", simulation)
synchronize :: proc(c: Controller, a: ^Animated, led: ^[dynamic]bool) {sim.only_in_a_match()}

// What a state plays, at a weight and normalized times. What it puts on its pose goes on as long as the state has
@(purr = "Animator.StateLeaves({0}, {1}, {2}, {3}, {4}, {5}, {6}, {7}, {8})", simulation)
state_leaves :: proc(
	c: Controller,
	a: Animated,
	layer: i32,
	state: i32,
	weight: f32,
	time: f32,
	last: f32,
	fresh: bool,
	p: ^Playing,
) {
	sim.only_in_a_match()
}

// ...and the motion it puts on that pose
@(purr = "Animator.AddedLeaves({0}, {1}, {2}, {3}, {4}, {5}, {6}, {7})", simulation)
added_leaves :: proc(
	c: Controller,
	a: Animated,
	s: State,
	weight: f32,
	time: f32,
	last: f32,
	fresh: bool,
	p: ^Playing,
) {
	sim.only_in_a_match()
}

@(purr = "Animator.Silence({0})", simulation)
silence :: proc(p: ^Playing) {sim.only_in_a_match()}

// What a layer plays: its clips, each with its weight. A state with no motion leaves the pose under the layer be, and a
// blend from one or to one fades the layer (Playing.shows)
@(purr = "Animator.LayerLeaves({0}, {1}, {2}, {3})", simulation)
layer_leaves :: proc(c: Controller, a: Animated, index: i32, p: ^Playing) {sim.only_in_a_match()}

// How much a layer is in the place of those under it, on every bone
@(purr = "Animator.Covers({0}, {1}, {2})", simulation)
covers :: proc(c: Controller, a: Animated, index: i32) -> f32 {sim.only_in_a_match()}

// How much a layer's states show, on the bones it's on
@(purr = "Animator.Shows({0}, {1}, {2})", simulation)
shows :: proc(c: Controller, a: Animated, index: i32) -> f32 {sim.only_in_a_match()}

// How much of a layer those over it leave
@(purr = "Animator.Uncovered({0}, {1}, {2})", simulation)
uncovered :: proc(c: Controller, a: Animated, index: i32) -> f32 {sim.only_in_a_match()}

// Whether a clip's time went past an event's in this step, looping as the clip does
@(purr = "Animator.PassedEvent({0}, {1}, {2}, {3}, {4})", simulation)
passed_event :: proc(clip: Clip, event_time: f32, last: f32, now: f32, fresh: bool) -> bool {sim.only_in_a_match()}

fire :: proc {
	fire_1,
	fire_2,
}

@(purr = "Animator.Fire({0}, {1}, {2}, {3})", simulation)
fire_1 :: proc(a: ^Animated, layer: i32, leaves: []Leaf, part: f32) {sim.only_in_a_match()}
@(purr = "Animator.Fire({0}, {1}, {2}, {3})", simulation)
fire_2 :: proc(a: ^Animated, layer: i32, p: Playing, part: f32) {sim.only_in_a_match()}

// What a layer's states fire where some may follow others of their sync group, which fire nothing
@(purr = "Animator.FireLeading({0}, {1}, {2}, {3})", simulation)
fire_leading :: proc(a: ^Animated, index: i32, led: []bool, part: f32) {sim.only_in_a_match()}

// A layer's weight, from its parameter
@(purr = "Animator.Weigh({0}, {1}, {2})", simulation)
weigh :: proc(a: ^Animated, layer: i32, parameter: i32) {sim.only_in_a_match()}

@(purr = "Animator.Step({0}, {1})", simulation)
step :: proc(a: ^Animated, dt: f32) {sim.only_in_a_match()}

@(purr = "Animator.RestPose({0})", simulation)
rest_pose :: proc(bone: Bone) -> Bone_Pose {sim.only_in_a_match()}

// A clip's local pose of a bone from 0 to its length, the length its last sample's even for a loop
@(purr = "Animator.SampleTrack({0}, {1}, {2}, {3})", simulation)
sample_track :: proc(clip: Clip, rest: Bone, bone: i32, time: f32) -> Bone_Pose {sim.only_in_a_match()}

// ...at any time, a loop's wrapped
@(purr = "Animator.SampleClip({0}, {1}, {2}, {3})", simulation)
sample_clip :: proc(clip: Clip, rest: Bone, bone: i32, time: f32) -> Bone_Pose {sim.only_in_a_match()}

reflected :: proc {
	reflected_1,
	reflected_2,
}

@(purr = "Animator.Reflected({0})", simulation)
reflected_1 :: proc(v: [3]f32) -> [3]f32 {sim.only_in_a_match()}
@(purr = "Animator.Reflected({0})", simulation)
reflected_2 :: proc(q: quaternion128) -> quaternion128 {sim.only_in_a_match()}

// A bone's local pose in a mirrored clip: the other side's, reflected, set on its own rest
@(purr = "Animator.SampleMirrored({0}, {1}, {2}, {3})", simulation)
sample_mirrored :: proc(c: Controller, clip: Clip, bone: i32, time: f32) -> Bone_Pose {sim.only_in_a_match()}

@(purr = "Animator.SampleLeaf({0}, {1}, {2}, {3})", simulation)
sample_leaf :: proc(c: Controller, leaf: Leaf, bone: i32, time: f32) -> Bone_Pose {sim.only_in_a_match()}

@(purr = "Animator.Adds({0})", simulation)
adds :: proc(blending: Layer_Blending) -> bool {sim.only_in_a_match()}

// ...of a clip that is how far already, which leaves a bone it doesn't move where it is
@(purr = "Animator.SampleDifference({0}, {1}, {2})", simulation)
sample_difference :: proc(c: Controller, leaf: Leaf, bone: i32) -> Bone_Pose {sim.only_in_a_match()}

// A bone's local pose in one layer, from its clips: a weighted sum, rotations on one side of the sphere. An additive
// layer's is how far each clip is from its first frame.
@(purr = "Animator.BlendLeaves({0}, {1}, {2}, {3})", simulation)
blend_leaves :: proc(c: Controller, leaves: []Leaf, bone: i32, blending: Layer_Blending) -> Bone_Pose {
	sim.only_in_a_match()
}

@(purr = "Animator.Masked({0}, {1}, {2})", simulation)
masked :: proc(c: Controller, layer: Layer, bone: i32) -> bool {sim.only_in_a_match()}

@(purr = "Animator.Share({0}, {1}, {2}, {3})", simulation)
share :: proc(c: Controller, layer: Layer, bone: i32, weight: f32) -> f32 {sim.only_in_a_match()}

@(purr = "Animator.BlendingOf({0}, {1})", simulation)
blending_of :: proc(c: Controller, layer: i32) -> Layer_Blending {sim.only_in_a_match()}

// Whether a layer that shows turns bones in the object's space: one bone's pose is then every bone's above it, and
// comes of the whole pose
@(purr = "Animator.TurnsOnMesh({0})", simulation)
turns_on_mesh :: proc(a: Animated) -> bool {sim.only_in_a_match()}

@(purr = "Animator.AddsOnMesh({0}, {1})", simulation)
adds_on_mesh :: proc(c: Controller, state: i32) -> bool {sim.only_in_a_match()}

// The first layer that isn't wholly under another
@(purr = "Animator.FirstShown({0}, {1}, {2})", simulation)
first_shown :: proc(c: Controller, a: Animated, p: ^Playing) -> i32 {sim.only_in_a_match()}

// What a layer plays on a bone's pose below it
@(purr = "Animator.PlayedOn({0}, {1}, {2}, {3}, {4}, {5})", simulation)
played_on :: proc(c: Controller, index: i32, p: Playing, bone: i32, w: f32, below: Bone_Pose) -> Bone_Pose {
	sim.only_in_a_match()
}

// A layer's pose of a bone on the pose below it, by the layer's weight
@(purr = "Animator.Layered({0}, {1}, {2}, {3})", simulation)
layered :: proc(below: Bone_Pose, p: Bone_Pose, w: f32, blending: Layer_Blending) -> Bone_Pose {sim.only_in_a_match()}

// A bone's local pose, every layer on the one below, then the match's IK
@(purr = "Animator.LocalPose({0}, {1})", simulation)
local_pose :: proc(a: Animated, bone: i32) -> Bone_Pose {sim.only_in_a_match()}

@(purr = "Animator.PoseLayer({0}, {1}, {2}, {3}, {4})", simulation)
pose_layer :: proc(c: Controller, layer: Layer, leaves: []Leaf, blending: Layer_Blending, w: f32) {
	sim.only_in_a_match()
}

// Builds every bone's local pose (and solves match IK if active) into the C workspace
@(purr = "Animator.BuildPose({0})", simulation)
build_pose :: proc(a: Animated) {sim.only_in_a_match()}

// Every bone's local pose, each as LocalPose has it, a layer's clips sampled and blended in C
@(purr = "Animator.Poses({0}, {1})", simulation)
poses :: proc(a: Animated, into: ^[dynamic]Bone_Pose) {sim.only_in_a_match()}

// A bone in the animated object's space: its parents' poses on it
@(purr = "Animator.ModelPose({0}, {1})", simulation)
model_pose :: proc(a: Animated, bone: i32) -> Bone_Pose {sim.only_in_a_match()}

// ...from every bone's local pose, as ModelPose puts them together
@(purr = "Animator.ModelPoseOf({0}, {1}, {2})", simulation)
model_pose_of :: proc(c: Controller, local: []Bone_Pose, bone: i32) -> Bone_Pose {sim.only_in_a_match()}

// A humanoid's limb's end, as HumanLimb (Unity's AvatarIKGoal) names it; -1 where the avatar has none
@(purr = "Animator.IKBone({0}, {1})", simulation)
ik_bone :: proc(c: Controller, goal: Human_Limb) -> i32 {sim.only_in_a_match()}

// The limb's end whose middle HumanHint (Unity's AvatarIKHint) names: a hint is its limb's goal's
@(purr = "Animator.IKHintBone({0}, {1})", simulation)
ik_hint_bone :: proc(c: Controller, hint: Human_Hint) -> i32 {sim.only_in_a_match()}

// Every goal and the look let go of
@(purr = "Animator.ClearIK({0})", simulation)
clear_ik :: proc(ik: ^IK) {sim.only_in_a_match()}

// The goals of a tick: the first set in it lets go of the last tick's
@(purr = "Animator.GoalsOfTick({0}, {1})", simulation)
goals_of_tick :: proc(ik: ^IK, tick: i32) {sim.only_in_a_match()}

// The goal of a limb's end, made where there's none
@(purr = "Animator.GoalOf({0}, {1})", simulation)
goal_of :: proc(ik: ^IK, bone: i32) -> i32 {sim.only_in_a_match()}

@(purr = "Animator.PutIKPosition({0}, {1}, {2})", simulation)
put_ik_position :: proc(ik: ^IK, bone: i32, position: [3]f32) {sim.only_in_a_match()}

@(purr = "Animator.PutIKPositionWeight({0}, {1}, {2})", simulation)
put_ik_position_weight :: proc(ik: ^IK, bone: i32, weight: f32) {sim.only_in_a_match()}

@(purr = "Animator.PutIKRotation({0}, {1}, {2})", simulation)
put_ik_rotation :: proc(ik: ^IK, bone: i32, rotation: quaternion128) {sim.only_in_a_match()}

@(purr = "Animator.PutIKRotationWeight({0}, {1}, {2})", simulation)
put_ik_rotation_weight :: proc(ik: ^IK, bone: i32, weight: f32) {sim.only_in_a_match()}

@(purr = "Animator.PutIKHintPosition({0}, {1}, {2})", simulation)
put_ik_hint_position :: proc(ik: ^IK, bone: i32, hint: [3]f32) {sim.only_in_a_match()}

@(purr = "Animator.PutIKHintPositionWeight({0}, {1}, {2})", simulation)
put_ik_hint_position_weight :: proc(ik: ^IK, bone: i32, weight: f32) {sim.only_in_a_match()}

@(purr = "Animator.PutLookAtWeight({0}, {1}, {2}, {3}, {4}, {5})", simulation)
put_look_at_weight :: proc(
	ik: ^IK,
	weight: f32,
	body_weight: f32,
	head_weight: f32,
	eyes_weight: f32,
	clamp_weight: f32,
) {
	sim.only_in_a_match()
}

// The match's goals, Unity's Animator's setters one for one, in a tick: `bone` is a limb's end (IKBone or IKHintBone
// for a humanoid's HumanLimb or HumanHint; BoneIndex of its path for another rig's), positions and rotations in
// the object's space. SetLookAtWeight's shorter forms leave Unity's defaults: body 0, head 1, eyes 0, clamp 0.5.
// SetLookAtHead names the bone that looks on a rig that isn't a humanoid (Unity's looks with a humanoid's head only).
@(purr = "Animator.SetIKPosition({0}, {1}, {2}, {3})", simulation)
set_ik_position :: proc(a: ^Animated, time: sim.Time, bone: i32, position: [3]f32) {sim.only_in_a_match()}

@(purr = "Animator.SetIKPositionWeight({0}, {1}, {2}, {3})", simulation)
set_ik_position_weight :: proc(a: ^Animated, time: sim.Time, bone: i32, weight: f32) {sim.only_in_a_match()}

@(purr = "Animator.SetIKRotation({0}, {1}, {2}, {3})", simulation)
set_ik_rotation :: proc(a: ^Animated, time: sim.Time, bone: i32, rotation: quaternion128) {sim.only_in_a_match()}

@(purr = "Animator.SetIKRotationWeight({0}, {1}, {2}, {3})", simulation)
set_ik_rotation_weight :: proc(a: ^Animated, time: sim.Time, bone: i32, weight: f32) {sim.only_in_a_match()}

@(purr = "Animator.SetIKHintPosition({0}, {1}, {2}, {3})", simulation)
set_ik_hint_position :: proc(a: ^Animated, time: sim.Time, bone: i32, hint: [3]f32) {sim.only_in_a_match()}

@(purr = "Animator.SetIKHintPositionWeight({0}, {1}, {2}, {3})", simulation)
set_ik_hint_position_weight :: proc(a: ^Animated, time: sim.Time, bone: i32, weight: f32) {sim.only_in_a_match()}

@(purr = "Animator.SetLookAtPosition({0}, {1}, {2})", simulation)
set_look_at_position :: proc(a: ^Animated, time: sim.Time, position: [3]f32) {sim.only_in_a_match()}

set_look_at_weight :: proc {
	set_look_at_weight_1,
	set_look_at_weight_2,
	set_look_at_weight_3,
	set_look_at_weight_4,
	set_look_at_weight_5,
}

@(purr = "Animator.SetLookAtWeight({0}, {1}, {2})", simulation)
set_look_at_weight_1 :: proc(a: ^Animated, time: sim.Time, weight: f32) {sim.only_in_a_match()}
@(purr = "Animator.SetLookAtWeight({0}, {1}, {2}, {3})", simulation)
set_look_at_weight_2 :: proc(a: ^Animated, time: sim.Time, weight: f32, body_weight: f32) {sim.only_in_a_match()}
@(purr = "Animator.SetLookAtWeight({0}, {1}, {2}, {3}, {4})", simulation)
set_look_at_weight_3 :: proc(a: ^Animated, time: sim.Time, weight: f32, body_weight: f32, head_weight: f32) {
	sim.only_in_a_match()
}

@(purr = "Animator.SetLookAtWeight({0}, {1}, {2}, {3}, {4}, {5})", simulation)
set_look_at_weight_4 :: proc(
	a: ^Animated,
	time: sim.Time,
	weight: f32,
	body_weight: f32,
	head_weight: f32,
	eyes_weight: f32,
) {
	sim.only_in_a_match()
}

@(purr = "Animator.SetLookAtWeight({0}, {1}, {2}, {3}, {4}, {5}, {6})", simulation)
set_look_at_weight_5 :: proc(
	a: ^Animated,
	time: sim.Time,
	weight: f32,
	body_weight: f32,
	head_weight: f32,
	eyes_weight: f32,
	clamp_weight: f32,
) {
	sim.only_in_a_match()
}

@(purr = "Animator.SetLookAtHead({0}, {1}, {2})", simulation)
set_look_at_head :: proc(a: ^Animated, time: sim.Time, bone: i32) {sim.only_in_a_match()}

@(purr = "Animator.GoalActive({0})", simulation)
goal_active :: proc(g: IK_Goal) -> bool {sim.only_in_a_match()}

@(purr = "Animator.IKActive({0})", simulation)
ik_active :: proc(ik: IK) -> bool {sim.only_in_a_match()}

@(purr = "Animator.ValidBone({0}, {1})", simulation)
valid_bone :: proc(c: Controller, bone: i32) -> bool {sim.only_in_a_match()}

// Whether a bone is above another, its parent or further up
@(purr = "Animator.Above({0}, {1}, {2})", simulation)
above :: proc(c: Controller, above: i32, bone: i32) -> bool {sim.only_in_a_match()}

// The limb a goal bends: a humanoid's leg or arm by its avatar, else the end's parent and its parent's; none where
// they aren't one above the other
@(purr = "Animator.LimbOf({0}, {1})", simulation)
limb_of :: proc(c: Controller, end: i32) -> Limb {sim.only_in_a_match()}

// Whether the IK may turn a bone
@(purr = "Animator.MovedByIK({0}, {1}, {2})", simulation)
moved_by_ik :: proc(c: Controller, ik: IK, bone: i32) -> bool {sim.only_in_a_match()}

@(purr = "Animator.Composed({0}, {1})", simulation)
composed :: proc(parent: Bone_Pose, local: Bone_Pose) -> Bone_Pose {sim.only_in_a_match()}

// A bone's parent's rotation in the object's space, the identity for a root
@(purr = "Animator.ParentRotation({0}, {1}, {2})", simulation)
parent_rotation :: proc(parents: []i32, model: []Bone_Pose, bone: i32) -> quaternion128 {sim.only_in_a_match()}

// A bone's local rotation for a rotation in the object's space under a parent's rotation
@(purr = "Animator.SetLocalRotation({0}, {1}, {2}, {3})", simulation)
set_local_rotation :: proc(local: ^[dynamic]Bone_Pose, bone: i32, parent: quaternion128, rotation: quaternion128) {
	sim.only_in_a_match()
}

// The poses in the object's space of a bone whose local pose changed and of everything under it. Bones are parents
// first, so what's under a bone is after it, and before `ends` of it (exactly what's there, where they're in the
// order of a walk down the tree, as the editor exports them)
@(purr = "Animator.Recompose({0}, {1}, {2}, {3}, {4}, {5})", simulation)
recompose :: proc(
	parents: []i32,
	local: []Bone_Pose,
	model: ^[dynamic]Bone_Pose,
	moved: ^[dynamic]bool,
	ends: []i32,
	bone: i32,
) {
	sim.only_in_a_match()
}

// A bone turned to a rotation in the object's space: its local pose, and the poses of everything under it
@(purr = "Animator.Turn({0}, {1}, {2}, {3}, {4}, {5}, {6})", simulation)
turn :: proc(
	parents: []i32,
	local: ^[dynamic]Bone_Pose,
	model: ^[dynamic]Bone_Pose,
	moved: ^[dynamic]bool,
	ends: []i32,
	bone: i32,
	rotation: quaternion128,
) {
	sim.only_in_a_match()
}

// Part of a rotation, about its own axis
@(purr = "Animator.Part({0}, {1})", simulation)
part :: proc(q: quaternion128, part: f32) -> quaternion128 {sim.only_in_a_match()}

// A rotation turned no further than an angle
@(purr = "Animator.Clamped({0}, {1})", simulation)
clamped :: proc(q: quaternion128, limit: f32) -> quaternion128 {sim.only_in_a_match()}

// A limb solved: its end to the goal's position, then turned to its rotation. For the position, the middle is bent
// so the end is as far from the top as the target is (within the limb's reach), then the limb is swung so its end is
// on the way to the target and turned about that way so its middle points to the hint. All of it is worked out from
// the poses before, and the limb's poses put together once.
@(purr = "Animator.SolveGoal({0}, {1}, {2}, {3}, {4}, {5}, {6})", simulation)
solve_goal :: proc(
	c: Controller,
	parents: []i32,
	g: IK_Goal,
	local: ^[dynamic]Bone_Pose,
	model: ^[dynamic]Bone_Pose,
	moved: ^[dynamic]bool,
	ends: []i32,
) {
	sim.only_in_a_match()
}

// A bone's rotation at its rest, in the object's space
@(purr = "Animator.RestRotation({0}, {1})", simulation)
rest_rotation :: proc(c: Controller, bone: i32) -> quaternion128 {sim.only_in_a_match()}

// Where a bone faces: the object's forward at its rest, turned as the bone is turned from its rest
@(purr = "Animator.Facing({0}, {1}, {2})", simulation)
facing :: proc(c: Controller, model: []Bone_Pose, bone: i32) -> [3]f32 {sim.only_in_a_match()}

// A humanoid's body bone that turns with a look (0 the spine, 1 the chest, 2 the upper chest), -1 where it has none
// or it isn't above the head
@(purr = "Animator.LookBody({0}, {1}, {2})", simulation)
look_body :: proc(c: Controller, i: i32, head: i32) -> i32 {sim.only_in_a_match()}

// The head to what it looks at: the way to it from the head, no further from where the head faces than the clamp
// lets it (1 - clampWeight of half a turn); the spine, chest and upper chest share the body's weight of the turn,
// the head takes its weight of what's left, and each eye its weight of the way from it to the position
@(purr = "Animator.Look({0}, {1}, {2}, {3}, {4}, {5}, {6})", simulation)
look :: proc(
	c: Controller,
	parents: []i32,
	look: Look_At,
	local: ^[dynamic]Bone_Pose,
	model: ^[dynamic]Bone_Pose,
	moved: ^[dynamic]bool,
	ends: []i32,
) {
	sim.only_in_a_match()
}

// The goals solved on a pose: every bone's local pose, in and out
@(purr = "Animator.SolveIK({0}, {1}, {2})", simulation)
solve_ik :: proc(c: Controller, ik: IK, local: ^[dynamic]Bone_Pose) {sim.only_in_a_match()}

@(purr = "Animator.RootSample({0}, {1})", simulation)
root_sample :: proc(clip: Clip, frame: f32) -> Bone_Pose {sim.only_in_a_match()}

// Sample relative to the start of the first loop in this step.
@(purr = "Animator.RootAt({0}, {1}, {2}, {3}, {4})", simulation)
root_at :: proc(clip: Clip, time: f32, length: f32, loop: f32, origin: f32) -> Bone_Pose {sim.only_in_a_match()}

// How far root motion moved from one time to another, in the space it was in at the first
@(purr = "Animator.RootDelta({0}, {1}, {2}, {3})", simulation)
root_delta :: proc(clip: Clip, from: f32, to: f32, mirror: bool) -> Bone_Pose {sim.only_in_a_match()}

// A layer's root motion this step: its clips', each by its weight. `over` is how much the layer weighs over those under
// it, 0 for the first
@(purr = "Animator.RootMotion({0}, {1}, {2})", simulation)
root_motion :: proc(a: ^Animated, leaves: []Leaf, over: f32) {sim.only_in_a_match()}

@(purr = "Animator.MotionLoops({0}, {1})", simulation)
motion_loops :: proc(c: Controller, motion: i32) -> bool {sim.only_in_a_match()}

@(purr = "Animator.SourceLayer({0}, {1})", simulation)
source_layer :: proc(c: Controller, layer: i32) -> i32 {sim.only_in_a_match()}

// As Unity's GetCurrentAnimatorStateInfo, or GetNextAnimatorStateInfo with `next`
@(purr = "Animator.Info({0}, {1}, {2})", simulation)
info :: proc(a: Animated, layer: i32, next: bool) -> State_Info {sim.only_in_a_match()}

@(purr = "Animator.InfoIsName({0}, {1}, {2})", simulation)
info_is_name :: proc(c: Controller, info: State_Info, name: string) -> bool {sim.only_in_a_match()}

@(purr = "Animator.InfoIsTag({0}, {1}, {2})", simulation)
info_is_tag :: proc(c: Controller, info: State_Info, tag: string) -> bool {sim.only_in_a_match()}

// As Unity's GetAnimatorTransitionInfo
@(purr = "Animator.Transitioning({0}, {1})", simulation)
transitioning :: proc(a: Animated, layer: i32) -> Transition_Info {sim.only_in_a_match()}

@(purr = "Animator.InTransition({0}, {1})", simulation)
in_transition :: proc(a: Animated, layer: i32) -> bool {sim.only_in_a_match()}

set_value :: proc {
	set_value_1,
	set_value_2,
}

@(purr = "Animator.SetValue({0}, {1}, {2})", simulation)
set_value_1 :: proc(a: ^Animated, parameter: i32, value: f32) {sim.only_in_a_match()}
// As Unity's Animator.SetFloat(name, value, dampTime, deltaTime): the value goes toward `value` by deltaTime over
// dampTime and deltaTime together, a step at each call, and is `value` with no damp time. Unity's own numbers, to the
// bit (measured on 6000.3.29f1: no speed is kept between calls, so nothing more is the match's than the value).
@(purr = "Animator.SetValue({0}, {1}, {2}, {3}, {4})", simulation)
set_value_2 :: proc(a: ^Animated, parameter: i32, value: f32, damp_time: f32, delta_time: f32) {sim.only_in_a_match()}

// As Unity's Animator.SetTrigger: set until a transition takes it. A bool can be one too
@(purr = "Animator.SetTrigger({0}, {1})", simulation)
set_trigger :: proc(a: ^Animated, parameter: i32) {sim.only_in_a_match()}

@(purr = "Animator.Value({0}, {1})", simulation)
value :: proc(a: Animated, parameter: i32) -> f32 {sim.only_in_a_match()}

@(purr = "Animator.SetLayerWeight({0}, {1}, {2})", simulation)
set_layer_weight :: proc(a: ^Animated, layer: i32, weight: f32) {sim.only_in_a_match()}

@(purr = "Animator.LayerWeight({0}, {1})", simulation)
layer_weight :: proc(a: Animated, layer: i32) -> f32 {sim.only_in_a_match()}

@(purr = "Animator.PlayedLayer({0}, {1}, {2})", simulation)
played_layer :: proc(c: Controller, state: i32, layer: i32) -> i32 {sim.only_in_a_match()}

// Played to a state at once, as Unity's Animator.Play, at a normalized time; a time that isn't a number keeps the
// state's own where it's the state playing, else starts it at its start
@(purr = "Animator.Play({0}, {1}, {2}, {3})", simulation)
play :: proc(a: ^Animated, state: i32, layer: i32, normalized_time: f32) {sim.only_in_a_match()}

// Into a state over a time, as Unity's Animator.CrossFade (seconds with fixedTime, as CrossFadeInFixedTime; else
// the playing state's length times it)
@(purr = "Animator.CrossFade({0}, {1}, {2}, {3}, {4}, {5})", simulation)
cross_fade :: proc(a: ^Animated, state: i32, duration: f32, fixed_time: bool, layer: i32, normalized_offset: f32) {
	sim.only_in_a_match()
}

// Every parameter and every layer as the controller starts them
@(purr = "Animator.Rebind({0})", simulation)
rebind :: proc(a: ^Animated) {sim.only_in_a_match()}

// The place at the root motion's end
@(purr = "Animator.MoveByRoot({0}, {1})", simulation)
move_by_root :: proc(a: Animated, at: ^sim.Transform) {sim.only_in_a_match()}

// What there is no way to say in Odin yet:
//	SetViewIKPosition, which only a view can call
//	SetViewIKPositionWeight, which only a view can call
//	SetViewIKRotation, which only a view can call
//	SetViewIKRotationWeight, which only a view can call
//	SetViewIKHintPosition, which only a view can call
//	SetViewIKHintPositionWeight, which only a view can call
//	SetViewLookAtPosition, which only a view can call
//	SetViewLookAtWeight, which only a view can call
//	SetViewLookAtWeight, which only a view can call
//	SetViewLookAtWeight, which only a view can call
//	SetViewLookAtWeight, which only a view can call
//	SetViewLookAtWeight, which only a view can call
//	SetViewLookAtHead, which only a view can call
//	Show, which only a view can call
//	TellClips, which only a view can call
//	ShowIK, which only a view can call
