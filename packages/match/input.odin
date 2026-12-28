// What a player's devices say, for `frame`. Whatever opens the window fills it.
package match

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
