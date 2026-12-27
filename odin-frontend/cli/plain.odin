// The way around names that Cheetah's runner can't have
package cli

import "core:fmt"
import "core:hash"
import "core:os"
import "core:path/filepath"
import "core:strings"
import "core:time"

// `files` go to these names. `names` are those that Cheetah's runner knows and the ones they were given for
Brought :: struct { files, names: [dynamic][2]string, folder: string }

// Cheetah's runner takes a file's name in the letters of this machine's own code page, and writes to another name for those it
// hasn't: such a file is read and written beside the build, whose folder it starts in, under a plain name.
is_plain :: proc(s: string) -> bool { for r in s do if r > 127 do return false; return true }

// A folder for this game whose path has no letters but plain ones: its .build, or one beside the frontend's or for passing files
plain_folder :: proc(p: Project) -> string {
	if is_plain(p.build) do return p.build
	passing, _ := os.temp_directory(context.allocator)
	for at in ([]string{join(p.frontend, ".build"), slashes(passing)}) do if at != "" && is_plain(at) do return fmt.aprintf("%s/cheetah-%s-%x", strings.trim_right(at, "/"), clean_name(p.name), hash.fnv64a(transmute([]u8)p.dir))
	complain("Cheetah's runner can't have the letters in %s in its path, and neither %s nor %s is without such", p.build, p.frontend, passing)
	return ""
}

// The lowered source there, where Cheetah's runner can start more programs of it. A file that's the same stays, and so does what was built
plain_copy :: proc(p: Project) -> string {
	folder := plain_folder(p)
	if folder == "" do return ""
	from, to := join(p.build, "purr"), join(folder, "purr")
	os.make_directory_all(to)
	ours, err := os.read_all_directory_by_path(from, context.allocator)
	if err != nil { complain("%s can't be read: %v", from, err); return "" }
	names: map[string]bool
	put :: proc(folder, name, text: string, names: ^map[string]bool) -> bool {
		names[name] = true
		old, e := os.read_entire_file(join(folder, name), context.allocator)
		if e == nil && string(old) == text do return true
		if os.write_entire_file(join(folder, name), transmute([]u8)text) != nil { complain("%s can't be written", join(folder, name)); return false }
		return true
	}
	for f in ours do if f.type != .Directory {
		data, e := os.read_entire_file(join(from, f.name), context.allocator)
		if e != nil { complain("%s can't be read: %v", join(from, f.name), e); return "" }
		text := string(data)
		if f.name == "game.purr" { // What it loads comes along: a path from here would be another there
			lines := strings.split_lines(text)
			for &l in lines do if strings.has_prefix(l, "asset ") && strings.has_suffix(l, "\";") {
				at := strings.index(l, " = \"")
				path := l[at + 4:len(l) - 2]
				whole, _ := filepath.clean(path if filepath.is_abs(path) else join(from, path), context.allocator)
				asset, e2 := os.read_entire_file(whole, context.allocator)
				if e2 != nil { complain("%s can't be read: %v", whole, e2); return "" }
				name := fmt.aprintf("loaded-%d", len(names))
				if !put(to, name, string(asset), &names) do return ""
				l = fmt.aprintf("%s = \"%s\";", l[:at], name)
			}
			text = strings.join(lines, "\n")
		}
		if f.name == "purr.packages" { // And so does a package that a runner can't name
			lines := strings.split_lines(text)
			for &l, i in lines do if whole := l if filepath.is_abs(l) || !strings.contains(l, "/") else slashes(filepath.clean(join(from, l), context.allocator) or_else l); !is_plain(whole) || whole != l {
				if is_plain(whole) && !strings.contains_any(whole, " \t#") { l = whole; continue }
				own := join(folder, fmt.aprintf("package-%d", i + 1))
				if !stands_alone(whole) do return ""
				count := 0
				if !copy_folder(whole, own, nil, nil, &count) do return ""
				l = fmt.aprintf("../package-%d", i + 1)
			}
			text = strings.join(lines, "\n")
		}
		if !put(to, f.name, text, &names) do return ""
	}
	theirs, _ := os.read_all_directory_by_path(to, context.allocator)
	for f in theirs do if f.type != .Directory && !names[f.name] do os.remove(join(to, f.name)) // An asset of before
	return to
}

