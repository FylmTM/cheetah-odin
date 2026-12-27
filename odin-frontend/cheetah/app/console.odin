package app

import "core:fmt"
import "core:os"
import "core:strings"
import "core:unicode/utf8"
import "cheetah:match"
import rl "vendor:raylib"

// The backquote key opens a line for the match's `dev` commands and for a few tools of Cheetah's own: `help` lists them.
// Tab completes, Page Up shows earlier answers, the arrows go through what was entered before, and `bind F6 give_gold 100` puts a line on a key. Only in
// development: a release has neither the commands nor this.
@(private)
Console :: struct {
	open:     bool,
	line:     [dynamic]rune,
	at:       int, // Where the next character goes
	said:     [dynamic]Answer, // Newest last
	hint:     string,
	back:     int, // How many lines up from the newest
	held:     f32, // How long an editing key has been down
	key:      match.Key,
	left:     f32, // Seconds that the answer to a key's line stays in view with the console closed
	keys:     string, // The file of the keys' lines
	reloads:  int,
	restored: bool,
}
@(private)
Answer :: struct { text: string, kind: enum { Entered, Fine, Wrong } }

@(private) SHOWN :: 14 // Lines of answers

// Takes the keys that are the console's out of the frame's input
@(private)
use_console :: proc(c: ^Console, a: ^App) {
	if !a.developing || !match.has_console(a.m) do return
	if !c.restored {
		c.restored = true
		if a.folder != "" {
			c.keys = fmt.aprintf("%s/.build/console-keys.txt", a.folder)
			if text, err := os.read_entire_file(c.keys, context.temp_allocator); err == nil do match.ask_console(a.m, string(text), .Restore)
		}
	}
	i := &a.input
	c.left = max(c.left - a.dt, 0)
	if match.key_pressed(i, .Backquote) && !a.typing {
		c.open = !c.open
		if c.open { match.ask_console(a.m, "", .Open); hint(c, a.m) }
		take_keys(i)
		return
	}
	if !c.open {
		if a.typing do return
		for key in match.Key.F1 ..= match.Key.F12 do if match.key_pressed(i, key) {
			answer := match.ask_console(a.m, fmt.tprint(key), .Shortcut)
			if answer == "" do continue
			say(c, answer, .Fine)
			c.left = 4
			match.key_set(i, key, false)
			i.keys_pressed[u8(key)/8] &~= 1 << (u8(key)%8)
		}
		return
	}
	defer take_keys(i)
	if match.key_pressed(i, .Escape) { c.open = false; return }
	changed := false
	for r in i.text[:i.text_count] do if r >= 32 && r != 127 { inject_at(&c.line, c.at, rune(r)); c.at += 1; changed = true }
	switch {
	case again(c, a, .Backspace): if c.at > 0 { c.at -= 1; ordered_remove(&c.line, c.at); changed = true }
	case again(c, a, .Delete): if c.at < len(c.line) { ordered_remove(&c.line, c.at); changed = true }
	case again(c, a, .Left): c.at = max(c.at - 1, 0); changed = true
	case again(c, a, .Right): c.at = min(c.at + 1, len(c.line)); changed = true
	case again(c, a, .Page_Up): c.back = clamp(c.back + SHOWN - 2, 0, max(len(c.said) - SHOWN, 0))
	case again(c, a, .Page_Down): c.back = max(c.back - SHOWN + 2, 0)
	case match.key_pressed(i, .Home): c.at = 0; changed = true
	case match.key_pressed(i, .End): c.at = len(c.line); changed = true
	case match.key_pressed(i, .Up): write(c, match.ask_console(a.m, all(c), .Up)); changed = true
	case match.key_pressed(i, .Down): write(c, match.ask_console(a.m, all(c), .Down)); changed = true
	case match.key_pressed(i, .Tab):
		back := match.key_down(i, .Left_Shift) || match.key_down(i, .Right_Shift)
		if whole := match.ask_console(a.m, before(c), .Previous if back else .Next); whole != "" { write(c, whole); changed = true }
	case match.key_pressed(i, .Enter), match.key_pressed(i, .Numpad_Enter):
		line := all(c)
		if strings.trim_space(line) == "" do break
		answer, ok := match.console(a.m, line)
		c.back = 0
		say(c, line, .Entered)
		if answer != "" do say(c, answer, .Fine if ok else .Wrong)
		if ok do write(c, "") // Another stays, to be put right
		if c.keys != "" do if kept := match.ask_console(a.m, "", .Dump); strings.has_prefix(strings.to_lower(strings.trim_space(line), context.temp_allocator), "bind") || strings.has_prefix(strings.to_lower(strings.trim_space(line), context.temp_allocator), "unbind") {
			if err := os.write_entire_file(c.keys, kept); err != nil do say(c, fmt.tprintf("%s can't be written: %v", c.keys, err), .Wrong)
		}
		changed = true
	}
	if a.m.reloads != c.reloads { c.reloads = a.m.reloads; changed = true }
	if changed do hint(c, a.m)
}

