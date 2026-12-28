// Other uses of the translated rules: running them in Cheetah's own runner, and building a dedicated server.
package build

import "core:fmt"
import "core:os"
import "core:strings"

// Runs what `translate` wrote in Cheetah's own runner, without a window, until it's over. `out` is what the match
// printed, and `said` what the runner did from when the match began. Nobody on other machines can join, and no relay is
// asked, without --lan.
run_rules :: proc(r: ^Rules, args: []string) -> (code: int, out, said: string) {
	return run_source(r, source_folder(r^), args)
}

// The same for a folder with Purr's source
run_source :: proc(r: ^Rules, source: string, args: []string) -> (code: int, out, said: string) {
	line := make([dynamic]string)
	append(&line, r.purr, "run", source)
	leveled, lan, saves := false, false, false
	for a in args {
		switch a {
		case "--lan":
			lan = true
		case "-O0", "-O1", "-O2", "-O3", "--release", "--distribution":
			leveled = true
			append(&line, a)
		case:
			saves ||= a == "--data-dir"
			append(&line, a)
		}
	}
	if !leveled do append(&line, "-O0")
	// What the rules save. Without this it's in a folder of the user's that all games have in common
	if !saves do append(&line, "--data-dir", join(r.out, "saved"))
	can_run_again(source)
	lend_engine(r, source, line[:], .Running)
	environment, _ := os.environ(context.allocator)
	all := make([dynamic]string)
	for e in environment {
		if !strings.has_prefix(e, "PURR_HIDDEN=") do append(&all, e)
	}
	if !lan do append(&all, "PURR_HIDDEN=1")
	state, printed, err, e := os.process_exec({command = line[:], env = all[:]}, context.allocator)
	if e != nil {
		complain(r, "%s didn't start: %v", r.purr, e)
		return 1, "", ""
	}
	building := string(err)
	if at := strings.index(building, "purr: starting game"); at >= 0 {
		said = building[at:]
		building = building[:at]
		if end := strings.index_byte(said, '\n'); end >= 0 do said = said[end + 1:]
		take_purr(r, {code = 0, err = building}, ".")
		keep_engine(r, source, line[:], .Running)
	} else {
		take_purr(r, {code = state.exit_code, err = building}, ".")
	}
	return state.exit_code, string(printed), said
}

// macOS kills a program that was opened for writing since it last ran, as if somebody had changed it. `purr run` does open
// the one that it kept from the last run of a folder, to see whether it's still running, and runs it then. A copy in
// its place is a new program to macOS.
@(private = "file")
can_run_again :: proc(folder: string) {
	if ODIN_OS == .Darwin {
		name := folder[strings.last_index_byte(folder, '/') + 1:]
		builds, _ := os.read_all_directory_by_path(join(folder, ".purr"), context.allocator)
		for b in builds {
			runs, _ := os.read_all_directory_by_path(join(folder, ".purr", b.name, "run"), context.allocator)
			for one in runs {
				program := join(folder, ".purr", b.name, "run", one.name, name)
				if !strings.has_prefix(one.name, "once-") || !os.exists(program) do continue
				copied := fmt.aprintf("%s-%d-%d", program, os.get_pid(), os.get_current_thread_id())
				if os.copy_file(copied, program) == nil do os.rename(copied, program)
			}
		}
	}
}

// Builds a dedicated server in <out>/server. `args` are Cheetah's own, such as --linux
server :: proc(r: ^Rules, args: []string) -> bool {
	os.make_directory_all(join(r.out, "server"))
	line := make([dynamic]string)
	append(
		&line,
		r.purr,
		"build",
		source_folder(r^),
		"--server",
		"--embedded-clients",
		"--distribution",
		"-o",
		join(r.out, "server/server"),
	)
	append(&line, ..args)
	lend_engine(r, source_folder(r^), line[:], .Server)
	take_purr(r, run(line[:], r.out)) or_return
	keep_engine(r, source_folder(r^), line[:], .Server)
	return true
}
