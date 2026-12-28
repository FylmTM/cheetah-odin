// Attributes on what can't have them, and procedures whose parameters aren't as their role wants.
package refused

import "cheetah:sim"

@(settings)
SETTINGS :: sim.Settings {
	title      = "Refused",
	prediction = sim.Prediction(7), //! there's no Prediction 7
}

@(scene)
Main :: struct {}
@(component)
Body :: struct {
	health: i32,
	at:     [2]f32,
}

@(component)
Other :: struct {
	n: i32,
}

@(singleton)
Log :: struct {
	n: int,
}

@(event)
Hit :: struct {
	damage: i32,
}

@(event, shown)
Seen :: struct {
	//! a shown event starts with `self: sim.Entity, line: i32`
	who:  sim.Entity,
	line: i32,
}

@(input)
Controls :: struct {
	move: f32,
}

@(row)
Body_Row :: struct {
	entity: sim.Entity,
	body:   Body,
}

@(component)
Points :: struct {
	to: ^Body, //! a simulation can't keep a pointer
}

@(component)
Slices :: struct {
	list: []i32, //! a simulation can't keep a slice
}

@(component)
Calls :: struct {
	f: proc(), //! a simulation can't keep a procedure
}

@(component)
Nested :: struct {
	log: Log, //! a singleton can't be a field
}

@(input)
Odd_Input :: struct {
	a: i32 `purr:"min="`, //! a number is missing in this tag
	b: i32 `purr:"clamp=10.."`, //! a number is missing in this tag
	c: i32 `purr:"absolute=false"`, //! says nothing to the match about this field
	d: bool `purr:"once="`, //! says nothing to the match about this field
	e: i32 `purr:"clamp=5..1"`, //! nothing is between 5 and 1
}

@(component)
Odd_Tag :: struct {
	a: i32 `purr:"wobbly"`, //! says nothing to the match about this field
}

@(component)
Wide :: struct {
	x: i128, //! a simulation has no type i128
}

@(component)
Raw :: struct #raw_union {
	//! can't be #raw_union
	a: i32,
	b: f32,
}

@(component)
Whole :: enum {
	//! @(component) goes on a struct
	A,
	B,
}

@(component, singleton)
Both :: struct {
	//! can't be both
	a: i32,
}

@(component, after = "x")
After :: struct {
	//! @(after) says nothing on a component
	a: i32,
}

@(sparse)
Lonely :: struct {
	//! @(sparse) says nothing by itself
	a: i32,
}

@(row)
Changes :: struct {
	body: ^Body, //! a query's rows can only be read
}

@(row)
Twice :: struct {
	a, b: Body, //! this row has a Body already
}

@(row)
Nothing :: struct {} //! a query asks for at least one component
@(row)
Placed :: struct {
	body: Body,
	_:    sim.In(Main), //! can't ask for a scene
}

@(row)
Not_One :: struct {
	x: i32, //! isn't a component
}

@(initial)
BODY :: Body {
	health = 1,
}

@(initial)
BODY_2 :: Body { 	//! Body has its initial values from BODY already
	health = 2,
}

@(initial)
NUMBER :: 5 //! initial values are of a component

@(system)
gives_back :: proc(body: Body) -> i32 {return body.health} 	//! a system gives nothing back
@(system)
wants_number :: proc(n: i32) {_ = n} 	//! can't ask for i32
@(system)
wants_hit :: proc(hit: Hit) {_ = hit} 	//! can't ask for Hit
@(system)
changes_input :: proc(controls: ^Controls, body: ^Body) { 	//! can only read this
	controls.move = 1
	body.health = 1
}

@(system)
changes_time :: proc(time: ^sim.Time) {time.dt = 1} 	//! can only read this
@(system)
twice_it :: proc(a: ^Body, b: Body) {a.health = b.health} 	//! it asks for Body already
@(system)
not_a_row :: proc(rows: []Body) { 	//! isn't a query's row
	for r in rows do _ = r
}

@(system, after = nobody_there) //! nobody_there isn't a system
lost :: proc(body: ^Body) {body.health = 1}
nobody_there :: proc() {}
@(system)
writes_by_value :: proc(body: Body) {
	body := body
	body.health = 1
}

@(on)
no_event :: proc(body: ^Body) {body.health = 1} 	//! the first parameter of an @(on) procedure is the event
@(on)
changes_event :: proc(hit: ^Hit) {hit.damage = 1} 	//! an event never changes
@(on)
no_field :: proc(change: sim.Changed(Body, i32)) {_ = change} 	//! which field's change this is for isn't said
@(on, field = "armor")
wrong_field :: proc(change: sim.Changed(Body, i32)) {_ = change} 	//! has no field armor
@(on, field = "at")
wrong_type :: proc(change: sim.Changed(Body, i32)) {_ = change} 	//! not a i32
@(command)
with_pointer :: proc(body: ^Body, list: []i32) {body.health = i32(len(list))} 	//! a command carries lists, not slices //! doesn't ask who sent it
@(command)
gives :: proc() -> i32 {return 1} 	//! a command gives nothing back
@(command)
from_anyone :: proc(log: ^Log) {log.n += 1} 	//! doesn't ask who sent it
@(sample)
sample :: proc(controls: Controls) {_ = controls} 	//! takes the input to change
@(sanitize)
sanitize :: proc(controls: ^Controls) -> Controls {return controls^} 	//! a @(sanitize) procedure gives nothing back
@(extrapolate)
extrapolate :: proc(controls: ^Controls) -> bool {return true} 	//! a @(extrapolate) procedure gives nothing back
@(system, dev = false) //! @(dev) takes no value
not_dev :: proc(body: ^Body) {body.health = 1}
@(command, unordered = true) //! @(unordered) takes no value
in_order :: proc(_: sim.Sender) {}
@(system, after)
after_what :: proc(body: ^Body) {body.health = 1} 	//! @(after) needs a value
@(task)
keeps_pointer :: proc(x: ^i32) {x^ = 1} 	//! what a task is given has to last
@(system)
loops :: proc(rows: []Body_Row, log: ^Log) {
	for row, i in rows do log.n += i + int(row.body.health) //! a query's rows have no numbers
	copies := rows[0] //! a query's rows have no order
	_ = copies
	x: i32
	sim.start(keeps_pointer, &x)
}

@(input)
Inferred :: struct {
	a: i32,
}

@(sample)
sample_inferred :: proc(controls: ^Inferred, devices := sim.Devices{}) {} 	//! a @(sample) procedure's parameters are single ones, with their types
@(input)
Several :: struct {
	a: i32,
}

@(sample)
sample_several :: proc(controls: ^Several, devices: ..sim.Devices) {} 	//! a @(sample) procedure's parameters are single ones, with their types
@(extrapolate)
guess_several :: proc(controls: ..^Several) {} 	//! a @(extrapolate) procedure's parameters are single ones, with their types
