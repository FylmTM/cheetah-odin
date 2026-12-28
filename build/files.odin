// Paths, files and running other programs, for the rest of the package.
package build

import "cheetah:match"
import "core:os"
import "core:path/filepath"
import "core:strings"
import "core:time"

EXE :: ".exe" when ODIN_OS == .Windows else ""
LIBRARY :: match.LIBRARY

@(private)
slashes :: proc(path: string) -> string {
	s, _ := strings.replace_all(path, "\\", "/")
	return s
}

// Of a folder that isn't there yet, too: Odin has it only on Windows
@(private)
absolute :: proc(path: string) -> string {
	there, rest := filepath.clean(path, context.allocator) or_else path, ""
	for {
		if p, err := filepath.abs(there, context.allocator); err == nil {
			return slashes(p) if rest == "" else join(strings.trim_right(slashes(p), "/"), rest)
		}
		folder, name := filepath.split(there)
		folder = strings.trim_right(folder, "/") if len(folder) > 1 else folder
		rest = name if rest == "" else join(name, rest)
		if folder == there do return slashes(path)
		there = folder if folder != "" else "."
	}
}

@(private)
join :: proc(parts: ..string) -> string {return strings.join(parts, "/")}

@(private)
has_sources :: proc(dir: string) -> bool {
	files, err := os.read_all_directory_by_path(dir, context.temp_allocator)
	if err == nil {
		for f in files {
			if strings.has_suffix(f.name, ".odin") do return true
		}
	}
	return false
}

// When anything in a folder last changed
newest :: proc(folder: string) -> (last: time.Time) {
	entries, err := os.read_all_directory_by_path(folder, context.allocator)
	if err != nil do return
	for e in entries {
		at := newest(join(folder, e.name)) if e.type == .Directory else e.modification_time
		if time.diff(last, at) > 0 do last = at
	}
	return
}

// The highest n among the files `<before><n><after>`, or 0
@(private)
newest_number :: proc(folder, before, after: string) -> (most: int) {
	entries, err := os.read_all_directory_by_path(folder, context.allocator)
	if err != nil do return
	for e in entries {
		if n, is := number_in(e.name, before, after); is do most = max(most, n)
	}
	return
}

@(private)
number_in :: proc(name, before, after: string) -> (n: int, ok: bool) {
	if len(name) <= len(before) + len(after) || !strings.has_prefix(name, before) || !strings.has_suffix(name, after) {
		return
	}
	for c in name[len(before):len(name) - len(after)] {
		if c < '0' || c > '9' do return
		n = n * 10 + int(c - '0')
	}
	return n, true
}

@(private)
same_file :: proc(a, b: string) -> bool {
	one, e := os.stat(a, context.temp_allocator)
	two, e2 := os.stat(b, context.temp_allocator)
	if e != nil || e2 != nil || one.size != two.size do return false
	x, e3 := os.read_entire_file(a, context.allocator)
	y, e4 := os.read_entire_file(b, context.allocator)
	defer {
		delete(x)
		delete(y)
	}
	return e3 == nil && e4 == nil && string(x) == string(y)
}

// Something may read the old one for a moment, such as a linker or whatever guards the computer
@(private)
move_file :: proc(from, to: string) -> (e: os.Error) {
	for try in 0 ..< 40 {
		if try > 0 do time.sleep(25 * time.Millisecond)
		if e = os.rename(from, to); e == nil do return
	}
	os.remove(from)
	return
}

// A command to read, or to run again: what has a space or a sign in it is in quotes, and nothing is escaped for one
// terminal or another
command_line :: proc(command: []string) -> string {
	b: strings.Builder
	for word, i in command {
		if i > 0 do strings.write_byte(&b, ' ')
		plain := word != "" && !strings.contains_any(word, " \t\"'`$&|;<>()*?!#%^~{}[]")
		strings.write_string(&b, word if plain else strings.concatenate({"\"", word, "\""}))
	}
	return strings.to_string(b)
}

Ran :: struct {
	code:     int,
	out, err: string,
}

// Runs another program to its end. All of them are started here, so that `show` gets each
@(private)
run :: proc(r: ^Rules, command: []string) -> Ran {
	if r.show != nil do r.show(command_line(command))
	state, out, err, e := os.process_exec({command = command}, context.allocator)
	if e != nil do return {code = 1, err = strings.concatenate({command[0], " didn't start: ", os.error_string(e)})}
	return {state.exit_code, string(out), string(err)}
}
