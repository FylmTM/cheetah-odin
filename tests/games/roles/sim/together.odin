// Loops whose bodies run all at once, over lists and grids, against the same rules by hand
package roles

import "cheetah:sim"

SIZE :: 40
WAVE :: 5000

@(singleton)
Wave :: struct {
	values, twin:        [dynamic]i32,
	pairs, paired:       [dynamic][2]i32,
	heat, by_hand, next: sim.Grid2(i32),
	grains, fallen:      sim.Grid2(i32),
	cube, cube_twin:     sim.Grid3(i32),
	wrong:               i32,
}

@(on, before = setup)
make_wave :: proc(_: sim.Early_Spawned, _: sim.With(Main), wave: ^Wave) {
	for i in i32(0) ..< WAVE {
		v := i * 7919 % 1000
		append(&wave.values, v)
		append(&wave.twin, v)
		append(&wave.pairs, [2]i32{v, i})
		append(&wave.paired, [2]i32{v, i})
	}
	wave.heat = sim.grid2(SIZE, SIZE, i32)
	wave.by_hand = sim.grid2(SIZE, SIZE, i32)
	wave.next = sim.grid2(SIZE, SIZE, i32)
	wave.grains = sim.grid2(SIZE, SIZE, i32)
	wave.fallen = sim.grid2(SIZE, SIZE, i32)
	wave.cube = sim.grid3(9, 8, 7, i32)
	wave.cube_twin = sim.grid3(9, 8, 7, i32)
	for y in i32(0) ..< SIZE {
		for x in i32(0) ..< SIZE {
			hot: i32 = 800 if (x * 7 + y * 13) % 11 == 0 else 0
			sim.set_cell(&wave.heat, {x, y}, hot)
			sim.set_cell(&wave.by_hand, {x, y}, hot)
			grain: i32 = 1 if y > SIZE / 2 && (x * 3 + y * 5) % 4 == 0 else 0
			sim.set_cell(&wave.grains, {x, y}, grain)
			sim.set_cell(&wave.fallen, {x, y}, grain)
		}
	}
}

at_place :: proc(list: [dynamic]i32, i: i32) -> i32 {return list[i] if i >= 0 && int(i) < len(list) else 0}

// Each from the list as it was
@(system)
smooth :: proc(wave: ^Wave) {
	for i in sim.parallel_places(wave.values) {
		wave.values[i] = (at_place(wave.values, i - 1) + wave.values[i] * 2 + at_place(wave.values, i + 1)) / 4
	}
}

@(system)
smooth_by_hand :: proc(wave: ^Wave) {
	was := sim.clone(wave.twin)
	for _, i in was do wave.twin[i] = (at_place(was, i32(i) - 1) + was[i] * 2 + at_place(was, i32(i) + 1)) / 4
}

@(system)
sort_pairs :: proc(time: sim.Time, wave: ^Wave) {
	for i in sim.parallel_places(wave.pairs, offset = time.tick % 2, by = 2) {
		if int(i) + 1 >= len(wave.pairs) do continue
		if a, b := wave.pairs[i], wave.pairs[i + 1]; b.x < a.x do wave.pairs[i], wave.pairs[i + 1] = b, a
	}
}

@(system)
sort_pairs_by_hand :: proc(time: sim.Time, wave: ^Wave) {
	for i := time.tick % 2; int(i) + 1 < len(wave.paired); i += 2 {
		if a, b := wave.paired[i], wave.paired[i + 1]; b.x < a.x do wave.paired[i], wave.paired[i + 1] = b, a
	}
}

spread_at :: proc(grid: sim.Grid2(i32), at: [2]i32) -> i32 {
	return(
		(sim.cell(grid, at) * 4 +
			sim.cell(grid, at + {1, 0}) +
			sim.cell(grid, at - {1, 0}) +
			sim.cell(grid, at + {0, 1}) +
			sim.cell(grid, at - {0, 1})) /
		8 \
	)
}

@(system)
spread :: proc(wave: ^Wave) {
	for at in sim.parallel_places(wave.heat) do sim.set_cell(&wave.heat, at, spread_at(wave.heat, at))
}

@(system)
spread_by_hand :: proc(wave: ^Wave) {
	for y in i32(0) ..< SIZE {
		for x in i32(0) ..< SIZE do sim.set_cell(&wave.next, {x, y}, spread_at(wave.by_hand, {x, y}))
	}
	for y in i32(0) ..< SIZE {
		for x in i32(0) ..< SIZE do sim.set_cell(&wave.by_hand, {x, y}, sim.cell(wave.next, {x, y}))
	}
}

// A grain falls into the empty cell under it, in blocks of two by two
@(system)
fall :: proc(time: sim.Time, wave: ^Wave) {
	for at in sim.parallel_places(wave.grains, 2, time.tick % 2) {
		a, b, c, d :=
			sim.cell(wave.grains, at + {0, 1}),
			sim.cell(wave.grains, at + {1, 1}),
			sim.cell(wave.grains, at),
			sim.cell(wave.grains, at + {1, 0})
		if a == 1 && c == 0 {
			sim.set_cell(&wave.grains, at, 1)
			sim.set_cell(&wave.grains, at + {0, 1}, 0)
		}
		if b == 1 && d == 0 {
			sim.set_cell(&wave.grains, at + {1, 0}, 1)
			sim.set_cell(&wave.grains, at + {1, 1}, 0)
		}
	}
}

@(system)
fall_by_hand :: proc(time: sim.Time, wave: ^Wave) {
	for y := time.tick % 2; y + 1 < SIZE; y += 2 {
		for x := time.tick % 2; x + 1 < SIZE; x += 2 {
			for column in i32(0) ..< 2 {
				if sim.cell(wave.fallen, {x + column, y + 1}) == 1 && sim.cell(wave.fallen, {x + column, y}) == 0 {
					sim.set_cell(&wave.fallen, {x + column, y}, 1)
					sim.set_cell(&wave.fallen, {x + column, y + 1}, 0)
				}
			}
		}
	}
}

