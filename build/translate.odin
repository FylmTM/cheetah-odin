// From rules in Odin to Purr's source: Odin checks them first, the `compiler` package translates them, and the result
// is written for Cheetah's compiler.
package build

import "../compiler"
import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:strings"

// Checks the rules, by Odin's own check and by what a match can have, and writes them as Purr's source:
// <out>/purr/game.purr. <out>/gen/commands gets the package that sends their commands.
translate :: proc(r: ^Rules) -> bool {
	collections := make(map[string]string)
	for name, path in r.collections do collections[name] = path
	collections["cheetah"] = join(r.home, "packages")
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
	compiler.take_export(c, semantics(r, command[:], files[:]) or_return)

	folder := source_folder(r^)
	ok: bool
	if r.translated, ok = compiler.compile(c); !ok {
		take_errors(r, c)
		return false
	}
	names := compiler.names_text(c)
	// What `match.names_file` finds
	r.purr_source = fmt.aprintf("%s\nstruct %s {{ bool none; }}\n", r.purr_source, compiler.names_mark(names))
	write_source(r, folder) or_return
	if !write_names(folder, compiler.names_file(names), names) {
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

// Of the names there's only the file that goes with the rules beside it
@(private = "file")
write_names :: proc(folder, name, text: string) -> bool {
	entries, _ := os.read_all_directory_by_path(folder, context.allocator)
	for e in entries {
		number, end := strings.trim_prefix(e.name, "names-"), ".json"
		if e.name == name || len(number) != 16 + len(end) || number == e.name || number[16:] != end do continue
		if strings.trim_left(number[:16], "0123456789abcdef") == "" do os.remove(join(folder, e.name))
	}
	return compiler.write_if_new(join(folder, name), text)
}

// The folder with the rules in Purr. Cheetah's own compiler takes it as any other game's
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
	for name, from in r.load_names {
		to := join(folder, name)
		if same_file(from, to) do continue
		if e := os.copy_file(to, from); e != nil {
			complain(r, "%s can't be copied to %s: %v", from, to, e)
			return false
		}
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
	ran := run(r, {r.purr, "schedule", source_folder(r^), "--write", join(r.out, "schedule.txt")})
	return take_purr(r, ran)
}

// Runs Odin's check, and gives what it says each name in these files stands for. A command line has an end, so for many
// files it runs more than once
@(private)
semantics :: proc(r: ^Rules, command, files: []string) -> (all: compiler.Export, ok: bool) {
	MOST :: 30000 // Letters that Windows starts a program with, and some to spare
	// Another step can ask the same at the same time
	path := fmt.aprintf("%s/semantics-%d-%d.json", r.out, os.get_pid(), os.get_current_thread_id())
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
		ran := run(r, line[:])
		// It says the same each time
		if from == 0 || ran.code != 0 {
			take_messages(r, ran.out)
			take_messages(r, ran.err)
		}
		if ran.code != 0 do return
		if why := compiler.add_export(&all, path); why != "" {
			complain(r, "what Odin says of the names in these files can't be read: %s", why)
			return
		}
		if len(files) == 0 do break
	}
	return all, true
}
