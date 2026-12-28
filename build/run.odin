// Other uses of the translated rules: running them in Cheetah's own runner, and building a dedicated server.
package build

import "core:os"
import "core:strings"

// Runs what `translate` wrote in Cheetah's own runner, without a window, until it's over. `out` is what the match
// printed, and `said` what the runner did from when the match began. Nobody on other machines can join, and no relay is
// asked, without --lan.
run_rules :: proc(r: ^Rules, args: []string) -> (code: int, out, said: string) {
	line := make([dynamic]string)
	append(&line, r.purr, "run", source_folder(r^))
	leveled, lan := false, false
	for a in args {
		switch a {
		case "--lan":
			lan = true
		case "-O0", "-O1", "-O2", "-O3", "--release", "--distribution":
			leveled = true
			append(&line, a)
		case:
			append(&line, a)
		}
	}
	if !leveled do append(&line, "-O0")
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
	} else {
		take_purr(r, {code = state.exit_code, err = building}, ".")
	}
	return state.exit_code, string(printed), said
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
	return take_purr(r, run(line[:], r.out))
}
