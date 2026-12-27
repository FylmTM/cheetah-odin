// The program around a game: a raylib window, the match, and the game's view, which is swapped in while it runs.
//
// The view is an ordinary Odin package that draws with raylib. It keeps everything of its own in one struct, and says what
// it has to do in three procedures:
//
//	package view
//	import "cheetah:app"
//	import "cheetah:match"
//	import game "game:sim"
//	import rl "vendor:raylib"
//
//	State :: struct { atlas: rl.Texture2D, shake: f32 }
//
//	@(export) cheetah_view :: proc() -> app.View { return app.view(State, start, frame, stop) }
//
//	start :: proc(s: ^State, a: ^app.App) { s.atlas = rl.LoadTexture(app.asset(a, "atlas.png")) }
//	frame :: proc(s: ^State, a: ^app.App) {
//		rl.ClearBackground(rl.BLACK)
//		for row in match.rows(a.m, game.Player) do rl.DrawTextureV(s.atlas, row.at, rl.WHITE)
//	}
//	stop :: proc(s: ^State, a: ^app.App) { rl.UnloadTexture(s.atlas) }
//
// `cheetah dev` builds the view as a library: the running program loads each new one and carries State over by its fields'
// names. In a release it's part of the program.
package app

import "core:fmt"
import "core:hash"
import "core:os"
import "core:path/filepath"
import "core:slice"
import "core:strconv"
import "core:strings"
import "core:sys/windows"
import "core:time"
import "cheetah:match"
import rl "vendor:raylib"
import "vendor:raylib/rlgl"

// What the view gets every frame
App :: struct {
	m:              ^match.Match,
	input:          match.Input, // This frame's devices
	size:           [2]f32, // The window's
	dt:             f32,    // Seconds since the last frame
	frame:          int,
	assets:         string, // The game's folder of them, or the package's
	folder:         string, // The game's own, where its sources are: for an editor that writes them. "" in a package
	args:           []string, // Those that neither this package nor Cheetah knows: see `flag` and `option`
	mute:           bool,
	reloaded:       bool, // This is the first frame of a new build of the view. `start` isn't called again
	assets_changed: bool, // Something in the assets' folder isn't as it was the frame before
	developing:     bool,
	times:          Times, // The last frame's

	// The view's to set
	typing:         bool, // A text field has the keyboard: the match gets no keys
	quit:           bool,
	fullscreen:     bool,

	asked:          [dynamic]string,
}

Times :: struct { match, view, draw: f32 } // Milliseconds

View :: struct {
	stamp:  u64,
	state:  typeid,
	info:   rawptr, // Its ^Type_Info, in the view's own library
	size, align: int,
	start, frame, stop: proc(state: rawptr, a: ^App),
}

view :: proc($State: typeid, start, frame, stop: proc(s: ^State, a: ^App)) -> View {
	return {stamp(), State, type_info_of(State), size_of(State), align_of(State), auto_cast start, auto_cast frame, auto_cast stop}
}

Options :: struct {
	name, title: string,
	size:        [2]int, // The window's at first. 1280 by 720
	assets:      string, // The folder's name in the game's own
	view:        View, // Empty: loaded from the one that's built beside the program, and again whenever that changes
	library:     u64, // Of the match that a view in the program itself was built with (match.library_mark)
}

@(private) WARM_UP :: 120 // Frames that a bench leaves out

@(private)
Arguments :: struct {
	fast, bench, steady, hidden, mute_, stay, status, desync_check: bool,
	frames, shot_at, players: int,
	shot, folder, record, replay: string,
	size: [2]int,
	program: int, // Of several that run with the same arguments
	deeds: [dynamic]Deed,
	match: [dynamic]string,
	view: [dynamic]string,
}

// By Travel.followed
@(private="file")
NOT_SAVED := [4]string{"", "This machine is sent a part of the match alone, for the game hides things from its players: record it where it's hosted", "No machine has the whole of a match of several servers", ""}

