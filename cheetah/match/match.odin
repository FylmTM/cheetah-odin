// A match, from the native side: a window with a view, a test, a dedicated tool. It loads what `cheetah build` made of
// the simulation, runs it a frame at a time, and gives and takes the simulation's own Odin types:
//
//	m: match.Match
//	if why, ok := match.start(&m, folder); !ok do fmt.panicf("%s", why)
//	for running {
//		match.frame(&m, seconds, &input, size)
//		for row in match.rows(&m, game.Player) do draw(row.at, row.entity)
//		for hit in match.events(&m, game.Hit) do spark(hit.at)
//	}
//	match.stop(&m)
//
// What a value holds of the match's memory, its text and lists, is good until the next frame.
package match

import "base:intrinsics"
import "cheetah:sim"
import "core:c"
import "core:dynlib"
import "core:fmt"
import "core:hash"
import "core:mem"
import "core:os"
import "core:reflect"
import "core:slice"
import "core:strconv"
import "core:strings"
import "core:time"

@(private)
ABI :: 65

// -------------------------------------------------------------------------------------- purr/embed.h, laid out in Odin

Input :: struct {
	keys:            [16]u8, // Held, a bit each, in Key's order
	mouse:           [2]f32, // Logical pixels from the top left, y down
	wheel:           [2]f32,
	moved:           [2]f32,
	mouse_buttons:   u32, // Mouse's bits
	mouse_locked:    bool,
	gamepad:         bool,
	touchscreen:     bool,
	_:               u8,
	left, right:     [2]f32, // Sticks, y down
	triggers:        [2]f32,
	// South, east, west, north, the shoulders, the sticks, start, select, and the d-pad's up, down, left, right
	gamepad_buttons: u32,
	text_count:      u32,
	text:            [32]u32, // Typed since the last frame
	touch_count:     u32,
	touches:         [32]struct {
		phase, source: u32,
		at:            [2]f32,
	},
	keys_pressed:    [16]u8, // Went down since the last frame
	mouse_pressed:   u32,
	gamepad_pressed: u32,
}

#assert(size_of(Input) == 748)

// In purr/devices.h's order
Key :: enum u8 {
	A,
	B,
	C,
	D,
	E,
	F,
	G,
	H,
	I,
	J,
	K,
	L,
	M,
	N,
	O,
	P,
	Q,
	R,
	S,
	T,
	U,
	V,
	W,
	X,
	Y,
	Z,
	N0,
	N1,
	N2,
	N3,
	N4,
	N5,
	N6,
	N7,
	N8,
	N9,
	Space,
	Enter,
	Escape,
	Tab,
	Backspace,
	Insert,
	Delete,
	Home,
	End,
	Page_Up,
	Page_Down,
	Up,
	Down,
	Left,
	Right,
	Left_Shift,
	Right_Shift,
	Left_Ctrl,
	Right_Ctrl,
	Left_Alt,
	Right_Alt,
	Caps_Lock,
	F1,
	F2,
	F3,
	F4,
	F5,
	F6,
	F7,
	F8,
	F9,
	F10,
	F11,
	F12,
	Minus,
	Equals,
	Left_Bracket,
	Right_Bracket,
	Backslash,
	Semicolon,
	Quote,
	Comma,
	Period,
	Slash,
	Backquote,
	Numpad0,
	Numpad1,
	Numpad2,
	Numpad3,
	Numpad4,
	Numpad5,
	Numpad6,
	Numpad7,
	Numpad8,
	Numpad9,
	Numpad_Enter,
	Numpad_Plus,
	Numpad_Minus,
	Numpad_Multiply,
	Numpad_Divide,
	Numpad_Period,
}

Mouse_Button :: enum u8 {
	Left,
	Right,
	Middle,
	Back,
	Forward,
}

key_down :: proc(i: ^Input, k: Key) -> bool {return i.keys[u8(k) / 8] & (1 << (u8(k) % 8)) != 0}
key_pressed :: proc(i: ^Input, k: Key) -> bool {return i.keys_pressed[u8(k) / 8] & (1 << (u8(k) % 8)) != 0}
key_set :: proc(i: ^Input, k: Key, down: bool, pressed := false) {
	if down {
		i.keys[u8(k) / 8] |= 1 << (u8(k) % 8)
	} else {
		i.keys[u8(k) / 8] &~= 1 << (u8(k) % 8)
	}
	if pressed do i.keys_pressed[u8(k) / 8] |= 1 << (u8(k) % 8)
}

