// Cheetah's engine, compiled once instead of for each game. Cheetah's compiler builds its engine and its physics from C
// into every game's own folder, and that takes nearly all of the time that a first build does. They're the same for all
// games, so they're kept beside the SDK, and lent to a game that has none that fits. A library that's built without an
// option doesn't need any of this: the engine for it comes compiled with the SDK.
//
// A mistake here can only cost time: what's lent has the stamp that Cheetah's compiler made it with, and what doesn't
// go with this SDK and these flags it compiles anew.
package build

import "core:fmt"
import "core:os"
import "core:strings"

// What a build is for. The engine is compiled in another way for each, and only on Linux into another folder
@(private)
Made_For :: enum {
	Running,
	Library,
	Server,
}

// Where Cheetah's compiler keeps what it made of a game's source with these options: <source>/.purr/<this>
@(private = "file")
configuration :: proc(options: []string, made_for: Made_For) -> string {
	kind, level, system := "debug", "", ""
	for o in options {
		switch o {
		case "--release":
			if kind == "debug" do kind = "release"
		case "--distribution":
			kind = "distribution" // Whatever else is said
		case "-O0", "-O1", "-O2", "-O3":
			level = o
		case "--linux":
			if ODIN_OS != .Linux do system = "linux-"
		}
	}
	return fmt.aprintf("%s%s-%s%s", system, "server-embedded" if made_for == .Server else "native", kind, level)
}

// The game's folder with it, and the one that it's kept in: beside the SDK, so that both go together. An SDK that
// somebody set themselves can change, and nothing is kept of that
@(private = "file")
engine_folders :: proc(
	r: ^Rules,
	source: string,
	options: []string,
	made_for: Made_For,
) -> (
	game, kept: string,
	ok: bool,
) {
	if r.sdk != own_sdk(r.home) do return
	name := configuration(options, made_for)
	kept = fmt.aprintf("%s/%s/sdk/engine-%s/%s%s", r.home, OUT, SDK, name, "-library" if made_for == .Library else "")
	return join(source, ".purr", name), kept, true
}

// Before a build of what's in `source` with these options
@(private)
lend_engine :: proc(r: ^Rules, source: string, options: []string, made_for: Made_For) {
	game, kept, ok := engine_folders(r, source, options, made_for)
	if !ok do return
	for part in engine_parts(r, kept, options, made_for) {
		if !same_stamps(join(kept, part), join(game, part)) do copy_objects(join(kept, part), join(game, part))
	}
}

// After one that went well
@(private)
keep_engine :: proc(r: ^Rules, source: string, options: []string, made_for: Made_For) {
	game, kept, ok := engine_folders(r, source, options, made_for)
	if !ok do return
	for part in engine_parts(r, game, options, made_for) {
		from, to := join(game, part), join(kept, part)
		if same_stamps(from, to) do continue
		// Several can do this at once. Each puts a whole one in place, and any of them will do
		mark := fmt.aprintf("%d-%d", os.get_pid(), os.get_current_thread_id())
		new, old := fmt.aprintf("%s.new-%s", to, mark), fmt.aprintf("%s.old-%s", to, mark)
		if copy_objects(from, new) {
			if os.exists(to) do os.rename(to, old)
			// Something may look into the new files for a moment. If it stays there, the one from before goes back
			if move_file(new, to) != nil && !os.exists(to) do os.rename(old, to)
		}
		if os.exists(new) do os.remove_all(new)
		if os.exists(old) do os.remove_all(old)
	}
}

// The folders in it that are the same for every game: the engine, and those of Cheetah's packages that have C. The
// latter aren't where they're made with the game's own header, for a server, or with its defines
@(private = "file")
engine_parts :: proc(r: ^Rules, folder: string, options: []string, made_for: Made_For) -> []string {
	parts := make([dynamic]string)
	for name in ([]string{"engine", "engine-pic"}) {
		if os.exists(join(folder, name, "stamp")) do append(&parts, name)
	}
	if made_for == .Server do return parts[:]
	for o in options {
		if strings.has_prefix(o, "--define") do return parts[:]
	}
	for name in ([]string{"c/packages", "c-pic/packages"}) {
		packages, _ := os.read_all_directory_by_path(join(folder, name), context.allocator)
		for p in packages {
			if os.is_dir(join(r.sdk, "src/packages", strings.to_lower(p.name))) do append(&parts, join(name, p.name))
		}
	}
	return parts[:]
}

@(private = "file")
is_stamp :: proc(name: string) -> bool {return name == "stamp" || strings.has_suffix(name, ".stamp")}

@(private = "file")
same_stamps :: proc(a, b: string) -> bool {
	entries, _ := os.read_all_directory_by_path(a, context.allocator)
	for e in entries {
		if is_stamp(e.name) && !same_file(join(a, e.name), join(b, e.name)) do return false
	}
	return true
}

// Stamps say that the objects beside them are whole. So they go first and come last, and only if they're still the ones
// that were there before: another program can put another engine in the place of this one meanwhile
@(private = "file")
copy_objects :: proc(from, to: string) -> bool {
	os.make_directory_all(to)
	there, _ := os.read_all_directory_by_path(to, context.allocator)
	for e in there {
		if is_stamp(e.name) do os.remove(join(to, e.name))
	}
	entries, err := os.read_all_directory_by_path(from, context.allocator)
	if err != nil do return false
	stamps := make(map[string]string)
	for e in entries {
		if e.type != .Regular || !is_stamp(e.name) do continue
		stamp, unread := os.read_entire_file(join(from, e.name), context.allocator)
		if unread != nil do return false
		stamps[e.name] = string(stamp)
	}
	for e in entries {
		if e.type != .Regular || is_stamp(e.name) do continue
		if os.copy_file(join(to, e.name), join(from, e.name)) != nil do return false
	}
	for name, stamp in stamps {
		now, unread := os.read_entire_file(join(from, name), context.allocator)
		if unread != nil || string(now) != stamp do return false
	}
	for name, stamp in stamps {
		if os.write_entire_file(join(to, name), transmute([]u8)stamp) != nil do return false
	}
	return true
}
