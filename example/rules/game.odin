// The rules of the example: a floor with a station for each thing that Cheetah can do, and a file for each station.
//
// Rules are ordinary Odin. They run the same on every player's machine, and are predicted and rolled back by
// themselves. This file has what all stations share: the settings, the players and what they press.
package rules

import "cheetah:box2d"
import "cheetah:chunks"
import "cheetah:sim"

// The timeout's zero is Cheetah's own default, as for each setting that isn't named here
@(settings)
SETTINGS :: sim.Settings {
	title       = "Cheetah in Odin",
	tick_rate   = 60,
	max_players = 4,
	prediction  = .Rollback,
	max_rewind  = 0.5,
}

// The match starts in the scene Main
@(scene)
Main :: struct {}

// A tick goes through these in turn, for the systems that say `stage=`
Stage :: enum {
	First,
	Normal,
	Last,
}

Station :: enum i32 {
	Range,
	Crates,
	Lights,
	Cave,
	Carts,
	Paint,
	Board,
	Cards,
	Clock,
	Flock,
	Guard,
}

// Where they are, in metres and y down. The program can read the rules' tables too
@(rodata)
PLACES := [Station][2]f32 {
	.Range  = {-24, -11},
	.Crates = {-8, -11},
	.Lights = {8, -11},
	.Cave   = {24, -11},
	.Carts  = {-24, 0},
	.Paint  = {-8, 0},
	.Board  = {8, 0},
	.Cards  = {24, 0},
	.Clock  = {-24, 11},
	.Flock  = {-8, 11},
	.Guard  = {8, 11},
}

SIZE :: [2]f32{14, 9}

// Helpers can be called from everywhere: by the rules, by the program and by tests
station_at :: proc(at: [2]f32) -> Maybe(Station) {
	for station in Station {
		if is_at(at, station) do return station
	}
	return nil
}

is_at :: proc(at: [2]f32, station: Station) -> bool {
	away := sim.abs(at - PLACES[station])
	return away.x <= SIZE.x / 2 && away.y <= SIZE.y / 2
}

// ------------------------------------------------------------------------------------------------------------ players

@(component)
Player :: struct {
	name:   string,
	number: i32, // From 0, in the order they came
	color:  sim.Color,
	score:  i32,
	facing: [2]f32,
	waved:  i32, // The tick
}

// What a component begins with, where the rules spawn this constant. `Player{}` is all zeros, as in any Odin
@(initial)
PLAYER :: Player {
	name   = "somebody",
	facing = {1, 0},
	waved  = -1000,
}

@(rodata)
COLORS := [?]sim.Color{{0.35, 0.65, 1, 1}, {1, 0.55, 0.3, 1}, {0.5, 0.9, 0.45, 1}, {0.95, 0.5, 0.85, 1}}

@(singleton)
Game :: struct {
	random: sim.Random, // The match gives it a seed, differently for each match
	joined: i32,
	best:   string `purr:"result"`, // Whoever runs the match is told these when it ends
	points: i32 `purr:"result"`,
}

// Before the first tick. The other stations have handlers of their own for this
@(on)
begin :: proc(_: sim.Early_Spawned, _: sim.With(Main), physics: ^box2d.Physics) {
	physics.gravity = {} // Seen from above
	sim.print(sim.format("the match %d begins", sim.match_seed()))
}

@(on)
join :: proc(joined: sim.Player_Joined, game: ^Game) {
	if joined.scene != sim.NONE do return // sim.join_again in the cave says it once more
	player := PLAYER
	player.name = sim.format("player %d", game.joined + 1)
	player.number = game.joined
	player.color = COLORS[game.joined % len(COLORS)]
	game.joined += 1
	body := box2d.BODY
	body.position = {f32(game.joined) * 1.5 - 4, 5.5}
	body.fixed_rotation = true
	viewer := chunks.Viewer {
		player = joined.player,
		radius = {1, 1, 0},
	}
	seen: sim.Visibility
	sim.restrict(&seen, sim.only(joined.player), Purse) // See cards.odin
	sim.spawn(
		player,
		body,
		box2d.CIRCLE,
		viewer,
		Purse{coins = sim.next_int(&game.random, 10, 100)},
		sim.Owner{joined.player},
		seen,
	)
}

@(row)
Owned_Row :: struct {
	entity: sim.Entity,
	owner:  sim.Owner,
}

@(on)
leave :: proc(left: sim.Player_Left, all: []Owned_Row) {
	for row in all {
		if row.owner.player == left.player do sim.destroy(row.entity)
	}
}