mouse_down :: proc(i: ^Input, b: Mouse_Button) -> bool {return i.mouse_buttons & (1 << u8(b)) != 0}
mouse_pressed :: proc(i: ^Input, b: Mouse_Button) -> bool {return i.mouse_pressed & (1 << u8(b)) != 0}

Session_State :: enum u32 {
	None,
	Connecting,
	Playing,
}

Status :: struct {
	state:                                                                       Session_State,
	// player: its number and one, 0 for none
	reason, player, ping_ms, verified_tick, predicted_tick, delay_ticks:         u32,
	// `resyncs` counts ticks that came out otherwise here than on the server: a fault
	resyncs, world_resends, repairs:                                             u32,
	sent_bytes, received_bytes:                                                  u64,
	server, open:                                                                bool,
	consensus, _:                                                                u8,
	room_bytes:                                                                  [64]u8,
	message_bytes:                                                               [256]u8,
	quit, start_held:                                                            u8,
	match_number:                                                                u16,
	disconnects, again_ticks, sent_rate, received_rate, again_rate, ahead_ticks: u32,
}

#assert(size_of(Status) == 408)

Travel_State :: enum u32 {
	Off,
	None,
	Live,
	Paused,
	Replay,
}

// What would do something now, for an editor's buttons: pausing either way, showing the tick before, a step, going on
// from the tick shown, `recording` and `replay`
Can :: enum u32 {
	Pause,
	Back,
	Step,
	Continue,
	Save,
	Open,
}

Travel :: struct {
	state:                                                             Travel_State,
	first, kept, last, shown, tick_rate, checked, differs, unreadable: u32,
	playing:                                                           bool,
	other_build:                                                       u8,
	background:                                                        bool,
	followed:                                                          u8,
	hash, expected, got:                                               u64,
	why, refused:                                                      [128]u8,
	fields_reset, entities_dropped, tasks_dropped:                     u32,
	can:                                                               bit_set[Can;u32],
}

#assert(size_of(Travel) == 336)

Checkpoint :: struct {
	tick, fields_reset, entities_dropped, tasks_dropped: u32,
	converted, reopen:                                   bool,
	_:                                                   [2]u8,
	lost:                                                [256]u8,
	said:                                                [512]u8,
}

#assert(size_of(Checkpoint) == 788)

Profile :: struct {
	ticks, ticks_again, rollbacks, _:            u32,
	systems_ms, after_ms, again_ms, rollback_ms: f64,
}

@(private)
Said :: struct {
	weight, kind, size, line: u32,
	text, file:               cstring,
}

@(private)
Desc :: struct {
	game, pack:                                 rawptr,
	pack_size:                                  c.size_t,
	tick_rate, argc:                            c.int,
	argv:                                       [^]cstring,
	game_name, relay, library_dir, project_key: cstring,
	start_held:                                 bool,
	build_hint:                                 cstring,
}

@(private)
Request :: enum c.int {
	None,
	Start,
	Join,
	Connect,
	Leave,
	Open,
	Close,
}

Handle :: distinct rawptr

