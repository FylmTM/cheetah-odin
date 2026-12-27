package cli

import "core:fmt"
import "core:strings"

// Runs the simulation in Cheetah's own runner
rules :: proc(p: Project, mode: Mode, rest: []string) -> int {
	if _, fine := lower(p); !fine do return 1
	line := make([dynamic]string)
	source := join(p.build, "purr")
	if !is_plain(p.build) { source = plain_copy(p); if source == "" do return 1 }
	append(&line, p.purr, "run", source)
	append(&line, "--release" if mode.release else mode.level if mode.level != "" else "-O0")
	if mode.release do append(&line, "--no-dev")
	plain, dir, brought := plain_paths(p, near(rest))
	if brought == nil do return 1
	append(&line, ..plain)
	unlock_build()
	ran := run_quietly(line[:], dir) // In the caller's folder, but for names it can't have: a file it names is one there
	ran.out, ran.err = as_given(brought^, ran.out), as_given(brought^, ran.err)
	building, playing := ran.err, ""
	playing_any := false
	if at := strings.index(ran.err, "purr: starting game"); at >= 0 {
		building = ran.err[:at]
		playing = ran.err[at:]
		playing_any = true
		if line_end := strings.index_byte(playing, '\n'); line_end >= 0 do playing = playing[line_end + 1:]
	}
	errors := translate(p, building)
	fmt.print(ran.out)
	for l in strings.split_lines_after_iterator(&playing) do fmt.print(l) // What the match says itself
	if ran.code != 0 && errors == 0 && !playing_any && len(strings.trim_space(ran.err)) > 0 do tell("%s", strings.trim_space(ran.err)) // Cheetah's own words for an argument it doesn't know
	if ran.code != 0 && errors == 0 && (ran.code < 0 || ran.code > 255) do complain("%s ended with 0x%08x", "the match" if playing_any || len(building) < len(ran.err) else "Cheetah's compiler", u32(ran.code))
	if !bring_back(brought^) do return ran.code if ran.code != 0 else 1
	return ran.code if errors == 0 else 1
}
