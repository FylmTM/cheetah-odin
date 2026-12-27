package app

import "cheetah:match"

// What a graphics library does for the program. `engine:raylib` and `engine:sdl3` have one each, and the program has the one
// that the game's cheetah.json asks for with "graphics". All sizes are the window's pixels.
//
// The view is a library of its own while a game is developed, and has its own copy of every Odin package, with the package's
// variables. So what both use has to be in a DLL that they share, as raylib's window is, or go through `native`, as SDL's device does.
// The command knows a graphics library by its line in tool/cli/engines.odin.
Window :: struct {
	open:       proc(o: Opening) -> bool,
	close:      proc(),
	devices:    proc() -> (input: match.Input, stays: bool), // Once there is room for a frame: all since the last. `stays`: nobody closes it
	size:       proc() -> [2]f32,
	native:     proc() -> rawptr, // For App.native
	fullscreen: proc(on: bool),

	begin:      proc(picture: bool), // `picture`: `save` is going to be called
	finish:     proc(), // Nothing more is drawn
	save:       proc(path: string) -> bool, // As a png
	show:       proc(),

	// For the console and what `cheetah dev` has to say, over what the view has drawn
	rectangle:  proc(at, size: [2]f32, color: Color),
	text:       proc(text: string, at: [2]f32, color: Color), // Ten pixels high
	text_width: proc(text: string) -> f32,
}

Opening :: struct {
	title:  string,
	size:   [2]int,
	fast:   bool, // Don't wait for the screen
	hidden: bool,
	mute:   bool,
}

Color :: [4]u8