Api :: struct {
	abi:                   proc "c" () -> u32,
	create:                proc "c" (desc: ^Desc) -> Handle,
	destroy:               proc "c" (e: Handle),
	frame:                 proc "c" (e: Handle, seconds: f32, input: ^Input, width, height: f32) -> f64,
	reload_check:          proc "c" (e: Handle),
	view:                  proc "c" (e: Handle, size: ^u32) -> [^]u8,
	view_verified:         proc "c" (e: Handle, size: ^u32) -> [^]u8,
	schema:                proc "c" (e: Handle, size: ^u32) -> [^]u8,
	status_of:             proc "c" (e: Handle, out: ^Status),
	log_next:              proc "c" (e: Handle, out: ^Said) -> bool,
	problems:              proc "c" (e: Handle) -> cstring,
	refused:               proc "c" (e: Handle) -> cstring,
	command:               proc "c" (e: Handle, type: u32, birth, lineage: u64, value: rawptr, size: u32) -> bool,
	// Its number, and 0 for one that did nothing
	request:               proc "c" (e: Handle, kind: Request, text: cstring, number: u32) -> u32,
	match_field:           proc "c" (
		e: Handle,
		type, offset: u32,
		birth, lineage: u64,
		value: rawptr,
		size: u32,
	) -> bool,
	local_value:           proc "c" (e: Handle, type: u32, birth, lineage: u64, value: rawptr, size: u32) -> bool,
	travel_of:             proc "c" (e: Handle, out: ^Travel),
	travel_keep:           proc "c" (e: Handle, seconds: f32),
	pause:                 proc "c" (e: Handle, paused: bool) -> bool,
	step:                  proc "c" (e: Handle) -> bool,
	show:                  proc "c" (e: Handle, tick: u32) -> bool,
	continue_:             proc "c" (e: Handle) -> bool `dynlib:"purr_embed_continue"`,
	recording:             proc "c" (e: Handle, size: ^u32) -> [^]u8,
	replay:                proc "c" (e: Handle, data: rawptr, size: u32) -> bool,
	replay_end:            proc "c" (e: Handle),
	checkpoint_save:       proc "c" (e: Handle, folder, name: cstring, out: ^Checkpoint) -> bool,
	checkpoint_go:         proc "c" (e: Handle, folder, name: cstring, out: ^Checkpoint) -> bool,
	checkpoint_save_bytes: proc "c" (e: Handle, size: ^u32, out: ^Checkpoint) -> [^]u8,
	checkpoint_load_bytes: proc "c" (e: Handle, data: rawptr, size: u32, out: ^Checkpoint) -> bool,
	profile:               proc "c" (e: Handle, on: bool),
	profile_of:            proc "c" (e: Handle, out: ^Profile),
	profile_window:        proc "c" (e: Handle, seconds: f32, size: ^u32) -> [^]u8,
	profile_clear:         proc "c" (e: Handle),
	desync_check:          proc "c" (e: Handle, on: bool),
	correction_smoothing:  proc "c" (e: Handle, scale: f32),
	// In development alone
	console:               proc "c" (e: Handle, line: cstring, mode: Console_Mode) -> cstring `optional:"yes"`,
}

Console_Mode :: enum u32 {
	Run,
	Hint,
	Next,
	Previous,
	Up,
	Down,
	Submit,
	Open,
	Shortcut,
	Dump,
	Restore,
}

// ------------------------------------------------------------------------------------------------------------- a match

Match :: struct {
	api:            Api,
	library:        dynlib.Library,
	handle:         Handle,
	folder:         string,
	argv:           []cstring, // Cheetah reads it for as long as it runs
	layout:         Schema,
	packet:         Packet,
	// The frame's, of the world that the server has confirmed, once something `.Verified` was read in it
	confirmed:      Packet,
	confirmed_at:   int, // Which frame's
	input:          Input, // The last frame's
	frames:         int,
	library_number: int, // Which of the folder's libraries runs: game-<number>
	reloads:        int, // Builds of the simulation that came in so far
	messages:       [dynamic]string, // What Cheetah said and what didn't fit, newest last
	problems:       int, // How many of those were faults
	quiet:          bool, // Doesn't print them
	allocator:      mem.Allocator, // For the messages
	unread:         bool, // The running build can't be read: until another comes in, the match has nothing to show
	unfit:          string, // Why the value that was made ready last can't be in the match
	moved:          bool, // Another tick is to be shown than the one the frame is of
	tick_rate:      int, // What `start` was asked for, over the game's own
	still:          int, // One more than the tick run_ticks waited at in vain
	waiting:        bool, // It's asked for in `run_ticks`, now and then: each time queues one more input
	stepped:        int, // One more than the tick shown when a step was asked for that hasn't come yet
	entered:        [dynamic]string, // The console's lines, as they were written
	entered_at:     int, // Which of them Up and Down are at
	holds:          bool, // It's the program's one match
	// What `poke` and `poke_field` wrote since the frame, whose packet doesn't have it yet
	poked:          map[Poked][]u8,
	arena:          mem.Dynamic_Arena, // What values read from the packet hold
}

