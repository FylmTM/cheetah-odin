// The devices of this machine's player, which a `@(sample)` procedure reads into the input.
package sim

// What this machine's devices say, for the procedure that makes an input of them: `@(sample) sample ::
// proc(controls: ^Controls, devices: sim.Devices)`. It runs on the player's own machine, once a tick.

@(purr = "Button")
Button :: struct {
	pressed: bool, // Down at any time since the last tick
	down:    bool, // Went down since then
	up:      bool, // Went up since then
}

// By where a key is, named as on a US keyboard.
@(purr = "Keyboard")
Keyboard :: struct {
	a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p, q, r, s, t, u, v, w, x, y, z:                             Button,
	digit0, digit1, digit2, digit3, digit4, digit5, digit6, digit7, digit8, digit9:                           Button,
	space, enter, escape, tab, backspace, insert, delete, home, end, page_up, page_down:                      Button,
	up_arrow, down_arrow, left_arrow, right_arrow:                                                            Button,
	left_shift, right_shift, left_ctrl, right_ctrl, left_alt, right_alt, caps_lock:                           Button,
	f1, f2, f3, f4, f5, f6, f7, f8, f9, f10, f11, f12:                                                        Button,
	minus, equals, left_bracket, right_bracket, backslash, semicolon, quote, comma, period, slash, backquote: Button,
	numpad0, numpad1, numpad2, numpad3, numpad4, numpad5, numpad6, numpad7, numpad8, numpad9:                 Button,
	numpad_enter, numpad_plus, numpad_minus, numpad_multiply, numpad_divide, numpad_period:                   Button,
}

@(purr = "Mouse")
Mouse :: struct {
	position, delta, scroll:            [2]f32, // Pixels from the bottom left, y up
	left, right, middle, back, forward: Button,
}

@(purr = "Dpad")
Dpad :: struct {
	up, down, left, right: Button,
}

@(purr = "Gamepad")
Gamepad :: struct {
	left_stick, right_stick:                                                             [2]f32, // -1 to 1, y up
	left_trigger, right_trigger:                                                         f32, // 0 to 1
	button_south, button_east, button_west, button_north:                                Button,
	left_shoulder, right_shoulder, left_stick_button, right_stick_button, start, select: Button,
	dpad:                                                                                Dpad,
	connected:                                                                           bool,
}

// A finger on the touchscreen. `press` goes down when it touches and up when it lifts.
@(purr = "Touch")
Touch :: struct {
	press:                           Button,
	id:                              i32, // The same while the finger stays down; 0 for none
	position, delta, start_position: [2]f32, // Pixels from the bottom left, y up
}

@(purr = "Touchscreen")
Touchscreen :: struct {
	primary_touch: Touch, // The finger that touched while no other was the primary one
	touches:       [10]Touch,
	connected:     bool,
}

// The mouse or the touchscreen, whichever was used last.
@(purr = "Pointer")
Pointer :: struct {
	position, delta: [2]f32,
	press:           Button, // The mouse's left button, or the primary touch
	touch:           bool, // It's a finger
}

@(purr = "Devices")
Devices :: struct {
	keyboard:    Keyboard,
	mouse:       Mouse,
	gamepad:     Gamepad,
	touchscreen: Touchscreen,
	pointer:     Pointer,
}

// Of a bool of an input: whether it went down, or up, since the last tick's input.
@(purr = "{0}.down", simulation, reads)
went_down :: proc(button: bool) -> bool {only_in_a_match()}
@(purr = "{0}.up", simulation, reads)
went_up :: proc(button: bool) -> bool {only_in_a_match()}
