package cli

import "base:runtime"
import "core:fmt"
import "core:hash"
import "core:os"
import "core:path/filepath"
import "core:encoding/json"
import "core:mem"
import "core:mem/virtual"
import "core:net"
import "core:odin/tokenizer"
import "core:slice"
import "core:strings"
import "core:time"
import "cheetah:match"
import "../compiler"

// ---------------------------------------------------------------------------------------------------------- run and dev

program_line :: proc(p: Project, mode: Mode, args: []string) -> []string {
	line := make([dynamic]string)
	append(&line, program_path(p, mode.release))
	append(&line, ..args)
	return line[:]
}

// What's run while a game is made is reached from this machine alone, whoever hosts: no port opens to the network, so Windows'
// firewall has nothing to ask. `--lan` opens it, and so does joining a match that's somewhere else.
near :: proc(args: []string) -> []string {
	rest := make([dynamic]string)
	away, hosts := false, false
	for a in args do hosts |= a == "--host" // Cheetah does that whatever else it's told
	for a, i in args {
		if a == "--lan" { away = true; continue }
		if a == "--join" && !hosts do away = true
		if a == "--connect" && !hosts && i + 1 < len(args) && !strings.has_prefix(args[i + 1], "127.") && !strings.has_prefix(args[i + 1], "localhost") do away = true
		append(&rest, a)
	}
	if !away do match.only_this_machine(true)
	return rest[:]
}

run_game :: proc(p: Project, mode: Mode, args: []string) -> int {
	if !has_view(p) { complain("%s has no view: %s isn't there. `cheetah rules` runs the simulation alone", p.name, join(p.dir, p.view)); return 1 }
	// --together <n>: as many programs in one match, on this machine
	args := args
	args = near(args)
	others := 0
	for a, i in args do if a == "--together" {
		if i + 1 >= len(args) { complain("--together needs how many"); return 1 }
		n, ok := parse_number(args[i + 1])
		if !ok || n < 2 || n > 16 { complain("--together takes 2 to 16, not %s", args[i + 1]); return 1 }
		others = n - 1
		rest := make([dynamic]string)
		append(&rest, ..args[:i])
		append(&rest, ..args[i + 2:])
		args = rest[:]
		break
	}
	if others > 0 do for a in args do switch a {
	case "--fast", "--steady", "--bench": complain("%s doesn't go with --together: programs in one match keep to the clock", a); return 2
	case "--host", "--connect", "--join": complain("%s doesn't go with --together, which has them meet by itself", a); return 2
	case "--stay": complain("%s is what --together already gives the first program", a); return 2
	}
	lock_build(p)
	if !build_all(p, mode) do return 1
	os.remove(join(p.build, "errors.txt"))
	unlock_build()
	keep_children()
	// They run in the caller's folder: a file it names is one there
	if others == 0 do return run_here(program_line(p, mode, args))
	port := free_port()
	if port == "" { complain("no UDP port is free on this machine"); return 1 }
	first := make([dynamic]string)
	append(&first, ..args)
	// Nobody's frames count until all are there. The match ends with the program that has it, so that one stays until the
	// others are done
	append(&first, "--host", port, "--players", fmt.aprint(others + 1), "--stay")
	programs := make([dynamic]os.Process)
	if program, ok := start_here(program_line(p, mode, first[:])); ok do append(&programs, program)
	else do return 1
	time.sleep(500 * time.Millisecond)
	for n in 0 ..< others {
		joins := make([dynamic]string)
		append(&joins, ..args)
		append(&joins, "--program", fmt.aprint(n + 2), "--connect", fmt.aprintf("127.0.0.1:%s", port), "--players", fmt.aprint(others + 1))
		if program, ok := start_here(program_line(p, mode, joins[:])); ok do append(&programs, program)
		else do return 1
	}
	code := 0
	for program in programs { state, _ := os.process_wait(program); if state.exit_code != 0 do code = state.exit_code }
	return code
}

// One that the first of them can have: Windows keeps ranges of them for itself, others are taken
free_port :: proc() -> string {
	from := 40000 + os.get_pid() % 20000
	for i in 0 ..< 200 {
		port := 40000 + (from - 40000 + i * 101) % 20000
		socket, err := net.make_bound_udp_socket(net.IP4_Loopback, port)
		if err != nil do continue
		net.close(socket)
		return fmt.aprint(port)
	}
	return ""
}

