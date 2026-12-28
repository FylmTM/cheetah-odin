package build

import "../compiler"
import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:strconv"
import "core:strings"

// Checks the rules, by Odin's own check and by what a match can have, and writes them as Purr's source:
// <out>/purr/game.purr. <out>/gen/commands gets the package that sends their commands.
translate :: proc(r: ^Rules) -> bool {
	collections := make(map[string]string)
	for name, path in r.collections do collections[name] = path
	collections["cheetah"] = join(r.home, "cheetah")
	c := compiler.make_compiler(r.folder, collections)
	if len(c.errors) > 0 {
		take_errors(r, c)
		return false
	}

	command := make([dynamic]string)
	append(&command, r.odin, "check", r.folder, "-no-entry-point", "-max-error-count:200")
	append(&command, ..odin_flags(r^))
	files := make([dynamic]string)
	for pkg in c.ordered {
		if !pkg.api {
			for f in pkg.files do append(&files, f.path)
		}
	}
	compiler.take_export(c, semantics(r, command[:], files[:], join(r.out, "semantics.json")) or_return)

	folder := source_folder(r^)
	c.lowered_to = folder
	ok: bool
	if r.translated, ok = compiler.compile(c); !ok {
		take_errors(r, c)
		return false
	}
	names := compiler.names_text(c)
	// What `match.names_file` finds
	r.purr_source = fmt.aprintf("%s\nstruct %s {{ bool none; }}\n", r.purr_source, compiler.names_mark(names))
	write_source(r, folder) or_return
	if !compiler.write_if_new(join(folder, "names.json"), names) {
		complain(r, "%s can't be written", folder)
		return false
	}
	if !compiler.write_commands(c, join(generated(r^), "commands")) {
		if len(c.errors) > 0 {
			take_errors(r, c)
		} else {
			complain(r, "%s/commands can't be written", generated(r^))
		}
		return false
	}
	return true
}

@(private)
source_folder :: proc(r: Rules) -> string {return join(r.out, "purr")}

// Purr's source as Cheetah's compiler takes it. `anonymous`: it says nothing of this machine's folders, for a library
// that others get
@(private)
write_source :: proc(r: ^Rules, folder: string, anonymous := false) -> bool {
	source := r.translated
	if anonymous {
		source.lines = make([dynamic]compiler.Pos, 0, len(r.lines))
		for l in r.lines {
			l := l
			l.file = filepath.base(l.file)
			append(&source.lines, l)
		}
	}
	os.make_directory_all(folder)
	if !compiler.write_result(source, join(folder, "game.purr")) {
		complain(r, "%s can't be written", folder)
		return false
	}
	listed := join(folder, "purr.packages")
	if r.purr_packages == "" {
		if e := os.remove(listed); e != nil && os.exists(listed) {
			complain(r, "%s can't be removed: %v", listed, e)
			return false
		}
		return true
	}
	// Cheetah ends a package's path at a space or a `#`. The way from here may have none
	lines := strings.split_lines(r.purr_packages)
	for &l in lines {
		if strings.contains_any(l, "/") && strings.contains_any(l, " \t#") {
			near, err := filepath.rel(folder, l, context.allocator)
			if err != nil || strings.contains_any(near, " \t#") {
				complain(r, "Cheetah can't have a space or a # in the path of a package: %s", l)
				return false
			}
			l = slashes(near)
		}
	}
	if !compiler.write_if_new(listed, strings.join(lines, "\n")) {
		complain(r, "%s can't be written", listed)
		return false
	}
	return true
}

// Whether Cheetah's compiler takes the rules too, without building them. It says which systems run at the same time:
// <out>/schedule.txt
check :: proc(r: ^Rules) -> bool {
	ran := run({r.purr, "schedule", source_folder(r^), "--write", join(r.out, "schedule.txt")}, r.out)
	return take_purr(r, ran)
}

// Runs Odin's check, and gives what it says each name in these files stands for. A command line has an end, so for many
// files it runs more than once
@(private)
semantics :: proc(r: ^Rules, command, files: []string, path: string) -> (all: compiler.Export, ok: bool) {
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
		ran := run(line[:])
		// It says the same each time
		if from == 0 || ran.code != 0 {
			take_messages(r, ran.out)
			take_messages(r, ran.err)
		}
		if ran.code != 0 do return
		if !compiler.add_export(&all, path) {
			complain(r, "Odin wrote no %s: is it dev-2026-12 or later?", path)
			return
		}
		if len(files) == 0 do break
	}
	return all, true
}

