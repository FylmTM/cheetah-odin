// How a match ends, what's left of it, and what's there where nothing is
package more

import "cheetah:sim"

Result :: struct {
	winner: sim.Player_Id,
	laps:   map[sim.Player_Id]i32,
	line:   string,
}

@(singleton)
Race :: struct {
	result: Result `purr:"result"`,
	ticks:  i32,
}

@(system)
race :: proc(race: ^Race) {race.ticks += 1}
@(command)
win :: proc(sender: sim.Sender, laps: i32, race: ^Race) {
	race.result.winner = sender
	race.result.laps[sender] += laps
	race.result.line = sim.format("won in %d", laps)
	sim.finish_match()
}

// A type with initial values begins with them where it's spawned as its constant, and nowhere else, as in Odin
@(component)
Lantern :: struct {
	oil:  i32,
	name: string,
}

@(initial)
LANTERN :: Lantern {
	oil  = 5,
	name = "lit",
}

Oil :: struct {
	oil:  i32,
	name: string,
}

Kept_Oil :: struct {
	oil: i32,
}

OIL :: Oil {
	oil  = 5,
	name = "lit",
}

@(singleton)
Dark :: struct {
	missing, resized, made, fresh, handle, refs: i32,
	found:                                       bool,
	by:                                          map[i32]Oil,
	list:                                        [dynamic]Oil,
	first, second, third, none:                  sim.Ref(Lantern),
}

@(component)
Here :: struct {}
@(on)
light :: proc(_: sim.Spawned, _: sim.With(Main), dark: ^Dark, world: sim.World, self: sim.Self) {
	dark.missing = sim.get(world, self, Lantern).oil + dark.by[7].oil // Both are missing
	lantern, found := sim.try_get(world, self, Lantern)
	dark.missing += lantern.oil
	other, also := dark.by[8]
	dark.found = found || also || other.name != ""
	resize(&dark.list, 3)
	dark.resized = dark.list[2].oil + dark.list[0].oil
	made: Oil
	dark.made = made.oil + Oil{name = "x"}.oil
	grid := sim.grid2(2, 2, Kept_Oil)
	dark.fresh = sim.cell(grid, {1, 1}).oil
	dark.by[1] = OIL
	here := sim.Ref(Here){sim.spawn(LANTERN, Here{})}
	dark.first = {
		entity = here.entity,
	} // Known to have the one, said to have the other
	dark.second.entity = self
	dark.second.entity = dark.first.entity
	pair: [2]sim.Ref(Lantern)
	pair[1].entity, dark.third = dark.second, {dark.first.entity}
	if dark.none == {} &&
	   dark.first.entity == here.entity &&
	   dark.second == dark.first &&
	   pair[1] == dark.third &&
	   pair[1] == dark.first {
		dark.refs += 1
	}
	dark.refs += sim.get(world, dark.none, Lantern).oil
}

@(system)
follow :: proc(dark: ^Dark, world: ^sim.World, time: sim.Time) {
	if lantern, ok := sim.edit(world, dark.first, Lantern); ok && time.tick == 5 {
		lantern.oil += 1
		dark.handle = lantern.oil
	}
}
