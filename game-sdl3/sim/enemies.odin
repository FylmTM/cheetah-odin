// The crowd: which enemies come, how they walk, and all that happens where they are
package game

import "cheetah:sim"

spawn_enemy :: proc(kind: Kind, at: [2]f32, toughness: f32) {
	enemy := Enemy{kind = kind}
	switch kind {
	case .Bat: enemy.health, enemy.radius, enemy.speed, enemy.damage = 4, 0.3, 3.1, 4
	case .Slime: enemy.health, enemy.radius, enemy.speed, enemy.damage = 9, 0.36, 1.5, 6
	case .Skeleton: enemy.health, enemy.radius, enemy.speed, enemy.damage = 16, 0.36, 2, 8
	case .Ghoul: enemy.health, enemy.radius, enemy.speed, enemy.damage = 30, 0.4, 2.5, 11
	case .Ogre: enemy.health, enemy.radius, enemy.speed, enemy.damage = 240, 0.85, 1.3, 25
	}
	enemy.health = max(1, i32(f32(enemy.health) * toughness))
	enemy.health_most = enemy.health
	sim.spawn(enemy, Pos{keep_in(at, enemy.radius)})
}

// Which kinds come, by how long the round has gone on
pick :: proc(match: ^Match) -> Kind {
	stage := match.time / 30
	roll := sim.next_float(&match.random)
	if stage > 2 && roll < 0.012 + stage * 0.002 do return .Ogre
	if stage > 3 && roll < 0.22 do return .Ghoul
	if stage > 1 && roll < 0.5 do return .Skeleton
	return .Slime if roll < 0.75 else .Bat
}

@(system, after=help_up)
spawn_waves :: proc(match: ^Match, tuning: Tuning, time: sim.Time, players: []Player_Row, enemies: []Enemy_Id) {
	if match.over do return
	match.time += time.dt
	match.spawn_debt += (tuning.spawn_per_second + match.time * tuning.spawn_growth) * time.dt
	count := i32(match.spawn_debt)
	match.spawn_debt -= f32(count)
	// Counted here, as match.enemies doesn't have those that the last tick spawned
	there: i32
	for _ in enemies do there += 1
	if tuning.crowd > 0 do count = min(tuning.crowd - there, 40)
	else do count = min(count, tuning.enemies_most - there)
	if count <= 0 do return

	around: [dynamic][2]f32
	for row in players do if !row.player.down do append(&around, row.pos.at)
	if len(around) == 0 do return
	for _ in 0 ..< count {
		// Out of sight of the player it comes for, or as far as the arena goes
		middle := around[sim.next_int(&match.random, i32(len(around)))]
		at := middle
		for _ in 0 ..< 6 {
			way := sim.next_float(&match.random) * TURN
			at = keep_in(middle + toward(way) * (14 + sim.next_float(&match.random) * 4), 1)
			if sim.distance(at, middle) > 9 do break
		}
		spawn_enemy(pick(match), at, tuning.enemy_health * (1 + match.time / 150))
	}
}

// Never one of the margin, wherever `at` is: an editor can put anything anywhere, and the crowd's step reads all the cells
// around this one
cell_of :: proc(at: [2]f32) -> i32 {
	x := sim.clamp(i32(at.x / CELL), 0, CELLS - 3) + 1
	y := sim.clamp(i32(at.y / CELL), 0, CELLS - 3) + 1
	return y * CELLS + x
}

// An Enemy as the crowd's step works on it
Foe :: struct {
	id:                        sim.Entity,
	kind:                      Kind,
	health, damage:            i32,
	radius, speed:             f32,
	push:                      [2]f32,
	flash, blade_wait:         f32,
	left:                      bool,
	at, to:                    [2]f32, // Where it was, and where it goes
	next:                      i32, // The next one in its cell of the grid, or -1
}

// What is asked of each neighbour, for every enemy: small, so that a large crowd is gone through faster than in whole Foes
Near :: struct { at: [2]f32, radius: f32, next: i32 }