@(system)
grow :: proc(wave: ^Wave) {
	for at in sim.parallel_places(wave.cube) {
		sim.set_cell3(&wave.cube, at, sim.cell3(wave.cube, at - {0, 0, 1}) + at.x * 3 + at.y)
	}
	for z := i32(6); z >= 0; z -= 1 {
		for y in i32(0) ..< 8 {
			for x in i32(0) ..< 9 {
				sim.set_cell3(&wave.cube_twin, {x, y, z}, sim.cell3(wave.cube_twin, {x, y, z - 1}) + x * 3 + y)
			}
		}
	}
}

@(system, after = {
	smooth,
	smooth_by_hand,
	sort_pairs,
	sort_pairs_by_hand,
	spread,
	spread_by_hand,
	fall,
	fall_by_hand,
	grow,
})
compare_wave :: proc(wave: ^Wave, time: sim.Time) {
	sum, moved: i32
	for i in 0 ..< len(wave.values) {
		if wave.values[i] != wave.twin[i] || wave.pairs[i] != wave.paired[i] do wave.wrong += 1
		if wave.pairs[i].y != i32(i) do moved += 1
	}
	for y in i32(0) ..< SIZE {
		for x in i32(0) ..< SIZE {
			if sim.cell(wave.heat, {x, y}) != sim.cell(wave.by_hand, {x, y}) ||
			   sim.cell(wave.grains, {x, y}) != sim.cell(wave.fallen, {x, y}) {
				wave.wrong += 1
			}
			sum += sim.cell(wave.heat, {x, y}) + y * sim.cell(wave.grains, {x, y})
		}
	}
	for z in i32(0) ..< 7 {
		for y in i32(0) ..< 8 {
			for x in i32(0) ..< 9 {
				if sim.cell3(wave.cube, {x, y, z}) != sim.cell3(wave.cube_twin, {x, y, z}) do wave.wrong += 1
			}
		}
	}
	if time.tick == 10 {
		say(
			time,
			sim.format(
				"all at once: %d wrong, %v moved, sum %v, %d %d",
				wave.wrong,
				moved > 1000,
				sum > 0,
				sum,
				sim.cell3(wave.cube, {8, 7, 6}),
			),
		)
	}
}

// A system that runs for each entity and only adds to a singleton: its rows run on threads, and what they add comes in
// the entities' order all the same
@(component)
Man :: struct {
	id, team: i32,
	at:       [2]f32,
	heat:     f32,
}

Spot :: struct {
	who: sim.Entity,
	at:  [2]f32,
}

Counted :: struct {
	spots:       [dynamic]Spot,
	standing:    [2]i32,
	sum:         [2][2]f32,
	total, most: f32,
	least:       [2]f32,
	names:       [dynamic]string,
}

@(singleton)
Crowd :: struct {
	by_row, by_hand: Counted,
	limit:           i32,
}

@(on)
make_men :: proc(_: sim.Early_Spawned, _: sim.With(Main), crowd: ^Crowd) {
	crowd.limit = 2500
	for i in i32(0) ..< 3000 do sim.spawn(Man{id = i, team = i % 2, at = {f32(i % 61) * 1.7, f32(i % 47) * 0.9}})
}

@(system)
nobody_yet :: proc(crowd: ^Crowd) {
	crowd.by_row = {}
	crowd.by_hand = {}
}

count_man :: proc(into: ^Counted, who: sim.Entity, man: Man, limit: i32) {
	into.standing[clamp(man.team, 0, 1)] += 1
	into.sum[man.team & 1] += man.at
	into.total += man.heat
	into.most = max(into.most, man.heat)
	into.least = {min(into.least.x, man.at.x - 5), min(into.least.y, man.heat)}
	if man.id >= limit do return
	append(&into.spots, Spot{who, man.at})
	if man.id % 97 == 3 do append(&into.names, sim.format("man %d", man.id))
}

@(system, after = nobody_yet)
enlist :: proc(self: sim.Self, man: ^Man, crowd: ^Crowd, time: sim.Time) {
	y := (man.heat + f32(man.id + time.tick)) * 0.001
	for _ in 0 ..< 300 do y = sim.sin(y * 1.3 + 0.7) + sim.cos(y * 0.9)
	man.heat = y
	man.at.x += y * 0.01
	count_man(&crowd.by_row, self, man^, crowd.limit)
}

@(row)
Man_Row :: struct {
	who: sim.Entity,
	man: Man,
}

@(system, after = enlist)
enlist_by_hand :: proc(rows: []Man_Row, crowd: ^Crowd, time: sim.Time, log: ^Log) {
	for row in rows do count_man(&crowd.by_hand, row.who, row.man, crowd.limit)
	a, b := &crowd.by_row, &crowd.by_hand
	wrong := 0
	if len(a.spots) != len(b.spots) || len(a.names) != len(b.names) {
		wrong += 1000
	} else {
		for spot, i in a.spots {
			if spot != b.spots[i] do wrong += 1
		}
		for name, i in a.names {
			if name != b.names[i] do wrong += 1
		}
	}
	if a.standing != b.standing || a.sum != b.sum || a.total != b.total || a.most != b.most || a.least != b.least {
		wrong += 1
	}
	if time.tick == 10 {
		say(
			time,
			sim.format(
				"a crowd: %d wrong, %d spots, %d names, %d and %d stand",
				wrong,
				len(a.spots),
				len(a.names),
				a.standing[0],
				a.standing[1],
			),
		)
	}
}