start_here :: proc(command: []string) -> (p: os.Process, ok: bool) {
	if !can_be_given(command) do return
	e: os.Error
	p, e = os.process_start({command = command, stdout = os.stdout, stderr = os.stderr, stdin = os.stdin})
	if e != nil { complain("%s didn't start: %v", command[0], e); return }
	return p, true
}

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
				if path != join(p.dir, p.tests) && path != join(p.dir, p.assets) do walk(p, path, files)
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
		append(&files, Watched{join(p.dir, p.simulation), path, info.modification_time._nsec, info.size, says})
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
	for f in files do if f.folder == join(p.dir, p.simulation) || slice.contains(packages, f.folder) do h = hash.fnv64a(transmute([]u8)fmt.tprint(f.folder, f.name, f.text), h)
	return fmt.aprintf("%x", h)
}

// Runs the game and builds what changes: the running program takes each new simulation and view in, and goes on. What
// doesn't build is said here and in the window, and the last that did goes on. A game that stopped by a fault begins again
// after the next change.
dev :: proc(p: Project, mode: Mode, args: []string) -> int {
	args := args
	args = near(args)
	if !has_view(p) { complain("%s has no view: %s isn't there", p.name, join(p.dir, p.view)); return 1 }
	if mode.release { complain("`cheetah dev` can't run a release, which has its view built in. -O2 has the simulation optimized, and `cheetah run --release` runs it all as others get it"); return 2 }
	keep_children()
	errors := join(p.build, "errors.txt")
	program: os.Process
	started, built := time.tick_now(), time.tick_now() // The program, and the last build that was put in place
	running, whole, fine := false, false, false // `whole`: a program could run at some time. `fine`: the last build was put in place
	seen, was: []Watched
	begin :: proc(p: Project, mode: Mode, args: []string, program: ^os.Process, running: ^bool, started: ^time.Tick) {
		program^, running^ = start_here(program_line(p, mode, args))
		started^ = time.tick_now()
	}
	// What a build leaves behind goes with it
	arena: virtual.Arena
	if virtual.arena_init_growing(&arena) != nil { complain("there's no memory"); return 1 }
	lasting := context.allocator
	strings.builder_init(&told, lasting)
	forget :: proc(files: []Watched, allocator: mem.Allocator) {
		for f in files { delete(f.folder, allocator); delete(f.name, allocator) }
		delete(files, allocator)
	}
	for first := true; true; first = false {
		if !first do time.sleep(25 * time.Millisecond)
		free_all(context.temp_allocator)
		gone :: proc(program: os.Process, running: ^bool) -> (ended: bool, code: int) {
			if !running^ do return
			state, _ := os.process_wait(program, 0)
			if !state.exited do return
			running^ = false
			return true, state.exit_code
		}
		if ended, code := gone(program, &running); ended {
			if code == 0 do return 0
			fmt.eprintfln("cheetah: the game stopped with %d (0x%x)", code, u32(code))
			// It may have stopped by what the last build has put right, before it took that in
			if fine && time.tick_diff(started, built) > 0 && time.tick_since(built) < time.Second do begin(p, mode, args, &program, &running, &started)
			else do fmt.eprintln("cheetah: it begins again after the next change")
		}
		now := look_at(p, context.temp_allocator)
		if !first && same_files(now, seen) do continue
		if !first && !same_files(now, was) { forget(was, lasting); was = look_at(p, lasting); continue } // An editor may still be writing: once it's the same twice
		if !first do for f in now do if f.name == "cheetah.json" && f.folder == p.dir && !slice.contains(seen, f) do fmt.eprintln("cheetah: cheetah.json changed: start `cheetah dev` again")
		forget(seen, lasting)
		seen = make([]Watched, len(now), lasting)
		for f, i in now { seen[i] = f; seen[i].folder, seen[i].name = strings.clone(f.folder, lasting), strings.clone(f.name, lasting) }
		strings.builder_reset(&told)
		{
			context.allocator = virtual.arena_allocator(&arena)
			defer free_all(context.allocator)
			lock_build(p)
			defer unlock_build()
			// The rules too unless those in place are of the same sources: what's wrong with them stays said until they build
			changed, ok := build_pair(p, mode, !whole, !whole)
			fine = ok
			if ok do whole = true
			if changed do continue // Its next look finds what did
			if !ok { _ = os.write_entire_file(errors, strings.to_string(told)); continue }
			os.remove(errors)
			built = time.tick_now()
		}
		// It may have stopped while this was built
		if ended, code := gone(program, &running); ended {
			if code == 0 do return 0
			fmt.eprintfln("cheetah: the game stopped with %d (0x%x)", code, u32(code))
		}
		if !running do begin(p, mode, args, &program, &running, &started)
	}
	return 0
}

