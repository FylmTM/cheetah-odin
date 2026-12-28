// Scenes: parts of the world that are loaded and unloaded while the match goes on; and the match's end.
package sim

// Loads a scene beside those there are, `sim.load_scene(Cave{depth = 3})`, and returns the entity that stands for it.
// Its `@(on)` procedures for sim.Early_Spawned with it run next: what they spawn is the scene's, and goes with it.
@(purr = "Scene.Load({0}, {1*})", simulation)
load_scene :: proc(scene: $S, components: ..any) -> Entity {only_in_a_match()}
// Loads it instead of those that are loaded.
@(purr = "Scene.Switch({0}, {1*})", simulation)
switch_scene :: proc(scene: $S, components: ..any) -> Entity {only_in_a_match()}
// Takes an entity out of its scene, with what's under it: it stays when the scene goes.
@(purr = "Scene.Keep({0})", simulation)
keep_loaded :: proc(entity: Entity) {only_in_a_match()}
// The scene that an entity is in, or NONE. Only an `@(on)` procedure can ask.
@(purr = "Scene.Of({0})", simulation, reads)
scene_of :: proc(entity: Entity) -> Entity {only_in_a_match()}
// Each player joins once more, for this scene: `@(on)` procedures that read a Player_Joined's `scene` get it in the
// next tick.
@(purr = "Scene.JoinAgain({0})", simulation)
join_again :: proc(scene: Entity) {only_in_a_match()}
@(purr = "Scene.Unload({0})", simulation)
unload_scene :: proc(scene: Entity) {only_in_a_match()}

// A procedure marked `@(prepare) make_cave :: proc(cave: Cave, places: ^Places)` makes what a scene has before it's part of the match: it
// runs once, on a thread of its own, and the match's time waits for it while the window goes on: the place for a
// level's generation. It can spawn and send events too, and the scene's Early_Spawned comes after all of it. Tasks can
// only be started there. Its first parameter is the scene, as it was loaded, and the others are as a system's.
//
// These say whether that is done: in the match, or on one player's machine too.
is_prepared :: proc {
	scene_is_prepared,
	scene_is_prepared_for,
}

@(purr = "Scene.IsPrepared({0})", simulation, reads)
scene_is_prepared :: proc(scene: Entity) -> bool {only_in_a_match()}
@(purr = "Scene.IsPrepared({0}, {1})", simulation, reads)
scene_is_prepared_for :: proc(scene: Entity, player: Player_Id) -> bool {only_in_a_match()}
// The match is over: whoever hosts it is told its result.
@(purr = "Scene.Finish()", simulation)
finish_match :: proc() {only_in_a_match()}
