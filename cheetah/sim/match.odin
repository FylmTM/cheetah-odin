package sim

// ------------------------------------------------------------------------------------------------------ waiting: tasks

// A procedure marked `@(task)` can wait inside and go on in a later tick. What it keeps is part of the match, so it
// rolls back like everything else. Start one with sim.start(it, its arguments...).
@(purr = "Task")
Task :: struct {
	id: i64,
	_:  [2]i32,
}

start :: proc {
	start0,
	start1,
	start2,
	start3,
	start4,
	start5,
	start6,
}

@(purr = "start", simulation)
start0 :: proc(task: proc()) -> Task {only_in_a_match()}
@(purr = "start", simulation)
start1 :: proc(task: proc(a: $A), a: A) -> Task {only_in_a_match()}
@(purr = "start", simulation)
start2 :: proc(task: proc(a: $A, b: $B), a: A, b: B) -> Task {only_in_a_match()}
@(purr = "start", simulation)
start3 :: proc(task: proc(a: $A, b: $B, c: $C), a: A, b: B, c: C) -> Task {only_in_a_match()}
@(purr = "start", simulation)
start4 :: proc(task: proc(a: $A, b: $B, c: $C, d: $D), a: A, b: B, c: C, d: D) -> Task {only_in_a_match()}
@(purr = "start", simulation)
start5 :: proc(task: proc(a: $A, b: $B, c: $C, d: $D, e: $E), a: A, b: B, c: C, d: D, e: E) -> Task {
	only_in_a_match()
}

@(purr = "start", simulation)
start6 :: proc(task: proc(a: $A, b: $B, c: $C, d: $D, e: $E, f: $F), a: A, b: B, c: C, d: D, e: E, f: F) -> Task {
	only_in_a_match()
}

@(purr = "await Wait.Ticks({0})", simulation, waits)
wait_ticks :: proc(ticks: i32) {only_in_a_match()}
@(purr = "await Wait.Seconds({0})", simulation, waits)
wait_seconds :: proc(seconds: f32) {only_in_a_match()}
// Seconds that sim.Time_Scale doesn't stretch.
@(purr = "await Wait.UnscaledSeconds({0})", simulation, waits)
wait_unscaled_seconds :: proc(seconds: f32) {only_in_a_match()}
// Until the fixed step has run this many times: what follows runs as `@(system, fixed)` do.
@(purr = "await Wait.Steps({0})", simulation, waits)
wait_steps :: proc(steps: i32) {only_in_a_match()}
// Until the other task ends.
@(purr = "await {0}", simulation, waits)
await :: proc(task: Task) {only_in_a_match()}
@(purr = "{0}.Cancel()", simulation)
cancel :: proc(task: ^Task) {only_in_a_match()}
@(purr = "{0}.isRunning", simulation)
is_running :: proc(task: Task) -> bool {only_in_a_match()}
@(purr = "{0}.isCompleted", simulation)
is_completed :: proc(task: Task) -> bool {only_in_a_match()}
@(purr = "{0}.isCancelled", simulation)
is_cancelled :: proc(task: Task) -> bool {only_in_a_match()}

// An entity's tasks, all of them or those of one procedure: `sim.count_tasks(enemy, burn)`.
count_tasks :: proc {
	count_all_tasks,
	count_tasks_of,
}

@(purr = "Task.Count({0})", simulation)
count_all_tasks :: proc(entity: Entity) -> i32 {only_in_a_match()}
@(purr = "tasks_of", simulation)
count_tasks_of :: proc(entity: Entity, task: $P) -> i32 {only_in_a_match()}
cancel_tasks :: proc {
	cancel_all_tasks,
	cancel_tasks_of,
}

@(purr = "Task.CancelAll({0})", simulation)
cancel_all_tasks :: proc(entity: Entity) {only_in_a_match()}
@(purr = "tasks_of", simulation)
cancel_tasks_of :: proc(entity: Entity, task: $P) {only_in_a_match()}

// -------------------------------------------------------------------------------------------------------------- scenes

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
@(purr = "Scene.Of({0})", simulation)
scene_of :: proc(entity: Entity) -> Entity {only_in_a_match()}
// Each player joins once more, for this scene: `@(on)` procedures that read a Player_Joined's `scene` get it in the
// next tick.
@(purr = "Scene.JoinAgain({0})", simulation)
join_again :: proc(scene: Entity) {only_in_a_match()}
@(purr = "Scene.Unload({0})", simulation)
unload_scene :: proc(scene: Entity) {only_in_a_match()}
// `@(prepare) make_cave :: proc(cave: Cave, places: ^Places)` makes what a scene has before it's part of the match: it
// runs once, on a thread of its own, and the match's time waits for it while the window goes on: the place for a
// level's generation. It can spawn and send events too, and the scene's Early_Spawned comes after all of it. Tasks can
// only be started there. Its first parameter is the scene, as it was loaded, and the others are as a system's.

// Whether that is done: in the match, or on one player's machine too.
is_prepared :: proc {
	scene_is_prepared,
	scene_is_prepared_for,
}

