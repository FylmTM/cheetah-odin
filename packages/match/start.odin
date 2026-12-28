// Starting and stopping a match: Cheetah's library is loaded from what `cheetah build` wrote, and a program has one match
// at a time.
package match

import "base:intrinsics"
import "core:c"
import "core:dynlib"
import "core:fmt"
import "core:hash"
import "core:mem"
import "core:os"
import "core:slice"
import "core:strconv"
import "core:strings"

// What this system calls a library, and the one of Cheetah's that runs a match
LIBRARY :: "." + dynlib.LIBRARY_FILE_EXTENSION
EMBED :: ("purr_embed" when ODIN_OS == .Windows else "libpurr_embed") + LIBRARY

// For this program and what it starts, before a match does: whoever hosts one takes players from this machine alone,
// and no relay is asked for a room but one that PURR_RELAY names. What tests want, and programs that meet here anyway.
// PURR_HIDDEN=0 in the environment is the other way, unless `whatever`.
only_this_machine :: proc(whatever := false) {
	if v := os.get_env("PURR_HIDDEN", context.temp_allocator); v != "" && !(whatever && v == "0") do return
	os.set_env("PURR_HIDDEN", "1")
	// C's library has read the environment by now, and what's changed there has to go through it
	when ODIN_OS == .Windows {
		if library, loaded := dynlib.load_library("ucrtbase.dll"); loaded {
			if address, found := dynlib.symbol_address(library, "_putenv_s"); found {
				(cast(proc "c" (name, value: cstring) -> c.int)address)("PURR_HIDDEN", "1")
			}
		}
	}
}

// Whether these arguments of a match ask for nobody elsewhere: to join one on another machine it needs the way there.
// Cheetah hosts whatever else it's told
stays_here :: proc(args: []string) -> bool {
	if slice.contains(args, "--host") do return true
	for a, i in args {
		if a == "--join" do return false
		if a == "--connect" &&
		   i + 1 < len(args) &&
		   !strings.has_prefix(args[i + 1], "127.") &&
		   !strings.has_prefix(args[i + 1], "localhost") {
			return false
		}
	}
	return true
}

// `folder` is what `cheetah build` wrote, `.out/match` in the game's folder. `args` are Cheetah's own: --host,
// --connect <address:port>, --join <room>, --seed <number>, --latency <ms>, --jitter <ms>, --loss <percent>. The
// machine of the player who opens a match runs it, unless they say --hosting consensus, which needs a project of
// PurrNet's.
//
// One match can run in a program at a time: another is refused until this one is stopped.
start :: proc(
	m: ^Match,
	folder: string,
	args: []string = nil,
	game := "game",
	tick_rate := 0,
) -> (
	why: string,
	ok: bool,
) {
	when ODIN_TEST do only_this_machine() // So that a test asks no firewall
	if why, ok = hold(m); !ok do return
	defer if !ok do stop(m) // What it had begun is let go of, and another try is a first one
	if why, ok = load(m, folder); !ok do return
	m.allocator = context.allocator
	m.messages.allocator = m.allocator
	m.entered.allocator = m.allocator
	m.folder = strings.clone(folder, m.allocator)
	m.tick_rate = tick_rate
	first := [?]string{game, "--hosting", "player"} // What `args` say of it comes later, and counts
	m.argv = make([]cstring, len(first) + len(args), m.allocator)
	for a, i in first do m.argv[i] = strings.clone_to_cstring(a, m.allocator)
	for a, i in args do m.argv[len(first) + i] = strings.clone_to_cstring(a, m.allocator)
	desc := Desc {
		argc        = c.int(len(m.argv)),
		argv        = raw_data(m.argv),
		tick_rate   = c.int(tick_rate),
		library_dir = strings.clone_to_cstring(m.folder, context.temp_allocator),
		game_name   = m.argv[0],
		build_hint  = "run cheetah build",
	}
	mem.dynamic_arena_init(&m.arena, m.allocator, m.allocator)
	m.handle = m.api.create(&desc)
	if m.handle == nil do return strings.clone_from_cstring(m.api.problems(nil), context.temp_allocator), false
	m.library_number = running_library(m.folder)
	if !read_schema(m) {
		said := m.messages[len(m.messages) - 1] if len(m.messages) > 0 else ""
		return fmt.tprintf("the schema of %s can't be read. %s", folder, said), false
	}
	return "", true
}