@(private)
Kind :: enum {
	Said,
	Problem,
	Reloaded,
	Restarted,
}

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

// `folder` is what `cheetah build` wrote, `.build/match` in the game's folder. `args` are Cheetah's own: --host,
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
	path := fmt.tprintf("%s/purr_embed.dll" when ODIN_OS == .Windows else "%s/libpurr_embed.so", folder)
	when ODIN_TEST do only_this_machine() // So that a test asks no firewall
	if m.holds do return "this match runs already: stop it before it starts anew", false
	if _, free := intrinsics.atomic_compare_exchange_strong(&taken, false, true); !free || !claim() {
		if free do intrinsics.atomic_store(&taken, false)
		return "a match runs in this program already, and there can be one at a time: stop it first", false
	}
	m.holds = true
	defer if !ok do stop(m) // What it had begun is let go of, and another try is a first one
	library, loaded := dynlib.load_library(path)
	if !loaded {
		return fmt.tprintf("couldn't load %s: build the game first (cheetah build). %s", path, dynlib.last_error()),
			false
	}
	m.library = library
	missing := 0
	for f in table(&m.api) {
		address, found := dynlib.symbol_address(library, f.name)
		if !found && !f.optional {
			missing += 1
			why = f.name
		}
		(^rawptr)(f.at)^ = address
	}
	if missing > 0 {
		return fmt.tprintf(
				"%s lacks %d functions this program calls, %s for one: it's of another version of Cheetah",
				path,
				missing,
				why,
			),
			false
	}
	if m.api.abi() != ABI {
		return fmt.tprintf("%s has ABI %d, and this program was written for %d", path, m.api.abi(), ABI), false
	}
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
	m.library_number = newest_library(folder)
	m.handle = m.api.create(&desc)
	if m.handle == nil do return strings.clone_from_cstring(m.api.problems(nil), context.temp_allocator), false
	if !read_schema(m) {
		return fmt.tprintf(
				"the schema of %s can't be read. %s",
				folder,
				m.messages[len(m.messages) - 1] if len(m.messages) > 0 else "",
			),
			false
	}
	return "", true
}

@(private)
taken: bool // Cheetah's library has room for one match, and two copies of it would share its files

@(private)
Entry :: struct {
	name:     string,
	at:       rawptr,
	optional: bool,
}

