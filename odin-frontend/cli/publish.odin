package cli

import "core:encoding/json"
import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:strings"
import "core:time"
import "../compiler"
import "cheetah:match"

// Where a build goes, and how a running game gets it.
//
//	.build/match-work    Purr's own folder, with everything it keeps from build to build
//	.build/match         What a game runs with: the match as a library, the newest of them numbered highest
//	.build/tests/match   The same for `cheetah test` and `cheetah replay`, so that they change nothing under a running game
//	.build/views         The view as a library, numbered too
//	.build/live.json     Which view goes with which rules, and which did before
//	.build/staging, publishing.json, left-open.json   Files on their way to these places, and what was there before
//	.build/release       The program of a release, with its view in it, and its match. .build/match-work-release is Purr's for it
//
// The simulation and the view share the game's types, so a build is one of both. Nothing is put in place until all of it is
// whole, and when something is in the way everything stays as it was. live.json goes first and the match last, which by then
// has only its name to get: a running game takes a view once its match has the rules it was built with, and until then goes
// on with the pair that it has. A game that begins between the two, or after a build that was cut off there, takes the pair
// before.

match_work :: proc(p: Project, release: bool) -> string { return join(p.build, "match-work-release" if release else "match-work") }
match_folder :: proc(p: Project, release: bool) -> string { return join(p.build, "release/match" if release else "match") }
tests_match :: proc(p: Project) -> string { return join(p.build, "tests/match") }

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

LIBRARY :: ".dll" when ODIN_OS == .Windows else ".so"
EMBED :: "purr_embed.dll" when ODIN_OS == .Windows else "libpurr_embed.so"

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

// ------------------------------------------------------------------------------------ several files that go together

// One of them: made in a folder where nobody looks, and what was there before is kept until all have their places
@(private)
Placing :: struct {
	new, to: string, // Without `new`, what's at `to` goes
	aside:   string, // What was there, meanwhile
	placed:  bool `json:"-"`,
}
Publication :: struct { build: string, files: [dynamic]Placing } // `build`: the game's .build

// What a publication is about to do is written down before it begins. A program that's killed on the way leaves that, and the
// next that has the lock finishes it: every file was whole by then. Nobody else writes in these.
@(private) under_way :: proc(build: string) -> string { return join(build, "publishing.json") }
@(private) staging :: proc(build: string) -> string { return join(build, "staging") }
@(private) left_open :: proc(build: string) -> string { return join(build, "left-open.json") } // Old files that a running program had open

// A copy of `from`, or `from` itself with `move`
stage_file :: proc(all: ^Publication, from, to: string, move := false) -> bool {
	new, ok := stage(all, to)
	if !ok do return false
	e: os.Error
	for try in 0 ..< 40 { // One that was just made can be open for a moment: whatever guards the computer reads it
		if try > 0 do time.sleep(25 * time.Millisecond)
		if e = os.rename(from, new) if move else os.copy_file(new, from); e == nil do break
	}
	if e != nil { complain("%s can't be copied to %s: %v", from, to, e); os.remove(new); return false }
	append(&all.files, Placing{new = new, to = to})
	return true
}
stage_text :: proc(all: ^Publication, to, text: string) -> bool {
	new, ok := stage(all, to)
	if !ok do return false
	if e := os.write_entire_file(new, transmute([]u8)text); e != nil { complain("%s can't be written: %v", to, e); os.remove(new); return false }
	append(&all.files, Placing{new = new, to = to})
	return true
}
stage_gone :: proc(all: ^Publication, path: string) { append(&all.files, Placing{to = path}) }

// A file for what's to be at `to`. What goes elsewhere than into .build is a package's, whose folder nobody has seen yet
@(private)
stage :: proc(all: ^Publication, to: string) -> (new: string, ok: bool) {
	os.make_directory_all(filepath.dir(to))
	if !strings.has_prefix(to, fmt.tprintf("%s/", all.build)) do return beside(to)
	os.make_directory_all(staging(all.build))
	return beside(join(staging(all.build), filepath.base(to)))
}

// Nothing of it is put in place
drop :: proc(all: ^Publication) {
	for f in all.files do if f.new != "" && !f.placed do os.remove(f.new)
	clear(&all.files)
}

