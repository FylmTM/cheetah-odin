package cli

import "core:fmt"
import "core:os"
import "core:strings"

// What opens a game's window and draws, as "graphics" in its cheetah.json says. All that the command knows of one is its line
// here: another is a package in engine/ with an app.Window, a line, and a folder in template/.
Engine :: struct {
	name:    string, // In cheetah.json, and of its package
	vendor:  string, // The library's folder in Odin's vendor collection
	library: string, // Its DLL there, which a program and its view share
	define:  string, // Says whether Odin takes that DLL. Without one it always does; with one, a release has the library inside
	license: string, // Of the library, in that folder too
	parts:   string, // Those of what's inside the library, if it has more: a file of its package
}

ENGINES := [?]Engine {
	{name = "raylib", vendor = "raylib", library = "windows/raylib.dll", define = "RAYLIB_SHARED", license = "LICENSE", parts = "parts.txt"},
	{name = "sdl3", vendor = "sdl3", library = "SDL3.dll", license = "LICENSE.txt"},
}

find_engine :: proc(name: string) -> ^Engine {
	for &e in ENGINES do if e.name == name do return &e
	return nil
}

// "raylib" or "sdl3"
engine_names :: proc() -> string {
	names := make([dynamic]string)
	for e in ENGINES do append(&names, fmt.aprintf("%q", e.name))
	return strings.join(names[:], " or ")
}

// Whether what's built has the engine's library, and where from
Linked :: enum { None, Shared, Inside }

// Where Odin's compiler has its libraries
vendor_folder :: proc(p: Project) -> string { return join(slashes(strings.trim_space(run_quietly({p.odin, "root"}).out)), "vendor") }

// Which Odin it is, as another builds another program of the same sources
odin_version :: proc(p: Project) -> string {
	@(static) said: string
	if said == "" do said = strings.trim_space(run_quietly({p.odin, "version"}).out)
	return said
}

// The engine's library, beside the programs that load it: the view's own and the program around it have to share one
put_library :: proc(p: Project, folder: string, release: bool) -> bool {
	when ODIN_OS != .Windows do return true
	if release && p.engine.define != "" do return true // It's inside
	from := join(vendor_folder(p), p.engine.vendor, p.engine.library)
	to := join(slashes(folder), p.engine.library[strings.last_index_byte(p.engine.library, '/') + 1:])
	if there, known := number_of(to); known do if wanted, is := number_of(from); is && wanted == there do return true // Another Odin has another
	os.make_directory_all(folder)
	if e := os.copy_file(to, from); e != nil { complain("%s can't be copied to %s: %v", from, to, e); return false }
	return true
}
