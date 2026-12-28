// A world in chunks, with cheetah:chunks: they're made as somebody comes near, go when nobody is, and are only sent to
// those near
package rules

import "cheetah:chunks"
import "cheetah:sim"

@(component)
Flower :: struct {
	at:    [2]f32,
	kind:  i32,
	chunk: sim.Entity,
}

@(row)
Flower_Row :: struct {
	entity: sim.Entity,
	flower: Flower,
}

@(on)
grow :: proc(_: chunks.Loading, chunk: chunks.Chunk, self: sim.Self, streaming: chunks.Streaming) {
	// The same flowers whenever it's made, from the match's seed and its place
	random := sim.random_seeded(i64(sim.match_seed()) * 1000003 + i64(chunk.at.x) * 1009 + i64(chunk.at.y))
	corner := [2]f32{f32(chunk.at.x), f32(chunk.at.y)} * streaming.size
	for _ in 0 ..< 12 {
		at := corner + sim.next_float2(&random) * streaming.size
		if station_at(at) == nil do sim.spawn(Flower{at, sim.next_int(&random, 3), self}, sim.Visibility{chunk.group})
	}
}

@(on)
wither :: proc(_: chunks.Unloading, _: chunks.Chunk, self: sim.Self, flowers: []Flower_Row) {
	for row in flowers {
		if row.flower.chunk == self do sim.destroy(row.entity)
	}
}