@(private)
place :: proc(f: ^Placing) -> bool {
	e: os.Error
	if os.is_dir(f.to) { complain("%s is a folder, and a file goes there", f.to); return false }
	for try := 0; !f.placed; try += 1 {
		if try == 40 { complain("%s can't be replaced: %v. Is it write-protected, or open in another program?", f.to, e); return false }
		if try > 0 do time.sleep(25 * time.Millisecond) // Another program may be reading it
		if f.aside != "" && os.exists(f.to) && !os.exists(f.aside) {
			// What was there gets a second name, so that its own always leads to one of the two
			if os.link(f.to, f.aside) != nil do if e = os.copy_file(f.aside, f.to); e != nil { os.remove(f.aside); continue }
		}
		put :: proc(f: ^Placing) -> os.Error {
			if f.new != "" do return os.rename(f.new, f.to)
			return os.remove(f.to) if os.exists(f.to) else nil
		}
		e = put(f)
		f.placed = e == nil
		// A program that runs has it open: it goes on with its own, under the other name alone
		if !f.placed && f.aside != "" && os.exists(f.to) {
			os.remove(f.aside)
			if e = os.rename(f.to, f.aside); e != nil do continue
			e = put(f)
			f.placed = e == nil
		}
	}
	return true
}

@(private)
take_back :: proc(files: []Placing) {
	#reverse for &f in files {
		if f.aside != "" && os.exists(f.aside) {
			if e := os.rename(f.aside, f.to); e != nil do complain("%s can't be put back: it's %s now", f.to, f.aside)
		} else if f.placed && f.new != "" do os.remove(f.to)
		f.placed = false
	}
}

// Each gets its place in the order they were staged, or everything is as it was
commit :: proc(all: ^Publication) -> bool {
	defer drop(all)
	for &f in all.files do f.aside = free_aside(all, f.to)
	log := under_way(all.build)
	text, err := json.marshal(all.files[:])
	if err != nil || !write_whole(log, string(text)) do return false
	cut, _ := parse_number(os.get_env("CHEETAH_CUT_AFTER", context.allocator)) // Ends here as if it was killed, for tests/host.sh
	for &f, i in all.files {
		if !place(&f) {
			take_back(all.files[:])
			os.remove(log)
			return false
		}
		if cut == i + 1 do os.exit(9)
	}
	let_go(all.build, all.files[:])
	os.remove(log)
	return true
}

// Finishes what a build that was killed had begun to put in place. Under the lock
@(private)
recover :: proc(p: Project) {
	log := under_way(p.build)
	data, err := os.read_entire_file(log, context.allocator)
	for try := 0; err != nil && os.exists(log); try += 1 { // Without it nobody knows what goes where, so nothing may be cleared away
		if try == 80 { complain("a build was cut off, and %s, which says how to finish it, can't be read: %v. Is it open in another program?", log, err); os.exit(1) }
		time.sleep(25 * time.Millisecond)
		data, err = os.read_entire_file(log, context.allocator)
	}
	if err == nil {
		files: []Placing
		if json.unmarshal(data, &files) == nil {
			fine := true
			for &f in files do if f.new == "" || os.exists(f.new) do if !place(&f) { fine = false; break }
			if fine do let_go(p.build, files)
			else { for &f in files do f.placed = f.new == "" || !os.exists(f.new); take_back(files) }
		}
		os.remove(log)
	}
	if os.exists(staging(p.build)) do os.remove_all(staging(p.build)) // Of one that was killed before it was whole
	let_go(p.build, nil)
}

// What was in the files' places before, and what earlier ones had to leave because a program had it open
@(private)
let_go :: proc(build: string, files: []Placing) {
	all, still: [dynamic]string
	data, err := os.read_entire_file(left_open(build), context.allocator)
	if err == nil do json.unmarshal(data, &all)
	if files == nil && len(all) == 0 do return
	for f in files do if f.aside != "" do append(&all, f.aside)
	for path in all do if os.exists(path) do if os.remove(path) != nil do append(&still, path)
	if len(still) == 0 { if err == nil do os.remove(left_open(build)); return }
	if text, e := json.marshal(still[:]); e == nil do write_whole(left_open(build), string(text))
}

// Where no file is, beside another
@(private)
free_aside :: proc(all: ^Publication, path: string) -> string {
	next: for n := 0; true; n += 1 {
		aside := fmt.aprintf("%s.cheetah-%d-%d.old", path, os.get_pid(), n)
		for f in all.files do if f.aside == aside do continue next
		if !os.exists(aside) do return aside
	}
	return ""
}

// ------------------------------------------------------------------------------------------------------------ the match

// The names that the library which programs load from here was built with, or ""
installed :: proc(to: string) -> string {
	last := newest_number(to, "game-", LIBRARY)
	if last == 0 do return ""
	data, err := os.read_entire_file(fmt.aprintf("%s/game-%d%s", to, last, LIBRARY), context.allocator)
	if err != nil do return ""
	defer delete(data)
	return strings.clone(match.names_file(data))
}

