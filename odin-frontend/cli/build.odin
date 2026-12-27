package cli

import "base:intrinsics"
import "core:dynlib"
import "core:fmt"
import "core:odin/ast"
import "core:odin/parser"
import "core:odin/tokenizer"
import "core:os"
import "core:path/filepath"
import "core:slice"
import "core:strings"
import "core:thread"
import "core:time"
import "../compiler"
import "cheetah:match"

_ :: dynlib // Not on Windows alone

Mode :: struct {
	release: bool, // Optimized, everything in one program
	level:   string, // -O0 to -O3, over the mode's own
}

@(private)
took :: proc(since: time.Tick) -> string { return fmt.aprintf("%.2f s", time.duration_seconds(time.tick_since(since))) }

// -------------------------------------------------------------------------- Cheetah's own C, for the native side of `sim`

NATIVE :: []string{"__cos", "__rem_pio2", "__rem_pio2_large", "__sin", "__tan", "acos", "asin", "atan", "atan2", "cos", "exp", "exp2", "log", "log10", "log2", "pow", "scalbn", "sin", "tan"}

// The procedures of `sim` that are Cheetah's own C (math, random numbers, numbers as text) are compiled for native code from
// the SDK's sources, once for each SDK.
ensure_native :: proc(p: Project) -> bool {
	folder := join(p.frontend, ".build/native")
	stamp := join(folder, "made-of")
	made_of := fmt.aprintf("%s\n%v\n%v\n%v", p.sdk_dir, newest(join(p.frontend, "native")), newest(join(p.sdk_dir, "src/engine/math64")), newest(join(p.sdk_dir, "include/purr")))
	there :: proc(folder, stamp, made_of: string) -> bool {
		old, err := os.read_entire_file(stamp, context.allocator)
		if err != nil || string(old) != made_of || !os.exists(join(folder, "cheetah_native.o")) do return false
		for name in NATIVE do if !os.exists(fmt.aprintf("%s/%s.o", folder, name)) do return false
		return true
	}
	if there(folder, stamp, made_of) do return true
	lock_build(p, .Native)
	defer unlock_build(.Native)
	if there(folder, stamp, made_of) do return true // Another did it meanwhile
	os.make_directory_all(folder)
	os.remove(stamp) // It says nothing of what's half made
	compile :: proc(p: Project, source, object: string) -> bool {
		ran := run_quietly({p.purr, "cc", "-c", "-O2", "-ffp-contract=off", "-I", join(p.sdk_dir, "include"), "-I", join(p.sdk_dir, "src/engine"), source, "-o", object})
		if ran.code != 0 do complain("%s doesn't compile:\n%s", source, ran.err)
		return ran.code == 0
	}
	if !compile(p, join(p.frontend, "native/native.c"), join(folder, "cheetah_native.o")) do return false
	for name in NATIVE do if !compile(p, fmt.aprintf("%s/src/engine/math64/%s.c", p.sdk_dir, name), fmt.aprintf("%s/%s.o", folder, name)) do return false
	return os.write_entire_file(stamp, transmute([]byte)made_of) == nil
}

// ------------------------------------------------------------------------------------------------------------ the match

// The simulation as Cheetah's library, in the folder that a program loads it from
build_match :: proc(p: Project, mode: Mode, to: string) -> bool {
	start := time.tick_now()
	result, ok := lower(p) // The one source that it's built from is what this wrote
	return ok && compile_match(p, mode, result, start) && publish_match(p, match_work(p, mode.release), to)
}

// What's left once it's lowered
compile_match :: proc(p: Project, mode: Mode, result: compiler.Result, start: time.Tick) -> bool {
	lowered := took(start)
	folder := match_work(p, mode.release)
	os.make_directory_all(folder)
	line := make([dynamic]string)
	append(&line, p.purr, "unity", join(p.build, "purr"), "-o", folder)
	if mode.level != "" do append(&line, mode.level)
	else if mode.release do append(&line, "--release")
	else do append(&line, "-O0")
	if !mode.release do append(&line, "--dev") // With what's marked so
	ran := run_quietly(line[:], p.dir)
	errors := translate(p, ran.err, ran_in = p.dir)
	if ran.code != 0 {
		if errors == 0 do tell("%s", ran.err)
		return false
	}
	fmt.printfln("simulation  %s (%s of it Odin): %d systems, %d variables checked against Odin's types", took(start), lowered, result.systems, result.checked)
	return true
}

