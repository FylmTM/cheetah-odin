package cli

import "core:fmt"
import "core:odin/tokenizer"
import "core:os"
import "core:path/filepath"
import "core:slice"
import "core:strings"


// The notices that have to go with a program which has this frontend, Cheetah and an engine's library in it, with what they're made with, and
// those of the packages and of Odin's vendor libraries that the game uses. For all else the game has a `licenses` folder of
// its own.
@(private)
add_licenses :: proc(p: Project, packages, to: string) -> bool {
	root := slashes(strings.trim_space(run_quietly({p.odin, "root"}).out))
	math := join(p.sdk_dir, "src/engine/math64")
	os.make_directory_all(to)
	musl: strings.Builder
	strings.write_string(&musl, comment_of(join(math, "COPYRIGHT.h")) or_return)
	sources, unread := os.read_all_directory_by_path(math, context.allocator)
	if unread != nil { complain("%s can't be read: %v", math, unread); return false }
	slice.sort_by(sources, proc(a, b: os.File_Info) -> bool { return a.name < b.name })
	for f in sources do if strings.has_suffix(f.name, ".c") { // Many have a notice of their own
		notice := comment_of(join(math, f.name)) or_return
		if strings.contains(notice, "Copyright") do fmt.sbprintf(&musl, "\n%s:\n%s", f.name, notice)
	}
	put :: proc(to, name, text: string) -> bool {
		if text == "" { complain("%s would be empty", name); return false }
		name := name
		for n := 2; true; n += 1 { // A package and a library can have one name
			old, none := os.read_entire_file(join(to, name), context.allocator)
			if none != nil do break
			if string(old) == text do return true
			name = fmt.aprintf("%s-%d.txt", strings.trim_suffix(name, ".txt") if n == 2 else name[:strings.last_index_byte(name, '-')], n)
		}
		if e := os.write_entire_file(join(to, name), transmute([]u8)text); e != nil { complain("%s can't be written: %v", join(to, name), e); return false }
		return true
	}
	text_in :: proc(path: string) -> (text: string, ok: bool) {
		data, err := os.read_entire_file(path, context.allocator)
		if err != nil { complain("%s, a license that goes with the package, can't be read: %v", path, err); return }
		return string(data), true
	}
	put(to, "cheetah-odin.txt", #load("../../LICENSE", string)) or_return
	put(to, "cheetah.txt", text_in(join(p.sdk_dir, "licenses/purr/LICENSE")) or_return) or_return
	put(to, "musl.txt", strings.to_string(musl)) or_return
	put(to, "litenetlib.txt", comment_of(join(p.sdk_dir, "src/platform/src/rtc/lite.c")) or_return) or_return
	put(to, "mingw-w64.txt", text_in(join(p.sdk_dir, "licenses/mingw-w64/COPYING.MinGW-w64-runtime.txt")) or_return) or_return
	put(to, "odin.txt", text_in(join(root, "LICENSE")) or_return) or_return
	put(to, fmt.aprintf("%s.txt", p.engine.name), text_in(join(root, "vendor", p.engine.vendor, p.engine.license)) or_return) or_return
	if p.engine.parts != "" do put(to, fmt.aprintf("%s-parts.txt", p.engine.name), text_in(join(p.home, "engine", p.engine.name, p.engine.parts)) or_return) or_return

	used := make([dynamic]string) // Folders of packages, and of what they use themselves
	add_package :: proc(p: Project, used: ^[dynamic]string, from, name: string) {
		if name == "" || strings.has_prefix(name, "package ") do return
		folder := join(p.sdk_dir, "src/packages", name)
		if strings.contains_any(name, "/\\") do folder = slashes(name) if filepath.is_abs(name) else join(from, name)
		for u in used do if u == folder do return
		append(used, folder)
		needs, err := os.read_entire_file(join(folder, "purr.packages"), context.allocator)
		if err == nil do for l in strings.split_lines(string(needs)) do add_package(p, used, folder, strings.trim_space(strings.split(l, "#")[0]))
	}
	for l in strings.split_lines(packages) do add_package(p, &used, join(p.build, "purr"), l)
	for folder in used {
		name := filepath.base(folder)
		for path in ([]string{join(folder, "LICENSE"), join(folder, name, "LICENSE")}) do if os.exists(path) do put(to, fmt.aprintf("%s.txt", name), text_in(path) or_return) or_return
	}
	for f in look_at(p) do if strings.has_suffix(f.name, ".odin") {
		for path in imported_by(text_in(join(f.folder, f.name)) or_return) do if strings.has_prefix(path, "vendor:") {
			folder, called := join(root, "vendor"), ""
			for part in strings.split(path[len("vendor:"):], "/") { // sdl3/image has its own beside SDL's
				folder = join(folder, part)
				called = fmt.aprintf("%s%s%s", called, "-" if called != "" else "", part)
				files, _ := os.read_all_directory_by_path(folder, context.allocator)
				for file in files do if strings.has_prefix(file.name, "LICENSE") && file.type != .Directory {
					of := strings.trim_left(strings.trim_suffix(strings.trim_suffix(file.name[len("LICENSE"):], ".txt"), ".md"), "._")
					put(to, fmt.aprintf("%s%s%s.txt", called, "-" if of != "" else "", of), text_in(join(folder, file.name)) or_return) or_return
				}
			}
		}
	}
	count := 0
	own := join(p.dir, "licenses")
	return !os.is_dir(own) || copy_folder(own, join(to, "game"), nil, nil, &count)
}


@(private)
imported_by :: proc(source: string) -> []string {
	paths := make([dynamic]string)
	t: tokenizer.Tokenizer
	tokenizer.init(&t, source, "", proc(pos: tokenizer.Pos, msg: string, args: ..any) {})
	importing := false
	for token := tokenizer.scan(&t); token.kind != .EOF; token = tokenizer.scan(&t) {
		if token.kind == .Import do importing = true
		else if importing && token.kind == .String { append(&paths, strings.trim(token.text, "\"`")); importing = false }
	}
	return paths[:]
}

// The comments that a source begins with, up to the first line that's none
@(private)
comment_of :: proc(path: string) -> (text: string, ok: bool) {
	data, err := os.read_entire_file(path, context.allocator)
	if err != nil { complain("%s, a license that goes with the package, can't be read: %v", path, err); return }
	notice: strings.Builder
	rest := string(data)
	inside := false
	for line in strings.split_lines_iterator(&rest) {
		l := strings.trim_right_space(line)
		if !inside && !strings.has_prefix(l, "//") && !strings.has_prefix(l, "/*") do break
		if strings.has_prefix(l, "//") && !inside { fmt.sbprintf(&notice, "%s\n", strings.trim_prefix(l[2:], " ")); continue }
		if !inside { inside = true; l = strings.trim_left(l[2:], "-*") }
		if end := strings.index(l, "*/"); end >= 0 { inside = false; l = l[:end] }
		l = strings.trim_prefix(strings.trim_prefix(strings.trim_prefix(l, " *"), "*"), " ")
		if l != "" || inside do fmt.sbprintf(&notice, "%s\n", l)
	}
	return strings.to_string(notice), true
}
