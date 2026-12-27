package cli

import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:strconv"
import "core:strings"
import "core:time"
import "../../frontend/compiler"

ATTRIBUTES :: "purr,with,data,simulation,waits,component,sparse,singleton,event,shown,input,scene,prefab,number,row,initial,settings,system,after,before,stage,fixed,on,each,field,command,channel,unordered,secret,task,sample,sanitize,extrapolate,prepare,dev"

check_flags :: proc(p: Project) -> []string {
	flags := make([dynamic]string)
	append(&flags, fmt.aprintf("-collection:cheetah=%s/frontend/cheetah", p.home), fmt.aprintf("-collection:%s=%s", p.engine_name, p.engine_dir), fmt.aprintf("-collection:game=%s", p.dir), fmt.aprintf("-collection:gen=%s/gen", p.build), fmt.aprintf("-custom-attribute:%s", ATTRIBUTES), "-max-error-count:200", "-integer-division-by-zero:zero") // As a match divides
	return flags[:]
}

Said :: struct { errors, warnings: int }

// Checks the simulation and lowers it to Purr. ok is false when anything was wrong, and it has been said.
lower :: proc(p: Project) -> (result: compiler.Result, ok: bool) {
	for again := 1; ; again += 1 {
		c: ^compiler.Compiler
		result, c, ok = lower_once(p)
		if !ok && c != nil && again < 10 && written_since(c) { fmt.println("a source changed while this was checked: again"); continue }
		if !ok && c != nil && len(c.errors) > 0 do say_errors(c)
		return
	}
}

// Whether what the frontend read is no longer there: Odin's check, which reads the files for itself, may have seen others
@(private="file")
written_since :: proc(c: ^compiler.Compiler) -> bool {
	for pkg in c.ordered do if !pkg.api {
		for f in pkg.files {
			now, err := os.read_entire_file(f.path, context.allocator)
			defer delete(now)
			if err != nil || string(now) != f.tree.src do return true
		}
		for path in pkg.blank do if now, err := os.read_entire_file(path, context.allocator); err != nil || strings.trim_space(string(now)) != "" do return true
	}
	for e in c.errors do if strings.has_prefix(e.text, "can't be read") && os.is_file(e.pos.file) do if _, err := os.read_entire_file(e.pos.file, context.allocator); err == nil do return true // An editor was at it
	return false
}

@(private="file")
lower_once :: proc(p: Project) -> (result: compiler.Result, c: ^compiler.Compiler, ok: bool) {
	dir := rules_folder(p)
	if !os.is_dir(dir) { complain("%s has no simulation: %s isn't there", p.name, dir); return }
	collections := make(map[string]string)
	collections["cheetah"] = join(p.home, "frontend/cheetah")
	collections["game"] = p.dir
	c = compiler.make_compiler(dir, collections)
	if len(c.errors) > 0 do return

	command := make([dynamic]string)
	append(&command, p.odin, "check", dir, "-no-entry-point")
	append(&command, ..check_flags(p))
	files := make([dynamic]string)
	for pkg in c.ordered do if !pkg.api do for f in pkg.files do append(&files, f.path)
	export := semantics(command[:], files[:], join(p.build, "semantics.json")) or_return
	compiler.take_export(c, export)

	folder := join(p.build, "purr")
	c.lowered_to = folder
	result, ok = compiler.compile(c, p.title)
	if !ok do return
	os.make_directory(folder)
	names := compiler.names_text(c)
	result.purr = fmt.aprintf("%s\nstruct %s {{ bool none; }}\n", result.purr, compiler.names_mark(names)) // What `match.names_file` finds
	if !compiler.write_result(result, join(folder, "game.purr")) { complain("%s can't be written", folder); return result, c, false }
	listed := join(folder, "purr.packages")
	if result.purr_packages == "" {
		if e := os.remove(listed); e != nil && os.exists(listed) { complain("%s can't be removed: %v", listed, e); return result, c, false }
	}
	else if packages, named := package_lines(p, folder, result.purr_packages); !named do return result, c, false
	else if !compiler.write_if_new(listed, packages) { complain("%s can't be written", listed); return result, c, false }
	gen := join(p.build, "gen/commands")
	if !compiler.write_if_new(join(folder, "names.json"), names) || !compiler.write_commands(c, gen) do return result, c, false
	return result, c, true
}

// Runs Odin's check, and gives what it says each name in these files stands for. A command line has an end, so for many files it
// runs more than once
semantics :: proc(command, files: []string, path: string) -> (all: compiler.Export, ok: bool) {
	MOST :: 30000 // Letters that Windows starts a program with, and some to spare
	defer os.remove(path)
	for next := 0; next < len(files) || next == 0; {
		os.remove(path)
		line := make([dynamic]string)
		append(&line, ..command)
		append(&line, "-export-semantics:json", fmt.aprintf("-export-semantics-file:%s", path))
		length := 0
		for a in line do length += len(a) + 3
		from := next
		for next < len(files) {
			a := fmt.aprintf("-export-semantics-for:%s", files[next])
			length += len(a) + 3
			if length > MOST && next > from do break
			append(&line, a)
			next += 1
		}
		ran := run_quietly(line[:])
		if from == 0 || ran.code != 0 { pass_on(ran.out); pass_on(ran.err) } // It says the same each time
		if ran.code != 0 do return
		if !compiler.add_export(&all, path) { complain("Odin wrote no %s: is it dev-2026-12 or later?", path); return }
		if len(files) == 0 do break
	}
	return all, true
}

