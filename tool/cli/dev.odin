package cli

import "core:fmt"
import "core:mem"
import "core:mem/virtual"
import "core:os"
import "core:slice"
import "core:strings"
import "core:time"


// Runs the game and builds what changes: the running program takes each new simulation and view in, and goes on. What
// doesn't build is said here and in the window, and the last that did goes on. A game that stopped by a fault begins again
// after the next change.
dev :: proc(p: Project, mode: Mode, args: []string) -> int {
	args := args
	args = near(args)
	if !has_view(p) { complain("%s has no view: %s isn't there", p.name, join(p.dir, VIEW)); return 1 }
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