// What Purr made, for the folder that programs load it from. The library comes last: once it's there, a running game takes
// it. `rules` is which names it has, for whoever goes with it.
stage_match :: proc(p: Project, all: ^Publication, from, to: string) -> (rules: string, ok: bool) {
	os.make_directory_all(to)
	made := newest_number(from, "game-", LIBRARY)
	if made == 0 { complain("Cheetah's compiler wrote no library in %s", from); return }
	library := fmt.aprintf("%s/game-%d%s", from, made, LIBRARY)
	names, err := os.read_entire_file(join(p.build, "purr/names.json"), context.allocator)
	if err != nil { complain("%s can't be read: %v", join(p.build, "purr/names.json"), err); return }
	rules = installed(from)
	if rules != fmt.aprintf("names-%s.json", strings.trim_prefix(compiler.names_mark(string(names)), compiler.NAMES_MARK)) { complain("%s is of other rules than those that were just built: build again", library); return }
	// Its name says what's in it: one that has something else there was changed since
	if there, missing := os.read_entire_file(join(to, rules), context.allocator); missing != nil || string(there) != string(names) do stage_text(all, join(to, rules), string(names)) or_return
	if !same_file(join(from, EMBED), join(to, EMBED)) do stage_file(all, join(from, EMBED), join(to, EMBED)) or_return
	if pack := newest_number(from, "pack-", ""); pack > 0 {
		last := newest_number(to, "pack-", "")
		if last == 0 || !same_file(fmt.aprintf("%s/pack-%d", from, pack), fmt.aprintf("%s/pack-%d", to, last)) do stage_file(all, fmt.aprintf("%s/pack-%d", from, pack), fmt.aprintf("%s/pack-%d", to, last + 1)) or_return
	}
	return rules, true
}

// The number that a library gets where programs load it from: the last one's if it's the same
library_number :: proc(from, to: string) -> int {
	made, last := newest_number(from, "game-", LIBRARY), newest_number(to, "game-", LIBRARY)
	same := last != 0 && same_file(fmt.aprintf("%s/game-%d%s", from, made, LIBRARY), fmt.aprintf("%s/game-%d%s", to, last, LIBRARY))
	return last if same else last + 1
}
stage_library :: proc(all: ^Publication, from, to: string) -> bool {
	made, n := newest_number(from, "game-", LIBRARY), library_number(from, to)
	if n == newest_number(to, "game-", LIBRARY) do return true
	return stage_file(all, fmt.aprintf("%s/game-%d%s", from, made, LIBRARY), fmt.aprintf("%s/game-%d%s", to, n, LIBRARY))
}

// What no program takes any more. One that's open stays, and goes another time
clear_match :: proc(to: string) {
	last := newest_number(to, "game-", LIBRARY)
	entries, _ := os.read_all_directory_by_path(to, context.allocator)
	for e in entries do if n, is := number_in(e.name, "game-", LIBRARY); is && n < last - 1 && e.type != .Directory do os.remove(join(to, e.name))
}

publish_match :: proc(p: Project, from, to: string) -> bool {
	all := Publication{build = p.build}
	if _, ok := stage_match(p, &all, from, to); !ok || !stage_library(&all, from, to) { drop(&all); return false }
	if !commit(&all) do return false
	clear_match(to)
	return true
}

// ------------------------------------------------------------------------------------------------------------- the view

// `schema` is the names that the match has, and `library` its number in .build/match: rules that only do something else have
// the same names. `before`: the pair that a program takes whose match is still the one before. `packages` are the folders
// that the rules are from, and `sources` a number for all that was in them.
Pair :: struct { schema, view: string, library: int }
Live :: struct { schema, view: string, library: int, sources: string, packages: []string, before: Pair }

live_file :: proc(p: Project) -> string { return join(p.build, "live.json") }
read_live :: proc(p: Project) -> (live: Live, ok: bool) {
	data := os.read_entire_file(live_file(p), context.allocator) or_else nil
	if data == nil || json.unmarshal(data, &live) != nil do return {}, false
	return live, true
}

// The next one's place, where no file of any kind has its number yet
next_view :: proc(p: Project) -> string {
	os.make_directory_all(join(p.build, "views"))
	most := 0
	entries, _ := os.read_all_directory_by_path(join(p.build, "views"), context.allocator)
	for e in entries do if n, is := parse_number(e.name[:strings.index_byte(e.name, '.') if strings.index_byte(e.name, '.') > 0 else len(e.name)]); is do most = max(most, n)
	return fmt.aprintf("views/%d%s", most + 1, LIBRARY)
}

// What a build of a view wrote, when nothing will take it
drop_view :: proc(p: Project, view: string) {
	for end in VIEW_FILES do os.remove(fmt.aprintf("%s/%s%s", p.build, strings.trim_suffix(view, LIBRARY), end))
}
@(private) VIEW_FILES :: []string{LIBRARY, ".pdb", ".lib", ".exp", ".rdi"}

