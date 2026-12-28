// The devices for Cheetah's input: what raylib says of keys, the mouse, gamepads and touches.
package example

import "cheetah:match"
import rl "vendor:raylib"

// What the match wants to know of the devices each frame. The rules' `sample` gets it as sim.Devices
read_devices :: proc() -> (input: match.Input) {
	for key in match.Key do match.key_set(&input, key, rl.IsKeyDown(KEYS[key]), false)
	// The queue has the keys that went down and up again between two frames too, which IsKeyPressed misses
	for pressed := rl.GetKeyPressed(); pressed != .KEY_NULL; pressed = rl.GetKeyPressed() {
		for key in match.Key {
			if KEYS[key] == pressed do match.key_set(&input, key, rl.IsKeyDown(pressed), true)
		}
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
			for &v in s {
				if abs(v) < 0.15 do v = 0
			}
			return
		}
		input.left, input.right = stick(.LEFT_X, .LEFT_Y), stick(.RIGHT_X, .RIGHT_Y)
		input.triggers = {
			(rl.GetGamepadAxisMovement(0, .LEFT_TRIGGER) + 1) / 2,
			(rl.GetGamepadAxisMovement(0, .RIGHT_TRIGGER) + 1) / 2,
		}
		for button, i in BUTTONS {
			if rl.IsGamepadButtonDown(0, button) do input.gamepad_buttons |= 1 << u32(i)
			if rl.IsGamepadButtonPressed(0, button) do input.gamepad_pressed |= 1 << u32(i)
		}
	}
	return
}

KEYS := [match.Key]rl.KeyboardKey {
	.A               = .A,
	.B               = .B,
	.C               = .C,
	.D               = .D,
	.E               = .E,
	.F               = .F,
	.G               = .G,
	.H               = .H,
	.I               = .I,
	.J               = .J,
	.K               = .K,
	.L               = .L,
	.M               = .M,
	.N               = .N,
	.O               = .O,
	.P               = .P,
	.Q               = .Q,
	.R               = .R,
	.S               = .S,
	.T               = .T,
	.U               = .U,
	.V               = .V,
	.W               = .W,
	.X               = .X,
	.Y               = .Y,
	.Z               = .Z,
	.N0              = .ZERO,
	.N1              = .ONE,
	.N2              = .TWO,
	.N3              = .THREE,
	.N4              = .FOUR,
	.N5              = .FIVE,
	.N6              = .SIX,
	.N7              = .SEVEN,
	.N8              = .EIGHT,
	.N9              = .NINE,
	.Space           = .SPACE,
	.Enter           = .ENTER,
	.Escape          = .ESCAPE,
	.Tab             = .TAB,
	.Backspace       = .BACKSPACE,
	.Insert          = .INSERT,
	.Delete          = .DELETE,
	.Home            = .HOME,
	.End             = .END,
	.Page_Up         = .PAGE_UP,
	.Page_Down       = .PAGE_DOWN,
	.Up              = .UP,
	.Down            = .DOWN,
	.Left            = .LEFT,
	.Right           = .RIGHT,
	.Left_Shift      = .LEFT_SHIFT,
	.Right_Shift     = .RIGHT_SHIFT,
	.Left_Ctrl       = .LEFT_CONTROL,
	.Right_Ctrl      = .RIGHT_CONTROL,
	.Left_Alt        = .LEFT_ALT,
	.Right_Alt       = .RIGHT_ALT,
	.Caps_Lock       = .CAPS_LOCK,
	.F1              = .F1,
	.F2              = .F2,
	.F3              = .F3,
	.F4              = .F4,
	.F5              = .F5,
	.F6              = .F6,
	.F7              = .F7,
	.F8              = .F8,
	.F9              = .F9,
	.F10             = .F10,
	.F11             = .F11,
	.F12             = .F12,
	.Minus           = .MINUS,
	.Equals          = .EQUAL,
	.Left_Bracket    = .LEFT_BRACKET,
	.Right_Bracket   = .RIGHT_BRACKET,
	.Backslash       = .BACKSLASH,
	.Semicolon       = .SEMICOLON,
	.Quote           = .APOSTROPHE,
	.Comma           = .COMMA,
	.Period          = .PERIOD,
	.Slash           = .SLASH,
	.Backquote       = .GRAVE,
	.Numpad0         = .KP_0,
	.Numpad1         = .KP_1,
	.Numpad2         = .KP_2,
	.Numpad3         = .KP_3,
	.Numpad4         = .KP_4,
	.Numpad5         = .KP_5,
	.Numpad6         = .KP_6,
	.Numpad7         = .KP_7,
	.Numpad8         = .KP_8,
	.Numpad9         = .KP_9,
	.Numpad_Enter    = .KP_ENTER,
	.Numpad_Plus     = .KP_ADD,
	.Numpad_Minus    = .KP_SUBTRACT,
	.Numpad_Multiply = .KP_MULTIPLY,
	.Numpad_Divide   = .KP_DIVIDE,
	.Numpad_Period   = .KP_DECIMAL,
}

// In match.Input's order: the face buttons by where they are, the shoulders, the sticks, start and select, the d-pad
BUTTONS := []rl.GamepadButton {
	.RIGHT_FACE_DOWN,
	.RIGHT_FACE_RIGHT,
	.RIGHT_FACE_LEFT,
	.RIGHT_FACE_UP,
	.LEFT_TRIGGER_1,
	.RIGHT_TRIGGER_1,
	.LEFT_THUMB,
	.RIGHT_THUMB,
	.MIDDLE_RIGHT,
	.MIDDLE_LEFT,
	.LEFT_FACE_UP,
	.LEFT_FACE_DOWN,
	.LEFT_FACE_LEFT,
	.LEFT_FACE_RIGHT,
}
