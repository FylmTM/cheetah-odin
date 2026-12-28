// Runs a game's rules in Cheetah's own runner, and builds a server of them, as the tests need it.
package tests

import "../build"
import "core:fmt"
import "core:os"
import "core:strings"
import "core:testing"

// Runs what `translate` wrote until it's over. `out` is what the match printed, and `said` what the runner did from when
// the match began, or why it didn't
run_rules :: proc(r: ^build.Rules, args: []string) -> (code: int, out, said: string) {
	return run_source(r, build.source_folder(r^), args)
}

// The same for a folder with Purr's source
run_source :: proc(r: ^build.Rules, source: string, args: []string) -> (code: int, out, said: string) {
	line := make([dynamic]string)
	append(&line, r.purr, "run", source)
	append(&line, ..args)
	// Most games are run once, and this builds them soonest
	if !has_any(args, "-O0", "-O1", "-O2", "-O3", "--release") do append(&line, "-O0")
	// What the rules save. Without this it's in a folder of the user's that all games have in common
	if !has_any(args, "--data-dir") do append(&line, "--data-dir", fmt.aprintf("%s/saved", r.out))
	build.lend_engine(r, source, line[:], .Running)
	state, printed, err, e := os.process_exec({command = line[:], env = hidden()}, context.allocator)
	if e != nil do return 1, "", fmt.aprintf("%s didn't start: %v", r.purr, e)
	said = string(err)
	if at := strings.index(said, "purr: starting game"); at >= 0 {
		build.keep_engine(r, source, line[:], .Running)
		said = said[at:]
		if end := strings.index_byte(said, '\n'); end >= 0 do said = said[end + 1:]
	}
	return state.exit_code, string(printed), said
}

// Builds a dedicated server in <out>/server, as the guide says it
build_server :: proc(t: ^testing.T, r: ^build.Rules, loc := #caller_location) {
	os.make_directory_all(fmt.aprintf("%s/server", r.out))
	source := build.source_folder(r^)
	line := []string {
		r.purr,
		"build",
		source,
		"--server",
		"--embedded-clients",
		"--distribution",
		"-o",
		fmt.aprintf("%s/server/server", r.out),
	}
	build.lend_engine(r, source, line, .Server)
	run(t, ..line, loc = loc)
	build.keep_engine(r, source, line, .Server)
}

// For this machine alone, and without a window that says why a program crashed
hidden :: proc() -> []string {
	environment, _ := os.environ(context.allocator)
	all := make([dynamic]string)
	for e in environment {
		if !strings.has_prefix(e, "PURR_HIDDEN=") do append(&all, e)
	}
	append(&all, "PURR_HIDDEN=1")
	return all[:]
}

@(private = "file")
has_any :: proc(args: []string, words: ..string) -> bool {
	for a in args {
		for w in words do if a == w do return true
	}
	return false
}
