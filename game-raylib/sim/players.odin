// The heroes: what they are told, how they move, shoot and hold blades, what they choose, and how friends help them up
package game

import "cheetah:sim"

@(input) Controls :: struct { move: [2]f32 }

@(sample)
sample :: proc(controls: ^Controls, devices: sim.Devices) {
	keys := devices.keyboard
	if keys.d.pressed || keys.right_arrow.pressed do controls.move.x += 1
	if keys.a.pressed || keys.left_arrow.pressed do controls.move.x -= 1
	if keys.s.pressed || keys.down_arrow.pressed do controls.move.y += 1
	if keys.w.pressed || keys.up_arrow.pressed do controls.move.y -= 1
	controls.move += {devices.gamepad.left_stick.x, -devices.gamepad.left_stick.y}
}

// What a player sends is never to be trusted
@(sanitize)
sanitize :: proc(controls: ^Controls) {
	length := sim.length(controls.move)
	if !(length <= 1000) do controls.move = {}
	else if length > 1 do controls.move /= length
}

// 0, 1 or 2 of what's on offer
@(command)
choose :: proc(pick: i32, player: ^Player, owner: sim.Owner, match: ^Match, sender: sim.Sender) {
	if sender != owner.player || player.pending <= 0 || pick < 0 || pick > 2 do return
	take(player, player.choice0 if pick == 0 else player.choice1 if pick == 1 else player.choice2, match)
}

@(command)
auto_play :: proc(on: bool, player: ^Player, owner: sim.Owner, sender: sim.Sender) { if sender == owner.player do player.auto = on }

// ---------------------------------------------------------------------------------------------------------- upgrades

// By number, as the icons of the art are
Upgrade :: enum { Damage, Rate, Multishot, Speed, Blade, Magnet, Health, Pierce }
RELOAD_LEAST :: 0.12
BOLTS_MOST :: 9
BLADES_MOST :: 8

take :: proc(player: ^Player, upgrade: i32, match: ^Match) {
	switch Upgrade(upgrade) {
	case .Damage: player.damage += 3
	case .Rate: player.reload = sim.max(RELOAD_LEAST, player.reload * 0.82)
	case .Multishot: player.bolts = min(player.bolts + 1, BOLTS_MOST)
	case .Speed: player.speed += 0.1
	case .Blade: player.blades = min(player.blades + 1, BLADES_MOST)
	case .Magnet: player.magnet += 1.2
	case .Health:
		player.health_most += 25
		player.health = min(player.health + 50, player.health_most)
	case .Pierce: player.pierce += 1
	}
	player.pending -= 1
	if player.pending > 0 do offer(player, match)
}

// Three different ones, none that would change nothing
offer :: proc(player: ^Player, match: ^Match) {
	player.choice0 = -1
	player.choice1 = -1
	player.choice0 = another(player^, match)
	player.choice1 = another(player^, match)
	player.choice2 = another(player^, match)
}

another :: proc(player: Player, match: ^Match) -> i32 {
	COUNT :: i32(len(Upgrade))
	useless :: proc(player: Player, upgrade: i32) -> bool {
		#partial switch Upgrade(upgrade) {
		case .Rate: return player.reload <= RELOAD_LEAST
		case .Multishot: return player.bolts >= BOLTS_MOST
		case .Blade: return player.blades >= BLADES_MOST
		}
		return false
	}
	pick := sim.next_int(&match.random, COUNT)
	for pick == player.choice0 || pick == player.choice1 || useless(player, pick) do pick = (pick + 1) % COUNT
	return pick
}

// ---------------------------------------------------------------------------------------------------- a tick of theirs

@(system)
move_players :: proc(player: ^Player, pos: ^Pos, controls: Controls, time: sim.Time, tuning: Tuning, match: ^Match, enemies: []Enemy_Row, gems: []Gem_Row, pillars: []Pillar_Row) {
	move := auto_move(pos.at, enemies, gems) if player.auto else controls.move
	if player.down || match.over do move = {}
	player.move = move
	if move.x < -0.01 do player.left = true
	if move.x > 0.01 do player.left = false
	pos.at = keep_in(pushed_out(pos.at + move * (tuning.player_speed * player.speed * time.dt), 0.35, places_of(pillars)), 0.4)

	player.hurt = sim.max(0, player.hurt - time.dt)
	if player.down do return
	player.regen += time.dt
	if player.regen >= 2 {
		player.regen = 0
		if player.health < player.health_most do player.health += 1
	}
	for player.xp >= player.xp_next {
		player.xp -= player.xp_next
		player.level += 1
		player.xp_next = 3 + player.level * 3
		player.pending += 1
		if player.pending == 1 do offer(player, match)
		sim.send(Fx{.Level_Up, pos.at, player.level})
	}
	if player.auto && player.pending > 0 do take(player, player.choice0, match)
}

