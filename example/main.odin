// The program of the example: a window with raylib, a match, and what's between them. The rules know nothing of this,
// and cheetah:match knows nothing of raylib. From the repository's root:
//
//	cheetah build example/rules
//	cheetah odin run example -out:.build/example.exe
//
// Build the rules again while it runs, and the match goes on with the new ones. What's after `--` is the match's own:
// `-- --host 7777` takes other players from this machine, `-- --connect 127.0.0.1:7777` joins, and
// `-- --latency 100 --loss 5` simulates a bad connection. This program's own are `--name Ada`, `--whole`,
// `--play .build/example.rec`, `--frames 600`, `--hidden` and `--picture last.png`.
package example

import "cheetah:box2d"
import "cheetah:match"
import "cheetah:sim"
import "core:fmt"
import "core:os"
import "core:strconv"
import "core:strings"
import "gen:commands"
import "rules"
import rl "vendor:raylib"

SCALE :: 44 // Pixels a metre

State :: struct {
	tools:   Tools,
	sparks:  [dynamic]Spark,
	camera:  rl.Camera2D,
	name:    string, // To send once this player is there
	kills:   int, // Targets this player has hit, for certain
	writing: bool, // A line for the board
	line:    [dynamic]rune,
	over:    string, // How it ended
	whole:   bool, // The whole floor is shown
}

Spark :: struct {
	from, to: [2]f32,
	left:     f32,
	hit:      bool,
}

main :: proc() {
	s: State
	frames, hidden, picture, play := -1, false, "", ""
	theirs := make([dynamic]string)
	for i := 1; i < len(os.args); i += 1 {
		switch os.args[i] {
		case "--frames":
			i += 1
			frames, _ = strconv.parse_int(os.args[i] if i < len(os.args) else "")
		case "--name":
			i += 1
			s.name = os.args[i] if i < len(os.args) else ""
		case "--hidden":
			hidden = true
		case "--whole":
			s.whole = true
		case "--play":
			i += 1
			play = os.args[i] if i < len(os.args) else ""
		case "--picture":
			// Of the last frame
			i += 1
			picture = os.args[i] if i < len(os.args) else ""
		case:
			append(&theirs, os.args[i])
		}
	}

	// Whoever hosts takes players from this machine alone, so that no firewall asks. Leave it out to play over a
	// network
	if match.stays_here(theirs[:]) do match.only_this_machine()
	m: match.Match
	if why, ok := match.start(&m, match.FOLDER, theirs[:], "example"); !ok {
		fmt.eprintln(why)
		os.exit(1)
	}
	defer match.stop(&m)
	match.keep(&m, 10) // Seconds, for going back in time
	match.smooth_corrections(&m, 1.5) // What was guessed wrong glides to its place half as fast again
	if play != "" {
		data, _ := os.read_entire_file(play, context.allocator)
		if why, ok := match.watch(&m, data); !ok do fmt.eprintln(why)
	}

	rl.SetTraceLogLevel(.WARNING)
	flags := rl.ConfigFlags{.WINDOW_RESIZABLE, .WINDOW_ALWAYS_RUN, .VSYNC_HINT, .MSAA_4X_HINT}
	if hidden do flags += {.WINDOW_HIDDEN}
	rl.SetConfigFlags(flags)
	rl.InitWindow(1280, 720, strings.clone_to_cstring(rules.SETTINGS.title))
	defer rl.CloseWindow()
	rl.SetExitKey(.KEY_NULL)

	for !rl.WindowShouldClose() && frames != 0 {
		free_all(context.temp_allocator)
		size := [2]f32{f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())}
		input := read_devices()
		use_tools(&s.tools, &m, &input) // They take the keys that are theirs out of it
		write_line(&s, &m, &input)
		match.set_input(&m, rules.Look{at = rl.GetScreenToWorld2D(input.mouse, s.camera) / SCALE})
		match.frame(&m, rl.GetFrameTime(), &input, size)
		update(&s, &m, size)

		rl.BeginDrawing()
		rl.ClearBackground({24, 27, 34, 255})
		rl.BeginMode2D(s.camera)
		draw_world(&s, &m)
		rl.EndMode2D()
		draw_screen(&s, &m, size)
		draw_tools(&s.tools, &m, size)
		if frames == 1 && picture != "" do rl.ExportImage(rl.LoadImageFromScreen(), strings.clone_to_cstring(picture))
		rl.EndDrawing()
		if frames > 0 do frames -= 1
	}
}

