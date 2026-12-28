package build

import "../compiler"
import "cheetah:match"
import "core:fmt"
import "core:os"
import "core:strings"

Settings :: struct {
	level:        string, // -O0 to -O3, or --release, which is Cheetah's own choice for that. -O0 if it's empty
	dev:          bool, // With what's marked @(…, dev)
	distribution: bool, // For others: optimized, and with nothing in it of this machine's folders
	// Where Cheetah's compiler keeps what makes the next build quick. Builds of other settings go elsewhere. <out>/work
	// if it's empty
	work:         string,
}

// Builds what `translate` wrote. `to` is the folder that `match.start` gets, where a match that runs takes the new
// library from. Without it the library stays in `work`, for `files_to_place`
compile :: proc(r: ^Rules, settings: Settings, to := "") -> bool {
	work := absolute(settings.work) if settings.work != "" else join(r.out, "work")
	source := source_folder(r^)
	if settings.distribution {
		source = join(r.out, "purr-distribution") // Beside the other, as what it loads is named from there
		write_source(r, source, true) or_return
	}
	os.make_directory_all(work)
	line := make([dynamic]string)
	append(
		&line,
		r.purr,
		"unity",
		source,
		"-o",
		work,
		"--distribution" if settings.distribution else settings.level if settings.level != "" else "-O0",
	)
	if settings.dev do append(&line, "--dev")
	take_purr(r, run(line[:], r.out)) or_return
	if to == "" do return true
	files := files_to_place(r, work, to) or_return
	return place(r, files)
}

File :: struct {
	from, to: string,
}

@(private)
EMBED :: "purr_embed.dll" when ODIN_OS == .Windows else "libpurr_embed.so"

// What a folder that matches start from needs of a build, in the order it has to get there: the library is last, as a
// match that runs takes it once it's there. Those that are there already aren't in it.
files_to_place :: proc(r: ^Rules, work, to: string) -> (files: []File, ok: bool) {
	all := make([dynamic]File)
	made := newest_number(work, "game-", LIBRARY)
	library := fmt.aprintf("%s/game-%d%s", work, made, LIBRARY)
	names, source := names_of(library), join(source_folder(r^), "names.json")
	text, err := os.read_entire_file(source, context.allocator)
	if err != nil ||
	   names !=
		   fmt.aprintf("names-%s.json", strings.trim_prefix(compiler.names_mark(string(text)), compiler.NAMES_MARK)) {
		complain(r, "%s isn't of the rules that were translated last", library if made > 0 else work)
		return
	}
	if !same_file(source, join(to, names)) do append(&all, File{source, join(to, names)})
	if !same_file(join(work, EMBED), join(to, EMBED)) do append(&all, File{join(work, EMBED), join(to, EMBED)})
	if pack := newest_number(work, "pack-", ""); pack > 0 {
		from, last := fmt.aprintf("%s/pack-%d", work, pack), newest_number(to, "pack-", "")
		if last == 0 || !same_file(from, fmt.aprintf("%s/pack-%d", to, last)) {
			append(&all, File{from, fmt.aprintf("%s/pack-%d", to, last + 1)})
		}
	}
	last := library_number(to)
	if last == 0 || !same_file(library, fmt.aprintf("%s/game-%d%s", to, last, LIBRARY)) {
		append(&all, File{library, fmt.aprintf("%s/game-%d%s", to, last + 1, LIBRARY)})
	}
	return all[:], true
}

// The number of the library that a match takes from this folder, or 0
library_number :: proc(folder: string) -> int {return newest_number(folder, "game-", LIBRARY)}

// The file that says what Odin calls things in this library, or "". Two libraries with the same one have the same types
names_of :: proc(library: string) -> string {
	data, err := os.read_entire_file(library, context.allocator)
	if err != nil do return ""
	defer delete(data)
	return strings.clone(match.names_file(data))
}

// Copies each whole or not at all, in this order
place :: proc(r: ^Rules, files: []File) -> bool {
	for f in files {
		os.make_directory_all(f.to[:strings.last_index_byte(f.to, '/')])
		new := fmt.aprintf("%s.%d.new", f.to, os.get_pid())
		e := os.copy_file(new, f.from)
		if e == nil do e = move_file(new, f.to)
		if e != nil {
			complain(r, "%s can't be written: %v. Is it open in another program?", f.to, e)
			return false
		}
	}
	if len(files) > 0 {
		clear_libraries(files[len(files) - 1].to[:strings.last_index_byte(files[len(files) - 1].to, '/')])
	}
	return true
}

// Removes libraries that no match takes any more. One that runs goes from its build to the next number, and finds none
// past a gap: the last KEPT stay, for one that stood still while they were built, as in a debugger
KEPT :: 20
clear_libraries :: proc(folder: string) {
	last := library_number(folder)
	entries, _ := os.read_all_directory_by_path(folder, context.allocator)
	for e in entries {
		if n, is := number_in(e.name, "game-", LIBRARY); is && n <= last - KEPT do os.remove(join(folder, e.name))
	}
}