@(purr = "Scene.IsPrepared({0})", simulation)
scene_is_prepared :: proc(scene: Entity) -> bool {only_in_a_match()}
@(purr = "Scene.IsPrepared({0}, {1})", simulation)
scene_is_prepared_for :: proc(scene: Entity, player: Player_Id) -> bool {only_in_a_match()}
// The match is over: whoever hosts it is told its result.
@(purr = "Scene.Finish()", simulation)
finish_match :: proc() {only_in_a_match()}

// ------------------------------------------------------------------------------------------------------- who sees what

@(purr = "Audience")
Audience :: struct {
	_: i32,
}

@(purr = "VisibilityGroup")
Visibility_Group :: struct {
	_: u64,
}

// Whom an entity is sent to. Whom it isn't sent to can't find it in their machine's memory either.
@(purr = "Visibility", component)
Visibility :: struct {
	group: Visibility_Group,
}

@(purr = "Audience.All", simulation)
everyone :: proc() -> Audience {only_in_a_match()}
@(purr = "Audience.None", simulation)
nobody :: proc() -> Audience {only_in_a_match()}
@(purr = "Audience.Only({0})", simulation)
only :: proc(player: Player_Id) -> Audience {only_in_a_match()}
@(purr = "Audience.From({0})", simulation)
these :: proc(players: []Player_Id) -> Audience {only_in_a_match()}
@(purr = "{0}.Add({1})", simulation)
audience_add :: proc(audience: ^Audience, player: Player_Id) {only_in_a_match()}
@(purr = "{0}.Remove({1})", simulation)
audience_remove :: proc(audience: ^Audience, player: Player_Id) {only_in_a_match()}
@(purr = "{0}.Contains({1})", simulation)
audience_has :: proc(audience: Audience, player: Player_Id) -> bool {only_in_a_match()}
@(purr = "Visibility.CreateGroup({0})", simulation)
create_group :: proc(audience: Audience) -> Visibility_Group {only_in_a_match()}
@(purr = "Visibility.Set({0}, {1})", simulation)
set_group :: proc(group: Visibility_Group, audience: Audience) {only_in_a_match()}
// What still has the group is hidden from everyone then.
@(purr = "Visibility.DestroyGroup({0})", simulation)
destroy_group :: proc(group: Visibility_Group) {only_in_a_match()}
// One component of the entity for this audience alone.
restrict :: proc {
	restrict_to,
	restrict_group,
}

@(purr = "{0}.Set<{C}>({1})", simulation)
restrict_to :: proc(visibility: ^Visibility, audience: Audience, $C: typeid) {only_in_a_match()}
@(purr = "{0}.Set<{C}>({1})", simulation)
restrict_group :: proc(visibility: ^Visibility, group: Visibility_Group, $C: typeid) {only_in_a_match()}

// ----------------------------------------------------------------------------------------------- what the server keeps

// Bytes under a key on the server's disk, or the host's: a player's progress, a world. The answer to a load comes in a
// later tick as sim.Loaded, to `to` or to the match. `cheetah server` says where the files are.
@(purr = "Storage.Save({0}, {1})", simulation)
save :: proc(key: string, bytes: [dynamic]u8) {only_in_a_match()}
@(purr = "Storage.Delete({0})", simulation)
delete_saved :: proc(key: string) {only_in_a_match()}
load :: proc {
	load_for_all,
	load_for,
}

@(purr = "Storage.Load({0})", simulation)
load_for_all :: proc(key: string) {only_in_a_match()}
@(purr = "Storage.Load({0}, {1})", simulation)
load_for :: proc(key: string, to: Entity) {only_in_a_match()}
// In a @(task) the answer can be waited for: `answer := sim.wait_load("maps/one"); if answer.found { ... }`
@(purr = "await NAME({0})", simulation, waits, with = `async Loaded NAME(string key)
{
    var got = await Storage.Load(key);
    if (got is List<byte> bytes) return Loaded { key = key, bytes = bytes, found = true };
    return Loaded { key = key, failed = !(got is IOError.NotFound) };
}`)
wait_load :: proc(key: string) -> Loaded {only_in_a_match()}
@(purr = "await NAME({0}, {1})", simulation, waits, with = `async Listed NAME(string prefix, string after)
{
    var got = await Storage.List(prefix, after);
    if (got is StorageKeys page) return Listed { prefix = prefix, after = after, keys = page.keys, more = page.more };
    return Listed { prefix = prefix, after = after, failed = true };
}`)
wait_list :: proc(prefix: string, after := "") -> Listed {only_in_a_match()}
// The keys that start with `prefix`, up to 1024 of them, as sim.Listed. `after` goes on from the last of an earlier
// answer.
@(purr = "Storage.List({0}, {2}, {1})", simulation)
list_saved :: proc(prefix: string, to: Entity, after := "") {only_in_a_match()}

// `found` is false when nothing is under the key, `failed` true when it couldn't be read: something may be there then.
@(purr = "Loaded", event)
Loaded :: struct {
	key:           string,
	bytes:         [dynamic]u8,
	found, failed: bool,
}

@(purr = "Listed", event)
Listed :: struct {
	prefix, after: string,
	keys:          [dynamic]string,
	more, failed:  bool,
}
