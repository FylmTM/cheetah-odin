// What a game's simulation is written with.
//
// A simulation package is ordinary Odin. `cheetah` finds what the attributes below mark, follows everything it reaches,
// and builds it as a Cheetah match: predicted, rolled back and the same bits on every machine.
//
//	@(component)  @(singleton)  @(event)  @(input)      on a struct: what the match keeps and sends
//	@(system)     @(on)         @(command)              on a procedure: when it runs
//	@(settings)   @(initial)    @(scene)                on a constant or a struct
//
// A procedure of the simulation says in its parameters what it reads and writes: `player: Player` reads, `player:
// ^Player` writes, `foes: []Foe_Row` queries. See GUIDE.md.
//
// The declarations here with a `purr` attribute stand for something of Cheetah's: the attribute is what it's called
// there.
package sim

import "core:fmt"

// Only a match has entities, events and a clock: outside one these stop the program. `cheetah check` finds such a call
// from native code before it runs.
only_in_a_match :: proc "contextless" () -> ! {
	panic_contextless("only simulation code can call this: there is no match here")
}

// ------------------------------------------------------------------------------------------------------------ entities

// Which entity. It stays unique for the whole match, so one kept past its entity's end never means another.
@(purr = "Entity")
Entity :: struct {
	birth, lineage: u64,
}

// No entity.
NONE :: Entity{}

// An entity known to have a component. Goes wherever an Entity does.
@(purr = "Entity<{C}>")
Ref :: struct($C: typeid) {
	using entity: Entity,
}

@(purr = "PlayerID")
Player_Id :: struct {
	_: i32,
}

// Nobody: what a Player_Id is before it's given one.
NO_PLAYER :: Player_Id{}

// A player by number, counted from 0: who started the match is 0. Whose number a Player_Id has can't be asked: compare
// it.
@(purr = "PlayerID({0})")
player :: proc(number: i32) -> Player_Id {return transmute(Player_Id)(number + 1)}

// Who sent a command, as the match knows it. A parameter of this type is never part of what's sent.
@(purr = "PlayerID")
Sender :: Player_Id

// The entity a system or a handler runs for: a parameter of this type isn't a component.
@(purr = "Entity")
Self :: Entity

// Ties an entity to a player: its systems get that player's input.
@(purr = "Owner", component)
Owner :: struct {
	player: Player_Id,
}

// Spawns an entity with these components and returns which it is. Queries see it from the next tick on. A literal is as
// in all of Odin, zero where it says nothing: spawn the @(initial) constant, or a copy of it, for the initial values.
@(purr = "Spawn({0*})", simulation)
spawn :: proc(components: ..any) -> Entity {only_in_a_match()}

// Spawns a prefab with these components beside or instead of its own.
@(purr = "Spawn({P}, {1*})", simulation)
spawn_prefab :: proc($P: typeid, components: ..any) -> Entity {only_in_a_match()}

// Which prefab, of those with a C among their own components, or none, which `{}` is: a choice that a field, a list or
// a command holds. `sim.prefab(Wolf, Enemy)` is one, == compares two, and match.prefab gives the same to the native
// side.
@(purr = "Prefab<{C}>")
Prefab :: struct($C: typeid) {
	_: i32,
}

@(purr = "{P}", simulation)
prefab :: proc($P, $C: typeid) -> Prefab(C) {only_in_a_match()}

// Spawns the one that was chosen, as spawn_prefab does by its name. None gives NONE.
@(purr = "Spawn({0}, {1*})", simulation)
spawn_chosen :: proc(which: Prefab($C), components: ..any) -> Entity {only_in_a_match()}

@(purr = "{0}.Destroy()", simulation)
destroy :: proc(entity: Entity) {only_in_a_match()}

@(purr = "{0}.Add({1*})", simulation)
add :: proc(entity: Entity, components: ..any) {only_in_a_match()}

@(purr = "{0}.Remove({C})", simulation)
remove :: proc(entity: Entity, $C: typeid) {only_in_a_match()}

// The entity moved at once: views don't glide it from where it was.
@(purr = "{0}.Snap()", simulation)
snap :: proc(entity: Entity) {only_in_a_match()}

// Under another entity, or under none with NONE. `keep` keeps it where it is in the world.
@(purr = "{0}.SetParent({1}, {2})", simulation)
set_parent :: proc(entity, parent: Entity, keep := true) {only_in_a_match()}

// ---------------------------------------------------------------------------------------------------------- the world

// Any entity's components, by which entity. `sim.World` reads and `^sim.World` writes too.
@(purr = "World")
World :: struct {
	_: u8,
}

@(purr = "{0}.Exists({1})", simulation, reads)
exists :: proc(world: World, entity: Entity) -> bool {only_in_a_match()}

@(purr = "{0}.Has<{C}>({1})", simulation, reads)
has :: proc(world: World, entity: Entity, $C: typeid) -> bool {only_in_a_match()}

