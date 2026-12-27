package app

import "core:fmt"
import "core:reflect"
import "core:slice"
import "core:strconv"
import "core:strings"
import "cheetah:match"
import rl "vendor:raylib"

@(private)
read_devices :: proc() -> (input: match.Input) {
	for key in match.Key do match.key_set(&input, key, rl.IsKeyDown(KEYS[key]), false)
	// The queue has the keys that went down and up again between two frames too, which IsKeyPressed misses
	for pressed := rl.GetKeyPressed(); pressed != .KEY_NULL; pressed = rl.GetKeyPressed() {
		for key in match.Key do if KEYS[key] == pressed do match.key_set(&input, key, rl.IsKeyDown(pressed), true)
	}
	for typed := rl.GetCharPressed(); typed != 0; typed = rl.GetCharPressed() {
		if input.text_count >= len(input.text) do break
		input.text[input.text_count] = u32(typed)
		input.text_count += 1
	}
	input.mouse = rl.GetMousePosition()
	input.moved = rl.GetMouseDelta()
	input.wheel = rl.GetMouseWheelMoveV()
	for button, i in ([]rl.MouseButton{.LEFT, .RIGHT, .MIDDLE, .SIDE, .EXTRA}) {
		if rl.IsMouseButtonDown(button) do input.mouse_buttons |= 1 << u32(i)
		if rl.IsMouseButtonPressed(button) do input.mouse_pressed |= 1 << u32(i)
	}
	if rl.IsGamepadAvailable(0) {
		input.gamepad = true
		stick :: proc(x, y: rl.GamepadAxis) -> (s: [2]f32) {
			s = {rl.GetGamepadAxisMovement(0, x), rl.GetGamepadAxisMovement(0, y)}
			for &v in s do if abs(v) < 0.15 do v = 0
			return
		}
		input.left, input.right = stick(.LEFT_X, .LEFT_Y), stick(.RIGHT_X, .RIGHT_Y)
		input.triggers = {(rl.GetGamepadAxisMovement(0, .LEFT_TRIGGER) + 1) / 2, (rl.GetGamepadAxisMovement(0, .RIGHT_TRIGGER) + 1) / 2}
		for button, i in BUTTONS {
			if rl.IsGamepadButtonDown(0, button) do input.gamepad_buttons |= 1 << u32(i)
			if rl.IsGamepadButtonPressed(0, button) do input.gamepad_pressed |= 1 << u32(i)
		}
	}
	return
}

@(private)
KEYS := [match.Key]rl.KeyboardKey {
	.A = .A, .B = .B, .C = .C, .D = .D, .E = .E, .F = .F, .G = .G, .H = .H, .I = .I, .J = .J, .K = .K, .L = .L, .M = .M,
	.N = .N, .O = .O, .P = .P, .Q = .Q, .R = .R, .S = .S, .T = .T, .U = .U, .V = .V, .W = .W, .X = .X, .Y = .Y, .Z = .Z,
	.N0 = .ZERO, .N1 = .ONE, .N2 = .TWO, .N3 = .THREE, .N4 = .FOUR, .N5 = .FIVE, .N6 = .SIX, .N7 = .SEVEN, .N8 = .EIGHT, .N9 = .NINE,
	.Space = .SPACE, .Enter = .ENTER, .Escape = .ESCAPE, .Tab = .TAB, .Backspace = .BACKSPACE, .Insert = .INSERT,
	.Delete = .DELETE, .Home = .HOME, .End = .END, .Page_Up = .PAGE_UP, .Page_Down = .PAGE_DOWN,
	.Up = .UP, .Down = .DOWN, .Left = .LEFT, .Right = .RIGHT,
	.Left_Shift = .LEFT_SHIFT, .Right_Shift = .RIGHT_SHIFT, .Left_Ctrl = .LEFT_CONTROL, .Right_Ctrl = .RIGHT_CONTROL,
	.Left_Alt = .LEFT_ALT, .Right_Alt = .RIGHT_ALT, .Caps_Lock = .CAPS_LOCK,
	.F1 = .F1, .F2 = .F2, .F3 = .F3, .F4 = .F4, .F5 = .F5, .F6 = .F6, .F7 = .F7, .F8 = .F8, .F9 = .F9, .F10 = .F10, .F11 = .F11, .F12 = .F12,
	.Minus = .MINUS, .Equals = .EQUAL, .Left_Bracket = .LEFT_BRACKET, .Right_Bracket = .RIGHT_BRACKET, .Backslash = .BACKSLASH, .Semicolon = .SEMICOLON,
	.Quote = .APOSTROPHE, .Comma = .COMMA, .Period = .PERIOD, .Slash = .SLASH, .Backquote = .GRAVE,
	.Numpad0 = .KP_0, .Numpad1 = .KP_1, .Numpad2 = .KP_2, .Numpad3 = .KP_3, .Numpad4 = .KP_4, .Numpad5 = .KP_5, .Numpad6 = .KP_6, .Numpad7 = .KP_7,
	.Numpad8 = .KP_8, .Numpad9 = .KP_9, .Numpad_Enter = .KP_ENTER, .Numpad_Plus = .KP_ADD, .Numpad_Minus = .KP_SUBTRACT, .Numpad_Multiply = .KP_MULTIPLY,
	.Numpad_Divide = .KP_DIVIDE, .Numpad_Period = .KP_DECIMAL,
}

// In match.Input's order: the face buttons by where they are, the shoulders, the sticks, start and select, the d-pad
@(private)
BUTTONS := []rl.GamepadButton{
	.RIGHT_FACE_DOWN, .RIGHT_FACE_RIGHT, .RIGHT_FACE_LEFT, .RIGHT_FACE_UP, .LEFT_TRIGGER_1, .RIGHT_TRIGGER_1, .LEFT_THUMB, .RIGHT_THUMB, .MIDDLE_RIGHT, .MIDDLE_LEFT,
	.LEFT_FACE_UP, .LEFT_FACE_DOWN, .LEFT_FACE_LEFT, .LEFT_FACE_RIGHT,
}

// ------------------------------------------------------------------------------------------------------------ scripted input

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
