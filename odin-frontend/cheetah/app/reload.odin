package app

import "core:dynlib"
import "core:encoding/json"
import "core:fmt"
import "core:mem"
import "core:os"
import "core:strings"
import "core:time"
import "cheetah:carry"
import "cheetah:match"
import rl "vendor:raylib"

// ------------------------------------------------------------------------------------------------- the view's library, live

@(private)
Pair :: struct { schema, view: string, library: int }
@(private)
Live :: struct { schema, view: string, library: int, before: Pair } // live.json: which view goes with which rules (cli/publish.odin)

@(private)
Loader :: struct {
	folder:  string,
	view:    View,
	state:   rawptr,
	written: time.Time, // When the live.json that `wanted` is from was written
	wanted:  Live,
	loaded:  string, // The one of these that runs, or was refused
	schema:  string, // Which rules it was built with
	missing: string, // The one that couldn't be loaded, and when that was tried last
	tried:   time.Tick,
	waits:   time.Tick, // Since when the match doesn't have the rules of the one that's wanted
	waited:  bool, // It was said
	count:   int,
	said:    string, // What stands in the way of the newest build, for the window
	said_at: time.Time,
}

@(private)
make_state :: proc(l: ^Loader) {
	l.state, _ = mem.alloc(max(l.view.size, 1), max(l.view.align, 16))
}

// Reads which view is the newest, if that changed. False when there's none
@(private)
read_live :: proc(l: ^Loader) -> bool {
	path := fmt.tprintf("%s/live.json", l.folder)
	written, err := os.modification_time_by_path(path)
	if err != nil do return false
	if written == l.written do return true
	data, err2 := os.read_entire_file(path, context.temp_allocator)
	if err2 != nil do return false // It's being replaced: again shortly
	wanted: Live
	if json.unmarshal(data, &wanted) != nil do return false
	l.written = written
	for text in ([]string{l.wanted.schema, l.wanted.view, l.wanted.before.schema, l.wanted.before.view}) do delete(text)
	l.wanted = wanted
	l.waits, l.waited = time.tick_now(), false
	return true
}

// The view that a game begins with: the newest, unless the match is still the one before, as its build was cut off or goes on
@(private)
load_first :: proc(l: ^Loader, a: ^App, m: ^match.Match) -> bool {
	for pair in ([]Pair{{l.wanted.schema, l.wanted.view, l.wanted.library}, l.wanted.before}) {
		if pair.library == m.library_number && pair.schema == m.layout.names_file {
			if !load(l, a, pair.view, nil) do return false
			l.schema = strings.clone(pair.schema)
			return true
		}
	}
	return false
}