@(private)
table :: proc(api: ^Api) -> []Entry {
	entries := make([dynamic]Entry, context.temp_allocator)
	info := type_info_of(Api)
	fields := struct_fields(info)
	for f in fields {
		name := fmt.tprintf("purr_embed_%s", f.name)
		if other := reflect.struct_tag_get(f.tag, "dynlib"); other != "" do name = other
		append(&entries, Entry{name, rawptr(uintptr(api) + f.offset), reflect.struct_tag_get(f.tag, "optional") != ""})
	}
	return entries[:]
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

// A view is a library with variables of its own, so that a match that runs is noted where the whole program can see it.
// A program that this one starts has the note as well, with another's number.
@(private)
claim :: proc() -> bool {
	own := fmt.tprint(os.get_pid())
	if os.get_env(CLAIMED, context.temp_allocator) == own do return false
	return os.set_env(CLAIMED, own) == nil
}

@(private)
CLAIMED :: "CHEETAH_MATCH_RUNS_IN"

// A newer build is in the folder: the next frame takes it, rather than when Cheetah looks there again, ten times a
// second
take_build :: proc(m: ^Match) {m.api.reload_check(m.handle)}

// One frame of the match: `seconds` since the last, what the devices say, and the window's size.
frame :: proc(m: ^Match, seconds: f32, input: ^Input = nil, size: [2]f32 = {1280, 720}) {
	m.input = input^ if input != nil else {}
	m.api.frame(m.handle, seconds, &m.input, size.x, size.y)
	m.poked, m.moved = nil, false
	mem.dynamic_arena_reset(&m.arena)
	m.frames += 1
	bytes: u32
	data := m.api.view(m.handle, &bytes)
	packet_open(m, &m.packet, data, bytes)
	// A new build with other types came in: they are numbered and laid out anew. Until its schema is read, nothing of
	// the packet can be
	if m.packet.in_match && m.packet.game_hash != m.layout.hash do read_schema(m)
	said: Said
	reloads := m.reloads
	for m.api.log_next(m.handle, &said) {
		kind: Kind = .Said
		switch said.kind {
		case 3:
			kind = .Reloaded
			m.reloads += 1
		case 4:
			kind = .Restarted
			m.reloads += 1
		case:
			if said.weight >= 2 do kind = .Problem
		}
		note(m, strings.string_from_ptr(cast([^]u8)said.text, int(said.size)), kind, true)
	}
	// Its types can say something else now even where they're laid out the same
	if m.reloads != reloads {
		m.library_number = newest_library(m.folder)
		read_schema(m)
	}
	if m.unread do m.packet = {}
	// While a scene is being prepared a step is taken and comes to nothing, so it's asked for until it's there
	if m.stepped > 0 {
		if t := travel(m); t.state != .Paused || int(t.shown) + 1 != m.stepped {
			m.stepped = 0
		} else if !m.waiting {
			m.api.step(m.handle)
		}
	}
}

// Ticks in a second, as this match runs them: what `--tick-rate` or `start` asked for, or the game's own
rate :: proc(m: ^Match) -> int {
	return int(travel(m).tick_rate) if m.packet.in_match && travel(m).tick_rate > 0 else m.layout.tick_rate
}

// Cheetah takes the one with the highest number
@(private)
newest_library :: proc(folder: string) -> (most: int) {
	SUFFIX :: ".dll" when ODIN_OS == .Windows else ".so"
	entries, _ := os.read_all_directory_by_path(folder, context.temp_allocator)
	for e in entries {
		if strings.has_prefix(e.name, "game-") && strings.has_suffix(e.name, SUFFIX) {
			if n, is := strconv.parse_int(e.name[len("game-"):len(e.name) - len(SUFFIX)], 10); is do most = max(most, n)
		}
	}
	return
}

// A number for what's in the library that a match in this folder runs with, or 0
library_mark :: proc(folder: string) -> u64 {
	path := fmt.tprintf("%s/game-%d%s", folder, newest_library(folder), ".dll" when ODIN_OS == .Windows else ".so")
	data, err := os.read_entire_file(path, context.allocator)
	defer delete(data)
	return hash.fnv64a(data) if err == nil else 0
}

// Runs ticks with the same input, a tick a frame: for tests and tools. A match that this machine has begun and that
// isn't there yet gets the frames it needs first, which count for none: `run_ticks(&m, 60)` right after `start` ends at
// tick 60. While a scene's @(prepare) procedure is at work the match has no ticks, and this waits for it, for a minute
// at most: the input counts for a tick or a few more then. As the guest of another machine's match it's a tick at
// least, for what this machine guesses ahead goes by the network.
run_ticks :: proc(m: ^Match, ticks: int, input: ^Input = nil) {
	if ticks > 0 {
		for began := time.tick_now(); !m.packet.in_match; {
			if s := status(m); !s.server || s.state != .Connecting || time.tick_since(began) > time.Minute do break
			if time.tick_since(began) > 50 * time.Millisecond do time.sleep(time.Millisecond)
			frame(m, 1 / f32(rate(m)), input)
		}
	}
	for _ in 0 ..< ticks {
		before, there := m.packet.tick, m.packet.in_match
		frame(m, 1 / f32(rate(m)), input)
		if !there || !m.packet.in_match || m.packet.tick != before || m.still == before + 1 do continue
		s := status(m)
		if s.state == .None do continue // It's over
		stepping := false
		#partial switch travel(m).state {
		case .Replay:
			// A tick's time can be a hair short of the recording's, and Cheetah takes no more than a quarter of a
			// second
			if t := travel(m); t.playing && int(t.shown) == before && t.shown < t.last && show(m, before + 1) {
				frame(m, 0, input)
				if before + 1 < int(t.last) do pause(m, false) // It ends there, and going on would begin it anew
			}
			continue
		case .Paused:
			if m.stepped == 0 do continue
			stepping = true
		}
		// Fractions of a second add up to a hair less than they should, at 50 a second soon: a hundredth of a tick's
		// time puts that right, for a long while
		if !stepping && s.server {
			frame(m, 0.01 / f32(rate(m)), input)
			if !m.packet.in_match || m.packet.tick != before do continue
		}
		// Each tick's time that a match gets while it waits queues one more input before the ones to come. So it gets
		// one when what it shows is another, as it is when the scene is there, and, for a scene that shows nothing new,
		// now and then: after each wait four times as long as the one before. A step that's asked for again does the
		// same. On another machine's match the time is for the network too, and that takes the time it takes
		began := time.tick_now()
		last := began
		shown := unstamped(&m.packet, m.allocator)
		defer delete(shown, m.allocator)
		changes, give := 0, false
		next := 250 * time.Millisecond
		defer m.waiting = false
		for m.packet.in_match && m.packet.tick == before && (!stepping || m.stepped > 0) {
			waited := time.tick_since(began)
			if waited > time.Minute {
				m.still = before + 1
				problem(
					m,
					"a tick after %d was asked for, and none has come for a minute: a scene is still being prepared, or the match waits for others",
					before,
				)
				break
			}
			time.sleep(200 * time.Microsecond if waited < 50 * time.Millisecond else time.Millisecond)
			if waited >= next {
				give = true
				next *= 4
			}
			m.waiting = !give
			// A hair more than a tick's, which could be a hair short
			frame(
				m,
				f32(time.duration_seconds(time.tick_lap_time(&last))) if !s.server else 1.01 / f32(rate(m)) if give else 0,
				input,
			)
			give = false
			if now := unstamped(&m.packet, m.allocator); !slice.equal(shown, now) {
				delete(shown, m.allocator)
				shown = now
				if changes += 1; changes <= 4 do give = true // Not for one that shows how far it is
			} else {
				delete(now, m.allocator)
			}
		}
	}
}