stage_live :: proc(p: Project, all: ^Publication, now: Live) -> bool {
	now := now
	last, _ := read_live(p)
	// The one whose match is there now, which isn't the last that was written when a build was cut off
	if there := newest_number(match_folder(p, false), "game-", LIBRARY); there != 0 && there != now.library {
		if last.library == there do now.before = {last.schema, last.view, last.library}
		else if last.before.library == there do now.before = last.before
	}
	text, err := json.marshal(now)
	return err == nil && stage_text(all, live_file(p), string(text))
}

// Libraries of views that no program takes any more
clear_views :: proc(p: Project) {
	now, there := read_live(p)
	if !there do return
	n, _ := number_in(now.view, "views/", LIBRARY)
	kept, _ := number_in(now.before.view, "views/", LIBRARY)
	entries, _ := os.read_all_directory_by_path(join(p.build, "views"), context.allocator)
	for e in entries {
		at := strings.index_byte(e.name, '.')
		if at <= 0 do continue
		made := false // What a build of it writes, and nothing else that lies there
		for end in VIEW_FILES do if e.name[at:] == end do made = true
		if old, is := parse_number(e.name[:at]); is && made && old < n - 1 && old != kept do os.remove(join(p.build, "views", e.name))
	}
}

// ------------------------------------------------------------------------------------------------ one build at a time

// The library that tests run with, and the program they're in, stay while they run. Native: what all games share, in the
// frontend's own folder
Lock :: enum { Build, Tests, Native }
@(private) held: [Lock]rawptr

// Two builds of a game at once would write over each other. The second waits, and a build that's killed lets go. What it had
// begun to put in place is finished first.
lock_build :: proc(p: Project, what := Lock.Build) {
	if held[what] != nil do return
	path := join(p.frontend, ".build/native.lock") if what == .Native else join(p.build, "build.lock" if what == .Build else "tests.lock")
	os.make_directory_all(filepath.dir(path))
	since, said := time.tick_now(), false
	for {
		handle, taken, why := take_lock(path)
		if why != 0 { complain("%s can't be opened, so nothing would keep two builds apart: the system says %d", path, why); os.exit(1) }
		if !taken { held[what] = handle; if what == .Build do recover(p); return }
		if !said && time.tick_since(since) > time.Second { said = true; fmt.eprintfln("cheetah: another cheetah is at work on %s: waiting for it", p.name) }
		time.sleep(20 * time.Millisecond)
	}
}
unlock_build :: proc(what := Lock.Build) {
	if held[what] != nil do drop_lock(held[what])
	held[what] = nil
}

when ODIN_OS == .Windows {
	@(private="file")
	take_lock :: proc(path: string) -> (handle: rawptr, taken: bool, why: u32) {
		wide := make([]u16, len(path) + 1, context.temp_allocator)
		at := 0
		for r in path {
			if r < 0x10000 { wide[at] = u16(r); at += 1 } else { wide[at] = u16(0xD800 + (r - 0x10000) >> 10); wide[at + 1] = u16(0xDC00 + (r - 0x10000) & 0x3FF); at += 2 }
		}
		// Nobody else can open it meanwhile. The file itself stays, whatever is in it
		handle = CreateFileW(raw_data(wide), 0x40000000, 0, nil, 4, 0, nil)
		if handle != rawptr(~uintptr(0)) do return
		why = GetLastError()
		if why == 32 || why == 33 do return nil, true, 0 // Another has it
		return nil, false, max(why, 1)
	}
	@(private="file")
	drop_lock :: proc(handle: rawptr) { CloseHandle(handle) }
	@(private="file") foreign import kernel32 "system:Kernel32.lib"
	@(private="file", default_calling_convention="system")
	foreign kernel32 {
		CreateFileW :: proc(name: [^]u16, access, share: u32, security: rawptr, creation, flags: u32, template: rawptr) -> rawptr ---
		CloseHandle :: proc(handle: rawptr) -> b32 ---
		GetLastError :: proc() -> u32 ---
	}
} else {
	@(private="file")
	take_lock :: proc(path: string) -> (handle: rawptr, taken: bool, why: u32) {
		file, err := os.open(path, {.Write, .Create})
		if err != nil do return nil, false, 1
		if flock(i32(os.fd(file)), 2 | 4) != 0 { os.close(file); return nil, true, 0 }
		return file, false, 0
	}
	@(private="file")
	drop_lock :: proc(handle: rawptr) { os.close((^os.File)(handle)) }
	@(private="file") foreign import libc "system:c"
	@(private="file")
	foreign libc { flock :: proc "c" (fd, operation: i32) -> i32 --- }
}
