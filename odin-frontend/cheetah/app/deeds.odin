package app

import "core:fmt"
import "core:reflect"
import "core:slice"
import "core:strconv"
import "core:strings"
import "cheetah:match"

// Scripted input, in place of the devices

@(private)
Deed :: struct {
	frame:    int,
	what:     string,
	from, to: [2]f32,
	key:      match.Key,
	frames:   int,
	text:     string,
	starts, after: int, // The frame that a text begins in, and how much of that frame's room others have taken
	done:     bool, // A picture that was saved
}

@(private)
read_deed :: proc(line: string) -> (d: Deed, ok: bool) {
	w := strings.fields(line)
	number :: proc(w: []string, i: int) -> (f32, bool) {
		n, is := strconv.parse_f32(w[i] if i < len(w) else "")
		return n, is && abs(n) <= 1e6 // Neither NaN
	}
	if len(w) < 3 do return
	d.frame = strconv.parse_int(w[0]) or_return
	if d.frame < 0 do return
	d.what = w[1]
	d.frames = 1
	switch d.what {
	case "key", "hold":
		if len(w) != (4 if d.what == "hold" else 3) do return
		d.key = reflect.enum_from_name(match.Key, w[2]) or_return
		if d.what == "hold" do d.frames = strconv.parse_int(w[3]) or_return
		if d.frames < 1 do return
	case "click", "move", "drag":
		if len(w) != (6 if d.what == "drag" else 4) do return
		d.from = {number(w, 2) or_return, number(w, 3) or_return}
		d.to = d.from
		if d.what == "drag" do d.to = {number(w, 4) or_return, number(w, 5) or_return}
	case "type", "shot": // All after the first two words
		after := strings.trim_left_space(strings.trim_left_space(line)[len(w[0]):])[len(w[1]):]
		d.text = strings.clone(strings.trim_space(after))
	case: return
	}
	return d, true
}

@(private)
add_deed :: proc(deeds: ^[dynamic]Deed, line: string) -> bool {
	d, ok := read_deed(line)
	if ok do append(deeds, d)
	else do fmt.eprintfln("cheetah: --do doesn't know `%s`: it has \"60 key Space\", \"60 hold D 30\", \"90 click 640 360\", \"90 drag 0 0 50 0\", \"90 move 640 360\", \"90 type hello\" and \"120 shot a.png\"", line)
	return ok
}

@(private) DRAG :: 10 // Frames it takes
@(private) PRESS :: 2 // Frames until the button goes down

// By their frames, and those of one frame as they were asked for. And which frame each text begins in: a frame has room for so
// many characters, whoever types them
@(private)
in_order :: proc(deeds: []Deed) {
	slice.stable_sort_by(deeds, proc(a, b: Deed) -> bool { return a.frame < b.frame })
	ROOM :: len(match.Input{}.text)
	frame, taken := 0, 0
	for &d in deeds do if d.what == "type" {
		if d.frame > frame do frame, taken = d.frame, 0
		d.starts, d.after = frame, taken
		taken += strings.rune_count(d.text)
		frame, taken = frame + taken / ROOM, taken % ROOM
	}
}

// How many frames it takes until all of it has reached the game. A key that's held needs only to go down
@(private)
needs :: proc(d: Deed) -> int {
	switch d.what {
	case "click": return PRESS + 2
	case "drag": return PRESS + DRAG + 2
	case "type": return d.starts - d.frame + (d.after + strings.rune_count(d.text) - 1) / len(match.Input{}.text) + 1
	}
	return 1
}

// The mouse stays where the last deed left it
@(private)
play :: proc(deeds: []Deed, frame: int, pointer: ^[2]f32) -> (input: match.Input) {
	for d in deeds {
		at := frame - d.frame
		if at < 0 do continue
		switch d.what {
		case "key", "hold": if at < d.frames do match.key_set(&input, d.key, true, at == 0)
		case "type":
			i := d.after
			for c in d.text {
				if d.starts + i / len(input.text) == frame && input.text_count < len(input.text) {
					input.text[input.text_count] = u32(c)
					input.text_count += 1
				}
				i += 1
			}
		case "move": if at == 0 do pointer^ = d.to
		case "click", "drag": // There for two frames, then down: an interface takes as long to see what's under the mouse
			lasts := DRAG if d.what == "drag" else 1
			if at <= PRESS + lasts + 1 do pointer^ = d.from + (d.to - d.from) * clamp(f32(at - PRESS) / f32(lasts), 0, 1)
			if at >= PRESS && at <= PRESS + lasts {
				input.mouse_buttons = 1
				if at == PRESS do input.mouse_pressed = 1
			}
		}
	}
	input.mouse = pointer^
	return
}