// Loads a view. The old library stays loaded: only developers reload, and nothing that points into it (a
// text, a procedure, a type) can dangle then. `cheetah` gives every build a name of its own, so none is in the way of the next.
@(private)
load :: proc(l: ^Loader, a: ^App, view: string, m: ^match.Match) -> bool {
	path := fmt.tprintf("%s/%s", l.folder, view)
	library, loaded := dynlib.load_library(path)
	if !loaded { // It can be open in another program for a moment, whatever guards the computer: `look` tries again
		l.tried = time.tick_now()
		if l.missing != view { delete(l.missing); l.missing = strings.clone(view); fmt.eprintfln("cheetah: %s can't be loaded: %s. Trying again until it can", path, dynlib.last_error()) }
		return false
	}
	delete(l.loaded)
	l.loaded = strings.clone(view)
	address, found := dynlib.symbol_address(library, "cheetah_view")
	if !found {
		fmt.eprintln("cheetah: the view has no `@(export) cheetah_view :: proc() -> app.View { return app.view(State, start, frame, stop) }`")
		dynlib.unload_library(library)
		return false
	}
	view := (proc() -> View)(address)()
	if view.stamp != stamp() {
		fmt.eprintln("cheetah: the view is of another version of the frontend than this program. Going on with the last: end the program and build again")
		dynlib.unload_library(library)
		return false
	}
	before, state := l.view, l.state
	l.view = view
	l.count += 1
	if state == nil { make_state(l); return true }
	if m != nil do match.forget_types(m) // The program's types are other ones now, and laid out anew
	to, from := (carry.Info)(view.info), (carry.Info)(before.info)
	// Its memory stays where it is, and all that points there, unless something in it has its type by number
	field, why := carry.unknown(from), "what an `any` or a typeid stands for can be another type now"
	if field == "" && carry.same(to, from) do return true
	make_state(l)
	lost: []string
	if field == "" do field, why = carry.stuck(to, from), "its type changed, and it has addresses in it"
	if field == "" do field, why = carry.blurred(to), "a #raw_union doesn't say whether it has an address, which would have to change"
	if field == "" { field, lost = carry.value(l.state, state, to, from); why = "what it points to has another place now, or is no more" }
	if field != "" {
		fmt.eprintfln("cheetah: the view begins anew: its State.%s can't be carried over: %s", field, why)
		before.stop(state, a)
		make_state(l)
		view.start(l.state, a)
	}
	for name in lost do fmt.eprintfln("cheetah: the new type of the view's State.%s can't hold all that it had, and what it can't is zero", name)
	return true
}

// Loads the view if there is a newer one, and the match has the rules that it was built with. True when it did
@(private)
look :: proc(l: ^Loader, a: ^App, m: ^match.Match) -> bool {
	if l.wanted.view == l.loaded || l.wanted.view == l.missing && time.tick_since(l.tried) < time.Second / 4 do return false
	if l.wanted.schema != m.layout.names_file || l.wanted.library != m.library_number {
		if !l.waited && time.tick_since(l.waits) > 3 * time.Second {
			l.waited = true
			fmt.eprintln("cheetah: there's a newer view, for rules that this match hasn't taken: both go on as they were")
		}
		return false
	}
	if !load(l, a, l.wanted.view, m) do return false
	delete(l.schema)
	l.schema = strings.clone(l.wanted.schema)
	fmt.eprintfln("cheetah: view reloaded (%d)", l.count - 1)
	return true
}

// Whether the match has other types already than the view was built with, whose successor can't be loaded yet. It would read
// nothing of them, and say so
@(private)
behind :: proc(l: ^Loader, m: ^match.Match) -> bool { return l.schema != m.layout.names_file && l.wanted.view != l.loaded && l.wanted.schema == m.layout.names_file }

// What `cheetah dev` can't build is in the window too, until it can
@(private)
notice :: proc(l: ^Loader, size: [2]f32) {
	path := fmt.tprintf("%s/errors.txt", l.folder)
	at, err := os.modification_time_by_path(path)
	if err != nil { delete(l.said); l.said = ""; return }
	if at != l.said_at {
		l.said_at = at
		text, _ := os.read_entire_file(path, context.temp_allocator)
		delete(l.said)
		l.said = strings.clone(strings.trim_space(string(text)))
	}
	if l.said == "" do return
	lines := strings.split_lines(l.said, context.temp_allocator)
	lines = lines[:min(len(lines), 8)]
	height := i32(len(lines)) * 14 + 16
	rl.DrawRectangle(0, i32(size.y) - height, i32(size.x), height, {90, 10, 20, 230})
	for line, i in lines do rl.DrawText(fmt.ctprint(line), 10, i32(size.y) - height + 8 + i32(i) * 14, 10, rl.WHITE)
}

// What the program and a view have to agree on: how the types that both use are laid out
@(private)
stamp :: proc() -> u64 {
	of_compiler := u64(14695981039346656037)
	for b in transmute([]u8)string(ODIN_VERSION) do of_compiler = (of_compiler ~ u64(b)) * 1099511628211
	return carry.hash(View, carry.hash(App, of_compiler))
}