// The crowd in one step: enemies walk, push each other apart, hurt players, and are hurt by bolts and blades. One system,
// as all of it asks the same grid
@(system, after=spawn_waves)
swarm :: proc(match: ^Match, world: ^sim.World, tuning: Tuning, time: sim.Time, enemies: []Enemy_Row, players: []Player_Row, bolts: []Bolt_Row, blades: []Blade_Row, pillars: []Pillar_Row, gems: []Gem_Id) {
	foes: [dynamic]Foe
	near: [dynamic]Near
	first: [dynamic]i32 // Of each cell of the grid
	resize(&first, CELLS * CELLS)
	for &f in first do f = -1
	for row in enemies {
		cell := cell_of(row.pos.at)
		e := row.enemy
		append(&foes, Foe{
			id = row.entity, kind = e.kind, health = e.health, damage = e.damage, radius = sim.max(0.1, e.radius), speed = e.speed,
			push = e.push, flash = e.flash, blade_wait = e.blade_wait, left = e.left, at = row.pos.at, next = first[cell],
		})
		append(&near, Near{row.pos.at, sim.max(0.1, e.radius), first[cell]})
		first[cell] = i32(len(foes) - 1)
	}
	blocks := places_of(pillars)
	heroes: [dynamic][2]f32
	for row in players do if !row.player.down do append(&heroes, row.pos.at)

	for i in 0 ..< i32(len(foes)) do walk(&foes, near, i, first, blocks, heroes, tuning, time)

	for row in bolts do fly(row, &foes, first, blocks, match, world, time)

	// Blades, but not those of a player who is down
	for row in blades {
		owner, there := sim.try_get(world^, row.blade.owner, Player)
		if match.over || !there || owner.down do continue
		place := row.pos.at
		cell := cell_of(keep_in(place, 0.1))
		for y in i32(-1) ..= 1 do for x in i32(-1) ..= 1 {
			for i := first[cell + y * CELLS + x]; i >= 0; i = foes[i].next {
				if foes[i].health <= 0 || foes[i].blade_wait > 0 do continue
				d := foes[i].to - place
				reach := foes[i].radius + 0.45
				square := sim.dot(d, d)
				if square >= reach * reach do continue
				strike(&foes, i, owner.damage, d * (4 / sim.max(0.1, sim.sqrt(square))), row.blade.owner, world)
				foes[i].blade_wait = 0.4
			}
		}
	}

	if !tuning.immortal && !match.over do for row in players do touch(row, foes, first, world)

	// What is left of them
	alive, dropped: i32
	for _ in gems do dropped += 1
	for foe in foes {
		if foe.health > 0 {
			alive += 1
			if enemy, ok := sim.edit(world, foe.id, Enemy); ok {
				enemy.health = foe.health
				enemy.push = foe.push
				enemy.flash = foe.flash
				enemy.blade_wait = foe.blade_wait
				enemy.left = foe.left
			}
			sim.set(world, foe.id, Pos{foe.to})
			continue
		}
		sim.destroy(foe.id)
		match.kills += 1
		sim.send(Fx{.Kill, foe.to, i32(foe.kind)})
		worth: i32 = 1
		#partial switch foe.kind {
		case .Ogre: worth = 25
		case .Ghoul: worth = 4
		case .Skeleton: worth = 2
		}
		if dropped >= GEMS_MOST { match.gem_bank += worth; continue }
		dropped += 1
		gem := Gem{value = worth, size = .Heart}
		if sim.next_float(&match.random) >= 0.012 {
			gem.value += match.gem_bank
			match.gem_bank = 0
			gem.size = .Big if gem.value >= 20 else .Mid if gem.value >= 3 else .Small
		}
		sim.spawn(gem, Pos{foe.to})
	}
	match.enemies = alive
}