// ---------------------------------------------------------------------------------------------------- the native programs

Raylib :: enum { None, Shared, Inside } // Whether what's built has raylib, and where from

odin_line :: proc(p: Project, command, folder: string, mode: Mode, more: ..string, program := false, raylib := Raylib.None) -> []string {
	line := make([dynamic]string)
	append(&line, p.odin, command, folder)
	append(&line, ..check_flags(p))
	if command != "check" do append(&line, "-o:speed" if mode.release else "-o:minimal")
	if command == "build" && !mode.release do append(&line, "-debug")
	// Cheetah's library asks Windows for files in the language of the machine, unless the program says it speaks UTF-8:
	// without this no game would run in a folder whose name has other letters
	when ODIN_OS == .Windows do if program do append(&line, fmt.aprintf("-resource:%s", join(p.frontend, "native/utf8.res")))
	if raylib != .None && p.graphics == "raylib" do append(&line, fmt.aprintf("-define:RAYLIB_SHARED=%v", raylib == .Shared)) // Odin warns of one that nothing asks for
	append(&line, ..more)
	return line[:]
}

// Runs Odin and passes on what it says
odin :: proc(line: []string) -> bool {
	ran := run_quietly(line)
	pass_on(ran.out)
	pass_on(ran.err)
	return ran.code == 0
}

// The simulation, the view and the program around them, built at the same time: they share the game's types, and are put in
// place together or not at all. Without `anyway` the simulation is only built if its sources aren't those of the one that's in
// place. `changed`: a source was written while they were built, so that they may be of different ones, and nothing was put in
// place.
build_pair :: proc(p: Project, mode: Mode, anyway, program: bool) -> (changed, ok: bool) {
	if !ensure_native(p) || !view_exported(p) do return
	start := time.tick_now()
	sources := look_at(p)
	to := match_folder(p, false)
	now, there := read_live(p)
	rules := anyway || !there || now.library != newest_number(to, "game-", LIBRARY) || now.sources != sources_of(p, sources, now.packages)
	all := Publication{build = p.build}
	defer drop(&all)
	if program && !stage_program(p, mode, &all) do return
	view := next_view(p)
	defer if !ok do drop_view(p, view)
	Work :: struct { line: []string, ran: Ran }
	begin :: proc(work: ^Work) -> ^thread.Thread { return thread.create_and_start_with_poly_data(work, proc(work: ^Work) { work.ran = run_quietly(work.line) }, context) }
	built, called := Work{line = view_line(p, mode, view)}, Work{line = calls_view(p)}
	if len(called.line) == 0 do return
	result: compiler.Result
	if rules {
		result = lower(p) or_return
		now = Live{sources = sources_of(p, sources, result.packages), packages = result.packages}
	}
	now.view, now.before = view, {}
	one, two := begin(&built), begin(&called)
	fine := !rules || compile_match(p, mode, result, start)
	for t in ([]^thread.Thread{one, two}) { thread.join(t); thread.destroy(t) }
	pass_on(built.ran.out)
	pass_on(built.ran.err)
	if built.ran.code == 0 && called.ran.code != 0 { pass_on(called.ran.out); pass_on(called.ran.err) } // Else it's the same again
	if !fine || built.ran.code != 0 || called.ran.code != 0 do return
	if !exports_view(join(p.build, view)) { complain("the library of %s has no cheetah_view for the program to call: `%s`", join(p.dir, p.view), EXPORT); return }
	fmt.printfln("view        %s", took(start))
	if rules {
		now.schema = stage_match(p, &all, match_work(p, false), to) or_return
		now.library = library_number(match_work(p, false), to)
	}
	if !stage_live(p, &all, now) do return
	if rules && !stage_library(&all, match_work(p, false), to) do return
	note_loads(p)
	if !same_files(sources, look_at(p)) do return true, false
	if !commit(&all) do return
	clear_match(to)
	clear_views(p)
	return false, true
}

