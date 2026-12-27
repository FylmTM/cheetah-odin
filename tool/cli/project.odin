package cli

import "core:encoding/json"
import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:reflect"
import "core:slice"
import "core:strings"

SDK :: "0.54.0" // The Cheetah this was written for and is tested with

// What a game's cheetah.json says. Everything has a default: `{}` will do.
Config :: struct {
	name:     string, // Of its files: letters, digits, '-' and '_'. As the folder is called
	title:    string, // The name
	graphics: string, // What the view draws with, one of ENGINES. raylib
	window:   [2]int, // Its size at first. 1280 by 720

	simulation_folder: string, // The one with the rules: sim
	engine_folder:     string, // The engine that it uses instead of the one here, from the game's folder: `../engine`
	engine_name:       string, // What that is imported as: engine
}

// The folders that a game can have, beside its cheetah.json
RULES :: "sim" // Or simulation_folder
VIEW :: "view"
TESTS :: "tests"
ASSETS :: "assets"

Project :: struct {
	using config: Config,
	engine:       ^Engine,
	dir:          string, // Absolute, with '/'
	build:        string, // Everything made goes here
	engine_dir:   string, // The packages that are imported as `engine:`, or by engine_name
	home:         string, // Where this repository is, with frontend/, engine/ and tool/
	sdk_dir:      string,
	purr:         string,
	odin:         string,
}

home_folder :: proc() -> string {
	if own := os.get_env("CHEETAH_ODIN", context.allocator); own != "" do return absolute(own)
	exe, err := os.get_executable_path(context.allocator)
	if err != nil do return ""
	dir := slashes(filepath.dir(exe))
	for _ in 0 ..< 3 { // It's .build/cheetah.exe there
		if os.exists(join(dir, "frontend/cheetah/sim/sim.odin")) do return dir
		dir = slashes(filepath.dir(dir))
	}
	return ""
}

// Whether a file is of the packages that every game can import, `cheetah:` and `engine:`
is_library :: proc(p: Project, path: string) -> bool {
	at := slashes(path)
	return strings.has_prefix(at, fmt.tprintf("%s/frontend/cheetah/", p.home)) || strings.has_prefix(at, fmt.tprintf("%s/", p.engine_dir))
}

rules_folder :: proc(p: Project) -> string { return join(p.dir, p.simulation_folder) }