// Cheetah ends a package's path at a space or a `#`. One with such in it is said from here, or copied to a name without
@(private="file")
package_lines :: proc(p: Project, folder, packages: string) -> (text: string, ok: bool) {
	lines := strings.split_lines(packages)
	for &l, i in lines do if strings.contains_any(l, "/") && strings.contains_any(l, " \t#") {
		if near, err := filepath.rel(folder, l, context.allocator); err == nil && !strings.contains_any(near, " \t#") { l = slashes(near); continue }
		own := join(p.build, fmt.aprintf("package-%d", i + 1))
		if e := os.remove_all(own); e != nil && os.exists(own) { complain("%s can't be written over: %v", own, e); return "", false }
		if !stands_alone(l) do return "", false
		count := 0
		if !copy_folder(l, own, nil, nil, &count) do return "", false
		l = fmt.aprintf("../package-%d", i + 1)
	}
	return strings.join(lines, "\n"), true
}

// Whether a package can be copied somewhere else: it names none by its path
stands_alone :: proc(folder: string) -> bool {
	needs, err := os.read_entire_file(join(folder, "purr.packages"), context.allocator)
	if err != nil do return true
	for line in strings.split_lines(string(needs)) do if strings.contains_any(strings.split(line, "#")[0], "/\\") {
		complain("%s needs a package by its path, and Cheetah can't have the letters in %s: rename the folder", folder, folder)
		return false
	}
	return true
}

say_errors :: proc(c: ^compiler.Compiler) {
	for e in c.errors {
		tell("%s(%d:%d) Error: %s", e.pos.file, e.pos.line, e.pos.column, e.text)
		source_line(c, e.pos)
		if e.note != "" do tell("\t%s", e.note)
	}
}

source_line :: proc(c: ^compiler.Compiler, pos: compiler.Pos) {
	f := compiler.source_of(c, pos)
	if f == nil do return
	src := f.tree.src
	for i := 1; true; i += 1 {
		l := strings.split_lines_iterator(&src) or_break
		if i != pos.line do continue
		// A long line around the place, as Odin shows it
		from := max(0, pos.column - 60) if len(l) > 120 else 0
		to := min(len(l), from + 120)
		text := strings.trim_space(l[from:to])
		tell("\t%s%s%s", "... " if from > 0 else "", text, " ..." if to < len(l) else "")
		return
	}
}

// Style advice about Purr that nobody wrote says nothing about the Odin it came from
STYLE := []string{"is never used", "never written", "is unused", "is never read", "never changes", "is never sent", "isn't used", "is always", "never spawned", "does nothing",
	"unreachable", "never runs", "never heard", "nothing sends", "is only written"}

// Prints Cheetah's own errors and warnings as Odin prints its own. The map beside the lowered source has given them their
// Odin lines already. Gives how many errors there were.
translate :: proc(p: Project, text: string, all := false, ran_in := "") -> int {
	errors := 0
	skipping := false
	rest := text
	said := make(map[string]bool, context.temp_allocator) // It says one more than once, for each procedure that has it
	for l in strings.split_lines_iterator(&rest) {
		t := strings.trim_space(l)
		if t == "" do continue
		is_error, is_warning := strings.index(l, "): error: "), strings.index(l, "): warning: ")
		if is_error < 0 && is_warning < 0 {
			if at := strings.index(l, ": error: "); at > 0 && strings.contains(l, "game.purr:") { errors += 1; skipping = false; tell("%s", l); continue }
			if strings.contains(l, "game.purr:") && strings.contains(l, ": warning: ") { skipping = !all; if all do tell("%s", l); continue }
		}
		if at := max(is_error, is_warning); at > 0 {
			open := strings.last_index_byte(l[:at], '(')
			message := l[strings.index(l[at:], ": ") + at + 2:]
			message = message[strings.index(message, ": ") + 2:]
			skipping = false
			if is_error < 0 && !all do for s in STYLE do if strings.contains(message, s) do skipping = true
			if skipping do continue
			if is_error > 0 do errors += 1
			path := slashes(l[:open])
			if !strings.contains(path, ":") && !strings.has_prefix(path, "/") { // From the folder that it ran in, this program's own unless it says so
				whole, err := os.get_absolute_path(path if ran_in == "" else join(ran_in, path), context.temp_allocator)
				if err == nil do path = slashes(whole)
			}
			if said[l] { skipping = true; continue }
			said[l] = true
			place, _ := strings.replace(l[open + 1:at], ",", ":", 1)
			tell("%s(%s) %s: Cheetah: %s", path, place, "Error" if is_error > 0 else "Warning", message)
			continue
		}
		if strings.has_prefix(t, "purr: ") {
			skipping = false
			if strings.contains(t, "error") || strings.contains(t, "fail") || strings.contains(t, "can't") { tell("%s", t); errors += 1 }
			continue
		}
		bar := strings.index_byte(t, '|')
		if bar == 0 do continue
		if bar > 0 do if _, number := strconv.parse_int(strings.trim_space(t[:bar])); number { if !skipping do tell("\t%s", strings.trim_space(t[bar + 1:])); continue }
		if strings.has_prefix(t, "= ") { if !skipping do tell("\t%s", strings.trim_prefix(strings.trim_space(t[1:]), "note: ")); continue }
		if !skipping do tell("%s", l)
	}
	return errors
}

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
	if dir := join(p.dir, TESTS); has_sources(dir) {
		if !check_native(p, odin_line(p, "check", dir, {}, "-no-entry-point"), result) do return false
		packages += 1
	}
	fmt.printfln("%s is fine: %d systems, %d variables checked against Odin's types, %d packages, %s", p.name, result.systems, result.checked, packages, took(start))
	return true
}