USAGE :: `  --frames <n>          End after so many frames
  --shot <file.png>     Save the picture of the last frame, or of --shot-at <frame>
  --do "<frame> <deed>" Scripted input instead of the devices, as often as needed: "60 key Space", "60 hold D 30",
                        "90 click 640 360", "90 drag 100 100 300 100", "90 move 640 360", "90 type hello", "120 shot a.png"
  --script <file>       The same from a file, one on a line
  --steady              Every frame is a 60th of a second, however long it took
  --hidden              No window to be seen, and no sound. A match that it hosts is for this machine alone
  --mute                No sound
  --fast                Don't wait for the screen
  --bench               --fast --steady, and a line of timings at the end
  --status              A line at the end of how the connection was: ticks run again, corrections, faults
  --desync-check        Make each tick again and say which fields came out otherwise
  --size <w>x<h>        The window's
  --record <file>       Save the match, to look at again: cheetah replay <file> checks it
  --replay <file>       Show a saved match instead of beginning one
  --players <n>         Frames count from when so many are in the match
  --program <n>         It's the n-th of several that run with the same arguments: its files are called shot-<n>.png
  --stay                After --frames, go on until the others have left the match
Cheetah's own: --seed <n>, --host [port], --connect <address:port>, --join <room code>, --latency <ms>, --jitter <ms>, --loss <percent>,
  --hosting player|consensus, --room <code>, --region <name>, --timeout <seconds>, --tick-rate <n>, --data-dir <folder>
On a dedicated server --connect <address:port>/0 begins a match, and says how the others get into it.`

