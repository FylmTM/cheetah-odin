// A new game, from tool/template: what every game has, and a view for its graphics library
package cli

import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:strings"

new_game :: proc(given: []string) -> int {
	engine := &ENGINES[0]
	args := make([dynamic]string)
	for i := 0; i < len(given); i += 1 {
		if given[i] == "--graphics" {
			i += 1
			engine = find_engine(given[i]) if i < len(given) else nil
			if engine == nil { complain("--graphics is %s", engine_names()); return 2 }
			continue
		}
		if strings.has_prefix(given[i], "-") { complain("new doesn't take %s. A folder of that name is ./%s", given[i], given[i]); return 2 }
		append(&args, given[i])
	}
	if len(args) != 1 && len(args) != 2 { complain("`cheetah new <folder> [title]` begins a game in a new folder"); return 2 }
	dir := absolute(args[0])
	Named :: struct { name, title: string }
	named := Named{slashes(filepath.base(dir)), slashes(filepath.base(dir)) if len(args) == 1 else args[1]}
	for r in named.title do if r < ' ' { complain("a title is one line of text"); return 2 }
	template := join(home_folder(), "tool/template")
	parts := []string{join(template, "game"), join(template, engine.name)} // What every game has, and its view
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
	for part in parts do in_the_way(part, dir, &there)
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
	for part in parts do if !copy_folder(part, dir, change, &named, &count) do return 1
	fmt.printfln("%s: %d files. `cheetah dev %s` runs it and follows your changes", dir, count, fmt.aprintf("\"%s\"", args[0]) if strings.contains_any(args[0], " &()'") else args[0])
	return 0
}