// Cheetah's library, with every function this program calls
@(private)
load :: proc(m: ^Match, folder: string) -> (why: string, ok: bool) {
	path := fmt.tprintf("%s/%s", folder, EMBED)
	loaded: bool
	m.library, loaded = dynlib.load_library(path)
	if !loaded {
		return fmt.tprintf("couldn't load %s: build the game first (cheetah build). %s", path, dynlib.last_error()),
			false
	}
	missing, one := 0, ""
	for f in table(&m.api) {
		address, found := dynlib.symbol_address(m.library, f.name)
		if !found && !f.optional do missing, one = missing + 1, f.name
		(^rawptr)(f.at)^ = address
	}
	if missing > 0 {
		return fmt.tprintf(
				"%s lacks %d functions this program calls, %s for one: it's of another version of Cheetah",
				path,
				missing,
				one,
			),
			false
	}
	if m.api.abi() != ABI {
		return fmt.tprintf("%s has ABI %d, and this program was written for %d", path, m.api.abi(), ABI), false
	}
	return "", true
}

// Ends the match and lets go of everything. Another can start then.
stop :: proc(m: ^Match) {
	if m.handle != nil {
		m.api.desync_check(m.handle, false) // It would stay on for the next match
		m.api.destroy(m.handle)
	}
	if m.arena.block_size > 0 do mem.dynamic_arena_destroy(&m.arena)
	// The library stays loaded: Cheetah has threads in it that nothing ends or waits for. Another match starts in it
	// anew
	free_schema(&m.layout)
	for text in m.messages do delete(text, m.allocator)
	delete(m.messages)
	for text in m.entered do delete(text, m.allocator)
	delete(m.entered)
	delete(m.folder, m.allocator)
	for a in m.argv do delete(a, m.allocator)
	delete(m.argv, m.allocator)
	held := m.holds
	m^ = {
		quiet = m.quiet,
	}
	if held {
		os.unset_env(CLAIMED)
		intrinsics.atomic_store(&taken, false)
	}
}

// ------------------------------------------------------------------------------------------------- one match at a time

@(private)
taken: bool // Cheetah's library has room for one match, and two copies of it would share its files

@(private)
CLAIMED :: "CHEETAH_MATCH_RUNS_IN"

// Takes the program's one place for a match, until `stop`
@(private)
hold :: proc(m: ^Match) -> (why: string, ok: bool) {
	if m.holds do return "this match runs already: stop it before it starts anew", false
	ANOTHER :: "a match runs in this program already, and there can be one at a time: stop it first"
	if _, free := intrinsics.atomic_compare_exchange_strong(&taken, false, true); !free do return ANOTHER, false
	if !claim() {
		intrinsics.atomic_store(&taken, false)
		return ANOTHER, false
	}
	m.holds = true
	return "", true
}

// A view is a library with variables of its own, so that a match that runs is noted where the whole program can see it.
// A program that this one starts has the note as well, with another's number.
@(private)
claim :: proc() -> bool {
	own := fmt.tprint(os.get_pid())
	if os.get_env(CLAIMED, context.temp_allocator) == own do return false
	return os.set_env(CLAIMED, own) == nil
}

// Whether it was started and not stopped. One that wasn't has nothing to show and does nothing: every call is fine
@(private)
runs :: proc(m: ^Match) -> bool {return m.handle != nil}

@(private)
NOT_STARTED :: "the match isn't started"

// ---------------------------------------------------------------------------------------------- the builds in a folder

// Cheetah takes the one with the highest number
@(private)
newest_library :: proc(folder: string) -> (most: int) {
	entries, _ := os.read_all_directory_by_path(folder, context.temp_allocator)
	for e in entries {
		if strings.has_prefix(e.name, "game-") && strings.has_suffix(e.name, LIBRARY) {
			if n, is := strconv.parse_int(e.name[len("game-"):len(e.name) - len(LIBRARY)], 10); is do most = max(most, n)
		}
	}
	return
}

// The one that runs. A newer one can be there already, so the highest number doesn't say it. Cheetah loads a copy,
// loaded-<number>-<process>, and has no other of them loaded once it has said that a build took over. What ended
// without tidying up leaves its copies, so the name alone doesn't say it either. 0: none is loaded
@(private)
running_library :: proc(folder: string) -> int {
	entries, _ := os.read_all_directory_by_path(folder, context.temp_allocator)
	for e in entries {
		if !strings.has_prefix(e.name, "loaded-") || !strings.has_suffix(e.name, LIBRARY) do continue
		// With a third number where that name was taken
		numbers := strings.split(e.name[len("loaded-"):len(e.name) - len(LIBRARY)], "-", context.temp_allocator)
		if len(numbers) < 2 || numbers[1] != fmt.tprint(os.get_pid()) do continue
		n := strconv.parse_int(numbers[0], 10) or_continue
		if is_loaded(fmt.tprintf("%s/%s", folder, e.name)) do return n
	}
	return 0
}

// A number for what's in the library that a match in this folder runs with, or 0
library_mark :: proc(folder: string) -> u64 {
	path := fmt.tprintf("%s/game-%d%s", folder, newest_library(folder), LIBRARY)
	data, err := os.read_entire_file(path, context.allocator)
	defer delete(data)
	return hash.fnv64a(data) if err == nil else 0
}
