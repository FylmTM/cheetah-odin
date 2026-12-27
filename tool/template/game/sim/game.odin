// The game's rules. They run the same on every player's machine, and are predicted and rolled back by themselves.
package game

import "cheetah:sim"

@(settings) SETTINGS :: sim.Settings{title = "GAME_TITLE", tick_rate = 60, max_players = 4}

@(scene) Main :: struct {}

@(component) Player :: struct {
	at:    [2]f32 `purr:"position"`,
	coins: i32,
}

@(component) Coin :: struct { at: [2]f32 }

@(singleton) Match :: struct { random: sim.Random }

@(event) Taken :: struct { at: [2]f32, by: sim.Player_Id }

@(input) Controls :: struct { move: [2]f32 }

SPEED :: 6
REACH :: 0.7
FIELD :: [2]f32{14, 7}

@(sample)
sample :: proc(controls: ^Controls, devices: sim.Devices) {
	keys := devices.keyboard
	if keys.d.pressed || keys.right_arrow.pressed do controls.move.x += 1
	if keys.a.pressed || keys.left_arrow.pressed do controls.move.x -= 1
	if keys.w.pressed || keys.up_arrow.pressed do controls.move.y -= 1
	if keys.s.pressed || keys.down_arrow.pressed do controls.move.y += 1
	controls.move += {devices.gamepad.left_stick.x, -devices.gamepad.left_stick.y}
}

// What a player sends is never to be trusted
@(sanitize)
sanitize :: proc(controls: ^Controls) {
	if sim.length(controls.move) > 1 do controls.move = sim.normalize(controls.move)
}

@(on)
begin :: proc(_: sim.Early_Spawned, _: sim.With(Main), match: ^Match) {
	for _ in 0 ..< 5 do sim.spawn(Coin{at = anywhere(&match.random)})
}

@(on)
join :: proc(joined: sim.Player_Joined) { sim.spawn(Player{}, sim.Owner{joined.player}) }

anywhere :: proc(random: ^sim.Random) -> [2]f32 { return sim.next_float2(random, -FIELD, FIELD) }

@(system)
move :: proc(time: sim.Time, controls: Controls, player: ^Player) {
	player.at = sim.clamp(player.at + controls.move * SPEED * time.dt, -FIELD, FIELD)
}

@(row) Coin_Row :: struct { entity: sim.Entity, coin: Coin }

@(row) Player_Row :: struct { entity: sim.Entity, owner: sim.Owner, player: Player }

// By the coin and not by the player: one that's taken is there until all systems are done, and two players can be close to it
@(system, after=move)
collect :: proc(coins: []Coin_Row, players: []Player_Row, match: ^Match, world: ^sim.World) {
	for row in coins do for who in players {
		if sim.distance(row.coin.at, who.player.at) > REACH do continue
		if player, ok := sim.edit(world, who.entity, Player); ok do player.coins += 1
		sim.send(Taken{at = row.coin.at, by = who.owner.player})
		sim.destroy(row.entity)
		sim.spawn(Coin{at = anywhere(&match.random)})
		break
	}
}