// Runs the game until its window is closed, and gives the program's exit code.
run :: proc(options: Options) -> int {
	args, ok := read_arguments(os.args[1:])
	if !ok do return 2
	exe, _ := os.get_executable_path(context.allocator)
	folder := filepath.dir(exe)
	if args.folder == "" do args.folder = fmt.aprintf("%s/match", folder)
	a := App{mute = args.mute_ || args.hidden, args = args.view[:], developing = options.view.frame == nil}
	a.assets = fmt.aprintf("%s/assets", folder)
	if !os.is_dir(a.assets) {
		at := filepath.dir(folder) // .build, or a release in it
		for _ in 0 ..< 2 {
			if os.exists(fmt.tprintf("%s/cheetah.json", at)) do break
			at = filepath.dir(at)
		}
		a.assets = fmt.aprintf("%s/%s", at, options.assets if options.assets != "" else "assets")
	}
	a.folder = sources_of(args.folder)

	m: match.Match
	a.m = &m
	if args.hidden do match.only_this_machine()
	if why, started := match.start(&m, args.folder, args.match[:], options.name); !started { fmt.eprintln("cheetah:", why); return 1 }
	defer match.stop(&m)
	if args.desync_check do match.check_desync(&m)
	l := Loader{folder = strings.clone(folder), view = options.view}
	if options.view.frame == nil {
		if !read_live(&l) || !load_first(&l, &a, &m) { fmt.eprintfln("cheetah: %s has no view that goes with its match: build the game first (cheetah build)", folder); return 1 }
	} else {
		if options.library != 0 && match.library_mark(args.folder) != options.library { fmt.eprintfln("cheetah: %s is of another build than this program. If a build was cut off, any cheetah command there finishes it. Else build or package the game again", args.folder); return 1 }
		make_state(&l)
	}
	if args.record != "" do match.keep(&m, 1)
	if args.replay != "" {
		data, err := os.read_entire_file(args.replay, context.allocator)
		if err != nil { fmt.eprintfln("cheetah: %s can't be read: %v", args.replay, err); return 1 }
		if why, shows := match.watch(&m, data); !shows { fmt.eprintfln("cheetah: %s can't be shown: %s", args.replay, why); return 1 }
	}

	size := args.size if args.size != {} else options.size if options.size != {} else {1280, 720}
	rl.SetTraceLogLevel(.WARNING)
	// Without ALWAYS_RUN raylib stops at a minimized window until it gets an event, and the others in the match lose this player
	flags := rl.ConfigFlags{.WINDOW_RESIZABLE, .WINDOW_ALWAYS_RUN}
	if !args.fast do flags += {.VSYNC_HINT}
	if args.hidden do flags += {.WINDOW_HIDDEN}
	rl.SetConfigFlags(flags)
	rl.InitWindow(i32(size.x), i32(size.y), strings.clone_to_cstring(options.title))
	if !rl.IsWindowReady() { fmt.eprintln("cheetah: no window can be opened here"); return 1 }
	defer rl.CloseWindow()
	rl.SetExitKey(.KEY_NULL)
	if !a.mute do rl.InitAudioDevice()
	defer if !a.mute do rl.CloseAudioDevice()

	a.size = {f32(size.x), f32(size.y)}
	l.view.start(l.state, &a)
	defer l.view.stop(l.state, &a)
	assets_were := contents(a.assets)
	assets_seen := assets_were
	looked, last := time.tick_now(), time.tick_now()
	times: [Part][dynamic]f32
	code := 0
	pointer: [2]f32
	pictured := false
	waiting, begun := args.players > 0, time.tick_now()
	console: Console
	opened: bool // Others could join, at one time or another
	named: bool // It was told how others get into the match that a server made for this player
	ended: []u8 // The recording of a match that's over: Cheetah has it no longer than to the next frame
	defer delete(ended)
	been: bool // In a match
	alone: time.Tick // Since when it stays for the others
	took :: proc(since: time.Tick) -> f32 { return f32(time.duration_milliseconds(time.tick_since(since))) }
	for !a.quit && !rl.WindowShouldClose() {
		if args.frames > 0 && a.frame >= args.frames {
			if !args.stay || match.players(&m) <= 1 do break
			if alone == {} do alone = time.tick_now()
			if time.tick_since(alone) > 60 * time.Second { fmt.eprintln("cheetah: the others are still in the match after a minute: it ends"); code = 1; break }
		}
		if waiting {
			if match.players(&m) >= args.players do waiting = false
			else if time.tick_since(begun) > 60 * time.Second {
				fmt.eprintfln("cheetah: %d of %d players are in the match after a minute (%s)", match.players(&m), args.players, said_by(&m))
				code = 1
				break
			}
		}
		free_all(context.temp_allocator)
		now := time.tick_now()
		seconds := f32(time.duration_seconds(time.tick_diff(last, now)))
		if args.bench && a.frame > WARM_UP do append(&times[.Frame], seconds * 1000)
		last = now
		a.dt = 1.0 / 60 if args.steady else clamp(seconds, 0, 0.25)
		a.reloaded, a.assets_changed = false, false
		if a.developing && time.tick_since(looked) > 50 * time.Millisecond {
			looked = now
			read_live(&l)
			seen := contents(a.assets)
			if seen != assets_were && seen == assets_seen { assets_were = seen; a.assets_changed = true } // Once whoever writes there is done
			assets_seen = seen
		}
		a.input = read_devices() if len(args.deeds) == 0 else play(args.deeds[:], a.frame, &pointer) if !waiting else {}
		a.size = {f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())}

		use_console(&console, &a)

		began := time.tick_now()
		given := a.input
		if a.typing do given.keys, given.keys_pressed, given.text_count = {}, {}, 0
		reloads := m.reloads
		match.frame(&m, a.dt, &given, a.size)
		a.times.match = took(began)
		if been && !m.packet.in_match && args.record != "" && NOT_SAVED[min(match.travel(&m).followed, 3)] == "" { delete(ended); ended = match.recording(&m) }
		been = m.packet.in_match
		opened |= match.status(&m).open
		if made := match.status(&m); !named && asks_for_a_match(args.match[:]) && made.room_bytes[0] != 0 && made.state == .Playing {
			named = true
			fmt.printfln("cheetah: others join this match with --connect %s", match.text_of(made.room_bytes[:]))
		}
		if a.developing {
			if m.reloads != reloads do read_live(&l) // The view that goes with these rules was put there before them
			a.reloaded = look(&l, &a, &m)
		}

		began = time.tick_now()
		rl.BeginDrawing()
		if a.developing && behind(&l, &m) {
			rl.ClearBackground(rl.BLACK)
			rl.DrawText("The view that goes with these rules can't be loaded yet", 10, 10, 20, rl.GRAY)
			time.sleep(10 * time.Millisecond) // A scripted run doesn't end before it's here
		} else do l.view.frame(l.state, &a)
		a.times.view = took(began)
		began = time.tick_now()
		if a.developing { notice(&l, a.size); draw_console(&console, a.size) }
		rlgl.DrawRenderBatchActive() // What EndDrawing would do first: it's drawing, not presenting
		if !waiting {
			for &d in args.deeds do if d.what == "shot" && d.frame == a.frame { d.done = true; if !take_picture(d.text) do code = 1 }
			if args.shot != "" && a.frame + 1 == args.shot_at { pictured = true; if !take_picture(args.shot) do code = 1 }
		}
		a.times.draw = took(began)
		rl.EndDrawing()
		if args.bench && a.frame > WARM_UP { append(&times[.Match], a.times.match); append(&times[.View], a.times.view); append(&times[.Draw], a.times.draw) }
		if rl.IsWindowMinimized() do time.sleep(10 * time.Millisecond) // Nothing waits for the screen then
		if a.fullscreen != rl.IsWindowState({.BORDERLESS_WINDOWED_MODE}) do rl.ToggleBorderlessWindowed()
		if a.frame == 0 do for given in a.args do if strings.has_prefix(given, "--") && !slice.contains(a.asked[:], given) {
			fmt.eprintfln("cheetah: nothing here takes %s", given)
			if args.frames > 0 { code = 1; a.quit = true } // A scripted run isn't the one that was asked for
		}
		if !waiting do a.frame += 1
	}
	if args.frames > 0 && a.frame < args.frames && code == 0 {
		fmt.eprintfln("cheetah: it ended at frame %d of %d: %s", a.frame, args.frames, "the view set `quit`" if a.quit else "its window was closed")
		code = 1
	}
	if t := match.travel(&m); args.replay != "" && args.desync_check { // Each tick shown was made again, and its world compared
		switch {
		case t.other_build > 1: fmt.eprintfln("cheetah: %s is of a build whose data is laid out otherwise, so none of its ticks could be compared", args.replay); code = 1
		case t.unreadable != 0: fmt.eprintfln("cheetah: %s: tick %d can't be read", args.replay, t.unreadable); code = 1
		case t.differs != 0: fmt.eprintfln("cheetah: %s: DIFFERENT at tick %d: its world was %16x, and this build makes %16x", args.replay, t.differs, t.expected, t.got); code = 1
		case t.checked <= t.first: fmt.eprintfln("cheetah: %s: none of its ticks was checked%s", args.replay, "" if t.last > t.first else ", as it has none"); code = 1
		}
	}
	if args.shot != "" && !pictured { fmt.eprintfln("cheetah: it ended at frame %d, before the picture of %d", a.frame, args.shot_at); code = 1 }
	for d in args.deeds do if d.what == "shot" && !d.done { fmt.eprintfln("cheetah: it ended at frame %d, before the picture of %d: %s", a.frame, d.frame, d.text); code = 1 }
	for d in args.deeds do if d.what != "shot" && d.frame + needs(d) > a.frame && args.frames > 0 {
		fmt.eprintfln("cheetah: it ended at frame %d, before `%d %s` was done", a.frame, d.frame, d.what)
		code = 1
	}
	if args.frames > 0 && !opened && slice.contains(args.match[:], "--host") {
		fmt.eprintfln("cheetah: the match was never open to others, though it was to be hosted. %s", said_by(&m))
		code = 1
	}
	if args.record != "" {
		t := match.travel(&m)
		data := match.recording(&m, context.temp_allocator)
		if !m.packet.in_match && ended != nil do data = ended
		ticks, _ := match.recorded_ticks(data, context.temp_allocator)
		if t.followed == 0 && len(ticks) == 0 { fmt.eprintfln("cheetah: there's no tick yet to save to %s: it takes more frames", args.record); code = 1 }
		else if data == nil || os.write_entire_file(args.record, data) != nil { fmt.eprintfln("cheetah: the match can't be saved to %s. %s", args.record, NOT_SAVED[min(t.followed, 3)]); code = 1 }
	}
	if s := match.status(&m); args.frames > 0 && args.replay == "" && !m.packet.in_match && s.reason == ENDED do fmt.println("cheetah: the match had come to its end")
	else if args.frames > 0 && args.replay == "" && !m.packet.in_match { // A scripted run says so to whoever runs it
		fmt.eprintfln("cheetah: there was no match at the end (state %d, reason %d). %s", s.state, s.reason, match.text_of(s.message_bytes[:]))
		code = 1
	}
	if s := match.status(&m); args.status {
		fmt.printfln(`{{"game":"%s","player":%d,"server":%v,"open":%v,"room":"%s","ticks":%d,"ping_ms":%d,"delay":%d,"ahead":%d,"ran_again":%d,"resyncs":%d,"world_resends":%d,"repairs":%d,"disconnects":%d}}`,
			options.name, s.player, s.server, s.open, match.text_of(s.room_bytes[:]), s.verified_tick, s.ping_ms, s.delay_ticks, s.ahead_ticks, s.again_ticks, s.resyncs, s.world_resends, s.repairs, s.disconnects)
	}
	if args.bench do print_bench(options.name, a.frame, &times, len(m.packet.entities))
	if m.problems > 0 && args.frames > 0 { fmt.eprintfln("cheetah: %d problems", m.problems); code = 1 } // A scripted run says so to whoever runs it
	return code
}