// Again when a source was written meanwhile, as long as someone may be writing them
settled_build :: proc(p: Project, build: proc(p: Project, mode: Mode) -> (changed, ok: bool), mode: Mode) -> bool {
	config :: proc(p: Project) -> string { return string(os.read_entire_file(join(p.dir, "cheetah.json"), context.allocator) or_else nil) }
	was := config(p)
	for _ in 0 ..< 4 {
		before := look_at(p)
		changed, ok := build(p, mode)
		if !changed && (ok || same_files(before, look_at(p))) do return ok // What failed may have been half written
		if config(p) != was { complain("cheetah.json changed while this was built, and nothing was put in place: build again"); return false }
		fmt.println("a source changed while this was built: again")
	}
	complain("the sources of %s change all the time: nothing was put in place", p.name)
	return false
}

view_line :: proc(p: Project, mode: Mode, to: string) -> []string {
	return odin_line(p, "build", join(p.dir, p.view), mode, "-build-mode:shared", fmt.aprintf("-out:%s/%s", p.build, to),
		"-export-dependencies:json", fmt.aprintf("-export-dependencies-file:%s", join(p.build, "dependencies.json")), raylib = .Shared)
}

EXPORT :: "@(export) cheetah_view :: proc() -> app.View { return app.view(State, start, frame, stop) }"

// Whether the view has the procedure that a program finds it by. A library without it builds as well as any
view_exported :: proc(p: Project) -> bool {
	dir := join(p.dir, p.view)
	found, exported, renamed := false, false, false
	for d in declared_in(dir) do if d.name == "cheetah_view" {
		found = true
		for a in d.attributes { exported |= a == "export"; renamed |= a == "link_name" }
	}
	if exported && !renamed do return true
	if exported do complain("cheetah_view in %s is exported by another name, and the program looks for that one: `%s`", dir, EXPORT)
	else if found do complain("cheetah_view in %s isn't exported: `%s`", dir, EXPORT)
	else do complain("the view in %s has no `%s`", dir, EXPORT)
	return false
}

Declared :: struct { name: string, attributes: []string, of: string } // `of`: its package

// What the files of a folder declare at their top, as far as they can be read: whoever builds them says what's wrong with them
declared_in :: proc(dir: string) -> []Declared {
	result := make([dynamic]Declared)
	entries, err := os.read_all_directory_by_path(dir, context.allocator)
	if err != nil do return nil
	for e in entries {
		if e.type == .Directory || !strings.has_suffix(e.name, ".odin") do continue
		text, err2 := os.read_entire_file(join(dir, e.name), context.allocator)
		if err2 != nil do continue
		file := ast.File{src = string(text), fullpath = join(dir, e.name)}
		reader := parser.default_parser()
		quiet :: proc(pos: tokenizer.Pos, format: string, args: ..any) {}
		reader.err, reader.warn = quiet, quiet
		parser.parse_file(&reader, &file)
		from := len(result)
		for s in file.decls do add_declared(&result, s)
		for &d in result[from:] do d.of = file.pkg_name
	}
	return result[:]
}

@(private)
add_declared :: proc(result: ^[dynamic]Declared, s: ^ast.Stmt) {
	#partial switch d in s.derived_stmt {
	case ^ast.Value_Decl:
		attributes := make([dynamic]string)
		for a in d.attributes do for e in a.elems {
			named := e
			if f, is := e.derived_expr.(^ast.Field_Value); is do named = f.field
			if id, is := named.derived_expr.(^ast.Ident); is do append(&attributes, id.name)
		}
		for n in d.names do if id, is := n.derived_expr.(^ast.Ident); is do append(result, Declared{id.name, attributes[:], ""})
	case ^ast.When_Stmt:
		add_declared(result, d.body)
		if d.else_stmt != nil do add_declared(result, d.else_stmt)
	case ^ast.Block_Stmt: for inner in d.stmts do add_declared(result, inner)
	}
}

