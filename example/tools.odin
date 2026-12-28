// What Cheetah has for whoever works on a game: a console, time travel, recordings, checkpoints and how the connection
// does
package example

import "cheetah:match"
import "core:fmt"
import "core:os"
import "core:strings"
import "core:unicode/utf8"
import rl "vendor:raylib"

Tools :: struct {
	open:     bool, // The console, with the backquote key. `help` lists what it can do
	line:     [dynamic]rune,
	said:     [dynamic]string, // Newest last
	help:     bool, // F1
	desyncs:  bool,
	problems: int, // Those of the match that were said already
}

RECORDING :: ".build/example.rec"
CHECKPOINTS :: ".build/checkpoints"

use_tools :: proc(t: ^Tools, m: ^match.Match, i: ^match.Input) {
	// A release has none
	if match.key_pressed(i, .Backquote) && match.has_console(m) {
		t.open = !t.open
		match.ask_console(m, "", .Open)
		i.text_count = 0
	}
	if t.open {
		use_console(t, m, i)
		i.keys, i.keys_pressed, i.text_count = {}, {}, 0
		return
	}
	travel := match.travel(m)
	// `can` says which of these would do something now
	switch {
	case match.key_pressed(i, .F1):
		t.help = !t.help
	case match.key_pressed(i, .F2) && .Pause in travel.can:
		match.pause(m, travel.state != .Paused)
	case match.key_pressed(i, .F3) && .Back in travel.can:
		match.show(m, max(int(travel.first), int(travel.shown) - (10 if match.key_down(i, .Left_Shift) else 1)))
	case match.key_pressed(i, .F4) && .Step in travel.can:
		match.step(m)
	case match.key_pressed(i, .F5) && .Continue in travel.can:
		match.continue_from_here(m)
	case match.key_pressed(i, .F6):
		said, _ := match.save_checkpoint(m, CHECKPOINTS, "one")
		say(t, said)
	case match.key_pressed(i, .F7):
		said, _ := match.load_checkpoint(m, CHECKPOINTS, "one")
		say(t, said)
	case match.key_pressed(i, .F8) && .Save in travel.can:
		say(t, "recorded" if match.save_recording(m, RECORDING) else "that didn't work")
	case match.key_pressed(i, .F9):
		if travel.state == .Replay {
			match.replay_end(m)
			break
		}
		if data, err := os.read_entire_file(RECORDING, context.temp_allocator); err != nil {
			say(t, "there's no recording: F8")
		} else if why, ok := match.replay(m, data); !ok {
			say(t, why)
		} else {
			match.pause(m, false)
		}
	case match.key_pressed(i, .F10):
		// Runs every tick twice
		t.desyncs = !t.desyncs
		match.check_desync(m, t.desyncs)
	case match.key_pressed(i, .F11):
		// Others can join this match, or no more
		s := match.status(m)
		if why, ok := match.request(m, .Close if s.open else .Open, number = 0 if s.open else 7777); !ok do say(t, why)
	case:
		// `bind F6 give 100` in the console puts a line on a key
		for key in match.Key.F1 ..= match.Key.F12 {
			if match.key_pressed(i, key) {
				if answer := match.ask_console(m, fmt.tprint(key), .Shortcut); answer != "" do say(t, answer)
			}
		}
	}
}

use_console :: proc(t: ^Tools, m: ^match.Match, i: ^match.Input) {
	for r in i.text[:i.text_count] {
		if r >= 32 && r != '`' do append(&t.line, rune(r))
	}
	line := text_of(t.line[:])
	put :: proc(t: ^Tools, text: string) {
		clear(&t.line)
		for r in text do append(&t.line, r)
	}
	switch {
	case match.key_pressed(i, .Escape):
		t.open = false
	case match.key_pressed(i, .Backspace):
		if len(t.line) > 0 do pop(&t.line)
	case match.key_pressed(i, .Tab):
		if whole := match.ask_console(m, line, .Next); whole != "" do put(t, whole)
	case match.key_pressed(i, .Up):
		put(t, match.ask_console(m, line, .Up))
	case match.key_pressed(i, .Down):
		put(t, match.ask_console(m, line, .Down))
	case match.key_pressed(i, .Enter):
		if line == "" do return
		say(t, fmt.tprint(">", line))
		answer, ok := match.console(m, line)
		say(t, answer)
		if ok do clear(&t.line)
	}
}

say :: proc(t: ^Tools, text: string) {
	text := text
	for line in strings.split_lines_iterator(&text) do append(&t.said, strings.clone(line))
	for len(t.said) > 12 {
		delete(t.said[0])
		ordered_remove(&t.said, 0)
	}
}
text_of :: proc(runes: []rune) -> string {return utf8.runes_to_string(runes, context.temp_allocator)}

HELP :: `WASD: walk   Z: the whole floor   E, R: use a station   Q: wave   T: write   1, 2, B: carts   C: show your card to the next player   F12: end the match
F2: pause   F3, F4: a tick back (Shift: ten), a tick on   F5: go on from here   F6, F7: save and load a checkpoint   F8, F9: record and replay
F10: check for desyncs   F11: let others join on port 7777   Backquote: console`

draw_tools :: proc(t: ^Tools, m: ^match.Match, size: [2]f32) {
	LINE :: 18
	put :: proc(text: string, at: [2]f32, color := rl.RAYWHITE) {
		rl.DrawText(fmt.ctprint(text), i32(at.x), i32(at.y), 10, color)
	}

	s, travel := match.status(m), match.travel(m)
	put(
		fmt.tprintf(
			"tick %d at %d a second, %d players, rules %d   F1: keys",
			match.tick(m),
			match.rate(m),
			match.players(m),
			m.library_number,
		),
		{10, size.y - 18},
		rl.GRAY,
	)
	if s.state == .Playing && !s.server {
		put(fmt.tprintf("%d ms, %d ticks run again", s.ping_ms, s.again_ticks), {10, size.y - 34}, rl.GRAY)
	}
	if travel.state == .Paused || travel.state == .Replay {
		put(
			fmt.tprintf("%v: tick %d of %d to %d", travel.state, travel.shown, travel.first, travel.last),
			{size.x / 2 - 60, 10},
			rl.YELLOW,
		)
	}
	if s.state == .None && match.text_of(s.message_bytes[:]) != "" {
		put(match.text_of(s.message_bytes[:]), {size.x / 2 - 60, 30}, rl.ORANGE)
	}
	if m.problems > t.problems {
		t.problems = m.problems
		say(t, m.messages[len(m.messages) - 1])
	}
	if t.help {
		lines := HELP
		y := size.y - 90
		for line in strings.split_lines_iterator(&lines) {
			put(line, {10, y})
			y += LINE
		}
	}

	if !t.open && len(t.said) == 0 do return
	if !t.open {
		put(t.said[len(t.said) - 1], {10, 10})
		return
	}
	rl.DrawRectangleV({}, {size.x, f32(len(t.said) + 4) * LINE}, {10, 14, 24, 235})
	y := f32(6)
	for line in t.said {
		put(line, {10, y}, {190, 230, 200, 255})
		y += LINE
	}
	put(fmt.tprintf("> %s_", text_of(t.line[:])), {10, y}, rl.GOLD)
	hints := match.ask_console(m, text_of(t.line[:]), .Hint)
	for hint in strings.split_lines_iterator(&hints) {
		y += LINE
		if y < f32(len(t.said) + 3) * LINE do put(hint, {22, y}, rl.GRAY)
	}
}