// `--connect <address>/0` has a dedicated server begin a match
@(private)
asks_for_a_match :: proc(given: []string) -> bool {
	for a, i in given do if a == "--connect" && i + 1 < len(given) && strings.has_suffix(given[i + 1], "/0") do return true
	return false
}

// The game's own folder, by that of the match that runs: `--match` can name another game's. "" for a packaged one
@(private)
sources_of :: proc(match_folder: string) -> string {
	at, err := filepath.abs(match_folder, context.temp_allocator)
	if err != nil do return ""
	for _ in 0 ..< 3 { // .build/match, or a release's in it
		at = filepath.dir(at)
		if os.exists(fmt.tprintf("%s/cheetah-package.json", at)) do return ""
		if os.exists(fmt.tprintf("%s/cheetah.json", at)) do return strings.clone(at)
	}
	return ""
}

// A file among the assets, for raylib
asset :: proc(a: ^App, name: string) -> cstring { return fmt.ctprintf("%s/%s", a.assets, name) }

// Whether the program was started with it: `app.flag(a, "--editor")`. Ask in `start`: what nobody asked for by the first
// frame is said to be unknown.
flag :: proc(a: ^App, name: string) -> bool {
	append(&a.asked, name)
	return slice.contains(a.args, name)
}
// What follows it, or "": `app.option(a, "--level")`
option :: proc(a: ^App, name: string) -> string {
	append(&a.asked, name)
	for given, i in a.args do if given == name && i + 1 < len(a.args) do return a.args[i + 1]
	return ""
}