GENERATED :: "// Made by `cheetah`: changes here are lost.\n"

program_path :: proc(p: Project, release: bool) -> string {
	return fmt.aprintf("%s/%s%s%s", p.build, "release/" if release else "", p.name, PROGRAM)
}

// The program with the window. In development it loads the view and swaps it, and is only made again when something of its
// own changed; a release has the view built in. It's made in a folder of its own, and staged for where it's run.
stage_program :: proc(p: Project, mode: Mode, all: ^Publication) -> bool {
	start := time.tick_now()
	target := program_path(p, mode.release)
	made := made_program(p, mode.release)
	text := program_text(p, mode.release, match_work(p, true))
	stamp := made_of_file(target)
	if os.exists(target) && !is_program(target) { complain("%s is there already, and `cheetah` didn't make it: move it away, or give the game another \"name\" in cheetah.json", target); return false }
	if data, err := os.read_entire_file(symbols_of(target), context.allocator); err == nil && !strings.has_prefix(string(data), "Microsoft C/C++ MSF") { complain("%s is there already, and `cheetah` didn't make it: move it away", symbols_of(target)); return false }
	made_of := fmt.aprintf("%s\n%v\n%s\n%s", text, newest(join(p.frontend, "cheetah")), p.frontend, p.sdk_dir)
	if !mode.release && os.exists(target) do if old, err := os.read_entire_file(stamp, context.allocator); err == nil && string(old) == made_of do return true
	if !make_program(p, mode, text) do return false
	if !put_library(p, filepath.dir(target), mode.release) do return false
	if !mode.release do stage_gone(all, stamp) // What it says is of another program from here on
	if !stage_file(all, made, target, true) do return false
	if os.exists(symbols_of(made)) && !stage_file(all, symbols_of(made), symbols_of(target), true) do return false
	if !mode.release && !stage_text(all, stamp, made_of) do return false
	fmt.printfln("program     %s", took(start))
	return true
}

@(private)
symbols_of :: proc(program: string) -> string { return fmt.aprintf("%s.pdb", strings.trim_suffix(program, PROGRAM)) }
@(private)
made_of_file :: proc(program: string) -> string { return fmt.aprintf("%s.made-of", program) }

// Whether a file is a program that this made, by what each has in it: the name it finds its view by
@(private)
is_program :: proc(path: string) -> bool {
	data, err := os.read_entire_file(path, context.allocator)
	defer delete(data)
	return err == nil && strings.contains(string(data), "cheetah_view")
}

@(private)
program_text :: proc(p: Project, release: bool, library: string) -> string { // `library`: the folder of the match that a release goes with
	return fmt.aprintf("%spackage main\n\nimport \"core:os\"\nimport \"cheetah:app\"\nimport graphics \"cheetah:%s\"\n%s\nmain :: proc() {{ os.exit(app.run({{window = graphics.WINDOW, name = %q, title = %q, size = {{%d, %d}}, assets = %q, view = %s, library = %d}})) }}\n", GENERATED, p.graphics,
		fmt.aprintf("import view \"game:%s\"\n", p.view) if release else "", p.name, p.title, p.window.x, p.window.y, p.assets, "view.cheetah_view()" if release else "{}", match.library_mark(library) if release else 0)
}

@(private)
make_program :: proc(p: Project, mode: Mode, text: string) -> bool {
	made := made_program(p, mode.release)
	folder := filepath.dir(made)
	os.make_directory_all(folder)
	path := join(folder, "main.odin")
	if old, err := os.read_entire_file(path, context.allocator); err != nil || string(old) != text do if !write_whole(path, text) do return false
	return odin(odin_line(p, "build", folder, mode, fmt.aprintf("-out:%s", made),
		"-source-code-locations:filename" if mode.release else "-source-code-locations:normal", program = true, raylib = .Inside if mode.release else .Shared)) // One for others says nothing of the folders on this machine
}