@(private="file")
hint :: proc(c: ^Console, m: ^match.Match) { delete(c.hint); c.hint = strings.clone(match.ask_console(m, before(c), .Hint)) }

// Down now, or held for long enough to count again
@(private="file")
again :: proc(c: ^Console, a: ^App, key: match.Key) -> bool {
	if match.key_pressed(&a.input, key) { c.key, c.held = key, 0; return true }
	if c.key != key || !match.key_down(&a.input, key) do return false
	c.held += a.dt
	if c.held < 0.4 do return false
	c.held -= 0.03
	return true
}

@(private="file") all :: proc(c: ^Console) -> string { return utf8.runes_to_string(c.line[:], context.temp_allocator) }
@(private="file") before :: proc(c: ^Console) -> string { return utf8.runes_to_string(c.line[:c.at], context.temp_allocator) }
@(private="file")
write :: proc(c: ^Console, text: string) {
	clear(&c.line)
	for r in text do append(&c.line, r)
	c.at = len(c.line)
}
@(private="file")
say :: proc(c: ^Console, text: string, kind: type_of(Answer{}.kind)) {
	text := text
	for line in strings.split_lines_iterator(&text) do append(&c.said, Answer{strings.clone(line), kind})
	for len(c.said) > 500 { delete(c.said[0].text); ordered_remove(&c.said, 0) }
}
@(private="file")
take_keys :: proc(i: ^match.Input) { i.keys, i.keys_pressed, i.text_count = {}, {}, 0 }

@(private)
draw_console :: proc(c: ^Console, size: [2]f32) {
	LINE :: 18
	FONT :: 10
	width := i32(size.x)
	draw :: proc(text: string, x, y: i32, color: rl.Color) { rl.DrawText(strings.clone_to_cstring(text, context.temp_allocator), x, y, FONT, color) }
	if !c.open {
		if c.left > 0 && len(c.said) > 0 {
			rl.DrawRectangle(0, 0, width, LINE + 4, {10, 14, 24, 220})
			draw(c.said[len(c.said) - 1].text, 10, 6, {190, 230, 200, 255})
		}
		return
	}
	hints := strings.split_lines(c.hint, context.temp_allocator)
	hints = hints[:min(len(hints), 6)]
	last := len(c.said) - c.back
	shown := c.said[max(last - SHOWN, 0):last]
	height := i32(len(shown) + len(hints) + 1) * LINE + 14
	rl.DrawRectangle(0, 0, width, height, {10, 14, 24, 235})
	y := i32(6)
	for s in shown {
		color := rl.Color{190, 230, 200, 255}
		switch s.kind { case .Fine: case .Entered: color = {150, 160, 180, 255}; case .Wrong: color = {255, 150, 140, 255} }
		draw(s.text, 10, y, color)
		y += LINE
	}
	draw(">", 10, y, {255, 215, 120, 255})
	draw(all(c), 22, y, rl.WHITE)
	rl.DrawRectangle(22 + rl.MeasureText(strings.clone_to_cstring(before(c), context.temp_allocator), FONT) + 1, y - 1, 1, FONT + 2, {255, 215, 120, 255})
	for h in hints { y += LINE; draw(h, 22, y, {130, 145, 170, 255}) }
	rl.DrawRectangle(0, height, width, 1, {255, 215, 120, 90})
}
