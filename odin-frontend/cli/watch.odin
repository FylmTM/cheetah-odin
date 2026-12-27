// The sources of a game, and whether they changed
package cli

import "base:runtime"
import "core:encoding/json"
import "core:fmt"
import "core:hash"
import "core:mem"
import "core:odin/tokenizer"
import "core:os"
import "core:slice"
import "core:strings"
import "core:time"

@(private)
Watched :: struct { folder, name: string, at, size: i64, text: u64 } // A file, when it was written, and what it says

@(private) Read :: struct { at, size: i64, text: u64, loads: []string, read: time.Tick }
@(private) texts: map[string]Read // By their paths

// What a file says, as a number. A tool can write one without its time changing, so each is read again every second
@(private)
text_of_file :: proc(path: string, at, size: i64) -> (text: u64, loads: []string) {
	known, was := texts[path]
	if was && known.at == at && known.size == size && time.tick_since(known.read) < time.Second do return known.text, known.loads
	data, err := os.read_entire_file(path, context.temp_allocator)
	if err != nil do return known.text, known.loads
	if texts == nil do texts = make(map[string]Read, runtime.heap_allocator())
	read := Read{at, size, hash.fnv64a(data), known.loads, time.tick_now()}
	if !was || read.text != known.text {
		for l in known.loads do delete(l, runtime.heap_allocator())
		delete(known.loads, runtime.heap_allocator())
		read.loads = nil
		if strings.has_suffix(path, ".odin") do read.loads = loaded_by(string(data), runtime.heap_allocator())
	}
	if was do texts[path] = read
	else do texts[strings.clone(path, runtime.heap_allocator())] = read
	return read.text, read.loads
}

// The files that a source has in it, by its `#load("name")`s. What one says by a constant's name, or puts together of several,
// isn't worked out here: then each text in the source that is a file's name counts, and all files in the source's own folder and
// in those that its texts name or begin with
@(private)
loaded_by :: proc(source: string, allocator: mem.Allocator) -> []string {
	found := make([dynamic]string, allocator)
	by_name := false
	rest := source
	for {
		at := strings.index(rest, "#load")
		if at < 0 do break
		rest = rest[at + len("#load"):]
		inside := strings.trim_left_space(strings.trim_prefix(rest, "_or"))
		if !strings.has_prefix(inside, "(") do continue // #load_directory and others are the view's own affair
		inside = strings.trim_left_space(inside[1:])
		if len(inside) == 0 || inside[0] != '"' && inside[0] != '`' { by_name = true; continue }
		end := strings.index_byte(inside[1:], inside[0])
		if end < 0 do continue
		if after := strings.trim_left_space(inside[end + 2:]); after == "" || after[0] != ',' && after[0] != ')' { by_name = true; continue }
		if end > 0 do append(&found, strings.clone(inside[1:][:end], allocator))
	}
	if by_name {
		t: tokenizer.Tokenizer
		append(&found, strings.clone(".", allocator))
		tokenizer.init(&t, source, "", proc(pos: tokenizer.Pos, format: string, args: ..any) {})
		before := ""
		for token := tokenizer.scan(&t); token.kind != .EOF; token = tokenizer.scan(&t) {
			if token.kind == .String && len(token.text) > 2 && len(token.text) < 300 && before != "import" {
				inside := token.text[1:len(token.text) - 1]
				if inside != "." && inside != "/" && !strings.contains_any(inside, "\\\n:*?") {
					append(&found, strings.clone(inside, allocator))
					if at := strings.last_index_byte(inside, '/'); at > 0 && at < len(inside) - 1 do append(&found, strings.clone(inside[:at], allocator))
				}
			}
			before = token.text
		}
	}
	return found[:]
}


