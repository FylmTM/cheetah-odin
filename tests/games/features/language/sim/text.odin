// Text.
package features

import "cheetah:sim"

score_label :: proc(line: string) -> string {
	parts := sim.split(line, ":")
	if len(parts) != 2 do return "invalid"
	score := sim.parse_i32(parts[1]) or_else 0
	return sim.format("%s: %d", parts[0], score)
}

@(system)
check_text :: proc() {_ = score_label("Ada:12")}
