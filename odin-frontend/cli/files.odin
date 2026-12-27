// Paths, and files that are read and written whole
package cli

import "core:fmt"
import "core:hash"
import "core:os"
import "core:path/filepath"
import "core:strings"
import "core:time"

slashes :: proc(path: string) -> string {
	s, _ := strings.replace_all(path, "\\", "/")
	return s
}

absolute :: proc(path: string) -> string {
	p, err := filepath.abs(path, context.allocator)
	return slashes(p if err == nil else path)
}

join :: proc(parts: ..string) -> string { return strings.join(parts, "/") }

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

parse_number :: proc(s: string) -> (n: int, ok: bool) {
	if s == "" do return
	for c in s { if c < '0' || c > '9' do return; n = n * 10 + int(c - '0') }
	return n, true
}

// The highest n among the files `<before><n><after>`, or 0
@(private)
newest_number :: proc(folder, before, after: string) -> (most: int) {
	entries, err := os.read_all_directory_by_path(folder, context.allocator)
	if err != nil do return
	for e in entries do if n, is := number_in(e.name, before, after); is do most = max(most, n)
	return
}

@(private)
number_in :: proc(name, before, after: string) -> (n: int, ok: bool) {
	if len(name) <= len(before) + len(after) || !strings.has_prefix(name, before) || !strings.has_suffix(name, after) do return
	return parse_number(name[len(before):len(name) - len(after)])
}


@(private)
number_of :: proc(path: string) -> (text: string, ok: bool) {
	data, err := os.read_entire_file(path, context.allocator)
	if err != nil do return
	defer delete(data)
	return fmt.aprintf("%x", hash.fnv64a(data)), true
}

@(private)
same_file :: proc(a, b: string) -> bool {
	one, e := os.stat(a, context.temp_allocator)
	two, e2 := os.stat(b, context.temp_allocator)
	if e != nil || e2 != nil || one.size != two.size do return false
	x, e3 := os.read_entire_file(a, context.allocator)
	y, e4 := os.read_entire_file(b, context.allocator)
	defer { delete(x); delete(y) }
	return e3 == nil && e4 == nil && string(x) == string(y)
}

// A file whole or not at all: whoever reads it sees the old one or the new one
write_whole :: proc(path: string, text: string) -> bool {
	new, ok := beside(path)
	if !ok do return false
	if e := os.write_entire_file(new, transmute([]u8)text); e != nil { complain("%s can't be written: %v", path, e); os.remove(new); return false }
	e: os.Error
	for try in 0 ..< 40 { // Another program may be reading it
		e = os.rename(new, path)
		if e == nil do return true
		if try < 39 do time.sleep(25 * time.Millisecond)
	}
	complain("%s can't be replaced: %v. Is it write-protected, or open in another program?", path, e)
	os.remove(new)
	return false
}

// An empty file of its own beside another, where nothing was
@(private)
beside :: proc(path: string) -> (new: string, ok: bool) {
	e: os.Error
	for n in 0 ..< 100 {
		new = fmt.aprintf("%s.%d-%d.new", path, os.get_pid(), n)
		file: ^os.File
		file, e = os.open(new, {.Write, .Create, .Excl})
		if e == nil { os.close(file); return new, true }
	}
	complain("%s can't be written: %v", path, e)
	return "", false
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
