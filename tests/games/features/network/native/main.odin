// Session control and reading confirmed state in an embedded match.
package native
import rules "../sim"
import "cheetah:match"
import "cheetah:sim"
import "core:fmt"

host :: proc(m: ^match.Match) -> bool {
	why, ok := match.start(m, ".out/match", {"--host"})
	if !ok do fmt.println(why)
	return ok
}

connect :: proc(m: ^match.Match) {
	why, ok := match.request(m, .Connect, "127.0.0.1", 7777)
	if !ok do fmt.println(why)
}

confirmed_position :: proc(m: ^match.Match, entity: sim.Entity) -> (at: [3]f32, ok: bool) {
	pawn, found := match.get(m, entity, rules.Pawn, .Verified)
	return pawn.position, found
}

check_network :: proc(m: ^match.Match) {
	match.check_desync(m)
}

join_room :: proc(m: ^match.Match, code: string) {
	why, ok := match.request(m, .Join, code)
	if !ok do fmt.println(why)
}

consensus :: proc(m: ^match.Match) -> bool {
	why, ok := match.start(m, ".out/match", {"--hosting", "consensus"})
	if !ok do fmt.println(why)
	return ok
}
