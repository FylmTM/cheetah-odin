package cli

import "core:encoding/json"
import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:slice"
import "core:strings"

SDK :: "0.54.0" // The Cheetah this was written for and is tested with

// What a game's cheetah.json says. Everything has a default but the name.
Config :: struct {
	name:       string, // Of its files: letters, digits, '-' and '_'
	title:      string,
	simulation: string, // Folders, from the game's own
	host:       string,
	view:       string,
	tests:      string,
	assets:     string,
	graphics:   string, // What the view draws with: "raylib" or "sdl3"
	sdk:        string,
	window:     [2]int, // Its size at first
}

Project :: struct {
	using config: Config,
	dir:          string, // Absolute, with '/'
	build:        string, // Everything made goes here
	frontend:     string,
	sdk_dir:      string,
	purr:         string,
	odin:         string,
}

complain :: proc(format: string, args: ..any) { tell("cheetah: %s", fmt.aprintf(format, ..args)) }

slashes :: proc(path: string) -> string {
	s, _ := strings.replace_all(path, "\\", "/")
	return s
}

absolute :: proc(path: string) -> string {
	p, err := filepath.abs(path, context.allocator)
	return slashes(p if err == nil else path)
}

join :: proc(parts: ..string) -> string { return strings.join(parts, "/") }

frontend_folder :: proc() -> string {
	if own := os.get_env("CHEETAH_ODIN", context.allocator); own != "" do return absolute(own)
	exe, err := os.get_executable_path(context.allocator)
	if err != nil do return ""
	dir := slashes(filepath.dir(exe))
	for _ in 0 ..< 3 { // odin-frontend/.build/cheetah.exe, or bin/cheetah.exe of a package
		if os.exists(join(dir, "cheetah/sim/sim.odin")) do return dir
		dir = slashes(filepath.dir(dir))
	}
	return ""
}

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
	or_default :: proc(s: ^string, value: string) { if s^ == "" do s^ = value }
	or_default(&p.title, filepath.base(dir) if p.name == "" else p.name)
	or_default(&p.name, clean_name(filepath.base(dir)))
	if clean_name(p.name) != p.name { complain("%s: \"name\" is what the game's files are called: letters, digits, '-' and '_', and not %q", path, p.name); return }
	or_default(&p.simulation, "sim")
	or_default(&p.host, "host")
	or_default(&p.view, "view")
	or_default(&p.tests, "tests")
	or_default(&p.assets, "assets")
	or_default(&p.graphics, "raylib")
	or_default(&p.sdk, SDK)
	for folder in ([]string{p.simulation, p.host, p.view, p.tests, p.assets}) {
		inside := folder[0] != '/' && folder[0] != '.'
		for part in strings.split(folder, "/") do if part == "" || part == ".." do inside = false
		for r in folder do if r == ':' || r == '\\' || r == '"' do inside = false
		if !inside { complain("%s: %q has to be a folder in the game's own, written with '/'", path, folder); return }
	}
	if p.graphics != "raylib" && p.graphics != "sdl3" { complain("%s: \"graphics\" is \"raylib\" or \"sdl3\", and not %q", path, p.graphics); return }
	p.build = join(dir, ".build")
	p.frontend = frontend_folder()
	if p.frontend == "" { complain("the frontend's own folder isn't beside this program: set CHEETAH_ODIN to it"); return }
	p.sdk_dir = find_sdk(p.sdk)
	if p.sdk_dir == "" { complain("Cheetah %s isn't installed here: set CHEETAH_SDK to its folder", p.sdk); return }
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

// ------------------------------------------------------------------------------------------------------ other programs

Ran :: struct { code: int, out, err: string }

run_quietly :: proc(command: []string, dir := "") -> Ran {
	if !can_be_given(command) do return {code = 2}
	state, out, err, e := os.process_exec({command = command, working_dir = dir}, context.allocator)
	if e != nil { complain("%s didn't start: %v", command[0], e); return {code = 1} }
	return {state.exit_code, string(out), string(err)}
}

// Odin's library starts a program with one line of text on Windows, in which it leaves out an empty argument and parts one at a tab
can_be_given :: proc(command: []string) -> bool {
	when ODIN_OS == .Windows do for a in command {
		if a == "" { complain("an argument is empty: %s", strings.join(command[1:], " ")); return false }
		if strings.contains_any(a, "\t\r\n") && !strings.contains_any(a, "()[]{}^=;!'+,`~\" ") { complain("a tab or a new line in an argument can't be passed on: %q", a); return false }
	}
	return true
}

// With this console as its own. It ends with this program.
run_here :: proc(command: []string, dir := "", env: []string = nil) -> int {
	if !can_be_given(command) do return 2
	p, e := os.process_start({command = command, working_dir = dir, env = env, stdout = os.stdout, stderr = os.stderr, stdin = os.stdin})
	if e != nil { complain("%s didn't start: %v", command[0], e); return 1 }
	state, _ := os.process_wait(p)
	return state.exit_code
}

// The same, but each line that it logs is heard first, and isn't shown when `hear` says that it was meant for that alone
run_heard :: proc(command: []string, data: ^$T, hear: proc(line: string, data: ^T) -> bool) -> int {
	if !can_be_given(command) do return 2
	read, write, piped := os.pipe()
	if piped != nil { complain("no pipe can be made: %v", piped); return 1 }
	defer os.close(read)
	p, e := os.process_start({command = command, stdout = os.stdout, stderr = write, stdin = os.stdin})
	os.close(write)
	if e != nil { complain("%s didn't start: %v", command[0], e); return 1 }
	kept := make([dynamic]u8)
	some: [4096]u8
	for {
		n, err := os.read(read, some[:])
		if n > 0 do append(&kept, ..some[:n])
		from := 0
		for at := slice.linear_search(kept[from:], '\n') or_else -1; at >= 0; at = slice.linear_search(kept[from:], '\n') or_else -1 {
			line := kept[from:][:at + 1]
			if !hear(string(line), data) do os.write(os.stderr, line)
			from += at + 1
		}
		remove_range(&kept, 0, from)
		if err != nil || n <= 0 do break
	}
	if len(kept) > 0 && !hear(string(kept[:]), data) do os.write(os.stderr, kept[:])
	state, _ := os.process_wait(p)
	return state.exit_code
}

// The environment with some variables more
with_env :: proc(more: ..string) -> []string {
	all, _ := os.environ(context.allocator)
	result := make([dynamic]string)
	for e in all {
		key := e[:strings.index_byte(e, '=') if strings.index_byte(e, '=') > 0 else len(e)]
		replaced := false
		for m in more do if strings.equal_fold(m[:strings.index_byte(m, '=')], key) do replaced = true
		if !replaced do append(&result, e)
	}
	append(&result, ..more)
	return result[:]
}