@(private)
made_program :: proc(p: Project, release: bool) -> string { return fmt.aprintf("%s/gen/%s/%s%s", p.build, "release" if release else "main", p.name, PROGRAM) }

PROGRAM :: ".exe" when ODIN_OS == .Windows else ""

// A program that calls the view as the game's does, for Odin to check: a library with another cheetah_view builds as well.
// Empty when it can't be written.
@(private)
calls_view :: proc(p: Project) -> []string {
	folder := join(p.build, "gen/view_check")
	os.make_directory_all(folder)
	text := fmt.aprintf("%spackage main\n\nimport \"cheetah:app\"\nimport view \"game:%s\"\n\nmain :: proc() {{ called: proc() -> app.View = view.cheetah_view; _ = called }}\n", GENERATED, p.view)
	path := join(folder, "main.odin")
	if old, err := os.read_entire_file(path, context.allocator); err != nil || string(old) != text do if !write_whole(path, text) do return nil
	return odin_line(p, "check", folder, {})
}

// Whether the library has cheetah_view under that name. Nothing in it runs for that
exports_view :: proc(path: string) -> bool {
	when ODIN_OS == .Windows {
		data, err := os.read_entire_file(path, context.allocator)
		if err != nil do return false
		defer delete(data)
		whole :: proc(data: []u8, at: int, $T: typeid) -> int { return int(intrinsics.unaligned_load((^T)(&data[at]))) if at >= 0 && at + size_of(T) <= len(data) else 0 }
		pe := whole(data, 0x3C, u32)
		if whole(data, pe, u32) != 0x4550 || whole(data, pe + 24, u16) != 0x20B do return false
		sections, first := whole(data, pe + 6, u16), pe + 24 + whole(data, pe + 20, u16)
		// Where something that's loaded at an address is in the file
		place :: proc(data: []u8, first, sections, address: int) -> int {
			for i in 0 ..< sections {
				at := first + 40 * i
				from := whole(data, at + 12, u32)
				if address >= from && address < from + whole(data, at + 16, u32) do return address - from + whole(data, at + 20, u32)
			}
			return -1
		}
		exports := place(data, first, sections, whole(data, pe + 24 + 112, u32))
		if exports < 0 do return false
		names := place(data, first, sections, whole(data, exports + 32, u32))
		NAME :: "cheetah_view"
		for i in 0 ..< whole(data, exports + 24, u32) {
			at := place(data, first, sections, whole(data, names + 4 * i, u32))
			if at > 0 && at + len(NAME) < len(data) && string(data[at:][:len(NAME)]) == NAME && data[at + len(NAME)] == 0 do return true
		}
		return false
	} else {
		library, loaded := dynlib.load_library(path)
		if !loaded do return false
		_, found := dynlib.symbol_address(library, "cheetah_view")
		dynlib.unload_library(library)
		return found
	}
}

// The graphics library, beside the programs that load it: the view's own and the program around it have to share one. A release
// has raylib in it, and SDL3 never is
put_library :: proc(p: Project, folder: string, release: bool) -> bool {
	when ODIN_OS != .Windows do return true
	if release && p.graphics == "raylib" do return true
	name := "SDL3.dll" if p.graphics == "sdl3" else "raylib.dll"
	from := join(slashes(strings.trim_space(run_quietly({p.odin, "root"}).out)), "vendor/sdl3" if p.graphics == "sdl3" else "vendor/raylib/windows", name)
	to := join(slashes(folder), name)
	if there, known := number_of(to); known do if wanted, is := number_of(from); is && wanted == there do return true // Another Odin has another
	os.make_directory_all(folder)
	if e := os.copy_file(to, from); e != nil { complain("%s can't be copied to %s: %v", from, to, e); return false }
	return true
}

has_view :: proc(p: Project) -> bool { return os.is_dir(join(p.dir, p.view)) }

