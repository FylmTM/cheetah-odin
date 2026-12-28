// What a release leaves out, and how a command travels
package more

import "cheetah:sim"

Lanes :: enum {
	Game,
	Chat,
	Late,
}

@(singleton)
Told :: struct {
	cheats, says, whispers, cheat_ticks, ticks, rate, odd: i32,
	last:                                                  string,
}

// Only something of `dev` needs it, and it isn't in a release either
count_cheat :: proc(told: ^Told, by: i32) {told.cheats += by}
@(command, dev)
cheat :: proc(_: sim.Sender, by: i32, told: ^Told) {count_cheat(told, by)}
@(command, dev)
cheat_a_lot :: proc(_: sim.Sender, told: ^Told) {told.cheats += 1000}
@(system, dev)
count_cheat_ticks :: proc(told: ^Told) {told.cheat_ticks += 1}
@(system)
count_ticks :: proc(told: ^Told, time: sim.Time) {
	told.ticks += 1
	told.rate = i32(1 / time.delta + 0.5)
}

@(command, channel = Lanes.Chat)
say :: proc(_: sim.Sender, text: string, told: ^Told) {
	told.says += 1
	told.last = text
}

@(command, unordered)
wave :: proc(_: sim.Sender, told: ^Told) {told.says += 10}
@(command, channel = Lanes.Late, secret)
whisper :: proc(_: sim.Sender, text: string, told: ^Told) {told.whispers += 3 if text == "abc" else 1}
// Names that what's made of it uses too
@(command)
odd_names :: proc(_: sim.Sender, _: i32, unused: i32, n: i32, values: Lanes, told: ^Told, i32: i32) {
	told.odd = unused * 100 + n * 10 + i32 + (1000 if values == .Late else 0)
}