// This machine's player, and where they are
me :: proc(m: ^match.Match) -> (player: match.Row(rules.Player), at: [2]f32, ok: bool) {
	for row in match.rows(m, rules.Player) {
		if row.mine {
			body := match.get(m, row.entity, box2d.Body) or_return
			return row, body.position, true
		}
	}
	return
}

// What the program does with a new frame of the match before it's drawn
update :: proc(s: ^State, m: ^match.Match, size: [2]f32) {
	if m.packet.in_match {
		s.over = ""
	} else if game, ok := match.singleton(m, rules.Game); ok && s.over == "" && match.status(m).state == .None {
		// sim.finish_match ended it. The result can still be read
		s.over =
			fmt.aprintf("%s has won with %d points", game.best, game.points) if game.best != "" else fmt.aprint("it's over")
	}

	mine, at, playing := me(m)
	if playing {
		s.camera = {
			target = at * SCALE,
			offset = size / 2,
			zoom   = min(size.x / 1280, size.y / 720),
		}
		if (match.key_pressed(&m.input, .Z) || match.mouse_pressed(&m.input, .Middle)) && !s.writing {
			s.whole = !s.whole
		}
		if s.whole || match.mouse_down(&m.input, .Right) {
			s.camera.target, s.camera.zoom = {}, min(size.x / 68, size.y / 36) / SCALE
		}
		if s.name != "" {
			commands.rename(m, mine.entity, s.name)
			s.name = ""
		}
		if !s.writing do use_keys(m, mine.entity, at)
	}

	// An event is there twice: as this machine guessed it, at once, and once more when it's certain
	for shot in match.events(m, rules.Shot) do append(&s.sparks, Spark{shot.from, shot.to, 0.15, shot.hit})
	for shot in match.events(m, rules.Shot, .Verified) {
		if shot.hit && shot.self == mine.entity do s.kills += 1
	}
	#reverse for &spark, i in s.sparks {
		spark.left -= rl.GetFrameTime()
		if spark.left <= 0 do unordered_remove(&s.sparks, i)
	}
}

// Keys that send commands. What's done all the time, such as walking, is in the rules' own `sample`
use_keys :: proc(m: ^match.Match, mine: sim.Entity, at: [2]f32) {
	i := &m.input
	if match.key_pressed(i, .N1) do commands.order(m, {what = match.prefab(m, rules.Coal_Cart, rules.Cargo), count = 2})
	// The rules allow 3
	if match.key_pressed(i, .N2) do commands.order(m, {what = match.prefab(m, rules.Milk_Cart, rules.Cargo), count = 9})
	if match.key_pressed(i, .Q) do commands.wave(m, mine)
	if match.key_pressed(i, .B) {
		for cart in match.rows(m, rules.Cart) {
			commands.break_wheel(m, cart.entity)
			break
		}
	}
	if match.key_pressed(i, .C) {
		for card in match.rows(m, rules.Card) {
			if card.mine {
				for other in match.rows(m, sim.Owner) {
					if other.player != match.player(m) {
						commands.show_card(m, card.entity, other.player)
						break
					}
				}
			}
		}
	}
	if match.key_pressed(i, .F12) {
		if !commands.end(m) do fmt.println(match.refused(m))
	}
}

write_line :: proc(s: ^State, m: ^match.Match, i: ^match.Input) {
	if !s.writing {
		if match.key_pressed(i, .T) {
			s.writing = true
			clear(&s.line)
			i.text_count = 0
		} else {
			return
		}
	}
	for r in i.text[:i.text_count] {
		if r >= 32 do append(&s.line, rune(r))
	}
	if match.key_pressed(i, .Backspace) && len(s.line) > 0 do pop(&s.line)
	if match.key_pressed(i, .Enter) {
		if mine, _, ok := me(m); ok do commands.write(m, mine.entity, text_of(s.line[:]))
	}
	if match.key_pressed(i, .Enter) || match.key_pressed(i, .Escape) do s.writing = false
	i.keys, i.keys_pressed, i.text_count = {}, {}, 0 // Nobody walks while they write
}
