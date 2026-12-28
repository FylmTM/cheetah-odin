// What a match has beside its procedures: every role, checked by what it prints against expected.txt.
package roles

import "cheetah:sim"
import "tools"

// Zeros are Cheetah's defaults
@(settings)
SETTINGS :: sim.Settings {
	title       = "Roles",
	tick_rate   = 50,
	max_players = 4,
	prediction  = .Rollback,
	timeout     = 0,
	max_rewind  = 0,
	meter       = 0,
	app_id      = "",
}

Order :: enum {
	First,
	Normal,
	Last,
}

@(scene)
Main :: struct {}

@(component)
Body :: struct {
	at:     [2]f32 `purr:"position"`,
	health: i32,
	name:   string,
	tags:   [dynamic]i32,
}

@(initial)
BODY :: Body {
	health = 10,
	name   = "body",
}

@(component)
Armor :: struct {
	points: i32,
}

@(component, sparse)
Burning :: struct {
	ticks: i32,
}

@(component)
Marker :: struct {}

@(singleton)
Log :: struct {
	spawned, destroyed, removed, changed, order, sum: i32,
	first, second:                                    sim.Entity,
	seen:                                             map[sim.Entity]i32,
}

@(initial)
LOG :: Log {
	order = 1,
}

@(on)
setup :: proc(_: sim.Early_Spawned, _: sim.With(Main), log: ^Log) {
	log.first = sim.spawn(Body{health = 3, at = {1, 2}}, Armor{points = 5})
	log.second = sim.spawn(BODY)
	sim.spawn(Body{name = "marked"}, Marker{})
	sim.spawn(BODY, Burning{ticks = 2})
	sim.print("setup")
}

say :: proc(time: sim.Time, text: string) {sim.print(sim.format("%d %s", time.tick, text))}

// --- lifetimes

@(on)
born :: proc(_: sim.Spawned, body: Body, log: ^Log) {
	log.spawned += 1
	sim.print(sim.format("born %s %d", body.name, body.health))
}

@(on)
gone :: proc(_: sim.Destroyed, body: Body, log: ^Log) {
	log.destroyed += 1
	sim.print(sim.format("gone %s %d", body.name, body.health))
}

@(on, field = "health")
health_changed :: proc(change: sim.Changed(Body, i32), body: Body, log: ^Log) {
	log.changed += 1
	sim.print(sim.format("health of %s %d -> %d", body.name, change.old, change.value))
}

// --- queries, with every filter

@(row)
Any_Row :: struct {
	entity: sim.Entity,
	body:   Body,
}

@(row)
Plain_Row :: struct {
	entity: sim.Entity,
	body:   Body,
	_:      sim.Without(Armor),
	_:      sim.Without(Marker),
}

@(row)
Marked_Row :: struct {
	body: Body,
	_:    sim.With(Marker),
}

@(row)
Armored_Row :: struct {
	entity: sim.Entity,
	body:   Body,
	armor:  Armor,
}

@(row)
Before_Row :: struct {
	entity: sim.Entity,
	was:    sim.Previous(Body),
}

@(system, stage = Order.First)
count_all :: proc(
	time: sim.Time,
	all: []Any_Row,
	plain: []Plain_Row,
	marked: []Marked_Row,
	armored: []Armored_Row,
	log: Log,
) {
	if time.tick > 2 do return
	n, p, m, a: i32
	for _ in all do n += 1
	for row in plain do p += row.body.health
	for row in marked {
		m += 1
		if row.body.name != "marked" do m += 100
	}
	for row in armored do a += row.armor.points + row.body.health + (1000 if row.entity != log.first else 0)
	say(time, sim.format("all %d plain %d marked %d armored %d", n, p, m, a))
}

// --- another entity's components

heal :: proc(world: ^sim.World, who: sim.Entity, by: i32) -> bool {
	if body, ok := sim.edit(world, who, Body); ok {
		body.health += by
		append(&body.tags, by)
		return true
	}
	return false
}