// ...as a whole number, or `otherwise` when it isn't there
number :: proc(a: ^App, name: string, otherwise := 0) -> int {
	text := option(a, name)
	if text == "" do return otherwise
	n, ok := strconv.parse_int(text)
	if !ok { fmt.eprintfln("cheetah: %s takes a number, not %s", name, text); return otherwise }
	return n
}

play_sound :: proc(a: ^App, sound: rl.Sound, volume: f32 = 1, pitch: f32 = 1) {
	if a.mute do return
	rl.SetSoundVolume(sound, volume)
	rl.SetSoundPitch(sound, pitch)
	rl.PlaySound(sound)
}

@(private)
read_arguments :: proc(given: []string) -> (a: Arguments, ok: bool) {
	i := 0
	next :: proc(given: []string, i: ^int) -> (text: string, ok: bool) {
		if i^ + 1 >= len(given) { fmt.eprintfln("cheetah: %s needs a value", given[i^]); return }
		i^ += 1
		return given[i^], true
	}
	file :: proc(given: []string, i: ^int) -> (path: string, ok: bool) {
		path = next(given, i) or_return
		if path == "" { fmt.eprintfln("cheetah: %s needs a file's name", given[i^ - 1]); return }
		if strings.has_prefix(path, "--") { fmt.eprintfln("cheetah: %s needs a file's name, and %s is another option. A file of that name is ./%s", given[i^ - 1], path, path); return }
		return path, true
	}
	setting :: proc(given: []string, i: ^int) -> (text: string, ok: bool) { // One of Cheetah's, which would take the next option for it
		text = next(given, i) or_return
		if text == "" || strings.has_prefix(text, "--") { fmt.eprintfln("cheetah: %s needs a value%s", given[i^ - 1], fmt.tprintf(", and %s is another option", text) if text != "" else ""); return "", false }
		return text, true
	}
	whole :: proc(given: []string, i: ^int) -> (n: int, ok: bool) {
		text := next(given, i) or_return
		n, ok = strconv.parse_int(text)
		ok &&= n > 0
		if !ok do fmt.eprintfln("cheetah: %s takes a number from 1 on, not %s", given[i^ - 1], text)
		return
	}
	scripts := make([dynamic]string, context.temp_allocator)
	for ; i < len(given); i += 1 {
		switch given[i] {
		case "--help": fmt.println(USAGE); os.exit(0)
		case "--fast": a.fast = true
		case "--status": a.status = true
		case "--desync-check": a.desync_check = true
		case "--bench": a.bench, a.fast, a.steady = true, true, true
		case "--steady": a.steady = true
		case "--hidden": a.hidden = true
		case "--mute": a.mute_ = true
		case "--frames": a.frames = whole(given, &i) or_return
		case "--shot-at": a.shot_at = whole(given, &i) or_return
		case "--program": a.program = whole(given, &i) or_return
		case "--players": a.players = whole(given, &i) or_return
		case "--stay": a.stay = true
		case "--shot":
			if a.shot != "" { fmt.eprintfln(`cheetah: --shot takes one picture. --do "<frame> shot <file.png>" takes others`); return }
			a.shot = file(given, &i) or_return
		case "--match": a.folder = file(given, &i) or_return
		case "--replay":
			if a.replay != "" { fmt.eprintln("cheetah: --replay shows one match"); return }
			a.replay = file(given, &i) or_return
		case "--record":
			if a.record != "" { fmt.eprintln("cheetah: --record goes to one file"); return }
			a.record = file(given, &i) or_return
		case "--size":
			text := next(given, &i) or_return
			w, h := text, ""
			if x := strings.index_byte(text, 'x'); x > 0 do w, h = text[:x], text[x + 1:]
			width, fine := strconv.parse_int(w)
			height, fine2 := strconv.parse_int(h)
			if !fine || !fine2 || width < 1 || height < 1 || width > 16384 || height > 16384 { fmt.eprintfln("cheetah: --size takes 1280x720, not %s", text); return }
			a.size = {width, height}
		case "--do": add_deed(&a.deeds, next(given, &i) or_return) or_return
		case "--script":
			path := file(given, &i) or_return
			append(&scripts, path)
			data, err := os.read_entire_file(path, context.allocator)
			if err != nil { fmt.eprintfln("cheetah: %s can't be read: %v", path, err); return }
			text := string(data)
			for line in strings.split_lines_iterator(&text) {
				l := strings.trim_space(line)
				if l != "" && l[0] != '#' do add_deed(&a.deeds, l) or_return
			}
		case "--host": // Cheetah takes the port right behind it
			append(&a.match, "--host")
			if i + 1 < len(given) && !strings.has_prefix(given[i + 1], "--") {
				i += 1
				if port, is := strconv.parse_uint(given[i], 10); !is || port < 1 || port > 65535 { fmt.eprintfln("cheetah: --host takes a port from 1 to 65535, not %s", given[i]); return }
				append(&a.match, given[i])
			}
		case "--seed", "--connect", "--join", "--latency", "--jitter", "--loss", "--tick-rate", "--timeout", "--data-dir", "--region", "--room", "--hosting":
			append(&a.match, given[i], setting(given, &i) or_return)
		case: append(&a.view, given[i])
		}
	}
	if a.record != "" && a.replay != "" { fmt.eprintln("cheetah: --record saves the match that's played, and with --replay none is: it takes one of the two"); return }
	ways := 0
	for way in ([]string{"--host", "--join", "--connect"}) do for given_it in a.match do ways += int(given_it == way)
	if ways > 1 { fmt.eprintln("cheetah: a match is hosted, joined or connected to: --host, --join and --connect don't go together"); return }
	in_order(a.deeds[:])
	if a.shot != "" && a.shot_at <= 0 do a.shot_at = a.frames if a.frames > 0 else WARM_UP
	if a.shot_at > 0 && a.shot == "" { fmt.eprintln("cheetah: --shot-at says when, and --shot <file.png> what to call it"); return }
	if a.bench && a.frames > 0 && a.frames <= WARM_UP + 1 { fmt.eprintfln("cheetah: --bench leaves the first %d frames out, so --frames %d has none to time", WARM_UP + 1, a.frames); return }
	if a.program > 1 { // Its files' names have its number: shot-2.png
		own :: proc(path: string, program: int) -> string {
			ext := filepath.ext(path)
			return fmt.aprintf("%s-%d%s", strings.trim_suffix(path, ext), program, ext) if path != "" else ""
		}
		a.shot, a.record = own(a.shot, a.program), own(a.record, a.program)
		for &d in a.deeds do if d.what == "shot" do d.text = own(d.text, a.program)
	}
	files := make([dynamic]string, context.temp_allocator) // Each is written once, and none that's read
	append(&files, a.replay)
	append(&files, ..scripts[:])
	read := len(files)
	append(&files, a.shot, a.record)
	for d in a.deeds do if d.what == "shot" do append(&files, d.text)
	for path, k in files do if k >= read && path != "" do for other, l in files[:k] do if other != "" && same_file(path, other) {
		if l < read do fmt.eprintfln("cheetah: %s is read, and would be written over", path)
		else do fmt.eprintfln("cheetah: %s would be written twice", path)
		return
	}
	if a.frames > 0 && a.shot_at > a.frames { fmt.eprintfln("cheetah: --shot-at %d is after the last of --frames %d", a.shot_at, a.frames); return }
	if a.frames > 0 do for d in a.deeds do if d.frame >= a.frames { fmt.eprintfln("cheetah: %q at frame %d is after the last of --frames %d", d.what, d.frame, a.frames); return }
	return a, true
}

