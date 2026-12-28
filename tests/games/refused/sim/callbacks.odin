// Procedures and values passed where they can't be, and names that aren't there.
package refused

import "cheetah:sim"

// Nothing would call these: they change no input
@(singleton)
Not_Input :: struct {
	n: i32,
}

@(sanitize)
clean_other :: proc(of: ^Not_Input) {of.n = 1} 	//! a @(sanitize) procedure takes the input to change
@(command)
with_default :: proc(at: [2]f32 = {1, 2}, _: sim.Sender, of: ^Not_Input) {of.n = i32(at.x)} 	//! a command's default is a number
@(command)
default_sender :: proc(n: i32 = 3, sender: sim.Sender = sim.NO_PLAYER, of: ^Not_Input) {of.n = n} 	//! nothing calls this without a value here
Some_Bits :: enum {
	One,
	Two,
}

@(command)
default_set :: proc(bits: bit_set[Some_Bits] = {.One}, _: sim.Sender, of: ^Not_Input) { 	//! a command's default is a number
	of.n = 1 if .One in bits else 0
}

Unsigned :: struct {
	a: u64 `purr:"max=100"`, //! Cheetah holds a u64 as a signed number
	b: [2]uint `purr:"clamp=0..5"`, //! Cheetah holds a uint as a signed number
	c: i64 `purr:"max=100"`,
	d: i32 `purr:"clamp=0x9..0x5"`, //! nothing is between 0x9 and 0x5
	e: f32 `purr:"clamp=1.5..1_0"`,
	f: f32 `purr:"clamp=5 .. 1"`, //! nothing is between
}

With_Spot :: struct {
	using spot: [2]f32,
	n:          i32,
}

@(singleton)
Spotted :: struct {
	using spot: [2]f32,
	n:          i32,
}

@(initial)
SPOTTED :: Spotted {
	n = 1,
	x = 4, //! x is a part of spot
}

@(system)
names_axis :: proc(of: ^Spotted) {of.n = With_Spot{x = 3}.n} 	//! x is a part of spot
@(command)
takes_unsigned :: proc(what: Unsigned, _: sim.Sender, of: ^Not_Input) {of.n = i32(what.c)}
@(prefab)
Lone :: struct {
	other: Not_Input_Either,
}

@(component)
Not_Input_Either :: struct {
	n: i32,
}

@(singleton)
Has_Grid :: struct {
	n: i32,
	g: sim.Grid2(i32),
}

@(system)
copies_grid :: proc(of: ^Has_Grid) {
	was := of^ //! Has_Grid has a grid, and can't be copied whole //! would share its memory
	of.n = was.n
}

@(component)
Not_In_It :: struct {
	n: i32,
}

@(system)
no_such_choice :: proc(of: ^Not_Input) {
	if sim.prefab(Lone, Not_In_It) == {} do of.n = 3 //! a Lone has no Not_In_It
}
