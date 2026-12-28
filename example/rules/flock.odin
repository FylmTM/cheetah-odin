// Many entities: loops on several threads, near ones found through an index, and what was a tick ago
package rules

import "cheetah:sim"

BIRDS :: 60

@(component)
Bird :: struct {
	at:         [2]f32 `purr:"position"`,
	way:        [2]f32,
	fear, gone: f32,
}

@(row)
Bird_Row :: struct {
	entity: sim.Entity,
	bird:   Bird,
}

@(on)
make_birds :: proc(_: sim.Early_Spawned, _: sim.With(Main), game: ^Game) {
	for _ in 0 ..< BIRDS {
		at := PLACES[.Flock] + sim.next_float2(&game.random, -SIZE / 3, SIZE / 3)
		sim.spawn(Bird{at = at, way = sim.next_direction2(&game.random) * sim.next_float(&game.random, 1, 3)})
	}
}

// For each bird, those near it. The loop has to begin by passing over what's too far
@(system, stage = Stage.First)
steer :: proc(self: sim.Self, bird: ^Bird, birds: []Bird_Row, time: sim.Time) {
	middle, way, apart: [2]f32
	count: f32
	for row in sim.indexed(birds) {
		if sim.distance(row.bird.at, bird.at) > 2 do continue
		if row.entity == self do continue
		middle += row.bird.at
		way += row.bird.way
		count += 1
		if away := bird.at - row.bird.at; sim.length(away) < 0.6 do apart += away
	}
	if count > 0 {
		bird.way += ((middle / count - bird.at) * 0.5 + (way / count - bird.way) * 0.8 + apart * 6) * time.dt
	}
	bird.way += (PLACES[.Flock] - bird.at) * 0.4 * time.dt
}

// One system for all, whose loop runs on several threads. Cheetah refuses what could depend on their order, and other
// rows in it
@(system, after = steer)
frighten :: proc(birds: []Bird_Row, players: []Player_Row) {
	feet: [dynamic][2]f32
	for row in players do append(&feet, row.body.position)
	for row in sim.parallel(birds) {
		if row.bird.fear > 0 do continue
		for at in feet {
			if sim.distance(at, row.bird.at) < 1 do sim.send_to(row.entity, Scared{at})
		}
	}
}

@(event)
Scared :: struct {
	by: [2]f32,
}

@(on)
scared :: proc(scared: Scared, bird: ^Bird) {
	bird.fear = 1
	bird.way = sim.normalize(bird.at - scared.by) * 6
}

@(on)
scare_all :: proc(used: Used, birds: []Bird_Row) {
	if used.station == .Flock {
		for row in birds do sim.send_to(row.entity, Scared{PLACES[.Flock]})
	}
}

@(system, after = frighten)
fly :: proc(bird: ^Bird, time: sim.Time) {
	bird.fear = max(bird.fear - time.dt, 0)
	if fast := sim.length(bird.way); fast > 3 && bird.fear == 0 do bird.way *= 0.95
	bird.at += bird.way * time.dt
}

@(singleton)
Tracks :: struct {
	moved: f32,
}

// Another entity's component, as the tick began: `had` asks whether it was there, and `try_get_previous` does both
@(system, stage = Stage.Last)
track :: proc(tracks: ^Tracks, birds: []Bird_Row, world: sim.World) {
	tracks.moved = 0
	for row in birds {
		if !sim.had(world, row.entity, Bird) do continue // It's from this tick
		from := sim.get_previous(world, row.entity, Bird).at
		if was, there := sim.try_get_previous(world, row.entity, Bird); there do sim.ensure(was.at == from)
		tracks.moved += sim.distance(from, row.bird.at)
	}
}
