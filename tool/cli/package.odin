package cli

import "core:encoding/json"
import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:slice"
import "core:strings"
import "core:time"
import "../../frontend/compiler"


// What `package` made, so that the next one replaces that and nothing else. `files` have a number each for what's in them
PACKED :: "cheetah-package.json"

Packed :: struct { name: string, files: map[string]string }


// The whole game in a folder of its own, for others: the program with its view built in, the match, the assets. It's put
// together beside its place, and takes that when it's whole.
package_game :: proc(p: Project, args: []string) -> int {
	mode := Mode{release = true}
	target := join(p.build, "package", p.name)
	for i := 0; i < len(args); i += 1 {
		if args[i] != "-o" { complain("package doesn't take %s", args[i]); return 2 }
		if i + 1 == len(args) { complain("-o needs a folder"); return 2 }
		i += 1
		target = absolute(args[i])
	}
	if !has_view(p) { complain("%s has no view: %s isn't there, and a package is a program with one. `cheetah build --release` makes the match alone", p.name, join(p.dir, VIEW)); return 1 }
	if !replaceable(p, target) || !check_all(p) || !ensure_native(p) do return 1
	start := time.tick_now()
	stage := fmt.aprintf("%s.cheetah-new-%d", target, os.get_pid())
	aside := fmt.aprintf("%s.cheetah-old-%d", target, os.get_pid())
	for path in ([]string{stage, aside}) do if os.exists(path) { complain("%s is in the way", path); return 1 }
	for try := 1; true; try += 1 {
		if e := os.make_directory_all(stage); e != nil && !os.is_dir(stage) { complain("%s can't be made: %v", stage, e); return 1 }
		before := look_at(p)
		changed, ok := fill_package(p, mode, stage)
		if ok && !changed do break
		os.remove_all(stage)
		if !ok && same_files(before, look_at(p)) do return 1 // What failed may have been half written
		if try == 4 { complain("the sources of %s change all the time: nothing was packaged", p.name); return 1 }
		fmt.println("a source changed while this was built: again")
	}
	files := make([dynamic]string)
	packed := Packed{name = p.name}
	whole := list_files(stage, "", &files)
	for f in files { ok: bool; packed.files[f], ok = number_of(join(stage, f)); whole &&= ok }
	text, err := json.marshal(packed, {pretty = true, sort_maps_by_key = true})
	if !whole do complain("%s can't be read", stage)
	if !whole || err != nil || !write_whole(join(stage, PACKED), string(text)) { os.remove_all(stage); return 1 }

	had := os.exists(target)
	if !replaceable(p, target) { os.remove_all(stage); return 1 } // Again: this took a while
	if had {
		if e := rename_folder(target, aside); e != nil { complain("%s can't be replaced: %v. Is the game running?", target, e); os.remove_all(stage); return 1 }
		if !replaceable(p, aside, target) { // It could still be written into until now
			if e := rename_folder(aside, target); e != nil do complain("what was in %s is in %s now: %v", target, aside, e)
			os.remove_all(stage)
			return 1
		}
	}
	if e := rename_folder(stage, target); e != nil {
		complain("%s can't be put in place: %v", target, e)
		if had do if back := rename_folder(aside, target); back != nil do complain("the last package is in %s now: %v", aside, back)
		os.remove_all(stage)
		return 1
	}
	if had do if e := os.remove_all(aside); e != nil do complain("the last package can't be removed from %s: %v", aside, e)
	fmt.printfln("%s: the program, its match and its assets, %d files, %s", target, len(files), took(start))
	return 0
}


// Windows refuses it while any file in it is open, and whatever guards the computer reads those that were just made
@(private)
rename_folder :: proc(from, to: string) -> (e: os.Error) {
	for try in 0 ..< 40 {
		if try > 0 do time.sleep(50 * time.Millisecond)
		if e = os.rename(from, to); e == nil do return
	}
	return
}