// ------------------------------------------------------------------------------------------- a new game, a server, a package

new_game :: proc(args: []string) -> int {
	if len(args) != 1 && len(args) != 2 { complain("`cheetah new <folder> [title]` begins a game in a new folder"); return 2 }
	for a in args do if strings.has_prefix(a, "-") { complain("new doesn't take %s. A folder of that name is ./%s", a, a); return 2 }
	dir := absolute(args[0])
	Named :: struct { name, title: string }
	named := Named{slashes(filepath.base(dir)), slashes(filepath.base(dir)) if len(args) == 1 else args[1]}
	for r in named.title do if r < ' ' { complain("a title is one line of text"); return 2 }
	from := join(frontend_folder(), "template")
	// Nothing that's there is written over
	in_the_way :: proc(from, to: string, found: ^[dynamic]string) {
		entries, _ := os.read_all_directory_by_path(from, context.allocator)
		for e in entries {
			target := join(to, e.name)
			if e.type == .Directory && os.is_dir(target) { in_the_way(join(from, e.name), target, found); continue }
			if os.exists(target) do append(found, target)
		}
	}
	there: [dynamic]string
	in_the_way(from, dir, &there)
	if len(there) > 0 { complain("%s has files that a new game would write over, and nothing was written: %s", dir, strings.join(there[:], ", ")); return 1 }
	count := 0
	change :: proc(text: string, named: rawptr) -> string {
		named := (^Named)(named)
		title: strings.Builder // JSON and Odin have the same way of writing these
		for r in named.title { if r == '"' || r == '\\' do strings.write_byte(&title, '\\'); strings.write_rune(&title, r) }
		parts := strings.split(text, "GAME_NAME", context.allocator) // The game's name can have either word in it
		for &p in parts do p, _ = strings.replace_all(p, "GAME_TITLE", strings.to_string(title))
		return strings.join(parts, clean_name(named.name))
	}
	ok := copy_folder(from, dir, change, &named, &count)
	if !ok do return 1
	fmt.printfln("%s: %d files. `cheetah dev %s` runs it and follows your changes", dir, count, fmt.aprintf("\"%s\"", args[0]) if strings.contains_any(args[0], " &()'") else args[0])
	return 0
}

copy_folder :: proc(from, to: string, change: proc(text: string, about: rawptr) -> string, about: rawptr, count: ^int) -> bool {
	entries, err := os.read_all_directory_by_path(from, context.allocator)
	if err != nil { complain("%s can't be read: %v", from, err); return false }
	os.make_directory_all(to)
	for e in entries {
		source, target := join(from, e.name), join(to, e.name)
		if e.type == .Directory { if e.name != ".build" { copy_folder(source, target, change, about, count) or_return }; continue }
		if change == nil {
			if e2 := os.copy_file(target, source); e2 != nil { complain("%s can't be written: %v", target, e2); return false }
		} else {
			data, e2 := os.read_entire_file(source, context.allocator)
			if e2 != nil { complain("%s can't be read: %v", source, e2); return false }
			if os.write_entire_file(target, transmute([]u8)change(string(data), about)) != nil { complain("%s can't be written", target); return false }
		}
		count^ += 1
	}
	return true
}

// What `package` made, so that the next one replaces that and nothing else. `files` have a number each for what's in them
PACKED :: "cheetah-package.json"
Packed :: struct { name: string, files: map[string]string }

@(private)
number_of :: proc(path: string) -> (text: string, ok: bool) {
	data, err := os.read_entire_file(path, context.allocator)
	if err != nil do return
	defer delete(data)
	return fmt.aprintf("%x", hash.fnv64a(data)), true
}