@(private) ENDED :: 5 // The reason of a match that its rules have finished

// Whether two paths are of one file, there or not yet, whatever names and links lead to it
@(private)
same_file :: proc(a, b: string) -> bool {
	one, _ := filepath.abs(a, context.temp_allocator)
	two, _ := filepath.abs(b, context.temp_allocator)
	if strings.equal_fold(one, two) do return true
	first, there := id_of(one)
	second, there2 := id_of(two)
	if there != there2 do return false
	if there do return first == second
	first, there = id_of(filepath.dir(one))
	second, there2 = id_of(filepath.dir(two))
	return there && there2 && first == second && strings.equal_fold(filepath.base(one), filepath.base(two))
}
// What the disk knows a file or a folder by
@(private)
id_of :: proc(path: string) -> (id: [2]u64, ok: bool) {
	when ODIN_OS == .Windows {
		h := windows.CreateFileW(windows.utf8_to_wstring(path, context.temp_allocator), 0, windows.FILE_SHARE_READ | windows.FILE_SHARE_WRITE | windows.FILE_SHARE_DELETE, nil, windows.OPEN_EXISTING, windows.FILE_FLAG_BACKUP_SEMANTICS, nil)
		if h == windows.INVALID_HANDLE_VALUE do return
		defer windows.CloseHandle(h)
		of: windows.BY_HANDLE_FILE_INFORMATION
		if !windows.GetFileInformationByHandle(h, &of) do return
		return {u64(of.dwVolumeSerialNumber), u64(of.nFileIndexHigh) << 32 | u64(of.nFileIndexLow)}, true
	} else {
		of, err := os.stat(path, context.temp_allocator)
		return {of.device, u64(of.inode)}, err == nil
	}
}

