// Paths, files and running other programs, for the rest of the package.
package build

import "core:os"
import "core:path/filepath"
import "core:strings"
import "core:time"

LIBRARY :: ".dll" when ODIN_OS == .Windows else ".so"

@(private)
slashes :: proc(path: string) -> string {
	s, _ := strings.replace_all(path, "\\", "/")
	return s
}

@(private)
absolute :: proc(path: string) -> string {
	p, err := filepath.abs(path, context.allocator)
	return slashes(p if err == nil else path)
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

Ran :: struct {
	code:     int,
	out, err: string,
}

@(private)
run :: proc(command: []string, dir := "") -> Ran {
	state, out, err, e := os.process_exec({command = command, working_dir = dir}, context.allocator)
	if e != nil do return {code = 1, err = strings.concatenate({command[0], " didn't start: ", os.error_string(e)})}
	return {state.exit_code, string(out), string(err)}
}