// The folder with a cheetah.json: this one, or the nearest above it
find_project :: proc(from: string) -> (p: Project, ok: bool) {
	dir := absolute(from)
	for !os.exists(join(dir, "cheetah.json")) {
		up := slashes(filepath.dir(dir))
		if up == dir || up == "." { complain("%s has no cheetah.json, and no folder above it does. `cheetah new <folder>` begins a game", absolute(from)); return }
		dir = up
	}
	p.dir = dir
	path := join(dir, "cheetah.json")
	data, err := os.read_entire_file(path, context.allocator)
	if err != nil { complain("%s can't be read: %v", path, err); return }
	if e := json.unmarshal(data, &p.config); e != nil { complain("%s isn't right: %v", path, e); return }
	known := reflect.struct_field_names(Config)
	if said, e := json.parse(data); e == nil do if fields, is := said.(json.Object); is { // A setting that's none would look as if it did something
		names, _ := slice.map_keys(fields, context.allocator)
		slice.sort(names)
		for name in names do if !slice.contains(known, name) { complain("%s: there is no setting %q, only %s", path, name, strings.join(known, ", ")); return }
	}
	or_default :: proc(s: ^string, value: string) { if s^ == "" do s^ = value }
	or_default(&p.title, filepath.base(dir) if p.name == "" else p.name)
	or_default(&p.name, clean_name(filepath.base(dir)))
	if clean_name(p.name) != p.name { complain("%s: \"name\" is what the game's files are called: letters, digits, '-' and '_', and not %q", path, p.name); return }
	or_default(&p.graphics, ENGINES[0].name)
	p.engine = find_engine(p.graphics)
	if p.engine == nil { complain("%s: \"graphics\" is %s, and not %q", path, engine_names(), p.graphics); return }
	or_default(&p.simulation_folder, RULES)
	if f := p.simulation_folder; clean_name(f) != f || f == VIEW || f == TESTS || f == ASSETS { complain("%s: \"simulation_folder\" is the name of a folder beside this file that has nothing else in it, and not %q", path, f); return }
	or_default(&p.engine_name, "engine")
	taken := []string{"cheetah", "game", "gen", "core", "base", "vendor", "shared", "system"}
	if n := p.engine_name; clean_name(n) != n || strings.contains(n, "-") || slice.contains(taken, n) { complain("%s: \"engine_name\" is what the engine is imported by: letters, digits and '_', and not %q", path, n); return }
	p.build = join(dir, ".build")
	p.home = home_folder()
	if p.home == "" { complain("this program isn't in the folder of cheetah-odin, whose packages games import: set CHEETAH_ODIN to it"); return }
	p.engine_dir = join(p.home, "engine") if p.engine_folder == "" else absolute(p.engine_folder if filepath.is_abs(p.engine_folder) else join(dir, p.engine_folder))
	if !os.is_dir(join(p.engine_dir, "app")) { complain("%s: \"engine_folder\" has no engine: %s/app isn't there", path, p.engine_dir); return }
	p.sdk_dir = find_sdk(SDK)
	if p.sdk_dir == "" { complain("Cheetah %s isn't installed here: set CHEETAH_SDK to its folder", SDK); return }
	p.purr = join(p.sdk_dir, "bin/purr.exe" when ODIN_OS == .Windows else "bin/purr")
	p.odin = os.get_env("CHEETAH_ODIN_COMPILER", context.allocator)
	if p.odin == "" do p.odin = "odin"
	if gen := join(p.build, "gen/commands"); !os.exists(gen) do os.make_directory_all(gen)
	return p, true
}

// A name for files, whatever the folder is called
clean_name :: proc(name: string) -> string {
	clean: strings.Builder
	for r in name do strings.write_rune(&clean, r if r >= 'a' && r <= 'z' || r >= 'A' && r <= 'Z' || r >= '0' && r <= '9' || r == '-' || r == '_' else '-')
	text := strings.to_string(clean)
	if text == "" || text[0] == '-' do return fmt.aprintf("game%s", text)
	reserved := []string{"con", "prn", "aux", "nul"} // Windows has no files of these names
	for r in reserved do if strings.equal_fold(text, r) do return fmt.aprintf("game-%s", text)
	if len(text) == 4 && (strings.equal_fold(text[:3], "com") || strings.equal_fold(text[:3], "lpt")) do return fmt.aprintf("game-%s", text)
	return text
}

find_sdk :: proc(version: string) -> string {
	if own := os.get_env("CHEETAH_SDK", context.allocator); own != "" do return absolute(own)
	home := os.get_env("LOCALAPPDATA", context.allocator) when ODIN_OS == .Windows else os.get_env("HOME", context.allocator)
	when ODIN_OS != .Windows do home = join(home, ".local/share")
	from := fmt.aprintf("%s/PurrNet/Cheetah/purr", slashes(home))
	found := make([dynamic]string)
	entries, _ := os.read_all_directory_by_path(from, context.allocator)
	for e in entries do if strings.has_prefix(e.name, version) && version_in(e.fullpath, e.name) == version do append(&found, fmt.aprintf("%s/%s", from, e.name))
	slice.sort(found[:])
	#reverse for f in found do if os.exists(join(slashes(f), "include/purr/embed.h")) do return strings.clone(slashes(f))
	return ""
}

// What the SDK in this folder is: 0.52.0-dev-772470feb6ce is 0.52.0-dev, which doesn't go with what is written for 0.52.0
@(private="file")
version_in :: proc(folder, name: string) -> string {
	if said, err := os.read_entire_file(join(folder, "VERSION"), context.allocator); err == nil do return strings.trim_space(string(said))
	return name[:strings.last_index(name, "-")] if strings.contains(name, "-") else name
}
