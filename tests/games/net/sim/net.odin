// What only shows between several machines: guesses that turn out wrong, secrets, who comes and goes. tests/net.sh
// plays it.
package net

import "cheetah:sim"

@(settings)
SETTINGS :: sim.Settings {
	title       = "Net",
	tick_rate   = 60,
	max_players = 4,
	max_rewind  = 0.5,
}

@(scene)
Main :: struct {}

@(component)
Player :: struct {
	number:        sim.Player_Id,
	at:            i32,
	guessed:       i32, // Ticks whose input was made up by `guess`
	held:          i32,
	pressed:       i32,
	starts, stops: i32, // Of walking
	aim:           i32,
	names:         i32,
	screens:       i32, // Ticks with what they saw as they gave their input
	told:          i32, // By `everyone_hears`
}

// Only its own player's machine is sent it, and the server's has them all
@(component)
Hand :: struct {
	card: i32,
}

// On every player, and only the owner is sent this part
@(component)
Purse :: struct {
	coins: i32,
}

@(singleton)
Match :: struct {
	rounds, left: i32,
	random:       sim.Random,
}

@(input)
Controls :: struct {
	walk:                    bool,
	press:                   bool `purr:"once"`,
	aim:                     i32 `purr:"absolute"`,
	guess:                   i32,
	devices, odin_all, self: i32, // Names that the frontend has uses for
}

@(sample)
sample :: proc(controls: ^Controls, devices: sim.Devices) {
	controls.walk = devices.keyboard.d.pressed
	controls.press = devices.keyboard.space.pressed
	controls.aim = 7 if every_device(devices) >= 0 else 8
	controls.devices, controls.odin_all, controls.self = 1, 2, 3
}

// Another player's input that isn't here yet
@(extrapolate)
guess :: proc(controls: ^Controls) {controls.guess += 1}

// The same step of a player's walk, told again with another value when the ticks before it are found to have been
// otherwise
@(event, shown)
Stepped :: struct {
	self: sim.Entity,
	line: i32,
	at:   i32,
}

@(event)
Stepped_Plain :: struct {
	self: sim.Entity,
	line: i32,
	at:   i32,
}

@(event)
Round :: struct {
	number: i32,
}

@(on)
begin :: proc(_: sim.Early_Spawned, _: sim.With(Main), match: ^Match) {}

@(on)
join :: proc(joined: sim.Player_Joined, match: ^Match) {
	mine := sim.only(joined.player)
	seen: sim.Visibility
	sim.restrict(&seen, mine, Purse)
	sim.spawn(Player{number = joined.player}, Purse{100}, sim.Owner{joined.player}, seen) // SECRET
	sim.spawn(
		Hand{card = sim.next_int(&match.random, 1, 1000)},
		sim.Owner{joined.player},
		sim.Visibility{sim.create_group(mine)}, // SECRET
	)
}

@(row)
Owned_Row :: struct {
	entity: sim.Entity,
	owner:  sim.Owner,
}

@(on)
leave :: proc(left: sim.Player_Left, owned: []Owned_Row, match: ^Match) {
	match.left += 1
	for row in owned {
		if row.owner.player == left.player do sim.destroy(row.entity)
	}
}

@(system)
walk :: proc(entity: sim.Self, controls: Controls, player: ^Player, time: sim.Time, screen: sim.View_Time) {
	if screen.valid && screen.tick > 0 && abs(i32(time.tick) - screen.tick) < 60 do player.screens += 1
	if controls.guess > 0 do player.guessed += 1
	player.names = max(player.names, controls.devices + controls.odin_all * 10 + controls.self * 100)
	if controls.press do player.pressed += 1
	if sim.went_down(controls.walk) do player.starts += 1
	if sim.went_up(controls.walk) do player.stops += 1
	player.aim = controls.aim
	if controls.walk {
		player.held += 1
		player.at += 3
	}
	if time.tick % 20 != 0 do return
	sim.send(Stepped{entity, i32(time.tick), player.at})
	sim.send(Stepped_Plain{entity, i32(time.tick), player.at})
}

@(system)
count_rounds :: proc(match: ^Match, time: sim.Time) {
	if time.tick % 100 != 0 do return
	match.rounds += 1
	sim.send(Round{match.rounds})
}

@(on, each)
everyone_hears :: proc(round: Round, player: ^Player) {player.told += round.number}