// To the nearest player, apart from each other. `to` is made from where all were, so the order doesn't matter
walk :: proc(foes: ^[dynamic]Foe, near: [dynamic]Near, i: i32, first: [dynamic]i32, blocks, heroes: [dynamic][2]f32, tuning: Tuning, time: sim.Time) {
	foe := foes[i]
	best: f32 = 1000000
	way: [2]f32
	for hero in heroes {
		d := hero - foe.at
		square := sim.dot(d, d)
		if square < best do best, way = square, d
	}
	walk: [2]f32
	if best < 1000000 && best > 0.01 do walk = way / sim.sqrt(best) * (foe.speed * tuning.enemy_speed)
	if walk.x < -0.05 do foe.left = true
	if walk.x > 0.05 do foe.left = false
	apart: [2]f32
	cell := cell_of(foe.at)
	for y in i32(-1) ..= 1 do for x in i32(-1) ..= 1 {
		for other := first[cell + y * CELLS + x]; other >= 0; other = near[other].next {
			if other == i do continue
			away := foe.at - near[other].at
			least := foe.radius + near[other].radius
			square := sim.dot(away, away)
			if square >= least * least do continue
			// The heavier one gives way less
			share := near[other].radius / least
			if square < 0.0001 do apart += {0.02 if i < other else -0.02, 0.01}
			else do apart += away * ((least / sim.sqrt(square) - 1) * share * 0.5)
		}
	}
	length := sim.length(apart)
	if length > 0.12 do apart *= 0.12 / length
	foe.to = keep_in(pushed_out(foe.at + (walk + foe.push) * time.dt + apart, foe.radius, blocks), foe.radius)
	foe.push *= 0.86
	foe.flash = sim.max(0, foe.flash - time.dt)
	foe.blade_wait = sim.max(0, foe.blade_wait - time.dt)
	foes[i] = foe
}

fly :: proc(row: Bolt_Row, foes: ^[dynamic]Foe, first: [dynamic]i32, blocks: [dynamic][2]f32, match: ^Match, world: ^sim.World, time: sim.Time) {
	bolt := row.bolt
	place := row.pos.at + bolt.velocity * time.dt
	bolt.life -= time.dt
	gone := bolt.life <= 0 || place.x < 0 || place.y < 0 || place.x > SIZE || place.y > SIZE
	if !gone do for block in blocks do if sim.distance(block, place) < 0.5 do gone = true
	if !gone && !match.over {
		cell := cell_of(place)
		search: for y in i32(-1) ..= 1 do for x in i32(-1) ..= 1 {
			for i := first[cell + y * CELLS + x]; i >= 0; i = foes[i].next {
				if foes[i].health <= 0 || foes[i].id == bolt.last do continue
				d := foes[i].to - {0, 0.3} - place
				reach := foes[i].radius + 0.2
				if sim.dot(d, d) >= reach * reach do continue
				strike(foes, i, bolt.damage, bolt.velocity * 0.45, bolt.owner, world)
				bolt.last = foes[i].id
				gone = bolt.pierce <= 0
				bolt.pierce -= 1
				if gone do break search
			}
		}
	}
	if gone { sim.destroy(row.entity); return }
	sim.set(world, row.entity, bolt)
	sim.set(world, row.entity, Pos{place})
}

// A player whom enemies touch is hurt by the worst of them
touch :: proc(row: Player_Row, foes: [dynamic]Foe, first: [dynamic]i32, world: ^sim.World) {
	if row.player.down || row.player.hurt > 0 do return
	place := row.pos.at
	worst: i32
	cell := cell_of(place)
	for y in i32(-1) ..= 1 do for x in i32(-1) ..= 1 {
		for i := first[cell + y * CELLS + x]; i >= 0; i = foes[i].next {
			if foes[i].health <= 0 do continue
			if sim.distance(foes[i].to, place) < foes[i].radius + 0.32 do worst = max(worst, foes[i].damage)
		}
	}
	if worst == 0 do return
	player := sim.get(world^, row.entity, Player) // Who may have struck something since the row was read
	player.health -= worst
	player.hurt = 0.5
	sim.send(Fx{.Hurt, place, worst})
	if player.health <= 0 {
		player.health = 0
		player.down = true
		player.revive = 0
		sim.send(Fx{kind = .Down, at = place})
	}
	sim.set(world, row.entity, player)
}

strike :: proc(foes: ^[dynamic]Foe, i, damage: i32, push: [2]f32, owner: sim.Entity, world: ^sim.World) {
	foe := &foes[i]
	foe.health -= damage
	foe.flash = 0.12
	foe.push += push * (0.36 / foe.radius) * (0.15 if foe.kind == .Ogre else 1)
	sim.send(Fx{.Hit, foe.to, damage})
	if foe.health > 0 do return
	if player, ok := sim.edit(world, owner, Player); ok do player.kills += 1
}
