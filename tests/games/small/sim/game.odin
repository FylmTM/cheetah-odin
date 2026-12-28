// A small game that has a bit of everything. The tests of the command build it.
package small

import "cheetah:sim"

@(settings)
SETTINGS :: sim.Settings {
	title       = "Small",
	tick_rate   = 60,
	max_players = 4,
}

SIZE :: 20.0
START :: [2]f32{SIZE / 2, SIZE / 2}

@(component)
Pos :: struct {
	at: [2]f32 `purr:"position"`,
}

Kind :: enum {
	Bat,
	Slime,
	Ogre,
}

@(component)
Player :: struct {
	health, best: i32,
	kinds:        [3]i32,
	bag:          [dynamic]i32,
	target:       Maybe(sim.Entity),
	speed:        f32,
	kind:         Kind,
}

@(initial)
PLAYER :: Player {
	health = 100,
	best   = 3,
	speed  = 1.5,
}

@(singleton)
Match :: struct {
	random: sim.Random,
	count:  i32,
	total:  i64,
	tags:   map[i32]i32,
}

@(event)
Hurt :: struct {
	who:    sim.Entity,
	amount: i32,
}

@(input)
Controls :: struct {
	move: [2]f32 `purr:"clamp=-1..1"`,
	jump: bool,
}

@(sample)
sample :: proc(controls: ^Controls, devices: sim.Devices) {
	if devices.keyboard.d.pressed do controls.move.x += 1
	controls.jump = devices.keyboard.space.pressed
}

@(sanitize)
clean :: proc(controls: ^Controls) {
	length := sim.length(controls.move)
	if length > 1 do controls.move /= length
}

@(row)
Player_Row :: struct {
	entity: sim.Entity,
	player: Player,
	pos:    Pos,
}

@(on)
setup :: proc(_: sim.Early_Spawned, _: sim.With(Main), match: ^Match) {
	match.random = sim.random_seeded(42)
	for i in 0 ..< 3 {
		e := sim.spawn(PLAYER, Pos{START + {f32(i), 0}})
		if i == 1 do sim.add(e, sim.Owner{sim.player(0)})
	}
}

@(scene)
Main :: struct {}

nearest :: proc(rows: []Player_Row, to: [2]f32) -> (best: sim.Entity, found: bool) {
	least: f32 = 1e9
	for row in rows {
		d := sim.distance(row.pos.at, to)
		if d < least && d > 0 {
			least = d
			best = row.entity
			found = true
		}
	}
	return
}

name_of :: proc(kind: Kind) -> string {
	switch kind {
	case .Bat:
		return "bat"
	case .Slime:
		return "slime"
	case .Ogre:
	}
	return "ogre"
}

@(system)
move :: proc(
	self: sim.Self,
	player: ^Player,
	pos: ^Pos,
	input: Controls,
	time: sim.Time,
	match: ^Match,
	others: []Player_Row,
) {
	pos.at += input.move * player.speed * time.dt
	player.health -= 1
	player.kinds[time.tick % 3] += 1
	append(&player.bag, player.health)
	if len(player.bag) > 4 do ordered_remove(&player.bag, 0)
	match.count += 1
	match.total += i64(player.health) * 1000000000
	match.tags[time.tick] += 1
	if other, ok := nearest(others, pos.at); ok do player.target = other
	player.kind = Kind((i32(player.kind) + 1) % 3)
	if time.tick < 3 {
		sim.print(
			sim.format(
				"%d: %s hp %d bag %d at %.2f total %d %v",
				time.tick,
				name_of(player.kind),
				player.health,
				len(player.bag),
				pos.at.x,
				match.total,
				player.target != nil,
			),
		)
		sim.send(Hurt{self, player.health})
	}
}

@(on)
hurt :: proc(hurt: Hurt, match: ^Match) {match.count += hurt.amount}

@(command)
give :: proc(amount: i32, player: ^Player, _: sim.Owned, sender: sim.Sender) {
	if sender == sim.player(0) do player.health += amount
}