// Checks everything without building it: the simulation's rules, then the native packages
check_all :: proc(p: Project) -> bool {
	start := time.tick_now()
	result, ok := lower(p)
	if !ok do return false
	line := []string{p.purr, "schedule", join(p.build, "purr"), "--write", join(p.build, "schedule.txt")}
	ran := run_quietly(line, p.dir)
	errors := translate(p, ran.err, ran_in = p.dir)
	if ran.code != 0 {
		if errors == 0 do tell("%s", ran.err)
		return false
	}
	packages := 1
	if has_view(p) { // As a release has it
		if !view_exported(p) do return false
		called := calls_view(p)
		if len(called) == 0 || !check_native(p, called, result) do return false
		packages += 1
	}
	{ // What the game sends its commands with, which nothing may use yet
		folder := join(p.build, "gen/commands")
		if !odin(odin_line(p, "check", folder, {}, "-no-entry-point")) do return false
	}
	if dir := join(p.dir, p.tests); has_sources(dir) {
		if !check_native(p, odin_line(p, "check", dir, {}, "-no-entry-point"), result) do return false
		packages += 1
	}
	fmt.printfln("%s is fine: %d systems, %d variables checked against Odin's types, %d packages, %s", p.name, result.systems, result.checked, packages, took(start))
	return true
}

// A simulation that has no view. A program that was built when it had one would find a match that isn't its own: it goes
build_alone :: proc(p: Project, mode: Mode) -> (changed, ok: bool) {
	start := time.tick_now()
	sources := look_at(p)
	result := lower(p) or_return
	if !compile_match(p, mode, result, start) do return
	all := Publication{build = p.build}
	defer drop(&all)
	from, to := match_work(p, mode.release), match_folder(p, mode.release)
	if _, staged := stage_match(p, &all, from, to); !staged do return
	program := program_path(p, mode.release)
	for path in ([]string{program, symbols_of(program), made_of_file(program), live_file(p) if !mode.release else ""}) {
		if path != "" && os.exists(path) && (path != program && path != symbols_of(program) || is_program(program)) do stage_gone(&all, path)
	}
	if !stage_library(&all, from, to) do return
	if !same_files(sources, look_at(p)) do return true, false
	if !commit(&all) do return
	clear_match(to)
	return false, true
}

build_all :: proc(p: Project, mode: Mode) -> bool {
	if !ensure_native(p) do return false
	if !has_view(p) do return settled_build(p, build_alone, mode)
	if !mode.release do return settled_build(p, proc(p: Project, mode: Mode) -> (changed, ok: bool) { return build_pair(p, mode, true, true) }, mode)
	return settled_build(p, proc(p: Project, mode: Mode) -> (changed, ok: bool) {
		start := time.tick_now()
		sources := look_at(p)
		result := lower(p) or_return
		if !view_exported(p) || !compile_match(p, mode, result, start) do return
		all := Publication{build = p.build}
		defer drop(&all)
		from, to := match_work(p, true), match_folder(p, true)
		if !stage_program(p, mode, &all) do return
		if _, staged := stage_match(p, &all, from, to); !staged || !stage_library(&all, from, to) do return
		if !same_files(sources, look_at(p)) do return true, false
		if !commit(&all) do return
		clear_match(to)
		return false, true
	}, mode)
}

// When anything in a folder last changed
newest :: proc(folder: string) -> (last: time.Time) {
	entries, err := os.read_all_directory_by_path(folder, context.allocator)
	if err != nil do return
	for e in entries {
		if strings.has_prefix(e.name, ".") do continue
		at := newest(join(folder, e.name)) if e.type == .Directory else e.modification_time
		if time.diff(last, at) > 0 do last = at
	}
	return
}

// --------------------------------------------------------------------------------------------------------------- tests

has_sources :: proc(dir: string) -> bool {
	files, err := os.read_all_directory_by_path(dir, context.temp_allocator)
	if err == nil do for f in files do if strings.has_suffix(f.name, ".odin") do return true
	return false
}