plain_paths :: proc(p: Project, given: []string) -> (rest: []string, dir: string, brought: ^Brought) {
	READ :: []string{"--script", "--replay-match", "--replay-side"}
	WRITTEN :: []string{"--record-match", "--profile"}
	FOLDERS :: []string{"--data-dir", "--record-matches", "--shard-journal", "--assets"}
	brought = new(Brought)
	of :: proc(list: []string, a: string) -> bool { for l in list do if l == a do return true; return false }
	all_plain := true
	for a, i in given do if i > 0 && (of(READ, given[i - 1]) || of(WRITTEN, given[i - 1])) do all_plain &&= is_plain(absolute(a))
	if all_plain do return given, "", brought
	folder := plain_folder(p)
	if folder == "" do return nil, "", nil
	brought.folder = fmt.aprintf("%s/paths/%d-%x", folder, os.get_pid(), time.to_unix_nanoseconds(time.now())) // Its own: what couldn't be brought from another stays there
	if e := os.make_directory_all(brought.folder); e != nil && !os.is_dir(brought.folder) { complain("%s can't be made: %v", brought.folder, e); return nil, "", nil }
	out := make([dynamic]string)
	for a, i in given {
		switch {
		case i > 0 && of(READ, given[i - 1]):
			name := fmt.aprintf("read-%d", i)
			if e := os.copy_file(join(brought.folder, name), absolute(a)); e != nil { complain("%s can't be read: %v", a, e); return nil, "", nil }
			append(&brought.names, [2]string{name, a})
			append(&out, name)
		case i > 0 && of(WRITTEN, given[i - 1]):
			name := fmt.aprintf("made-%d", i)
			append(&brought.files, [2]string{name, absolute(a)})
			append(&brought.names, [2]string{fmt.aprintf("%s.rec", name), a})
			append(&out, fmt.aprintf("%s.rec", name))
		case i > 0 && of(FOLDERS, given[i - 1]): append(&out, absolute(a)) // From the caller's folder still
		case: append(&out, a)
		}
	}
	return out[:], brought.folder, brought
}

// What the runner made goes to the names that were asked for: `match ī.rec`, and with several players `match ī-1.rec` and `match ī.rec-1.side`.
// What can't be written there stays, and false says so
bring_back :: proc(b: Brought) -> (ok: bool) {
	ok = true
	if b.folder == "" do return
	made, _ := os.read_all_directory_by_path(b.folder, context.allocator)
	for m in made {
		there := true
		for f in b.files do if strings.has_prefix(m.name, f[0]) {
			after := m.name[len(f[0]):] // ".rec", "-1.rec", ".rec-1.side", ".rec.side"
			ext := filepath.ext(f[1])
			at := strings.index(after, ".rec")
			if at < 0 || after[0] != '.' && after[0] != '-' do continue // made-11 isn't of made-1
			to := fmt.aprintf("%s%s%s%s", f[1][:len(f[1]) - len(ext)], after[:at], ext, after[at + len(".rec"):])
			if e := os.copy_file(to, join(b.folder, m.name)); e != nil { complain("%s can't be written: %v. It's kept as %s", to, e, join(b.folder, m.name)); ok, there = false, false }
			else if ext != ".json" do fmt.printfln("%s", to)
		}
		if there do os.remove(join(b.folder, m.name))
	}
	if ok do os.remove(b.folder)
	return
}

// What Cheetah's runner says, with the names it was called with in place of the plain ones
as_given :: proc(b: Brought, text: string) -> string {
	text := text
	for f in b.files do if strings.contains(text, fmt.tprintf("%s-", f[0])) do for player in 1 ..= 64 { // `match ī-1.rec`
		ext := filepath.ext(f[1])
		name, to := fmt.tprintf("%s-%d.rec", f[0], player), fmt.tprintf("%s-%d%s", f[1][:len(f[1]) - len(ext)], player, ext)
		for at in ([]string{join(b.folder, name), name}) {
			other, _ := strings.replace_all(at, "/", "\\")
			text, _ = strings.replace_all(text, at, to)
			text, _ = strings.replace_all(text, other, to)
		}
	}
	#reverse for n in b.names { // read-11 before read-1
		for at in ([]string{join(b.folder, n[0]), n[0]}) {
			text, _ = strings.replace_all(text, at, n[1])
			other, _ := strings.replace_all(at, "/", "\\")
			text, _ = strings.replace_all(text, other, n[1])
		}
	}
	return text
}