// The whole game in a folder of its own, for others: the program with its view built in, the match, the assets. It's put
// together beside its place, and takes that when it's whole.
package_game :: proc(p: Project, args: []string) -> int {
	mode := Mode{release = true}
	target := join(p.build, "package", p.name)
	for i := 0; i < len(args); i += 1 {
		if args[i] != "-o" { complain("package doesn't take %s", args[i]); return 2 }
		if i + 1 == len(args) { complain("-o needs a folder"); return 2 }
		i += 1
		target = absolute(args[i])
	}
	if !has_view(p) { complain("%s has no view: %s isn't there, and a package is a program with one. `cheetah build --release` makes the match alone", p.name, join(p.dir, p.view)); return 1 }
	if !replaceable(p, target) || !check_all(p) || !ensure_native(p) do return 1
	start := time.tick_now()
	stage := fmt.aprintf("%s.cheetah-new-%d", target, os.get_pid())
	aside := fmt.aprintf("%s.cheetah-old-%d", target, os.get_pid())
	for path in ([]string{stage, aside}) do if os.exists(path) { complain("%s is in the way", path); return 1 }
	for try := 1; true; try += 1 {
		if e := os.make_directory_all(stage); e != nil && !os.is_dir(stage) { complain("%s can't be made: %v", stage, e); return 1 }
		before := look_at(p)
		changed, ok := fill_package(p, mode, stage)
		if ok && !changed do break
		os.remove_all(stage)
		if !ok && same_files(before, look_at(p)) do return 1 // What failed may have been half written
		if try == 4 { complain("the sources of %s change all the time: nothing was packaged", p.name); return 1 }
		fmt.println("a source changed while this was built: again")
	}
	files := make([dynamic]string)
	packed := Packed{name = p.name}
	whole := list_files(stage, "", &files)
	for f in files { ok: bool; packed.files[f], ok = number_of(join(stage, f)); whole &&= ok }
	text, err := json.marshal(packed, {pretty = true, sort_maps_by_key = true})
	if !whole do complain("%s can't be read", stage)
	if !whole || err != nil || !write_whole(join(stage, PACKED), string(text)) { os.remove_all(stage); return 1 }

	had := os.exists(target)
	if !replaceable(p, target) { os.remove_all(stage); return 1 } // Again: this took a while
	if had {
		if e := rename_folder(target, aside); e != nil { complain("%s can't be replaced: %v. Is the game running?", target, e); os.remove_all(stage); return 1 }
		if !replaceable(p, aside, target) { // It could still be written into until now
			if e := rename_folder(aside, target); e != nil do complain("what was in %s is in %s now: %v", target, aside, e)
			os.remove_all(stage)
			return 1
		}
	}
	if e := rename_folder(stage, target); e != nil {
		complain("%s can't be put in place: %v", target, e)
		if had do if back := rename_folder(aside, target); back != nil do complain("the last package is in %s now: %v", aside, back)
		os.remove_all(stage)
		return 1
	}
	if had do if e := os.remove_all(aside); e != nil do complain("the last package can't be removed from %s: %v", aside, e)
	fmt.printfln("%s: the program, its match and its assets, %d files, %s", target, len(files), took(start))
	return 0
}

// Windows refuses it while any file in it is open, and whatever guards the computer reads those that were just made
@(private)
rename_folder :: proc(from, to: string) -> (e: os.Error) {
	for try in 0 ..< 40 {
		if try > 0 do time.sleep(50 * time.Millisecond)
		if e = os.rename(from, to); e == nil do return
	}
	return
}

// Whether the folder isn't there, is empty, or has what an earlier package put in it and nothing else. `called`: how it's
// named, if it was moved
@(private)
replaceable :: proc(p: Project, folder: string, called := "") -> bool {
	target := called if called != "" else folder
	if !os.exists(folder) do return true
	if !os.is_dir(folder) { complain("%s is a file", target); return false }
	files := make([dynamic]string)
	if !list_files(folder, "", &files) { complain("%s can't be read", target); return false }
	if len(files) == 0 do return true
	packed: Packed
	data, err := os.read_entire_file(join(folder, PACKED), context.allocator)
	ours := err == nil && json.unmarshal(data, &packed) == nil && packed.name != ""
	any_known := false // A list of what isn't there says nothing
	if ours do for name, number in packed.files do if now, there := number_of(join(folder, name)); there && now == number { any_known = true; break }
	ours &&= any_known
	if ours && packed.name != p.name { complain("%s is a package of %s: give another folder with -o", target, packed.name); return false }
	if !ours { complain("%s has other files in it already, %s for one: give another folder with -o", target, files[0]); return false }
	for f in files {
		if f == PACKED do continue
		known, listed := packed.files[f]
		if !listed { complain("%s has %s, which no package put there: move it away, or give another folder with -o", target, f); return false }
		if now, ok := number_of(join(folder, f)); !ok || now != known { complain("%s was changed in %s since it was packaged: move it away, or give another folder with -o", f, target); return false }
	}
	return true
}

@(private)
list_files :: proc(folder, under: string, files: ^[dynamic]string) -> bool {
	entries, err := os.read_all_directory_by_path(folder, context.allocator)
	if err != nil do return false
	for e in entries {
		name := e.name if under == "" else join(under, e.name)
		if e.type != .Directory do append(files, name)
		else if !list_files(join(folder, e.name), name, files) do return false
	}
	return true
}