// Every .odin file of the game's but its tests, the files they load into the program, and cheetah.json
@(private)
look_at :: proc(p: Project, allocator := context.allocator) -> []Watched {
	walk :: proc(p: Project, folder: string, files: ^[dynamic]Watched) {
		entries, err := os.read_all_directory_by_path(folder, context.temp_allocator)
		if err != nil do return
		slice.sort_by(entries, proc(a, b: os.File_Info) -> bool { return a.name < b.name })
		for e in entries {
			if strings.has_prefix(e.name, ".") do continue
			if e.type == .Directory {
				path := fmt.tprintf("%s/%s", folder, e.name)
				if path != join(p.dir, TESTS) && path != join(p.dir, ASSETS) do walk(p, path, files)
			} else if strings.has_suffix(e.name, ".odin") || folder == p.dir && e.name == "cheetah.json" {
				text, loads := text_of_file(fmt.tprintf("%s/%s", folder, e.name), e.modification_time._nsec, e.size)
				append(files, Watched{folder, e.name, e.modification_time._nsec, e.size, text})
				for name in loads { // Counted as in the folder of the source that has it
					path := fmt.tprintf("%s/%s", folder, name)
					info, missing := os.stat(path, context.temp_allocator)
					if missing != nil do continue
					if info.type == .Directory { // The start of a name that's put together
						inside, _ := os.read_all_directory_by_path(path, context.temp_allocator)
						for f in inside do if f.type != .Directory && !strings.has_suffix(f.name, ".odin") {
							says, _ := text_of_file(fmt.tprintf("%s/%s", path, f.name), f.modification_time._nsec, f.size)
							append(files, Watched{folder, fmt.tprintf("%s/%s", name, f.name), f.modification_time._nsec, f.size, says})
						}
						continue
					}
					says, _ := text_of_file(path, info.modification_time._nsec, info.size)
					append(files, Watched{folder, name, info.modification_time._nsec, info.size, says})
				}
			}
		}
	}
	allocator := allocator
	context.allocator = context.temp_allocator
	files := make([dynamic]Watched)
	walk(p, p.dir, &files)
	// What the last build had in it besides, wherever it is. The rules can have it too
	noted := string(os.read_entire_file(join(p.build, "loads.txt"), context.allocator) or_else nil)
	next: for path in strings.split_lines_iterator(&noted) {
		if path == "" do continue
		for f in files do if len(path) == len(f.folder) + 1 + len(f.name) && strings.has_prefix(path, f.folder) && strings.has_suffix(path, f.name) do continue next
		info, missing := os.stat(path, context.allocator)
		if missing != nil do continue
		says, _ := text_of_file(path, info.modification_time._nsec, info.size)
		append(&files, Watched{join(p.dir, RULES), path, info.modification_time._nsec, info.size, says})
	}
	result := make([]Watched, len(files), allocator)
	for f, i in files { result[i] = f; result[i].folder, result[i].name = strings.clone(f.folder, allocator), strings.clone(f.name, allocator) }
	return result
}


// The files that a view was built with, as Odin says it: by whatever names its `#load`s have them
note_loads :: proc(p: Project) {
	data, err := os.read_entire_file(join(p.build, "dependencies.json"), context.allocator)
	if err != nil do return
	said: struct { load_files: []string }
	if json.unmarshal(data, &said) != nil do return
	b: strings.Builder
	slice.sort(said.load_files)
	for f in said.load_files do if path := slashes(f); !strings.has_prefix(path, fmt.tprintf("%s/cheetah/", p.frontend)) do fmt.sbprintln(&b, path)
	if had, e := os.read_entire_file(join(p.build, "loads.txt"), context.allocator); e == nil && string(had) == strings.to_string(b) do return
	write_whole(join(p.build, "loads.txt"), strings.to_string(b))
}


@(private)
same_files :: proc(a, b: []Watched) -> bool {
	if len(a) != len(b) do return false
	for f, i in a do if f != b[i] do return false
	return true
}


// A number for what the simulation is made of: the sources in its own folder and in those of the packages that it uses. A
// package that the view uses too is among them, as they are built together then.
sources_of :: proc(p: Project, files: []Watched, packages: []string) -> string {
	h := u64(14695981039346656037)
	for f in files do if f.folder == join(p.dir, RULES) || slice.contains(packages, f.folder) do h = hash.fnv64a(transmute([]u8)fmt.tprint(f.folder, f.name, f.text), h)
	return fmt.aprintf("%x", h)
}