@(system, after = count_all)
edits :: proc(time: sim.Time, world: ^sim.World, log: ^Log, _: sim.With(Main)) {
	switch time.tick {
	case 1:
		ok := heal(world, log.first, 4)
		nope := heal(world, sim.NONE, 4)
		body := sim.get(world^, log.first, Body)
		say(time, sim.format("healed %v %v %d %d", ok, nope, body.health, len(body.tags)))
		armor, has := sim.try_get(world^, log.second, Armor)
		say(
			time,
			sim.format(
				"armor %v %d has %v exists %v %v",
				has,
				armor.points,
				sim.has(world^, log.first, Armor),
				sim.exists(world^, log.first),
				sim.exists(world^, sim.NONE),
			),
		)
		sim.set(world, log.second, Body{health = 42, name = "second"})
		if _, ok2 := sim.edit(world, log.second, Armor); ok2 {
			say(time, "never")
		} else {
			say(time, "no armor")
		}
	case 2:
		sim.add(log.second, Armor{points = 7}, Marker{})
		sim.remove(log.first, Armor)
		say(time, sim.format("structure %v %v", sim.has(world^, log.second, Armor), sim.has(world^, log.first, Armor)))
	case 3:
		say(
			time,
			sim.format("structure after %v %v", sim.has(world^, log.second, Armor), sim.has(world^, log.first, Armor)),
		)
		sim.destroy(log.first)
		log.seen[log.second] += 5
	case 4:
		say(time, sim.format("destroyed %v seen %d", sim.exists(world^, log.first), log.seen[log.second]))
	}
}

// --- a component that comes and goes

@(system)
burn :: proc(self: sim.Self, burning: ^Burning, body: ^Body, time: sim.Time) {
	burning.ticks -= 1
	body.health -= 1
	if burning.ticks == 0 {
		sim.remove(self, Burning)
		say(time, "burnt")
	}
}

@(system)
still :: proc(_: sim.Without(Burning), body: Body, time: sim.Time, log: ^Log) {
	if time.tick == 3 do log.sum += body.health
}

@(system, after = "still")
still_sum :: proc(time: sim.Time, log: Log, _: sim.With(Main)) {
	if time.tick == 3 do say(time, sim.format("not burning %d", log.sum))
}

// --- what it was when the tick began

@(system, after = {burn, edits}, stage = Order.Last)
before :: proc(_: sim.With(Main), rows: []Before_Row, world: sim.World, time: sim.Time) {
	if time.tick != 1 do return
	for row in rows {
		body := sim.get(world, row.entity, Body)
		if body.health != row.was.health {
			say(time, sim.format("%s was %d is %d", body.name, row.was.health, body.health))
		}
	}
}

// --- order

@(system, before = third)
second :: proc(log: ^Log) {log.order = log.order * 3 % 1000}
@(system)
third :: proc(log: ^Log, time: sim.Time) {
	log.order += time.tick
	if time.tick < 4 do say(time, sim.format("order %d", log.order))
}

// --- loops that say how they run

@(system)
near :: proc(body: Body, rows: []Any_Row, time: sim.Time) {
	if time.tick != 2 do return
	n := 0
	for row in sim.indexed(rows) {
		if sim.distance(row.body.at, body.at) > 1 do continue
		n += 1
	}
	say(time, sim.format("near %s %d", body.name, n))
}

@(system)
all_at_once :: proc(_: sim.With(Main), rows: []Any_Row, time: sim.Time) {
	if time.tick != 5 do return
	for row in sim.parallel(rows) {
		if row.body.health < 5 do continue
		sim.send_to(row.entity, Pushed{by = {f32(row.body.health), 0}})
		sim.send(Heard{row.body.health})
	}
}

@(event)
Pushed :: struct {
	by: [2]f32,
}

@(event)
Heard :: struct {
	value: i32,
}

@(on)
pushed :: proc(push: Pushed, body: ^Body) {body.at += push.by}
@(on)
heard :: proc(heard: Heard, log: ^Log) {log.sum = log.sum * 7 % 1000 + heard.value}

@(system, stage = Order.Last)
wrap_up :: proc(_: sim.With(Main), rows: []Any_Row, log: Log, time: sim.Time) {
	if time.tick != 6 do return
	for row in rows do say(time, sim.format("%s at %.1f hp %d", row.body.name, row.body.at.x, row.body.health))
	say(
		time,
		sim.format(
			"log %d %d %d %d, tools %d",
			log.spawned,
			log.destroyed,
			log.changed,
			log.sum,
			tools.twice(i32(4)) + tools.VALUE,
		),
	)
}