// Its component, or zeros when it has none.
@(purr = "{0}.Get<{C}>({1})", simulation, reads)
get :: proc(world: World, entity: Entity, $C: typeid) -> C {only_in_a_match()}

@(purr = "{0}.TryGet<{C}>({1}, out {r0})", simulation, reads)
try_get :: proc(world: World, entity: Entity, $C: typeid) -> (component: C, ok: bool) {only_in_a_match()}

// The same as the tick began, whatever changed since, for another entity than those a sim.Previous parameter gives. A
// task has none: it goes on after the tick.
@(purr = "{0}.GetPrevious<{C}>({1})", simulation, reads)
get_previous :: proc(world: World, entity: Entity, $C: typeid) -> C {only_in_a_match()}
@(purr = "{0}.HasPrevious<{C}>({1})", simulation, reads)
had :: proc(world: World, entity: Entity, $C: typeid) -> bool {only_in_a_match()}
@(purr = "{0}.TryGetPrevious<{C}>({1}, out {r0})", simulation, reads)
try_get_previous :: proc(world: World, entity: Entity, $C: typeid) -> (component: C, ok: bool) {only_in_a_match()}

@(purr = "{0}.Set<{C}>({1}, {2})", simulation)
set :: proc(world: ^World, entity: Entity, component: $C) {only_in_a_match()}

// Another entity's component, changed where it is:
//
//	if enemy, ok := sim.edit(world, id, Enemy); ok { enemy.health -= 3 }
//
// It must be the statement of an `if` as above.
@(purr = "edit", simulation)
edit :: proc(world: ^World, entity: Entity, $C: typeid) -> (component: ^C, ok: bool) {only_in_a_match()}

@(purr = "{0}.Parent({1})", simulation, reads)
parent :: proc(world: World, entity: Entity) -> Entity {only_in_a_match()}
@(purr = "{0}.ChildCount({1})", simulation, reads)
child_count :: proc(world: World, entity: Entity) -> i32 {only_in_a_match()}
@(purr = "{0}.Child({1}, {2})", simulation, reads)
child :: proc(world: World, entity: Entity, index: i32) -> Entity {only_in_a_match()}
@(purr = "{0}.FirstChild({1})", simulation, reads)
first_child :: proc(world: World, entity: Entity) -> Entity {only_in_a_match()}
@(purr = "{0}.NextSibling({1})", simulation, reads)
next_sibling :: proc(world: World, entity: Entity) -> Entity {only_in_a_match()}
@(purr = "{0}.LocalToWorld({1})", simulation, reads)
local_to_world :: proc(world: World, entity: Entity) -> matrix[4, 4]f32 {only_in_a_match()}
@(purr = "{0}.ParentToWorld({1})", simulation, reads)
parent_to_world :: proc(world: World, entity: Entity) -> matrix[4, 4]f32 {only_in_a_match()}

// Where an entity is, in 3D, under its parent if it has one. A 2D game can keep a position of its own instead.
@(purr = "Transform", component)
Transform :: struct {
	position: [3]f32 `purr:"localPosition"`,
	rotation: quaternion128 `purr:"localRotation"`,
	scale:    [3]f32 `purr:"localScale"`,
}

// At its parent's place, unturned and of its own size: copy it and set what differs.
@(initial)
TRANSFORM :: Transform {
	rotation = 1,
	scale    = {1, 1, 1},
}

// -------------------------------------------------------------------------------------- parameters and rows of queries

// In a row or a parameter list: only entities that have it, too.
@(purr = "with")
With :: struct($C: typeid) {}
// Only entities without it.
@(purr = "without")
Without :: struct($C: typeid) {}
// Only what a loaded scene of this type has, or what none has. The scene a match starts with isn't a loaded one.
@(purr = "scene")
In :: struct($Scene: typeid) {}
@(purr = "no scene")
Not_In :: struct($Scene: typeid) {}
// In a command: only entities the sender owns.
@(purr = "ownership")
Owned :: struct {}
// The component as it was when the tick began, whatever changed it since: a system that asks for it waits for no
// writer.
@(purr = "previous")
Previous :: struct($C: typeid) {
	using value: C,
}

// The rows, for a loop whose body can run on several threads at once: `for row in sim.parallel(rows)`. Cheetah refuses
// a body whose result could depend on the order.
@(purr = "parallel", simulation = false)
parallel :: proc(rows: []$T) -> []T {return rows}

// The places of a list or of a grid's cells, for a loop whose body runs for all of them at once, on several threads:
//
//	for i in sim.parallel_places(wave.values) do wave.values[i] = (wave.values[i - 1] + wave.values[i + 1]) / 2
//
// The body reads the list as it was before the loop, wherever it looks, and changes the element at its place alone.
// With `by`, a constant, every so many places is the start of a block, and the body reads and changes all of its block:
// `by=2` puts a list in order pair by pair. `offset` is where the first block starts.
@(purr = "parallel_places")
parallel_places :: proc {
	parallel_list,
	parallel_grid2,
	parallel_grid3,
}

