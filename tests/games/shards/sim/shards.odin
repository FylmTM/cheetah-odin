// The same as ../original/shards.purr, where it says what's what
package shards

import "cheetah:sim"

@(settings)
SETTINGS :: sim.Settings {
	shards = true,
	reach  = 8,
}

@(component)
Mover :: struct {
	position:   [2]f32 `purr:"position"`,
	velocity:   [2]f32,
	id, wallet: i32,
	bank:       sim.Entity,
}

@(component)
Bank :: struct {
	coins, received: i32,
}

@(component)
Transfer :: struct {
	to:           sim.Entity,
	amount, left: i32,
}

@(event)
Pay :: struct {
	amount: i32,
}

@(scene)
Main :: struct {}

@(on)
setup :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	a := sim.spawn(Mover{position = {-20, 5}, id = 100}, Bank{coins = 1000}, Levied{})
	b := sim.spawn(Mover{position = {20, 5}, id = 101}, Bank{coins = 1000}, Levied{})
	sim.add(a, Transfer{to = b, amount = 3, left = 40})
	sim.add(b, Transfer{to = a, amount = 5, left = 40})
	for i in i32(0) ..< 20 {
		speed: f32 = 6 if i % 2 == 0 else -6
		mover := sim.spawn(
			Mover{position = {f32(-28 + i * 3), -5}, velocity = {speed, 0}, id = i, wallet = 10, bank = a},
		)
		if i % 5 == 0 do sim.add(mover, Ticker{bank = b})
		if i % 5 == 1 do sim.add(mover, Fuse{at = 90, left = a, right = b})
		if i % 5 == 2 do sim.add(mover, Dun{at = 90, bank = a if i % 2 == 0 else b})
		if i % 4 == 0 do sim.add(mover, Pack{})
	}
	for i in i32(0) ..< 6 {
		sim.spawn(
			Mover{position = {f32(-30 + i * 2), 8}, id = 50 + i},
			Courier{purse = 20, until = 240 + i * 45, bank = b},
		)
	}
}

@(component)
Ticker :: struct {
	counted: i32,
	started: bool,
	bank:    sim.Entity,
}

@(system)
start_ticking :: proc(me: sim.Self, t: ^Ticker, world: ^sim.World) {
	if t.started do return
	t.started = true
	sim.start(count, t, world)
}

@(task)
count :: proc(t: ^Ticker, world: ^sim.World) {
	for _ in 0 ..< 600 {
		sim.wait_ticks(1)
		t.counted += 1
	}
	bank := sim.get(world^, t.bank, Bank)
	sim.set(world, t.bank, Bank{coins = bank.coins + 5, received = bank.received})
}

@(component)
Fuse :: struct {
	at, started, ended, burned, paid: i32,
	left, right:                      sim.Entity,
}

@(task)
tip :: proc(bank: sim.Entity, coins: i32, world: ^sim.World) {
	sim.wait_ticks(1)
	if b, ok := sim.edit(world, bank, Bank); ok do b.coins += coins
}

@(task)
spark :: proc(bank: sim.Entity, world: ^sim.World) {
	sim.wait_ticks(50)
	b := sim.get(world^, bank, Bank)
	sim.set(world, bank, Bank{coins = b.coins + 2, received = b.received})
}

@(task)
burn :: proc(fuse: ^Fuse, time: sim.Time, world: ^sim.World) {
	fuse.started = time.tick + 1
	if bank, ok := sim.edit(world, fuse.left, Bank); ok do bank.coins += 1
	if bank, ok := sim.edit(world, fuse.right, Bank); ok do bank.coins += 1
	for i in 0 ..< 400 {
		sim.wait_ticks(1)
		fuse.burned += 1
		if i % 100 == 99 {
			sim.await(sim.start(tip, fuse.right, 1, world))
			fuse.paid += 1
		}
		if i == 199 do sim.start(spark, fuse.left, world)
	}
	fuse.ended = time.tick
}

@(system)
light :: proc(fuse: ^Fuse, time: sim.Time, world: ^sim.World) {
	if fuse.started != 0 || time.tick < fuse.at do return
	sim.start(burn, fuse, time, world)
}

