package cli

import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:strings"


// ------------------------------------------------------------------------------------------- a new game, a server, a package

new_game :: proc(args: []string) -> int {
	if len(args) != 1 && len(args) != 2 { complain("`cheetah new <folder> [title]` begins a game in a new folder"); return 2 }
	for a in args do if strings.has_prefix(a, "-") { complain("new doesn't take %s. A folder of that name is ./%s", a, a); return 2 }
	dir := absolute(args[0])
	Named :: struct { name, title: string }
	named := Named{slashes(filepath.base(dir)), slashes(filepath.base(dir)) if len(args) == 1 else args[1]}
	for r in named.title do if r < ' ' { complain("a title is one line of text"); return 2 }
	from := join(frontend_folder(), "template")
	// Nothing that's there is written over
	in_the_way :: proc(from, to: string, found: ^[dynamic]string) {
		entries, _ := os.read_all_directory_by_path(from, context.allocator)
		for e in entries {
			target := join(to, e.name)
			if e.type == .Directory && os.is_dir(target) { in_the_way(join(from, e.name), target, found); continue }
			if os.exists(target) do append(found, target)
		}
	}
	there: [dynamic]string
	in_the_way(from, dir, &there)
	if len(there) > 0 { complain("%s has files that a new game would write over, and nothing was written: %s", dir, strings.join(there[:], ", ")); return 1 }
	count := 0
	change :: proc(text: string, named: rawptr) -> string {
		named := (^Named)(named)
		title: strings.Builder // JSON and Odin have the same way of writing these
		for r in named.title { if r == '"' || r == '\\' do strings.write_byte(&title, '\\'); strings.write_rune(&title, r) }
		parts := strings.split(text, "GAME_NAME", context.allocator) // The game's name can have either word in it
		for &p in parts do p, _ = strings.replace_all(p, "GAME_TITLE", strings.to_string(title))
		return strings.join(parts, clean_name(named.name))
	}
	ok := copy_folder(from, dir, change, &named, &count)
	if !ok do return 1
	fmt.printfln("%s: %d files. `cheetah dev %s` runs it and follows your changes", dir, count, fmt.aprintf("\"%s\"", args[0]) if strings.contains_any(args[0], " &()'") else args[0])
	return 0
}