// Whether the folder isn't there, is empty, or has what an earlier package put in it and nothing else. `called`: how it's
// named, if it was moved
@(private)
replaceable :: proc(p: Project, folder: string, called := "") -> bool {
	target := called if called != "" else folder
	if !os.exists(folder) do return true
	if !os.is_dir(folder) { complain("%s is a file", target); return false }
	files := make([dynamic]string)
	if !list_files(folder, "", &files) { complain("%s can't be read", target); return false }
	if len(files) == 0 do return true
	packed: Packed
	data, err := os.read_entire_file(join(folder, PACKED), context.allocator)
	ours := err == nil && json.unmarshal(data, &packed) == nil && packed.name != ""
	any_known := false // A list of what isn't there says nothing
	if ours do for name, number in packed.files do if now, there := number_of(join(folder, name)); there && now == number { any_known = true; break }
	ours &&= any_known
	if ours && packed.name != p.name { complain("%s is a package of %s: give another folder with -o", target, packed.name); return false }
	if !ours { complain("%s has other files in it already, %s for one: give another folder with -o", target, files[0]); return false }
	for f in files {
		if f == PACKED do continue
		known, listed := packed.files[f]
		if !listed { complain("%s has %s, which no package put there: move it away, or give another folder with -o", target, f); return false }
		if now, ok := number_of(join(folder, f)); !ok || now != known { complain("%s was changed in %s since it was packaged: move it away, or give another folder with -o", f, target); return false }
	}
	return true
}


@(private)
list_files :: proc(folder, under: string, files: ^[dynamic]string) -> bool {
	entries, err := os.read_all_directory_by_path(folder, context.allocator)
	if err != nil do return false
	for e in entries {
		name := e.name if under == "" else join(under, e.name)
		if e.type != .Directory do append(files, name)
		else if !list_files(join(folder, e.name), name, files) do return false
	}
	return true
}


@(private)
fill_package :: proc(p: Project, mode: Mode, target: string) -> (changed, ok: bool) {
	sources := look_at(p)
	rules, lowered := lower(p)
	if !lowered do return
	folder, source := join(p.build, "match-package"), join(p.build, "purr-package")
	if !lower_for_others(p, rules, source) do return
	ran := run_quietly({p.purr, "unity", source, "-o", folder, "--distribution"}, p.dir)
	errors := translate(p, ran.err, ran_in = p.dir)
	if ran.code != 0 { if errors == 0 do tell("%s", ran.err); return }
	if !publish_match(p, folder, join(target, "match")) do return
	if !view_exported(p) || !make_program(p, mode, program_text(p, true, folder)) do return
	program := fmt.aprintf("%s%s", p.name, PROGRAM)
	if e := os.copy_file(join(target, program), made_program(p, true)); e != nil { complain("the program can't be copied: %v", e); return }
	if !put_library(p, target, true) do return
	count := 0
	assets := join(p.dir, ASSETS)
	if os.is_dir(assets) && !copy_folder(assets, join(target, "assets"), nil, nil, &count) do return
	if !add_licenses(p, rules.purr_packages, join(target, "licenses")) do return
	return !same_files(sources, look_at(p)), true
}


// The lowered source again, for a library that says nothing of the folders on this machine
@(private)
lower_for_others :: proc(p: Project, rules: compiler.Result, folder: string) -> bool {
	told := rules
	told.lines = slice.clone_to_dynamic(rules.lines[:])
	for &l in told.lines {
		file := slashes(l.file)
		from := ""
		for f in ([]string{p.dir, p.home}) do if strings.has_prefix(file, fmt.tprintf("%s/", f)) { from = f; break }
		l.file = file[len(from) + 1:] if from != "" else filepath.base(file)
	}
	os.make_directory_all(folder)
	if !compiler.write_result(told, join(folder, "game.purr")) { complain("%s can't be written", folder); return false }
	listed := join(folder, "purr.packages")
	packages, err := os.read_entire_file(join(p.build, "purr/purr.packages"), context.allocator)
	if err == .Not_Exist { // Nor may one of an earlier build stay
		if e := os.remove(listed); e != nil && os.exists(listed) { complain("%s can't be removed: %v", listed, e); return false }
		return true
	}
	if err != nil { complain("%s can't be read: %v", join(p.build, "purr/purr.packages"), err); return false }
	if !compiler.write_if_new(listed, string(packages)) { complain("%s can't be written", listed); return false }
	return true
}
