// Builds the translated rules with Cheetah's own compiler, as the library that `match.start` loads.
package build

import "cheetah:match"
import "core:fmt"
import "core:os"
import "core:strings"

Optimization :: enum {
	// Builds in the least time: the rules as they're written, and Cheetah's engine and physics as they come with the SDK,
	// compiled and optimized
	Debug,
	O0, // From here on it's the level for the rules and the engine, which is mostly compiled for it
	O1,
	O2,
	O3,
	Release, // As far as Cheetah itself chooses
	Distribution, // The same, for others to have: it has nothing in it of this machine's folders
}

@(private)
FLAGS := [Optimization]string {
	.Debug        = "",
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
	append(&line, r.purr, "unity", source, "-o", work)
	if flag := FLAGS[settings.optimization]; flag != "" do append(&line, flag)
	if settings.dev do append(&line, "--dev")
	lend_engine(r, source, line[:], .Library)
	take_purr(r, run(r, line[:])) or_return
	keep_engine(r, source, line[:], .Library)
	if ODIN_OS == .Darwin {
		if settings.optimization == .Distribution do name_without_folder(r, work) or_return
	}
	if to == "" do return true
	files, _ := files_to_place(r, work, to) or_return
	return place(r, files)
}

// On macOS a library has its own path in it, as it was when it was linked. Nothing looks for it by that, and others
// needn't see this machine's folders
@(private = "file")
name_without_folder :: proc(r: ^Rules, work: string) -> bool {
	for name in ([]string{match.EMBED, fmt.aprintf("game-%d%s", newest_number(work, "game-", LIBRARY), LIBRARY)}) {
		library := join(work, name)
		// "<library>:", and its own name on the next line
		said := run(r, {"otool", "-D", library})
		if said.code == 0 && !strings.contains(said.out[strings.index_byte(said.out, '\n') + 1:], "/") do continue
		if ran := run(r, {"install_name_tool", "-id", name, library}); ran.code != 0 {
			complain(r, "the folder in %s can't be taken out", library)
			note(r, "%s", ran.err)
			return false
		}
	}
	return true
}
