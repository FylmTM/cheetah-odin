// Builds the translated rules with Cheetah's own compiler, as the library that `match.start` loads.
package build

import "core:os"

Optimization :: enum {
	O0, // Builds in the least time
	O1,
	O2,
	O3,
	Release, // As far as Cheetah itself chooses
	Distribution, // The same, for others to have: it has nothing in it of this machine's folders
}

@(private)
FLAGS := [Optimization]string {
	.O0           = "-O0",
	.O1           = "-O1",
	.O2           = "-O2",
	.O3           = "-O3",
	.Release      = "--release",
	.Distribution = "--distribution",
}

Settings :: struct {
	optimization: Optimization,
	dev:          bool, // With what's marked @(…, dev)
	// Where Cheetah's compiler keeps what makes the next build quick. If it's empty, that's <out>/work, and
	// <out>/work-release or work-distribution for those
	work:         string,
}

@(private = "file")
work_folder :: proc(r: Rules, settings: Settings) -> string {
	if settings.work != "" do return absolute(settings.work)
	#partial switch settings.optimization {
	case .Release:
		return join(r.out, "work-release")
	case .Distribution:
		return join(r.out, "work-distribution")
	}
	return join(r.out, "work")
}

// Builds what `translate` wrote. `to` is the folder that `match.start` gets, where a match that runs takes the new
// library from. Without it the library stays in `work`, for `files_to_place`
compile :: proc(r: ^Rules, settings: Settings, to := "") -> bool {
	work := work_folder(r^, settings)
	source := source_folder(r^)
	if settings.optimization == .Distribution {
		source = join(r.out, "purr-distribution") // Beside the other, as what it loads is named from there
		write_source(r, source, true) or_return
	}
	os.make_directory_all(work)
	line := make([dynamic]string)
	append(&line, r.purr, "unity", source, "-o", work, FLAGS[settings.optimization])
	if settings.dev do append(&line, "--dev")
	take_purr(r, run(line[:], r.out)) or_return
	if to == "" do return true
	files := files_to_place(r, work, to) or_return
	return place(r, files)
}