@(private)
note :: proc(m: ^Match, text: string, kind: Kind = .Problem, printed := false) {
	if kind == .Problem do m.problems += 1
	if !m.quiet && !printed do fmt.eprintln("cheetah:", text)
	append(&m.messages, strings.clone(text, m.allocator))
	if len(m.messages) > 200 {
		delete(m.messages[0], m.allocator)
		ordered_remove(&m.messages, 0)
	}
}

status :: proc(m: ^Match) -> (s: Status) {
	m.api.status_of(m.handle, &s)
	return
}

travel :: proc(m: ^Match) -> (t: Travel) {
	m.api.travel_of(m.handle, &t)
	return
}

// The tick this machine has predicted to
tick :: proc(m: ^Match) -> int {return int(status(m).predicted_tick)}
// How many players are in it, on all machines
players :: proc(m: ^Match) -> int {
	for t, i in m.layout.types {
		if t.name == "PurrEmbedPlayers" {
			bytes := bytes_of(m, i)
			for f in t.fields {
				if f.name == "present" && len(bytes) >= f.offset + 4 {
					kept := stored(m, &bytes[f.offset])
					return int((^u32)(raw_data(kept))^) if len(kept) >= 4 else 0
				}
			}
		}
	}
	return 0
}

// This machine's player, or sim.NO_PLAYER
player :: proc(m: ^Match) -> sim.Player_Id {return transmute(sim.Player_Id)i32(status(m).player)}

// A prefab as the simulation has it in a sim.Prefab: to compare one it shows with, or to send in a command. What none
// is, `{}`, when the match has no such prefab, or it has no C: the messages say which
prefab :: proc(m: ^Match, $P, $C: typeid) -> sim.Prefab(C) {
	named, is := type_info_of(P).variant.(^reflect.Type_Info_Named)
	has := false
	if is {
		for f in reflect.struct_fields_zipped(P) do has |= f.type.id == C
	}
	if !has {
		problem(m, "%v has no %v", typeid_of(P), typeid_of(C))
		return {}
	}
	at := prefab_at(m, named)
	if part, named_part := type_info_of(C).variant.(^reflect.Type_Info_Named);
	   at > 0 && named_part && prefab_at(m, part) > 0 {
		problem(m, "%v is a prefab under %v, not a component it has", typeid_of(C), typeid_of(P))
		return {}
	}
	if at == 0 do problem(m, "the match has no prefab %v", typeid_of(P))
	return transmute(sim.Prefab(C))at
}