// Away from what is close, towards the nearest gem, and around the middle rather than along the walls
auto_move :: proc(at: [2]f32, enemies: []Enemy_Row, gems: []Gem_Row) -> [2]f32 {
	want: [2]f32
	for row in enemies {
		away := at - row.pos.at
		square := sim.dot(away, away)
		if square < 16 && square > 0.0001 do want += away * (2.5 / (square * sim.sqrt(square)) + 0.02)
	}
	best: f32 = 81
	gem: [2]f32
	for row in gems {
		to := row.pos.at - at
		square := sim.dot(to, to)
		if square < best do best, gem = square, to
	}
	if best < 81 && best > 0.01 do want += gem * (0.55 / sim.sqrt(best))
	want += ([2]f32{SIZE / 2, SIZE / 2} - at) * 0.025
	length := sim.length(want)
	return want / length if length > 1 else want
}

@(system, after=move_players)
shoot :: proc(self: sim.Self, player: ^Player, pos: Pos, tuning: Tuning, time: sim.Time, match: Match, enemies: []Enemy_Row) {
	player.wait = sim.max(0, player.wait - time.dt)
	if player.down || match.over || player.wait > 0 do return
	best: f32 = 100
	way: [2]f32
	for row in enemies {
		to := row.pos.at - pos.at
		square := sim.dot(to, to)
		if square < best do best, way = square, to
	}
	if best >= 100 || best < 0.0001 do return
	way /= sim.sqrt(best)
	player.wait = player.reload
	for i in 0 ..< player.bolts {
		turn := (f32(i) - f32(player.bolts - 1) * 0.5) * 0.17
		c, s := sim.cos(turn), sim.sin(turn)
		to := [2]f32{way.x * c - way.y * s, way.x * s + way.y * c}
		bolt := BOLT
		bolt.velocity, bolt.damage, bolt.pierce, bolt.owner = to * tuning.bolt_speed, player.damage, player.pierce, self
		sim.spawn(bolt, Pos{pos.at + to * 0.4 - {0, 0.3}})
	}
	sim.send(Fx{kind = .Shoot, at = pos.at})
}

@(system, after=shoot)
hold_blades :: proc(self: sim.Self, player: Player, pos: Pos, blades: []Held_Row) {
	held: i32
	for row in blades do if row.blade.owner == self do held += 1
	if held < player.blades do sim.spawn(Blade{owner = self, index = held}, Pos{pos.at})
}

@(system, after=hold_blades)
turn_blades :: proc(self: sim.Self, blade: Blade, pos: ^Pos, time: sim.Time, world: sim.World) {
	player, there := sim.try_get(world, blade.owner, Player)
	if !there { sim.destroy(self); return }
	around := time.t * 3.2 + f32(blade.index) * TURN / f32(max(1, player.blades))
	pos.at = sim.get(world, blade.owner, Pos).at + toward(around) * 1.7
}

// A friend beside a player who is down helps them up. With everyone down, the round is over
@(system, after=turn_blades)
help_up :: proc(match: ^Match, world: ^sim.World, time: sim.Time, players: []Player_Row) {
	there, up: i32
	for row in players {
		there += 1
		if !row.player.down { up += 1; continue }
		helped := false
		for friend in players do if !friend.player.down && sim.distance(friend.pos.at, row.pos.at) < 1.6 do helped = true
		player := row.player
		player.revive = sim.max(0, player.revive + (time.dt / 2 if helped else -time.dt / 4))
		if player.revive >= 1 {
			player.revive = 0
			player.down = false
			player.health = player.health_most / 2
			player.hurt = 2
			sim.send(Fx{kind = .Heal, at = row.pos.at})
		}
		sim.set(world, row.entity, player)
	}
	if match.over do match.over_for += time.dt
	else if there > 0 && up == 0 {
		match.over = true
		sim.send(Fx{kind = .Game_Over, at = {SIZE / 2, SIZE / 2}})
	}
}
