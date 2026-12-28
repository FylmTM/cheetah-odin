// Files that the match's machine keeps from one match to the next.
package sim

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