// Which of the match's prefabs this is, from 1, or 0. Two packages can each have one of this name
@(private)
prefab_at :: proc(m: ^Match, type: ^reflect.Type_Info_Named) -> i32 {
	name := type.name
	if i, known := m.layout.names.by_odin[fmt.tprintf("%s.%s", type.pkg, name)]; known {
		name = m.layout.names.types[i].purr
	} else if len(m.layout.names.types) > 0 {
		return 0
	}
	for p, i in m.layout.prefabs {
		if p == name do return i32(i + 1)
	}
	return 0
}

// Why Cheetah didn't take the last command, field or request. It's there until the frame's end (context.temp_allocator)
refused :: proc(m: ^Match) -> string {
	return strings.clone_from_cstring(m.api.refused(m.handle), context.temp_allocator)
}

text_of :: proc(bytes: []u8) -> string {return strings.truncate_to_byte(string(bytes), 0)}

// Opens this machine's match to others (Open, on `number` as its port), joins one (Join with a room's code, Connect
// with an address and its port), or leaves. False says why in `why`, until the frame's end.
request :: proc(m: ^Match, kind: Request, text := "", number := 0) -> (why: string, ok: bool) {
	if number < 0 || number > (65535 if kind == .Connect || kind == .Open else int(max(u32))) {
		return fmt.tprintf("%d can't be a port", number) if kind == .Connect || kind == .Open else fmt.tprintf("%d is no number for this", number),
			false
	}
	if strings.contains_rune(text, 0) do return "a text can't have a zero character in it", false
	if m.api.request(
		   m.handle,
		   kind,
		   strings.clone_to_cstring(text, context.temp_allocator) if text != "" else nil,
		   u32(number),
	   ) ==
	   0 {
		return refused(m), false
	}
	return "", true
}

// Cheetah's desync check, for testing: each tick of a match that this machine runs is made again a little later, and
// one that comes out otherwise is said as a problem, with the fields. On a guest it's compared with what the server
// had. Ticks take twice as long meanwhile.
check_desync :: proc(m: ^Match, on := true) {m.api.desync_check(m.handle, on)}
// How softly what was guessed wrong is eased to its right place in what this machine draws: 1 as the connection asks
// for, 2 takes twice as long, 0 is at once. The match is the same.
smooth_corrections :: proc(m: ^Match, scale: f32) {m.api.correction_smoothing(m.handle, scale)}

// -------------------------------------------------------------------------------- time travel, recordings, checkpoints

// Keeps the worlds of the last seconds and records the match, so it can be paused, stepped and taken back.
keep :: proc(m: ^Match, seconds: f32) {m.api.travel_keep(m.handle, seconds)}
pause :: proc(m: ^Match, paused := true) -> bool {
	if !m.api.pause(m.handle, paused) do return false
	if !paused do m.stepped = 0 // Pausing what's paused leaves a step that's on its way
	return true
}

// The next frame shows it: what's read before that is still of the tick shown until then.
step :: proc(m: ^Match) -> bool {
	from := int(travel(m).shown) + 1
	if !moves(m, m.api.step(m.handle)) do return false
	m.stepped = from
	return true
}

show :: proc(m: ^Match, tick: int) -> bool {
	if tick < 0 || tick > int(max(u32)) || !m.api.show(m.handle, u32(tick)) do return false
	m.stepped = 0
	return moves(m, true)
}

@(private)
moves :: proc(m: ^Match, ok: bool) -> bool {
	m.moved |= ok
	return ok
}

// Goes on from the tick shown: those after it are let go.
continue_from_here :: proc(m: ^Match) -> bool {
	if !m.api.continue_(m.handle) do return false
	m.stepped = 0
	return true
}

// Everything that went into the match, for `replay` on this machine or another.
recording :: proc(m: ^Match, allocator := context.allocator) -> []u8 {
	size: u32
	data := m.api.recording(m.handle, &size)
	if data == nil do return nil
	copy_ := make([]u8, size, allocator)
	copy(copy_, data[:size])
	return copy_
}