@(component)
Levied :: struct {
	begun, ticks, ended: i32,
}

@(component)
Dun :: struct {
	at, asked: i32,
	bank:      sim.Entity,
}

@(task)
levy :: proc(levied: ^Levied) {
	levied.begun += 1
	for _ in 0 ..< 200 {
		sim.wait_ticks(1)
		levied.ticks += 1
	}
	levied.ended += 1
}

@(system)
collect :: proc(dun: ^Dun, time: sim.Time, world: ^sim.World) {
	if dun.asked != 0 || time.tick < dun.at do return
	if levied, ok := sim.edit(world, dun.bank, Levied); ok {
		sim.start(levy, levied)
		dun.asked = time.tick + 1
	}
}

@(component)
Pack :: struct {
	packed: bool,
}

@(component)
Bag :: struct {
	id:     i32,
	holder: sim.Entity,
}

@(system)
pack_up :: proc(me: sim.Self, pack: ^Pack, m: Mover) {
	if pack.packed do return
	pack.packed = true
	sim.spawn(Bag{id = m.id, holder = me})
}

@(component)
Courier :: struct {
	purse, until: i32,
	bank:         sim.Entity,
}

@(system)
expire :: proc(me: sim.Self, c: Courier, time: sim.Time) {
	if time.tick >= c.until do sim.destroy(me)
}

@(on)
bequeath :: proc(_: sim.Destroyed, c: Courier, world: ^sim.World) {
	bank := sim.get(world^, c.bank, Bank)
	sim.set(world, c.bank, Bank{coins = bank.coins + c.purse, received = bank.received})
}

@(system)
move :: proc(m: ^Mover, time: sim.Time) {
	m.position += m.velocity * time.dt
	if m.position.x > 36 || m.position.x < -36 do m.velocity.x = -m.velocity.x
}

@(system)
pay :: proc(me: sim.Self, t: ^Transfer, world: ^sim.World, time: sim.Time, _: sim.With(Mover)) {
	if t.left <= 0 || time.tick % 4 != 0 do return
	mine := sim.get(world^, me, Bank)
	theirs := sim.get(world^, t.to, Bank)
	sim.set(world, me, Bank{coins = mine.coins - t.amount, received = mine.received})
	sim.set(world, t.to, Bank{coins = theirs.coins + t.amount, received = theirs.received})
	t.left -= 1
}

@(system)
spend :: proc(m: ^Mover, time: sim.Time) {
	if m.wallet <= 0 || (time.tick + m.id * 7) % 31 != 0 do return
	m.wallet -= 1
	sim.send_to(m.bank, Pay{amount = 1})
}

@(on)
receive :: proc(pay: Pay, bank: ^Bank) {
	bank.coins += pay.amount
	bank.received += 1
}

@(system)
tell :: proc(m: Mover, bank: Bank, time: sim.Time) {
	if time.tick % 60 == 59 {
		sim.print(sim.format("1 tick %d bank %d has %d received %d", time.tick, m.id, bank.coins, bank.received))
	}
}

@(system)
tell_ticker :: proc(m: Mover, t: Ticker, time: sim.Time) {
	if time.tick % 120 == 119 {
		sim.print(
			sim.format(
				"2 tick %d mover %d at %.3f counted %d wallet %d",
				time.tick,
				m.id,
				m.position.x,
				t.counted,
				m.wallet,
			),
		)
	}
}

@(system)
tell_fuse :: proc(m: Mover, f: Fuse, time: sim.Time) {
	if time.tick % 120 == 119 {
		sim.print(
			sim.format("3 tick %d fuse %d burned %d paid %d ended %v", time.tick, m.id, f.burned, f.paid, f.ended > 0),
		)
	}
}

@(system)
tell_levy :: proc(m: Mover, l: Levied, time: sim.Time) {
	if time.tick % 120 == 119 {
		sim.print(sim.format("4 tick %d levied %d %d %d %d", time.tick, m.id, l.begun, l.ticks, l.ended))
	}
}

@(system)
tell_bag :: proc(b: Bag, time: sim.Time) {
	if time.tick == 299 do sim.print(sim.format("5 bag %d", b.id))
}