// -------------------------------------------------------------------------------------------------------------- input

// What a player does all the time. Each machine sends its own, and guesses that of the others until it's there
@(input)
Controls :: struct {
	move:  [2]f32 `purr:"clamp=-1..1"`,
	fire:  bool,
	use:   bool `purr:"once"`, // Never guessed
	again: bool `purr:"once"`,
}

// Another input, which the program fills in with match.set_input: only it knows where in the world the mouse is
@(input)
Look :: struct {
	at: [2]f32 `purr:"absolute"`,
}

@(sample)
sample :: proc(controls: ^Controls, devices: sim.Devices) {
	keys, pad, pointer := devices.keyboard, devices.gamepad, devices.pointer
	if keys.d.pressed || keys.right_arrow.pressed || pad.dpad.right.pressed do controls.move.x += 1
	if keys.a.pressed || keys.left_arrow.pressed || pad.dpad.left.pressed do controls.move.x -= 1
	if keys.s.pressed || keys.down_arrow.pressed || pad.dpad.down.pressed do controls.move.y += 1
	if keys.w.pressed || keys.up_arrow.pressed || pad.dpad.up.pressed do controls.move.y -= 1
	controls.move += {pad.left_stick.x, -pad.left_stick.y}
	if devices.touchscreen.primary_touch.press.pressed do controls.move = sim.normalize(pointer.delta * {1, -1})
	controls.fire = devices.mouse.left.pressed || keys.left_ctrl.pressed || pad.right_trigger > 0.5
	controls.use = keys.e.down || pad.button_south.down // `pressed` is true while it's held, `down` when it went down
	controls.again = keys.r.down || pad.button_east.down
}

// What a player sends isn't to be trusted: their program can be another one
@(sanitize)
sanitize :: proc(controls: ^Controls) {
	if sim.length(controls.move) > 1 do controls.move = sim.normalize(controls.move)
}

// How another player's input is guessed for a tick that it isn't there for yet
@(extrapolate)
guess :: proc(controls: ^Controls) {controls.move *= 0.95}

SPEED :: 6

// A system runs in each tick, for each entity that has what its parameters name. What `^` stands before it can change
@(system, before = box2d.Physics_Stages.Step)
walk :: proc(player: ^Player, body: ^box2d.Body, controls: Controls, look: Look) {
	body.velocity = controls.move * SPEED
	if way := look.at - body.position; sim.length_sq(way) > 0.01 do player.facing = sim.normalize(way)
}

// Somebody pressed E or R at a station. The files of the stations hear it with @(on)
@(event)
Used :: struct {
	by:      sim.Entity,
	player:  sim.Player_Id,
	station: Station,
	again:   bool,
}

@(system)
use :: proc(self: sim.Self, owner: sim.Owner, body: box2d.Body, controls: Controls, _: sim.With(Player)) {
	if !controls.use && !controls.again do return
	if station, at_one := station_at(body.position).?; at_one {
		sim.send(Used{self, owner.player, station, controls.again})
	}
}

add_score :: proc(world: ^sim.World, who: sim.Entity, points: i32) {
	if player, ok := sim.edit(world, who, Player); ok do player.score += points
}

// ----------------------------------------------------------------------------------------------------------- commands

// What happens once and has to arrive. The program calls `commands.rename(&m, player, "Ada")`. `sim.Owned` lets players
// do it with their own entity alone
@(command)
rename :: proc(name: string, player: ^Player, _: sim.Owned) {
	if clean := sim.trim(name); clean != "" do player.name = sim.substring(clean, 0, 16)
}

// These arrive in any order, as nothing depends on it
@(command, unordered)
wave :: proc(player: ^Player, owner: sim.Owner, sender: sim.Sender, time: sim.Time) {
	if sender == owner.player do player.waved = time.tick
}

@(row)
Player_Row :: struct {
	entity: sim.Entity,
	player: Player,
	body:   box2d.Body,
	owner:  sim.Owner,
}

// `dev` ones are for the console and for tools, and a release hasn't got them
@(command, dev)
give :: proc(points: i32 = 10, _: sim.Sender, players: []Player_Row, world: ^sim.World) {
	for row in players do add_score(world, row.entity, points)
}

// Only who started the match can end it
@(command)
end :: proc(sender: sim.Sender, players: []Player_Row, game: ^Game) {
	if sender != sim.player(0) do return
	for row in players {
		if row.player.score >= game.points do game.best, game.points = row.player.name, row.player.score
	}
	sim.finish_match()
}
