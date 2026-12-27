// What the fallen leave: it flies to who comes near
package game

import "cheetah:sim"

HEART_HEALS :: 30

@(system, after=swarm)
pull_gems :: proc(self: sim.Self, gem: ^Gem, pos: ^Pos, world: ^sim.World, tuning: Tuning, time: sim.Time, players: []Player_Row) {
	if gem.to == sim.NONE {
		best: f32 = 1000000
		for row in players {
			if row.player.down do continue
			far := sim.distance(row.pos.at, pos.at)
			if far < row.player.magnet && far < best do best, gem.to = far, row.entity
		}
		return
	}
	player, there := sim.try_get(world^, gem.to, Player)
	if !there || player.down { gem.to = sim.NONE; return }
	way := sim.get(world^, gem.to, Pos).at - pos.at
	far := sim.length(way)
	step := tuning.gem_pull * time.dt
	if far > step + 0.3 { pos.at += way * (step / far); return }
	if gem.size == .Heart do player.health = min(player.health + HEART_HEALS, player.health_most)
	else do player.xp += gem.value
	sim.set(world, gem.to, player)
	sim.send(Fx{.Heal if gem.size == .Heart else .Pickup, pos.at, i32(gem.size)})
	sim.destroy(self)
}