// The ticks of a recording, each as the match kept it: what went in and what came of it. Two programs that were in one
// match have the same ones, but for those from before one of them came.
recorded_ticks :: proc(data: []u8, allocator := context.temp_allocator) -> (ticks: map[u32][]u8, ok: bool) {
	next :: proc(data: []u8, at: ^int) -> (n: u32, ok: bool) {
		if at^ < 0 || at^ + 4 > len(data) do return
		n = u32(data[at^]) | u32(data[at^ + 1]) << 8 | u32(data[at^ + 2]) << 16 | u32(data[at^ + 3]) << 24
		at^ += 4
		return n, true
	}
	if len(data) < 72 || string(data[:8]) != "PURRTIME" || data[8] != 2 && data[8] != 3 do return
	at := 68 // Whose match it is, and then its layout and its first world, packed and raw
	for _ in 0 ..< 3 {
		size := next(data, &at) or_return
		at += int(size)
	}
	streamed := data[8] == 3 // Written as the match ran, to a size of 0, or as far as it came
	count := max(u32) if streamed else next(data, &at) or_return
	ticks = make(map[u32][]u8, allocator)
	for _ in 0 ..< count {
		size, there := next(data, &at)
		if streamed && (!there || size == 0 || at + int(size) > len(data)) do break
		if !there do return
		from := at
		tick := next(data, &at) or_return
		at = from + int(size)
		if size < 16 || at > len(data) do return
		ticks[tick] = data[from:at]
	}
	return ticks, true
}

save_recording :: proc(m: ^Match, path: string) -> bool {
	data := recording(m, context.temp_allocator)
	return data != nil && os.write_entire_file(path, data) == nil
}

// Shows a recording, paused at its first tick. Each tick is made again and its world checked: travel().differs says the
// first that came out otherwise.
replay :: proc(m: ^Match, data: []u8) -> (why: string, ok: bool) {
	if m.api.replay(m.handle, raw_data(data), u32(len(data))) do return "", moves(m, true)
	t := travel(m)
	return fmt.tprint(text_of(t.refused[:])), false
}

// The same for a match that has only just started, and it plays
watch :: proc(m: ^Match, data: []u8) -> (why: string, ok: bool) {
	keep(m, 1)
	frame(m, 1.0 / 60, &Input{}, {1, 1}) // There's no match to leave for a recording before its first frame
	if refusal, shows := replay(m, data); !shows do return refusal, false
	pause(m, false)
	return "", true
}

// Plays a recording to its end at once and compares every tick's world with the recorded one
check_recording :: proc(m: ^Match, data: []u8) -> (t: Travel, why: string, ok: bool) {
	if refusal, shows := watch(m, data); !shows do return travel(m), refusal, false
	t = travel(m)
	show(m, int(t.last))
	return travel(m), "", true
}

replay_end :: proc(m: ^Match) {
	m.api.replay_end(m.handle)
	m.moved = true
}

save_checkpoint :: proc(m: ^Match, folder, name: string) -> (said: string, ok: bool) {
	if strings.contains_rune(folder, 0) || strings.contains_rune(name, 0) {
		return "a checkpoint's name can't have a zero character in it", false
	}
	out: Checkpoint
	ok = m.api.checkpoint_save(
		m.handle,
		strings.clone_to_cstring(folder, context.temp_allocator),
		strings.clone_to_cstring(name, context.temp_allocator),
		&out,
	)
	return fmt.tprint(text_of(out.said[:])), ok
}

load_checkpoint :: proc(m: ^Match, folder, name: string) -> (said: string, ok: bool) {
	if strings.contains_rune(folder, 0) || strings.contains_rune(name, 0) {
		return "a checkpoint's name can't have a zero character in it", false
	}
	out: Checkpoint
	ok = m.api.checkpoint_go(
		m.handle,
		strings.clone_to_cstring(folder, context.temp_allocator),
		strings.clone_to_cstring(name, context.temp_allocator),
		&out,
	)
	return fmt.tprint(text_of(out.said[:])), moves(m, ok)
}

// Where `cheetah build` puts a match, from the folder it ran in
FOLDER :: #config(CHEETAH_MATCH, ".build/match")