@(private)
said_by :: proc(m: ^match.Match) -> string { s := match.status(m); return strings.clone(match.text_of(s.message_bytes[:]), context.temp_allocator) }

@(private)
take_picture :: proc(path: string) -> bool {
	picture := rl.LoadImageFromScreen()
	defer rl.UnloadImage(picture)
	if rl.ExportImage(picture, fmt.ctprint(path)) do return true
	fmt.eprintfln("cheetah: %s can't be written", path)
	return false
}

@(private) Part :: enum { Match, View, Draw, Frame }

@(private)
print_bench :: proc(name: string, frames: int, times: ^[Part][dynamic]f32, entities: int) {
	fmt.printf(`{{"game":"%s","frames":%d,"entities":%d`, name, frames, entities)
	words := [Part]string{.Match = "match_ms", .View = "view_ms", .Draw = "draw_ms", .Frame = "frame_ms"}
	for word, part in words {
		all := times[part][:]
		slice.sort(all)
		median, p99: f32
		if len(all) > 0 do median, p99 = all[len(all) / 2], all[len(all) * 99 / 100]
		fmt.printf(`,"%s":{{"median":%.3f,"p99":%.3f}}`, word, median, p99)
	}
	fmt.println("}")
}

// A number for which files a folder has, and when each was last written
@(private)
contents :: proc(folder: string, of := u64(14695981039346656037)) -> (all: u64) {
	all = of
	entries, err := os.read_all_directory_by_path(folder, context.temp_allocator)
	if err != nil do return
	for e in entries { // Their order is the system's, and stays
		what := fmt.tprintf("%s %d %d", e.name, e.size if e.type != .Directory else 0, time.to_unix_nanoseconds(e.modification_time) if e.type != .Directory else 0)
		all = contents(fmt.tprintf("%s/%s", folder, e.name), hash.fnv64a(transmute([]u8)what, all)) if e.type == .Directory else hash.fnv64a(transmute([]u8)what, all)
	}
	return
}
