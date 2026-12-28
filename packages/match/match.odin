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

import "cheetah:sim"
import "core:dynlib"
import "core:fmt"
import "core:mem"
import "core:reflect"
import "core:strings"

// Where `cheetah build` puts a match, from the folder it ran in
FOLDER :: #config(CHEETAH_MATCH, ".build/match")

Match :: struct {
	// To read
	packet:         Packet, // The frame
	confirmed:      Packet, // The same of the world that the server has confirmed, once `.Verified` was asked for
	layout:         Schema, // What the running build has
	input:          Input, // The last frame's
	frames:         int,
	reloads:        int, // Builds of the simulation that came in so far
	messages:       [dynamic]string, // What Cheetah said and what didn't fit, newest last
	problems:       int, // How many of those were faults
	folder:         string,
	library_number: int, // Which of the folder's libraries runs: game-<number>
	moved:          bool, // Another tick is to be shown than the one the frame is of

	// To set
	quiet: bool, // Doesn't print the messages

	// This package's own
	api:          Api,
	library:      dynlib.Library,
	handle:       Handle, // nil: it doesn't run
	holds:        bool, // It's the program's one match
	argv:         []cstring, // Cheetah reads it for as long as it runs
	allocator:    mem.Allocator, // For the messages
	arena:        mem.Dynamic_Arena, // What values read from the packet hold
	tick_rate:    int, // What `start` was asked for, over the game's own
	confirmed_at: int, // Which frame's `confirmed` is
	unread:       bool, // The running build can't be read: until another comes in, the match has nothing to show
	unfit:        string, // Why the value that was made ready last can't be in the match
	poked:        map[Poked][]u8, // What `poke` wrote since the frame, whose packet doesn't have it yet
	still:        int, // One more than the tick run_ticks waited at in vain
	waiting:      bool, // It's asked for in `run_ticks`, now and then: each time queues one more input
	stepped:      int, // One more than the tick shown when a step was asked for that hasn't come yet
	entered:      [dynamic]string, // The console's lines, as they were written
	entered_at:   int, // Which of them Up and Down are at
}

@(private)
Kind :: enum {
	Said,
	Problem,
	Reloaded,
	Restarted,
}

// A newer build is in the folder: the next frame takes it, rather than when Cheetah looks there again, ten times a
// second
take_build :: proc(m: ^Match) {
	if runs(m) do m.api.reload_check(m.handle)
}

// One frame of the match: `seconds` since the last, what the devices say, and the window's size.
frame :: proc(m: ^Match, seconds: f32, input: ^Input = nil, size: [2]f32 = {1280, 720}) {
	if !runs(m) do return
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
	if runs(m) do m.api.status_of(m.handle, &s)
	return
}

travel :: proc(m: ^Match) -> (t: Travel) {
	if runs(m) do m.api.travel_of(m.handle, &t)
	return
}

// The tick this machine has predicted to
tick :: proc(m: ^Match) -> int {return int(status(m).predicted_tick)}
// How many players are in it, on all machines
players :: proc(m: ^Match) -> int {
	PLAYERS :: "PurrEmbedPlayers" // Cheetah's own singleton: `present` is the number of the list of them
	for t, i in m.layout.types {
		if t.name != PLAYERS do continue
		bytes := bytes_of(m, i)
		for f in t.fields {
			if f.name != "present" || len(bytes) < f.offset + 4 do continue
			list := stored(&m.packet, &bytes[f.offset])
			return int((^u32)(raw_data(list))^) if len(list) >= 4 else 0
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
	if !runs(m) do return NOT_STARTED
	return strings.clone_from_cstring(m.api.refused(m.handle), context.temp_allocator)
}

text_of :: proc(bytes: []u8) -> string {return strings.truncate_to_byte(string(bytes), 0)}

// Opens this machine's match to others (Open, on `number` as its port), joins one (Join with a room's code, Connect
// with an address and its port), or leaves. False says why in `why`, until the frame's end.
request :: proc(m: ^Match, kind: Request, text := "", number := 0) -> (why: string, ok: bool) {
	if !runs(m) do return NOT_STARTED, false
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
check_desync :: proc(m: ^Match, on := true) {
	if runs(m) do m.api.desync_check(m.handle, on)
}

// How softly what was guessed wrong is eased to its right place in what this machine draws: 1 as the connection asks
// for, 2 takes twice as long, 0 is at once. The match is the same.
smooth_corrections :: proc(m: ^Match, scale: f32) {
	if runs(m) do m.api.correction_smoothing(m.handle, scale)
}