@(private)
fill_package :: proc(p: Project, mode: Mode, target: string) -> (changed, ok: bool) {
	sources := look_at(p)
	rules, lowered := lower(p)
	if !lowered do return
	folder, source := join(p.build, "match-package"), join(p.build, "purr-package")
	if !lower_for_others(p, rules, source) do return
	ran := run_quietly({p.purr, "unity", source, "-o", folder, "--distribution"}, p.dir)
	errors := translate(p, ran.err, ran_in = p.dir)
	if ran.code != 0 { if errors == 0 do tell("%s", ran.err); return }
	if !publish_match(p, folder, join(target, "match")) do return
	if !view_exported(p) || !make_program(p, mode, program_text(p, true, folder)) do return
	program := fmt.aprintf("%s%s", p.name, PROGRAM)
	if e := os.copy_file(join(target, program), made_program(p, true)); e != nil { complain("the program can't be copied: %v", e); return }
	if !put_library(p, target, true) do return
	count := 0
	assets := join(p.dir, p.assets)
	if os.is_dir(assets) && !copy_folder(assets, join(target, "assets"), nil, nil, &count) do return
	if !add_licenses(p, rules.purr_packages, join(target, "licenses")) do return
	return !same_files(sources, look_at(p)), true
}

// The lowered source again, for a library that says nothing of the folders on this machine
@(private)
lower_for_others :: proc(p: Project, rules: compiler.Result, folder: string) -> bool {
	told := rules
	told.lines = slice.clone_to_dynamic(rules.lines[:])
	for &l in told.lines {
		file := slashes(l.file)
		from := ""
		for f in ([]string{p.dir, p.frontend}) do if strings.has_prefix(file, fmt.tprintf("%s/", f)) { from = f; break }
		l.file = file[len(from) + 1:] if from != "" else filepath.base(file)
	}
	os.make_directory_all(folder)
	if !compiler.write_result(told, join(folder, "game.purr")) { complain("%s can't be written", folder); return false }
	listed := join(folder, "purr.packages")
	packages, err := os.read_entire_file(join(p.build, "purr/purr.packages"), context.allocator)
	if err == .Not_Exist { // Nor may one of an earlier build stay
		if e := os.remove(listed); e != nil && os.exists(listed) { complain("%s can't be removed: %v", listed, e); return false }
		return true
	}
	if err != nil { complain("%s can't be read: %v", join(p.build, "purr/purr.packages"), err); return false }
	if !compiler.write_if_new(listed, string(packages)) { complain("%s can't be written", listed); return false }
	return true
}

// The notices that have to go with a program which has this frontend, Cheetah, raylib or SDL3, and what they're made with in it, and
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
	if p.graphics == "sdl3" do put(to, "sdl3.txt", text_in(join(root, "vendor/sdl3/LICENSE.txt")) or_return) or_return
	else {
		put(to, "raylib.txt", text_in(join(root, "vendor/raylib/LICENSE")) or_return) or_return
		put(to, "raylib-parts.txt", text_in(join(p.frontend, "native/raylib-parts.txt")) or_return) or_return
	}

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

parse_number :: proc(s: string) -> (n: int, ok: bool) {
	if s == "" do return
	for c in s { if c < '0' || c > '9' do return; n = n * 10 + int(c - '0') }
	return n, true
}

// ------------------------------------------------------------------------------------------------- the programs it starts

// Whatever this program starts ends with it, however it ends
keep_children :: proc() {
	when ODIN_OS == .Windows {
		job := CreateJobObjectW(nil, nil)
		if job == nil do return
		limits: [144]u8
		(^u32)(&limits[16])^ = 0x2000 // JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE
		SetInformationJobObject(job, 9, &limits, size_of(limits))
		AssignProcessToJobObject(job, rawptr(~uintptr(0))) // This process, and those it starts from here on
	}
}

when ODIN_OS == .Windows {
	foreign import kernel32 "system:Kernel32.lib"
	@(default_calling_convention="system")
	foreign kernel32 {
		CreateJobObjectW         :: proc(attributes, name: rawptr) -> rawptr ---
		SetInformationJobObject  :: proc(job: rawptr, class: i32, info: rawptr, size: u32) -> b32 ---
		AssignProcessToJobObject :: proc(job, process: rawptr) -> b32 ---
	}
}
