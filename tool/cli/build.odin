// The match, the view and the program, built together
package cli

import "core:fmt"
import "core:os"
import "core:thread"
import "core:time"
import "../../frontend/compiler"

Mode :: struct {
	release: bool, // Optimized, everything in one program
	level:   string, // -O0 to -O3, over the mode's own
}

@(private)
took :: proc(since: time.Tick) -> string { return fmt.aprintf("%.2f s", time.duration_seconds(time.tick_since(since))) }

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

odin_line :: proc(p: Project, command, folder: string, mode: Mode, more: ..string, program := false, linked := Linked.None) -> []string {
	line := make([dynamic]string)
	append(&line, p.odin, command, folder)
	append(&line, ..check_flags(p))
	if command != "check" do append(&line, "-o:speed" if mode.release else "-o:minimal")
	if command == "build" && !mode.release do append(&line, "-debug")
	// Cheetah's library asks Windows for files in the language of the machine, unless the program says it speaks UTF-8:
	// without this no game would run in a folder whose name has other letters
	when ODIN_OS == .Windows do if program do append(&line, fmt.aprintf("-resource:%s", join(p.home, "frontend/native/utf8.res")))
	if linked != .None && p.engine.define != "" do append(&line, fmt.aprintf("-define:%s=%v", p.engine.define, linked == .Shared)) // Odin warns of one that nothing asks for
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
	if !exports_view(join(p.build, view)) { complain("the library of %s has no cheetah_view for the program to call: `%s`", join(p.dir, VIEW), EXPORT); return }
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
	return odin_line(p, "build", join(p.dir, VIEW), mode, "-build-mode:shared", fmt.aprintf("-out:%s/%s", p.build, to),
		"-export-dependencies:json", fmt.aprintf("-export-dependencies-file:%s", join(p.build, "dependencies.json")), linked = .Shared)
}

has_view :: proc(p: Project) -> bool { return os.is_dir(join(p.dir, VIEW)) }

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