@(private)
take_errors :: proc(r: ^Rules, c: ^compiler.Compiler) {
	for e in c.errors {
		error_in(r, e.pos.file, e.pos.line, e.pos.column, "%s", e.text)
		source_line(r, c, e.pos)
		if e.note != "" do note(r, "%s", e.note)
	}
}

@(private)
source_line :: proc(r: ^Rules, c: ^compiler.Compiler, pos: compiler.Pos) {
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
		note(r, "%s%s%s", "... " if from > 0 else "", text, " ..." if to < len(l) else "")
		return
	}
}

// Style advice about Purr that nobody wrote says nothing about the Odin it came from
@(private = "file")
STYLE := []string {
	"is never used",
	"never written",
	"is unused",
	"is never read",
	"never changes",
	"is never sent",
	"isn't used",
	"is always",
	"never spawned",
	"does nothing",
	"unreachable",
	"never runs",
	"never heard",
	"nothing sends",
	"is only written",
}

// Takes what Cheetah's compiler printed apart. The map beside the source has given its messages their Odin lines
// already. Not ok when it failed
@(private)
take_purr :: proc(r: ^Rules, ran: Ran, ran_in := "") -> bool {
	began, errors := len(r.messages), 0
	skipping := false
	said := make(map[string]bool, context.temp_allocator) // It says one more than once, for each procedure that has it
	rest := ran.err
	for l in strings.split_lines_iterator(&rest) {
		t := strings.trim_space(l)
		if t == "" do continue
		is_error, is_warning := strings.index(l, "): error: "), strings.index(l, "): warning: ")
		if at := max(is_error, is_warning); at > 0 {
			open := strings.last_index_byte(l[:at], '(')
			message := l[at + len("): error: " if is_error > 0 else "): warning: "):]
			skipping = said[l]
			if is_error < 0 {
				for s in STYLE {
					if strings.contains(message, s) do skipping = true
				}
			}
			if skipping do continue
			said[l] = true
			place := l[open + 1:at]
			comma := strings.index_any(place, ",:")
			line, _ := strconv.parse_int(place[:comma] if comma > 0 else place, 10)
			column, _ := strconv.parse_int(place[comma + 1:], 10)
			file := slashes(l[:open])
			if !strings.contains(file, ":") && !strings.has_prefix(file, "/") {
				file = absolute(join(ran_in if ran_in != "" else r.out, file))
			}
			error_in(r, file, line, column, "Cheetah: %s", message)
			if is_error > 0 {
				errors += 1
			} else {
				r.messages[len(r.messages) - 1].severity = .Warning
			}
			continue
		}
		if strings.contains(l, "game.purr:") && strings.contains(l, ": warning: ") {
			skipping = true
			continue
		}
		// Of a line that comes from none in Odin
		if strings.contains(l, "game.purr:") && strings.contains(l, ": error: ") {
			skipping = false
			errors += 1
			complain(r, "%s", t)
			continue
		}
		if strings.has_prefix(t, "purr: ") {
			skipping = false
			if strings.contains(t, "error") || strings.contains(t, "fail") || strings.contains(t, "can't") {
				complain(r, "%s", t)
				errors += 1
			}
			continue
		}
		if skipping || len(r.messages) == began do continue
		// The source, and hints below it
		bar := strings.index_byte(t, '|')
		if bar == 0 do continue
		if bar > 0 {
			if _, number := strconv.parse_int(strings.trim_space(t[:bar])); number {
				note(r, "%s", strings.trim_space(t[bar + 1:]))
				continue
			}
		}
		note(r, "%s", strings.trim_prefix(strings.trim_space(t[1:]), "note: ") if strings.has_prefix(t, "= ") else t)
	}
	if ran.code != 0 && errors == 0 {
		complain(r, "Cheetah's compiler ended with %d: %s", ran.code, strings.trim_space(ran.err))
	}
	return ran.code == 0
}
