// Cheetah's C API for a program that has a match in it (purr/embed.h): its functions, found by name in the library, and
// their structs.
package match

import "core:c"
import "core:fmt"
import "core:reflect"

@(private)
ABI :: 65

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