run_tests :: proc(p: Project, mode: Mode, args: []string) -> int {
	match.only_this_machine()
	dir := join(p.dir, p.tests)
	if !has_sources(dir) { complain("%s has no tests: %s has no .odin file", p.name, dir); return 1 }
	names, flags := make([dynamic]string), make([dynamic]string)
	for a in args do append(&flags if strings.has_prefix(a, "-") else &names, a)
	known := make([dynamic]string)
	of, draws := "", false
	for d in declared_in(dir) { of = d.of; for a in d.attributes do if a == "test" do append(&known, d.name) }
	if len(known) == 0 { complain("%s has no tests: nothing in it has @(test)", dir); return 1 }
	for f in flags { // It's by these lines that a test is known to have run
		level := strings.trim_prefix(f, "-define:ODIN_TEST_LOG_LEVEL=")
		if strings.has_prefix(f, "-define:ODIN_TEST_LOG_STATE_CHANGES=") || level != f && level != "debug" && level != "info" { complain("%s doesn't go with `cheetah test`, which reads there which tests ran", f); return 2 }
	}
	for &n in names { // Odin's own runner takes a name that nothing has for a test that's fine
		there := false
		for k in known do if n == k || n == fmt.aprintf("%s.%s", of, k) { there = true; n = fmt.aprintf("%s.%s", of, k); break }
		if !there { complain("%s has no test %s. It has %s", dir, n, strings.join(known[:], ", ")); return 1 }
	}
	entries, _ := os.read_all_directory_by_path(dir, context.allocator)
	for e in entries do if text, err := os.read_entire_file(join(dir, e.name), context.allocator); err == nil do draws |= strings.contains(string(text), "vendor:raylib") || strings.contains(string(text), fmt.aprintf("/%s\"", p.view)) || strings.contains(string(text), fmt.aprintf(":%s\"", p.view))
	if !ensure_native(p) || !put_library(p, p.build, false) || !build_match(p, mode, tests_match(p)) do return 1
	unlock_build()
	start := time.tick_now()
	line := make([dynamic]string)
	append(&line, ..odin_line(p, "test", dir, mode, fmt.aprintf("-out:%s/tests.exe", p.build), "-define:ODIN_TEST_THREADS=1", "-define:ODIN_TEST_FANCY=false",
		fmt.aprintf("-define:CHEETAH_MATCH=%s", tests_match(p)), fmt.aprintf("-define:CHEETAH_GAME=%s", p.dir), program = true, raylib = .Shared if draws else .None)) // They import the view
	append(&line, ..flags[:])
	if len(names) > 0 do append(&line, fmt.aprintf("-define:ODIN_TEST_NAMES=%s", strings.join(names[:], ",")))
	// Odin's runner is as content with a test that a `when` leaves out as with one that's fine
	append(&line, "-define:ODIN_TEST_LOG_STATE_CHANGES=true")
	left := make(map[string]bool)
	for name in (names[:] if len(names) > 0 else known[:]) do left[name[strings.last_index_byte(name, '.') + 1:]] = true
	wanted := len(left)
	code := run_heard(line[:], &left, proc(line: string, left: ^map[string]bool) -> bool {
		at, ends := strings.index(line, "Test #"), strings.index(line, " changed state to ")
		if at < 0 || ends < at do return false
		name := line[at:ends]
		delete_key(left, name[strings.last_index_byte(name, '.') + 1:])
		return true
	})
	if code == 0 && len(left) > 0 {
		out, _ := slice.map_keys(left, context.allocator)
		slice.sort(out)
		complain("not run, as a `when` leaves %s out: %s", "it" if len(out) == 1 else "them", strings.join(out, ", "))
		if len(names) > 0 || len(left) == wanted do code = 1
	}
	fmt.printfln("tests       %s", took(start))
	return code
}

// ------------------------------------------------------------------------------------------------------------ arguments

take_mode :: proc(args: []string) -> (mode: Mode, rest: []string) {
	others := make([dynamic]string)
	for a in args {
		switch a {
		case "--release": mode.release = true
		case "-O0", "-O1", "-O2", "-O3": mode.level = a
		case: append(&others, a)
		}
	}
	return mode, others[:]
}