@(purr = "parallel_places", simulation)
parallel_list :: proc(list: [dynamic]$T, by: i32 = 1, offset: i32 = 0) -> []i32 {only_in_a_match()}
@(purr = "parallel_places", simulation)
parallel_grid2 :: proc(grid: Grid2($T), by: i32 = 1, offset: i32 = 0) -> [][2]i32 {only_in_a_match()}
@(purr = "parallel_places", simulation)
parallel_grid3 :: proc(grid: Grid3($T), by: i32 = 1, offset: i32 = 0) -> [][3]i32 {only_in_a_match()}

// The rows, for a loop that starts with a test which skips most of them, `if sim.distance(...) > range do continue`:
// found through an index instead of one by one.
@(purr = "indexed", simulation = false)
indexed :: proc(rows: []$T) -> []T {return rows}

// ----------------------------------------------------------------------------------------------------------- the clock

@(purr = "Time")
Time :: struct {
	dt:         f32, // Seconds a tick
	t:          f32, // Seconds since the match started
	tick:       i32,
	tick_rate:  i32,
	delta:      f32, // Seconds of the match's own time in this tick, and before it: they follow Time_Scale
	now:        f32,
	step_now:   f32,
	ticks:      f64,
	stepping:   bool,
	max_rewind: f32,
}

// What the player who owns the entity saw on their screen as they gave this tick's input: `alpha` of the way from the
// tick before `tick` to it. A parameter of a system over owned entities, for asking what was where then (box2d.rewind).
// It needs `max_rewind` in the settings, and isn't `valid` without, or where nobody's screen is meant.
@(purr = "ViewTime")
View_Time :: struct {
	tick:  i32,
	alpha: f32,
	valid: bool,
}

// The match's own speed.
@(purr = "Time.Scale")
Time_Scale :: struct {
	value: f32,
}

@(purr = "Time.SetScale({0}, {1}, \"sim.set_time_scale\")", simulation)
set_time_scale :: proc(speed: ^Time_Scale, scale: f32) {only_in_a_match()}

// -------------------------------------------------------------------------------------------------------------- events

@(purr = "Send({0})", simulation)
send :: proc(event: any) {only_in_a_match()}

// To one entity: its `@(on)` handlers get it with their components.
@(purr = "{0}.Send({1})", simulation)
send_to :: proc(entity: Entity, event: any) {only_in_a_match()}

// The entity spawned this tick, before this tick's systems. With `_: sim.With(Main)` alone: the
// match, or that scene, starts.
@(purr = "EarlySpawned", event)
Early_Spawned :: struct {}
// The entity spawned.
@(purr = "Spawned", event)
Spawned :: struct {}
// The entity is about to go: its components are still there.
@(purr = "Destroyed", event)
Destroyed :: struct {}
@(purr = "PlayerJoined", event)
Player_Joined :: struct {
	player:   Player_Id,
	rejoined: bool, // They were in this match before
	// The one of sim.join_again, or NONE when they join the match. Only a handler that reads it hears those
	scene:    Entity,
}

@(purr = "PlayerLeft", event)
Player_Left :: struct {
	player: Player_Id,
}

// A field changed over a tick: `@(on, field="health")` with a first parameter of `sim.Changed(Player, i32)`.
@(purr = "Changed", event)
Changed :: struct($C, $F: typeid) {
	old, value: F,
}

// A line for whoever runs the match. A tick that runs again says it again.
@(purr = "Debug.Log({0})")
print :: proc(text: string) {fmt.println(text)}

// Stops the program with the file and the line when the condition is false.
@(purr = "Debug.Assert({0}, {1})")
ensure :: proc(condition: bool, message := "", at := #caller_location) {assert(condition, message, at)}

// ------------------------------------------------------------------------------------------------ the match's settings

// Rollback: a client guesses the inputs of others, and runs ticks again. Delay: it waits for them. Owned: it guesses
// only what its own player's entities do, and shows the rest as it was confirmed.
Prediction :: enum u8 {
	Rollback,
	Delay,
	Owned,
}

// `@(settings) SETTINGS :: sim.Settings{title = "My game", tick_rate = 60, max_players = 4}`. What's zero keeps
// Cheetah's own default.
Settings :: struct {
	title:                 string,
	tick_rate:             i32, // Ticks a second. 60
	max_players:           i32, // 16
	timeout:               i32, // Seconds of silence before a player is dropped. 5
	app_id:                string,
	version:               string,
	host_migration:        bool,
	prediction:            Prediction,
	prediction_range:      f32, // How far from this player's entities clients predict. Everything
	max_rewind:            f32, // Seconds back that lag compensated queries can look
	shards:                bool,
	reach:                 f32,
	z_up:                  bool,
	meter:                 f32,
	ticks_alongside_views: bool,
}

// -------------------------------------------------------------------------------------------------------------- colors

@(purr = "Color")
Color :: struct {
	r, g, b, a: f32,
}

@(purr = "Rect")
Rect :: struct {
	x, y, width, height: f32,
}
