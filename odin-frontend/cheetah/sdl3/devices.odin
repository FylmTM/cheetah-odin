package cheetah_sdl3

import "cheetah:match"
import sdl "vendor:sdl3"

// What SDL has to say since the last frame. What's held stays in `p.held` from one to the next
@(private)
devices :: proc() -> (input: match.Input, stays: bool) {
	wait()
	h := &p.held
	h.keys_pressed, h.mouse_pressed, h.gamepad_pressed, h.text_count, h.wheel, h.moved = {}, 0, 0, 0, 0, 0
	per_point := sdl.GetWindowPixelDensity(p.window) if p.window != nil else 1
	e: sdl.Event
	for sdl.PollEvent(&e) {
		#partial switch e.type {
		case .QUIT, .WINDOW_CLOSE_REQUESTED: p.closing = true
		case .KEY_DOWN, .KEY_UP: if key, known := key_of(e.key.scancode); known do match.key_set(h, key, e.key.down, e.key.down && !e.key.repeat)
		case .TEXT_INPUT:
			for r in string(e.text.text) {
				if h.text_count >= len(h.text) do break
				h.text[h.text_count] = u32(r)
				h.text_count += 1
			}
		case .MOUSE_MOTION:
			h.mouse = {e.motion.x, e.motion.y} * per_point
			h.moved += [2]f32{e.motion.xrel, e.motion.yrel} * per_point
		case .MOUSE_BUTTON_DOWN, .MOUSE_BUTTON_UP:
			BITS := [6]u32{0, 1, 4, 2, 8, 16} // SDL's left, middle, right, back, forward
			if int(e.button.button) >= len(BITS) do break
			bit := BITS[e.button.button]
			h.mouse = {e.button.x, e.button.y} * per_point
			if e.button.down { h.mouse_buttons |= bit; h.mouse_pressed |= bit }
			else do h.mouse_buttons &~= bit
		case .MOUSE_WHEEL: h.wheel += {e.wheel.x, e.wheel.y} * (-1 if e.wheel.direction == .FLIPPED else 1)
		case .GAMEPAD_ADDED: if p.pad == nil { p.pad = sdl.OpenGamepad(e.gdevice.which); p.pads = e.gdevice.which }
		case .GAMEPAD_REMOVED:
			if p.pad == nil || e.gdevice.which != p.pads do break
			sdl.CloseGamepad(p.pad)
			p.pad = nil
			count: i32
			others := sdl.GetGamepads(&count)
			if count > 0 { p.pad = sdl.OpenGamepad(others[0]); p.pads = others[0] }
			sdl.free(others)
		case .GAMEPAD_BUTTON_DOWN: if e.gbutton.which == p.pads do for button, i in BUTTONS do if u8(button) == e.gbutton.button do h.gamepad_pressed |= 1 << u32(i)
		}
	}
	if p.window != nil {
		w, tall: i32
		sdl.GetWindowSizeInPixels(p.window, &w, &tall)
		if w > 0 && tall > 0 do p.pixels = {f32(w), f32(tall)}
	}
	read_gamepad(h)
	return h^, !p.closing
}

@(private)
read_gamepad :: proc(h: ^match.Input) {
	h.gamepad = p.pad != nil
	h.left, h.right, h.triggers, h.gamepad_buttons = 0, 0, 0, 0
	if p.pad == nil do return
	axis :: proc(a: sdl.GamepadAxis) -> f32 { return max(f32(sdl.GetGamepadAxis(p.pad, a)) / 32767, -1) }
	stick :: proc(x, y: sdl.GamepadAxis) -> (s: [2]f32) {
		s = {axis(x), axis(y)}
		for &v in s do if abs(v) < 0.15 do v = 0
		return
	}
	h.left, h.right = stick(.LEFTX, .LEFTY), stick(.RIGHTX, .RIGHTY)
	h.triggers = {axis(.LEFT_TRIGGER), axis(.RIGHT_TRIGGER)}
	for button, i in BUTTONS do if sdl.GetGamepadButton(p.pad, button) do h.gamepad_buttons |= 1 << u32(i)
}

// In match.Input's order
@(private)
BUTTONS := [?]sdl.GamepadButton{
	.SOUTH, .EAST, .WEST, .NORTH, .LEFT_SHOULDER, .RIGHT_SHOULDER, .LEFT_STICK, .RIGHT_STICK, .START, .BACK,
	.DPAD_UP, .DPAD_DOWN, .DPAD_LEFT, .DPAD_RIGHT,
}

@(private)
key_of :: proc(code: sdl.Scancode) -> (match.Key, bool) {
	for has, key in KEYS do if has == code do return key, true
	return {}, false
}

// By where they are on the keyboard, whatever is written on them
@(private)
KEYS := [match.Key]sdl.Scancode {
	.A = .A, .B = .B, .C = .C, .D = .D, .E = .E, .F = .F, .G = .G, .H = .H, .I = .I, .J = .J, .K = .K, .L = .L, .M = .M,
	.N = .N, .O = .O, .P = .P, .Q = .Q, .R = .R, .S = .S, .T = .T, .U = .U, .V = .V, .W = .W, .X = .X, .Y = .Y, .Z = .Z,
	.N0 = ._0, .N1 = ._1, .N2 = ._2, .N3 = ._3, .N4 = ._4, .N5 = ._5, .N6 = ._6, .N7 = ._7, .N8 = ._8, .N9 = ._9,
	.Space = .SPACE, .Enter = .RETURN, .Escape = .ESCAPE, .Tab = .TAB, .Backspace = .BACKSPACE, .Insert = .INSERT,
	.Delete = .DELETE, .Home = .HOME, .End = .END, .Page_Up = .PAGEUP, .Page_Down = .PAGEDOWN,
	.Up = .UP, .Down = .DOWN, .Left = .LEFT, .Right = .RIGHT,
	.Left_Shift = .LSHIFT, .Right_Shift = .RSHIFT, .Left_Ctrl = .LCTRL, .Right_Ctrl = .RCTRL,
	.Left_Alt = .LALT, .Right_Alt = .RALT, .Caps_Lock = .CAPSLOCK,
	.F1 = .F1, .F2 = .F2, .F3 = .F3, .F4 = .F4, .F5 = .F5, .F6 = .F6, .F7 = .F7, .F8 = .F8, .F9 = .F9, .F10 = .F10, .F11 = .F11, .F12 = .F12,
	.Minus = .MINUS, .Equals = .EQUALS, .Left_Bracket = .LEFTBRACKET, .Right_Bracket = .RIGHTBRACKET, .Backslash = .BACKSLASH, .Semicolon = .SEMICOLON,
	.Quote = .APOSTROPHE, .Comma = .COMMA, .Period = .PERIOD, .Slash = .SLASH, .Backquote = .GRAVE,
	.Numpad0 = .KP_0, .Numpad1 = .KP_1, .Numpad2 = .KP_2, .Numpad3 = .KP_3, .Numpad4 = .KP_4, .Numpad5 = .KP_5, .Numpad6 = .KP_6, .Numpad7 = .KP_7,
	.Numpad8 = .KP_8, .Numpad9 = .KP_9, .Numpad_Enter = .KP_ENTER, .Numpad_Plus = .KP_PLUS, .Numpad_Minus = .KP_MINUS, .Numpad_Multiply = .KP_MULTIPLY,
	.Numpad_Divide = .KP_DIVIDE, .Numpad_Period = .KP_PERIOD,
}
