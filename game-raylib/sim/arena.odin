// Arena Survivors: the whole match, as every machine in it runs it. Nothing here draws or plays a sound: ../view does, from
// the components below and the Fx events.
//
// Units are tiles (16 pixels in the art), x to the right and y DOWN, as 2D screens have it. The arena is 0..SIZE both ways.
package game

import "cheetah:sim"

@(settings) SETTINGS :: sim.Settings{title = "Arena Survivors", tick_rate = 60, max_players = 4}

@(scene) Main :: struct {}

SIZE :: 44
CELL :: 2 // A cell of the crowd's grid. No two circles that touch are further apart
CELLS :: 24 // ...and how many a side: SIZE / CELL and one of margin at each end
GEMS_MOST :: 400
HEROES :: 4
TURN :: 6.2831853

// Numbers to tune the game by. The editor changes them while the match runs
@(singleton)
Tuning :: struct {
	spawn_per_second: f32, // At the start...
	spawn_growth:     f32, // ...and how much more each second
	enemies_most:     i32,
	crowd:            i32, // More than 0: keep that many enemies in the arena, for measuring
	enemy_speed:      f32,
	enemy_health:     f32,
	player_speed:     f32,
	bolt_speed:       f32,
	gem_pull:         f32,
	immortal:         bool,
}
@(initial)
TUNING :: Tuning{
	spawn_per_second = 1.5,
	spawn_growth     = 0.035,
	enemies_most     = 700,
	enemy_speed      = 1,
	enemy_health     = 1,
	player_speed     = 4.6,
	bolt_speed       = 11,
	gem_pull         = 13,
}

@(singleton)
Match :: struct {
	random:     sim.Random,
	time:       f32,
	spawn_debt: f32,
	enemies:    i32,
	kills:      i32,
	heroes:     i32, // Which are taken, a bit each. Kept here as a hero spawned this tick isn't in any query yet
	bots:       i32, // ...and which of them a bot plays, who makes room for a player
	gem_bank:   i32, // What gems past GEMS_MOST were worth: the next one dropped has it
	over:       bool,
	over_for:   f32,
}

@(component) Pos :: struct { at: [2]f32 `purr:"position"` }

@(component)
Player :: struct {
	slot:        i32, // Which hero: 0 to 3
	auto:        bool, // The computer plays it
	health:      i32,
	health_most: i32,
	level:       i32,
	xp:          i32,
	xp_next:     i32,
	kills:       i32,
	pending:     i32, // Upgrades to choose, with the choices on offer for the first
	choice0:     i32,
	choice1:     i32,
	choice2:     i32,
	// What upgrades change
	damage:      i32,
	reload:      f32,
	bolts:       i32,
	pierce:      i32,
	speed:       f32,
	blades:      i32,
	magnet:      f32,
	// How it is now
	move:        [2]f32,
	left:        bool,
	wait:        f32, // Until the next bolt
	hurt:        f32, // Untouchable for that long
	regen:       f32,
	down:        bool,
	revive:      f32, // How far a friend is with helping them up, 0 to 1
}
@(initial)
PLAYER :: Player{
	health = 100, health_most = 100, level = 1, xp_next = 4,
	damage = 6, reload = 0.42, bolts = 1, speed = 1, magnet = 2,
}

Kind :: enum { Bat, Slime, Skeleton, Ghoul, Ogre }

@(component)
Enemy :: struct {
	kind:        Kind,
	health:      i32,
	health_most: i32,
	radius:      f32,
	speed:       f32,
	damage:      i32,
	push:        [2]f32, // Knocked back this fast, fading
	flash:       f32, // Hit just now
	blade_wait:  f32,
	left:        bool,
}

@(component) Bolt :: struct { velocity: [2]f32, life: f32, damage, pierce: i32, owner, last: sim.Entity }
@(initial) BOLT :: Bolt{life = 1.1}
@(component) Blade :: struct { owner: sim.Entity, index: i32 }
@(component) Gem :: struct { value: i32, size: Gem_Size, to: sim.Entity }
@(component) Pillar :: struct { radius: f32 }
@(initial) PILLAR :: Pillar{radius = 0.55}

Gem_Size :: enum { Small, Mid, Big, Heart }

Fx_Kind :: enum { Shoot, Hit, Kill, Pickup, Level_Up, Hurt, Down, Game_Over, Heal }

// Something to see or hear once. `value`: the damage of a Hit, the Kind of a Kill, the size of a Pickup's gem
@(event) Fx :: struct { kind: Fx_Kind, at: [2]f32, value: i32 }

// What queries ask for
@(row) Player_Row :: struct { entity: sim.Entity, player: Player, pos: Pos }
@(row) Enemy_Row :: struct { entity: sim.Entity, enemy: Enemy, pos: Pos }
@(row) Enemy_Id :: struct { entity: sim.Entity, _: sim.With(Enemy) }
@(row) Gem_Row :: struct { gem: Gem, pos: Pos }
@(row) Gem_Id :: struct { entity: sim.Entity, _: sim.With(Gem) }
@(row) Bolt_Row :: struct { entity: sim.Entity, bolt: Bolt, pos: Pos }
@(row) Bolt_Id :: struct { entity: sim.Entity, _: sim.With(Bolt) }
@(row) Blade_Row :: struct { entity: sim.Entity, blade: Blade, pos: Pos }
@(row) Held_Row :: struct { blade: Blade }
@(row) Pillar_Row :: struct { entity: sim.Entity, pos: Pos, _: sim.With(Pillar) }

keep_in :: proc(at: [2]f32, radius: f32) -> [2]f32 {
	return {sim.clamp(at.x, radius, SIZE - radius), sim.clamp(at.y, radius, SIZE - radius)}
}

pushed_out :: proc(at: [2]f32, radius: f32, pillars: [dynamic][2]f32) -> [2]f32 {
	at := at
	for pillar in pillars {
		away := at - pillar
		least := radius + PILLAR.radius
		square := sim.dot(away, away)
		if square >= least * least || square < 0.0001 do continue
		at = pillar + away * (least / sim.sqrt(square))
	}
	return at
}

places_of :: proc(pillars: []Pillar_Row) -> (places: [dynamic][2]f32) {
	for row in pillars do append(&places, row.pos.at)
	return
}

toward :: proc(angle: f32) -> [2]f32 { return {sim.cos(angle), sim.sin(angle)} }
