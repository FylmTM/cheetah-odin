// Everything a value can hold, and every way in and out of a match: what the native side reads and sends is checked in
// ../tests.
package kinds

import "cheetah:animator"
import "cheetah:sim"

@(settings)
SETTINGS :: sim.Settings {
	title       = "Kinds",
	tick_rate   = 60,
	max_players = 4,
}

@(scene)
Main :: struct {}

Suit :: enum {
	Clubs,
	Hearts,
	Spades = 7,
}

Small :: enum u8 {
	One,
	Two,
}

Flag :: enum {
	Wet,
	Cold,
	Lit,
}

Flags :: bit_set[Flag;u32]
Part :: struct {
	id:     i32,
	weight: f64,
	name:   string,
}

Shape :: union {
	f32,
	Part,
	[2]f32,
}

@(component)
Everything :: struct {
	yes:                           bool,
	i8_, small:                    i8,
	u8_:                           u8,
	i16_:                          i16,
	u16_:                          u16,
	i32_:                          i32,
	u32_:                          u32,
	i64_:                          i64,
	int_:                          int,
	f32_:                          f32,
	f64_:                          f64,
	letter:                        rune,
	text:                          string,
	suit:                          Suit,
	tiny:                          Small,
	flags:                         Flags,
	v2:                            [2]f32,
	v3:                            [3]f32,
	i2:                            [2]i32,
	d4:                            [4]f64,
	many:                          [5]i32,
	bytes:                         [3]u8,
	by_suit:                       [Small]f32,
	parts:                         [2]Part,
	list:                          [dynamic]i32,
	names:                         [dynamic]string,
	part_list:                     [dynamic]Part,
	lists:                         [dynamic][dynamic]i32,
	map_:                          map[i32]Part,
	by_name:                       map[string]i32,
	maybe:                         Maybe(i32),
	no:                            Maybe(Part),
	shape, shape2, shape3, shape4: Shape,
	who:                           sim.Entity,
	maybe_who:                     Maybe(sim.Entity),
	player:                        sim.Player_Id,
	turn:                          quaternion128,
	mat:                           matrix[2, 2]f32,
	set:                           sim.Set(i32),
	color:                         sim.Color,
	// Names that mean something else in the match
	input, view:                   i32,
	anon:                          struct {
		x, y: i32,
	},
}

@(component)
Tag :: struct {}
Level :: distinct i32
@(component)
More :: struct {
	field:  sim.Grid2(i32),
	deep:   sim.Grid3(u8),
	open:   sim.Grid2(Suit),
	half:   sim.Grid2(i32),
	tall:   sim.Grid3(i32),
	random: sim.Random,
	work:   sim.Task,
	box:    sim.Rect,
	level:  Level,
}

Couple :: struct($T: typeid) {
	two: [2]T,
}

Own_Couple :: distinct Couple(i32)
@(component)
Generic :: struct {
	field:    sim.Grid2(i32),
	set:      sim.Set(i32),
	pair:     Couple(i32),
	ref:      sim.Ref(Counter),
	own:      Own_Couple,
	maybe:    Maybe(Couple(Suit)),
	purrfect: i32,
	tiny:     Small,
	score:    i32,
}

@(component)
Seen :: struct {
	score: i32,
	text:  string,
	seen:  sim.Audience,
	last:  i32,
}

@(task)
waiting :: proc() {sim.wait_seconds(1000)}
@(component)
Counter :: struct {
	n: i32,
}

@(singleton)
Heard :: struct {
	calls:        i32,
	last:         string,
	sender:       sim.Player_Id,
	list:         [dynamic]i32,
	part:         Part,
	suit:         Suit,
	small:        i8,
	jumps, holds: i32,
	move:         [2]f32,
	aim:          f32,
}

@(event)
Ping :: struct {
	n:    i32,
	text: string,
	list: [dynamic]Part,
}

@(input)
Controls :: struct {
	move:  [2]f32 `purr:"clamp=-1..1"`,
	aim:   f32 `purr:"absolute"`,
	jump:  bool,
	level: i8,
	once:  bool `purr:"once"`,
}

@(sample)
sample :: proc(controls: ^Controls, devices: sim.Devices) {
	keys, pad := devices.keyboard, devices.gamepad
	left := devices.keyboard.a
	if keys.d.pressed do controls.move.x += 1
	if left.pressed do controls.move.x -= 1
	controls.move.x += pad.left_stick.x + sideways(pad.dpad)
	for i in 0 ..< len(devices.touchscreen.touches) {
		finger := devices.touchscreen.touches[i]
		if finger.press.down do controls.jump = true
	}
	for finger in devices.touchscreen.touches {
		if held(finger.press) do controls.jump = true
	}
	if devices.pointer.touch && held(devices.pointer.press) do controls.aim = devices.pointer.position.x
	controls.jump |= devices.keyboard.space.pressed
	if devices.mouse.left.pressed do controls.aim = devices.mouse.position.x
}

sideways :: proc(pad: sim.Dpad) -> f32 {return (1 if held(pad.right) else 0) - (1 if held(pad.left) else 0)}
held :: proc(button: sim.Button) -> bool {return button.pressed}
@(sanitize)
sanitize :: proc(controls: ^Controls) {
	if controls.level > 5 do controls.level = 5
}

@(extrapolate)
extrapolate :: proc(controls: ^Controls) {controls.move *= 0.5}

everything :: proc() -> (e: Everything) {
	e.yes, e.i8_, e.small, e.u8_, e.i16_, e.u16_ = true, -5, 100, 200, -30000, 60000
	e.i32_, e.u32_, e.i64_, e.int_ = -2000000000, 4000000000, -9000000000000000000, 5000000000
	e.f32_, e.f64_, e.letter, e.text = 0.1, 0.1, 'ж', "héllo"
	e.suit, e.tiny, e.flags = .Spades, .Two, {.Wet, .Lit}
	e.v2, e.v3, e.i2, e.d4 = {1, 2}, {3, 4, 5}, {-6, 7}, {1.5, 2.5, 3.5, 4.5}
	for i in 0 ..< 5 do e.many[i] = i32(i * i)
	e.bytes = {9, 8, 255}
	e.by_suit[.Two] = 2.5
	e.parts[1] = {4, 0.25, "one"}
	append(&e.list, 10, 20, 30)
	append(&e.names, "a", "", "ccc")
	append(&e.part_list, Part{1, 1.5, "x"}, Part{2, 2.5, "yy"})
	inner: [dynamic]i32
	append(&inner, 7, 8)
	append(&e.lists, sim.clone(inner))
	e.map_[5] = {5, 5.5, "five"}
	e.map_[-1] = {6, 6.5, "minus"}
	e.by_name["k"] = 3
	e.by_name["longer key"] = 4
	e.maybe = 0
	e.shape = Part{8, 8.5, "eight"}
	e.shape2 = f32(1.25)
	e.shape3 = [2]f32{3, 4}
	e.player = sim.player(2)
	e.turn = quaternion(w = 0.5, x = -0.5, y = 0.5, z = 0.5)
	e.mat = {1, 2, 3, 4}
	sim.set_add(&e.set, 3)
	sim.set_add(&e.set, 1)
	e.color = {1, 0.5, 0.25, 0}
	e.input, e.view = 11, 12
	e.anon = {
		x = 1,
		y = 2,
	}
	return
}

@(on)
setup :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	e := everything()
	e.who = sim.spawn(Counter{5}, sim.Owner{sim.player(0)}, Tag{})
	e.maybe_who = e.who
	sim.spawn(e)
	sim.spawn(Counter{1})
	sim.spawn(Generic {
		field    = sim.grid2(4, 4, i32),
		pair     = {{5, 6}},
		own      = {{7, 8}},
		maybe    = Couple(Suit){{.Spades, .Clubs}},
		purrfect = 37,
		score    = 1,
	})
	sim.spawn(Seen{1, "as it was", sim.everyone(), 2})
	sim.spawn(More {
		field  = sim.grid2(20, 9, i32),
		half   = sim.grid2(0, 3, i32),
		tall   = sim.grid3(2, 2, 0, i32),
		deep   = sim.grid3(3, 2, 2, u8),
		random = sim.random_seeded(77),
		box    = {1, 2, 3, 4},
		level  = 6,
		work   = sim.start(waiting),
	})
}

@(on)
fill :: proc(_: sim.Spawned, more: ^More) {
	for y in 0 ..< i32(9) {
		for x in 0 ..< i32(20) {
			if (x + y) % 3 == 0 do sim.set_cell(&more.field, {x, y}, x * 100 + y)
		}
	}
	sim.set_cell3(&more.deep, {2, 1, 1}, 200)
	sim.set_cell3(&more.deep, {0, 1, 0}, 7)
	sim.set_cell(&more.field, {20, 0}, 1) // Outside: nothing
	sim.set_cell(&more.open, {-300, 5}, .Spades)
	sim.set_cell(&more.open, {4000, 0}, .Hearts)
	for x in ([3]i32{-500, 1, 70}) {
		for y in i32(-1) ..= 3 do sim.set_cell(&more.half, {x, y}, x * 10 + y)
	}
	for z in ([3]i32{-9, 0, 33}) {
		for x in i32(-1) ..= 2 do sim.set_cell3(&more.tall, {x, 1, z}, z * 10 + x + 1)
	}
}

@(system)
listen :: proc(controls: Controls, heard: ^Heard, _: Counter, _: sim.With(sim.Owner)) {
	if sim.went_down(controls.jump) do heard.jumps += 1
	if controls.jump do heard.holds += 1
	heard.move += controls.move
	heard.aim = controls.aim
	heard.small = controls.level
}

@(system)
pings :: proc(time: sim.Time, counter: ^Counter, self: sim.Self, _: sim.With(Tag)) {
	counter.n += 1
	if time.tick % 10 == 3 {
		ping := Ping {
			n    = time.tick,
			text = sim.format("ping %d", time.tick),
		}
		append(&ping.list, Part{time.tick, 0.5, "p"})
		sim.send_to(self, ping)
	}
}

@(command)
tell :: proc(text: string, list: [dynamic]i32, part: Part, suit: Suit, small: i8, heard: ^Heard, sender: sim.Sender) {
	heard.calls += 1
	heard.last = text
	heard.sender = sender
	heard.list = sim.clone(list)
	heard.part = part
	heard.suit = suit
	heard.small = small
}

@(command)
bump :: proc(by: i32, counter: ^Counter, _: sim.Owned) {counter.n += by * 1000}
@(command)
bump_twice :: proc(by: i32, counter: ^Counter, _: sim.Owned) {counter.n += by * 2000}
@(command)
bump_other :: proc(input: i32, counter: ^Counter, _: sim.Without(sim.Owned)) {counter.n += input * 1000}

// What the match has otherwise than Odin does, and what's only a number in it
Far_Flag :: enum {
	A = 5,
	B = 7,
	C = 30,
}

Late_Flag :: enum {
	Low  = 3,
	High = 9,
}

Wide :: enum i64 {
	Zero,
	One,
	Most = 2147483647,
}

Hp :: distinct i8
@(singleton)
Odd :: struct {
	far:           bit_set[Far_Flag],
	late:          bit_set[Late_Flag],
	held:          bit_set[Late_Flag;u16],
	wide:          Wide,
	big:           i64,
	input:         i32,
	small, medium: i64,
	hp:            i32,
	count:         i32,
	line:          string,
	near:          [2]Hp,
	seen:          [6]bool,
	large:         u64,
	vector:        [2]i32,
}

@(singleton)
Uneven :: struct {
	board:  [2][3]i32,
	deep:   [3][2][4]u8,
	named:  #sparse[Suit][2]i16,
	points: [4][3][2]f32,
	rows:   [dynamic][3][2]i32,
	sum:    i32,
}

@(on)
begin_uneven :: proc(_: sim.Early_Spawned, _: sim.With(Main), u: ^Uneven) {
	for i in 0 ..< 2 {
		for j in 0 ..< 3 do u.board[i][j] = i32(i * 10 + j)
	}
	for i in 0 ..< 3 {
		for j in 0 ..< 2 {
			for k in 0 ..< 4 do u.deep[i][j][k] = u8(i * 100 + j * 10 + k)
		}
	}
	for i in 0 ..< 4 {
		for j in 0 ..< 3 do u.points[i][j] = {f32(i), f32(j)}
	}
	u.named[.Spades] = {5, 6}
	append(&u.rows, [3][2]i32{{1, 2}, {3, 4}, {5, 6}})
}

@(command)
set_board :: proc(board: [2][3]i32, named: #sparse[Suit][2]i16, _: sim.Sender, u: ^Uneven) {
	u.board = board
	u.named = named
	u.sum = board[1][2] * 100 + board[0][1]
}

@(on)
begin_odd :: proc(_: sim.Early_Spawned, _: sim.With(Main), odd: ^Odd) {
	odd.far, odd.late, odd.held, odd.input = {.A, .C}, {.High}, {.Low}, 257
	sim.spawn(animator.Animated{speed = 2})
}

@(system)
look_at_odd :: proc(odd: ^Odd) {
	odd.seen = {.A in odd.far, .B in odd.far, .C in odd.far, .Low in odd.late, .High in odd.late, .High in odd.held}
}

@(command)
set_flags :: proc(
	far: bit_set[Far_Flag],
	late: bit_set[Late_Flag],
	held: bit_set[Late_Flag;u16],
	_: sim.Sender,
	odd: ^Odd,
) {
	odd.far, odd.late, odd.held = far, late, held
}

@(command)
set_wide :: proc(wide: Wide, _: sim.Sender, odd: ^Odd) {
	odd.wide = wide
	odd.count += 1
}

@(command, dev)
small_numbers :: proc(n: i8, medium: u16, hp: Hp, _: sim.Sender, odd: ^Odd) {
	odd.small, odd.medium, odd.hp = i64(n), i64(medium), i32(hp)
	odd.count += 1
}

@(command)
small_lists :: proc(near: [2]Hp, list: [dynamic]i16, _: sim.Sender, odd: ^Odd) {
	odd.near = near
	for n in list do odd.small += i64(n)
	odd.count += 1
}

Small_Or_Not :: union {
	i8,
	f32,
}

@(command)
small_inside :: proc(maybe: Maybe(i8), either: Small_Or_Not, _: sim.Sender, odd: ^Odd) {
	odd.small = i64(maybe.? or_else 50)
	odd.medium = i64(either.(i8) or_else 60)
	odd.count += 1
}

@(command, dev)
tell_line :: proc(line: string, _: sim.Sender, odd: ^Odd) {
	odd.line = line
	odd.count += 1
}

@(command, dev)
large_number :: proc(n: u64, _: sim.Sender, odd: ^Odd) {
	odd.large = n
	odd.count += 1
}

@(command, dev)
some_flags :: proc(far: bit_set[Far_Flag], _: sim.Sender, odd: ^Odd) {
	odd.far = far
	odd.count += 1
}

// The match has another name for the first: `event` is a word of its language
Flavor :: enum {
	event = 7,
	Event = 8,
	Good  = 9,
}

@(command, dev)
taste :: proc(flavor: Flavor, _: sim.Sender, odd: ^Odd) {
	odd.medium = i64(flavor)
	odd.count += 1
}

@(command, dev)
calc :: proc(_: sim.Sender, odd: ^Odd) {odd.count += 1}
@(command, dev)
some_vector :: proc(vector: [2]i32, _: sim.Sender, odd: ^Odd) {
	odd.vector = vector
	odd.count += 1
}

@(command, dev)
some_small :: proc(vector: [2]i16, _: sim.Sender, odd: ^Odd) {odd.count += i32(vector.x)}
@(command, dev)
mark_it :: proc(n: i8, counter: ^Counter, _: sim.Sender) {counter.n = 1000 + i32(n)}
@(command)
give :: proc(Values_give: i32, _: sim.Sender, odd: ^Odd) {odd.count += Values_give}

// A prefab as a value: which one the next spawn makes
@(component)
Enemy :: struct {
	rank: i32,
}

@(component)
Health :: struct {
	value: i32,
}

@(prefab)
Cub :: struct {
	enemy: Enemy,
}

@(prefab)
Wolf :: struct {
	enemy:  Enemy,
	health: Health,
}

@(prefab)
Bear :: struct {
	health: Health,
	enemy:  Enemy,
	cub:    Cub,
}

// Called otherwise in the match
@(prefab)
List :: struct {
	health: Health,
}

@(initial)
WOLF :: Wolf {
	enemy = {rank = 1},
	health = {value = 20},
}

@(initial)
BEAR :: Bear {
	enemy = {rank = 5},
	health = {value = 80},
}

Choice :: struct {
	which: sim.Prefab(Enemy),
	times: i32 `purr:"clamp=1..3"`,
}

@(singleton)
Order :: struct {
	what, other:                           sim.Prefab(Enemy),
	any:                                   sim.Prefab(Health),
	maybe:                                 Maybe(sim.Prefab(Enemy)),
	history:                               [dynamic]sim.Prefab(Enemy),
	two:                                   [2]sim.Prefab(Enemy),
	last, none:                            sim.Entity,
	wolves, bears, others, health, orders: i32,
	known, same:                           bool,
}

other_one :: proc(which: sim.Prefab(Enemy)) -> sim.Prefab(Enemy) {
	wolf := sim.prefab(Wolf, Enemy)
	if which == wolf do return sim.prefab(Bear, Enemy)
	return wolf if which != {} else {}
}

@(command)
choose :: proc(choice: Choice, any: sim.Prefab(Health) = {}, _: sim.Sender, order: ^Order) {
	order.what, order.any, order.other = choice.which, any, other_one(choice.which)
	order.two = {choice.which, sim.prefab(Wolf, Enemy)}
	order.maybe = choice.which
	order.same = order.two[0] == order.two[1]
	order.known = sim.prefab(Bear, Enemy) == choice.which
	append(&order.history, choice.which)
	switch {
	case choice.which == sim.prefab(Wolf, Enemy):
		order.wolves += 1
	case choice.which == sim.prefab(Bear, Enemy):
		order.bears += 1
	case:
		order.others += 1
	}
	order.none = sim.NONE
	for _ in 0 ..< choice.times {
		order.last = sim.spawn_chosen(choice.which, Health{value = 5})
		sim.spawn_chosen(order.any)
		order.orders += 1
	}
}

Speed :: distinct f32
STEPS :: 3
WIDE :: "a\u00a0é\tb\\" // A space that doesn't break
Reach :: struct {
	fine:  f64 `purr:"max=0.1"`,
	finer: f64 `purr:"max=0.9999999999999999"`,
	half:  f32 `purr:"max=1.0000000596046448"`,
	count: i32 `purr:"clamp=-2..2"`,
	list:  [dynamic]f32 `purr:"min=0,max=1"`,
	far:   [2]i32 `purr:"max=9"`,
	many:  i32 `purr:"clamp=10..1_000"`,
	some:  i32 `purr:"clamp=1_0..0x20"`,
}

@(singleton)
Asked :: struct {
	steps:            i32,
	speed:            Speed,
	name:             string,
	suit:             Suit,
	part:             Part,
	yes:              bool,
	tiny:             i8,
	maybe:            Maybe(i32),
	reach:            Reach,
	big:              u64,
	half:             f64,
	rank:             Maybe(Suit),
	wide:             string,
	none:             i32,
	there, not_there: Maybe(Zeros),
	below:            bool,
	nobody, somebody: Maybe(sim.Entity),
	few:              Maybe([2]u8),
	tags:             [3]i32,
	sums:             [4]i32,
}

Zeros :: struct {
	x: i32,
}

@(command)
ask :: proc(
	steps: i32 = STEPS,
	speed: Speed = 1.5,
	name := "none \"yet\"",
	suit := Suit.Spades,
	part: Part = {},
	yes := true,
	tiny: i8 = -4,
	maybe: Maybe(i32) = nil,
	reach: Reach,
	big: u64 = 1 << 63,
	half := 0.1,
	rank: Maybe(Suit) = Suit.Hearts,
	wide := WIDE,
	none: [dynamic]i32 = nil,
	there: Maybe(Zeros) = Zeros{},
	not_there: Maybe(Zeros) = {},
	below: f64 = -0.0,
	nobody: Maybe(sim.Entity) = {},
	somebody: Maybe(sim.Entity) = sim.Entity{},
	few: Maybe([2]u8) = [2]u8{},
	tagged: Maybe(Mb_U) = i32{},
	plain: Mb_U = Mb_P{},
	empty: Maybe(Mb_U) = Mb_U{},
	three: Mb_U = 3,
	four: Maybe(Mb_U) = i32(4),
	named: Mb_U = Mb_E.B,
	wider: Mc_FF = 1.5,
	_: sim.Sender,
	asked: ^Asked,
) {
	asked^ = {
		steps,
		speed,
		name,
		suit,
		part,
		yes,
		tiny,
		maybe,
		{reach.fine, reach.finer, reach.half, reach.count, sim.clone(reach.list), reach.far, reach.many, reach.some},
		big,
		half,
		rank,
		wide,
		i32(len(none)),
		there,
		not_there,
		1 / below < 0,
		nobody,
		somebody,
		few,
		{mb_hu(tagged.? or_else Mb_E.A), mb_hu(plain), mb_hu(empty.? or_else Mb_E.A)},
		{mb_hu(three), mb_hu(four.? or_else Mb_E.A), mb_hu(named), mc_ff(wider)},
	}
}

// A singleton as a whole: read, kept, compared, given back, put in place of another and begun anew
@(singleton)
Round :: struct {
	a, b:   i32,
	name:   string,
	list:   [dynamic]i32,
	part:   Part,
	two:    [2]Part,
	shape:  Shape,
	random: sim.Random,
	work:   sim.Task,
	maybe:  Maybe(i32),
	counts: [Small]i32,
}

@(initial)
ROUND :: Round {
	a    = 7,
	b    = 9,
	name = "first",
}

@(singleton)
Plain :: struct {
	a, b: i32,
	v:    [2]f32,
	text: string,
}

@(initial)
PLAIN :: Plain {
	a = 1,
	b = 2,
}

@(singleton)
Told :: struct {
	stage: i32,
	notes: [dynamic]i32,
}

FIVE :: Plain {
	a    = 5,
	text = "five",
}

sum_of :: proc(plain: Plain) -> i32 {return plain.a * 10 + plain.b}
swapped :: proc(plain: Plain) -> Plain {return {a = plain.b, b = plain.a, v = plain.v, text = plain.text}}
raise :: proc(plain: ^Plain, by: i32) {
	plain.a += by
	plain.b += by
}

begin_anew :: proc(plain: ^Plain) {plain^ = {}}
kept_and_raised :: proc(plain: Plain) -> i32 {
	copy := plain
	raise(&copy, 100)
	return sum_of(copy)
}

@(task)
later :: proc(plain: ^Plain) {
	sim.wait_ticks(2)
	was := plain^
	plain^ = {
		a = was.a + 1000,
		b = was.b,
	}
}

@(command)
whole :: proc(stage: i32, _: sim.Sender, plain: ^Plain, round: ^Round, told: ^Told) {
	switch stage {
	case 1:
		append(&told.notes, sum_of(plain^), round.a, round.b)
		plain^ = {
			a = plain.b,
			b = plain.a,
		} // Both are read before either is changed
		append(&told.notes, sum_of(plain^))
		plain^ = swapped(plain^)
		append(&told.notes, sum_of(plain^))
		was := plain^
		raise(plain, 1)
		append(&told.notes, sum_of(was), sum_of(plain^), i32(was == plain^), i32(was == {a = 1, b = 2}))
		raise(&was, 1)
		append(&told.notes, i32(was == plain^), kept_and_raised(plain^), kept_and_raised(was), sum_of(plain^))
		plain^ = FIVE
		append(&told.notes, sum_of(plain^), sim.char_count(plain.text))
		p := plain
		p^ = was if told.stage == 0 else FIVE
		append(&told.notes, sum_of(p^))
		begin_anew(p)
		append(&told.notes, sum_of(plain^), i32(plain^ == {}))
		plain^ = PLAIN
		append(&told.notes, sum_of(plain^))
	case 2:
		append(&round.list, 1, 2, 3)
		round.name = "second"
		round.two[1] = {4, 0.5, "x"}
		round.shape = f32(2)
		round.counts[.Two] = 8
		round.random = sim.random_seeded(5)
		round.work = sim.start(waiting)
		other := Round {
			a      = round.a,
			name   = round.name,
			list   = sim.clone(round.list),
			two    = round.two,
			shape  = round.shape,
			random = round.random,
			work   = round.work,
			counts = round.counts,
		}
		append(&round.list, 4)
		append(&told.notes, i32(len(other.list)), i32(len(round.list)), other.two[1].id, other.counts[.Two])
		round^ = {
			a      = other.a,
			name   = other.name,
			list   = sim.clone(other.list),
			two    = other.two,
			shape  = other.shape,
			random = other.random,
			work   = other.work,
			counts = other.counts,
		}
		append(&told.notes, i32(len(round.list)), round.counts[.Two])
	case 3:
		round^ = {
			b = 3,
		}
	case 4:
		round^ = {}
	case 6:
		round^ = ROUND
	case 5:
		sim.start(later, plain)
	}
	told.stage = stage
}

// The same as a match and as ordinary Odin
Base :: struct {
	x, y: i32,
}

@(singleton)
Board :: struct {
	using base: Base,
	l:          [dynamic]i32,
	g:          sim.Grid2(i32),
	u:          union {
		i32,
		f32,
	},
	m:          map[i32]i32,
	arr:        [2]Base,
}

@(singleton)
Score :: struct {
	using base: Base,
	z:          i32,
	v:          [3]f32,
}

@(singleton)
Written :: struct {
	out: [dynamic]i32,
}

pick :: proc(a, b: Score, c: bool) -> Score {return a if c else b}
twice :: proc(v: $T) -> T {return v}
copy_to :: proc(to: ^$A, from: A) {to^ = from}
two :: proc(t: Score) -> (Score, i32) {return {z = t.z + 1}, 7}
@(singleton)
Gaps :: struct {
	a: i32,
	_: i32,
	b: i32,
}

@(initial)
GAPS :: Gaps {
	a = 3,
	b = 4,
}

gaps_of :: proc(a, b: Gaps) -> i32 {return a.a * 10 + b.a}
hit :: proc(base: ^Base) {base.x += 5}
@(system)
write_them :: proc(s: ^Board, t: ^Score, gaps: ^Gaps, chosen: ^Mc_Kept, log: ^Written, time: sim.Time) {
	if len(log.out) > 0 do return
	p := &t.x
	t^ = {
		base = {1, 2},
		z    = 3,
		v    = {1, 2, 3},
	}
	append(&log.out, p^)
	q := &t.base
	t^ = {
		base = {t.y, t.x},
		z    = t.z,
	}
	append(&log.out, p^, q.y, t.z, i32(t.v.x))
	t^ = twice(t^)
	n: i32
	t^, n = two(t^)
	append(&log.out, t.z, n)
	other := Score {
		z = 50,
	}
	t^ = pick(t^, other, false)
	append(&log.out, t.z)
	copy_to(t, other)
	copy_to(&other, Score{z = 4})
	other, t^ = t^, other
	append(&log.out, t.z, other.z)
	for i in 0 ..< 2 {
		t^ = {
			z = t.z + i32(i),
		}
	}
	append(&log.out, t.z)
	list := [2]Score{t^, other}
	append(&log.out, list[0].z, list[1].z)
	append(&s.l, 1, 2)
	s.g = sim.grid2(2, 2, i32)
	s.m[3] = 4
	s.u = i32(5)
	s.arr[1] = {7, 8}
	s^ = {
		g    = sim.grid2(s.arr[1].x, 3, i32),
		l    = sim.clone(s.l),
		base = {4, s.arr[1].y},
	}
	append(&log.out, s.g.size.x, s.g.size.y, i32(len(s.l)), i32(len(s.m)), s.x, s.y, s.arr[1].x, i32(s.u == nil))
	s^ = {}
	append(&log.out, i32(len(s.l)), i32(len(s.m)), sim.cell(s.g, {1, 1}), s.arr[1].y, i32(s.u == nil))
	if w := t^; w.z > 0 do append(&log.out, w.z)
	switch t^ == other {
	case true:
		append(&log.out, 1)
	case:
		append(&log.out, 2)
	}
	maybe: Maybe(Score) = t^
	append(&log.out, maybe.?.z)
	first, other_gaps := gaps^, Gaps {
			a = 9,
		}
	append(&log.out, gaps_of(gaps^, other_gaps), gaps_of(other_gaps, gaps^)) // Each has a procedure of its own
	gaps^ = {}
	append(&log.out, first.a, first.b, gaps.a, gaps.b)
	before := t.x
	hit(t) // By way of its `using` field
	was := t^
	hit(&was)
	append(&log.out, t.x - before, was.x - before)
	try_maybes(&log.out)
	try_choices(&log.out, chosen)
}

// Nothing, and a zero that's there, wherever a Maybe or a union goes
Mb_P :: struct {
	x: i32,
}

Mb_E :: enum {
	A,
	B,
}

Mb_F :: bit_set[Mb_E]
Mb_U :: union {
	i32,
	Mb_P,
	Mb_E,
}

Mb_D :: distinct i32
Mb_H :: struct {
	a: Maybe(i32),
	b: Maybe(Mb_P),
	u: Mb_U,
	e: Maybe(Mb_E),
	n: i32,
}

Mb_All :: struct {
	a: Maybe(i32),
	b: Maybe(Mb_P),
	u: Mb_U,
	h: Mb_H,
	m: map[i32]Mb_H,
	l: [dynamic]Mb_H,
}

@(singleton)
Mb_Kept :: struct {
	h: Mb_H,
	b: Maybe(Mb_P),
}

@(initial)
MB_KEPT :: Mb_Kept {
	h = {a = i32{}, b = {}},
	b = Mb_P{},
}

mb_hm :: proc(v: Maybe($X)) -> i32 {return 1 if v != nil else 0}
mb_hu :: proc(v: Mb_U) -> i32 {
	switch x in v {
	case i32:
		return 1 + x * 10
	case Mb_P:
		return 2 + x.x * 10
	case Mb_E:
		return 3
	case:
		return 0
	}
	return -1
}

mb_r1 :: proc(k: i32) -> Maybe(Mb_P) {
	if k == 0 do return {}
	if k == 1 do return Mb_P{}
	if k == 2 do return nil
	return Mb_P{3}
}

mb_r2 :: proc(k: i32) -> (v: Maybe(i32), u: Mb_U) {
	if k == 0 do return
	if k == 1 do return {}, {}
	if k == 2 do return 0, i32(0)
	return i32{}, Mb_P{}
}

mb_r3 :: proc(k: i32) -> Mb_U {return {} if k == 0 else Mb_P{} if k == 1 else i32(0)}
mb_wh :: proc(h: Mb_H) -> i32 {return mb_hm(h.a) * 1000 + mb_hm(h.b) * 100 + mb_hu(h.u) * 10 + mb_hm(h.e)}
try_maybes :: proc(o: ^[dynamic]i32) {
	s: Mb_All
	append(o, mb_hm(s.a), mb_hu(s.u))
	for k in i32(0) ..< 4 {
		v, u := mb_r2(k)
		append(o, mb_hm(mb_r1(k)), mb_hm(v), mb_hu(u), mb_hu(mb_r3(k)))
	}
	c := len(o) > 0
	x: Maybe(i32) = {} if c else 4
	append(o, mb_hm(x))
	x = 4 if c else {}
	append(o, mb_hm(x))
	x = 0
	append(o, mb_hm(x), x.? or_else 9)
	x = nil if c else 1
	append(o, mb_hm(x))
	x = i32{} if c else i32(4)
	append(o, mb_hm(x))
	y: Maybe(Mb_P)
	append(o, mb_hm(y))
	y = Mb_P{}
	append(o, mb_hm(y), y.?.x)
	y = {}
	append(o, mb_hm(y))
	y = Mb_P{2}
	z, ok := y.?
	append(o, z.x, i32(ok))
	y = Mb_P{} if c else {}
	append(o, mb_hm(y))
	y = {} if c else Mb_P{}
	append(o, mb_hm(y))
	y = Mb_P{} if !c else {}
	append(o, mb_hm(y))
	append(o, mb_hm(Maybe(Mb_P)(Mb_P{}) if c else {}), mb_hu({} if c else 3), mb_hu(Mb_E.B if c else {}))
	u: Mb_U
	append(o, mb_hu(u))
	u = Mb_P{}
	append(o, mb_hu(u))
	u = {}
	append(o, mb_hu(u))
	u = Mb_E.A
	append(o, mb_hu(u))
	u = Mb_E{}
	append(o, mb_hu(u))
	u = 7
	append(o, mb_hu(u))
	u = nil
	append(o, mb_hu(u))
	u = i32{}
	append(o, mb_hu(u))
	e: Maybe(Mb_E) = Mb_E{}
	append(o, mb_hm(e))
	e = {}
	append(o, mb_hm(e))
	e = .A
	append(o, mb_hm(e))
	f: Maybe(Mb_F) = Mb_F{}
	append(o, mb_hm(f))
	f = {}
	append(o, mb_hm(f))
	f = Mb_F{.A}
	append(o, mb_hm(f))
	str: Maybe(string) = ""
	append(o, mb_hm(str))
	str = {}
	append(o, mb_hm(str))
	str = string{}
	append(o, mb_hm(str))
	bo: Maybe(bool) = false
	append(o, mb_hm(bo))
	bo = {}
	append(o, mb_hm(bo))
	bo = bool{}
	append(o, mb_hm(bo))
	d: Maybe(Mb_D) = Mb_D{}
	append(o, mb_hm(d))
	d = Mb_D(0)
	append(o, mb_hm(d))
	d = {}
	append(o, mb_hm(d))
	fl: Maybe(f32) = 0
	append(o, mb_hm(fl))
	fl = f32{}
	append(o, mb_hm(fl))
	fl = {}
	append(o, mb_hm(fl))
	lo: Maybe(i64) = 0
	append(o, mb_hm(lo))
	lo = {}
	append(o, mb_hm(lo))
	ve: Maybe([2]f32) = [2]f32{}
	append(o, mb_hm(ve))
	ve = {}
	append(o, mb_hm(ve))
	ve = 0
	append(o, mb_hm(ve))
	ar: Maybe([5]i32) = [5]i32{}
	append(o, mb_hm(ar))
	ar = {}
	append(o, mb_hm(ar))
	q: Maybe(quaternion128) = quaternion128{}
	append(o, mb_hm(q))
	q = {}
	append(o, mb_hm(q))
	m: Maybe(matrix[2, 2]f32) = matrix[2, 2]f32{}
	append(o, mb_hm(m))
	m = {}
	append(o, mb_hm(m))
	h := Mb_H{}
	append(o, mb_wh(h))
	h = {
		a = {},
		b = Mb_P{},
		u = {},
		e = Mb_E{},
	}
	append(o, mb_wh(h))
	h = {
		a = 0,
		b = {},
		u = Mb_P{},
		e = {},
	}
	append(o, mb_wh(h))
	h.a = {}
	h.b = Mb_P{}
	h.u = {}
	append(o, mb_wh(h))
	h = {}
	append(o, mb_wh(h))
	append(&s.l, Mb_H{}, Mb_H{a = 0}, h)
	s.l[1].a = {}
	s.l[2].b = Mb_P{}
	append(o, mb_wh(s.l[0]), mb_wh(s.l[1]), mb_wh(s.l[2]))
	s.l[2] = {}
	append(o, mb_wh(s.l[2]))
	s.m[1] = {
		a = 0,
	}
	append(o, mb_wh(s.m[1]))
	s.m[1] = {}
	append(o, mb_wh(s.m[1]), mb_wh(s.m[7]))
	s.h = {
		e = .B,
	}
	append(o, mb_wh(s.h))
	s.h = {}
	append(o, mb_wh(s.h))
	p := &s.h.a
	p^ = 0
	append(o, mb_hm(s.h.a))
	p^ = {}
	append(o, mb_hm(s.h.a))
	pu := &s.u
	pu^ = Mb_P{}
	append(o, mb_hu(s.u))
	pu^ = {}
	append(o, mb_hu(s.u))
	a1, a2: Maybe(i32) = {}, 0
	append(o, mb_hm(a1), mb_hm(a2))
	a1, a2 = a2, a1
	append(o, mb_hm(a1), mb_hm(a2))
	a1, a2 = {}, i32{}
	append(o, mb_hm(a1), mb_hm(a2))
	if v, got := a2.?; got do append(o, v + 100)
	if v, got := a1.?; !got do append(o, v + 200)
	switch v in a2 {
	case i32:
		append(o, v + 300)
	case:
		append(o, 400)
	}
	append(
		o,
		i32(a1 == nil),
		i32(a2 != nil),
		i32(u == nil),
		i32(mb_hm(Maybe(Mb_P){})),
		mb_hm(Maybe(Mb_P)(Mb_P{})),
		mb_hu(Mb_U{}),
		mb_hu(Mb_U(Mb_P{})),
		mb_hu({}),
	)
	en: Maybe(sim.Entity) = sim.NONE
	append(o, mb_hm(en))
	en = {}
	append(o, mb_hm(en))
	en = sim.Entity{}
	append(o, mb_hm(en))
	en = nil
	append(o, mb_hm(en))
}

// Which variant a number becomes, choices of zeros and of arrays, and Maybes changed through a pointer
Mc_FI :: union {
	f32,
	i32,
}

Mc_IF :: union {
	i32,
	f32,
}

Mc_BI :: union {
	u8,
	i32,
}

Mc_FF :: union {
	f32,
	f64,
}

Mc_IR :: union {
	i32,
	rune,
}

Mc_VS :: union {
	[2]f32,
	string,
}

Mc_VV :: union {
	[2]i32,
	[3]f32,
}

Mc_IU :: union {
	int,
	u64,
}

Mc_Line :: struct {
	line: i32,
	x:    i32,
}

Mc_H :: struct {
	m: Maybe(i32),
	p: Maybe(Mb_P),
	n: i32,
}

@(singleton)
Mc_Kept :: struct {
	h: Mc_H,
	q: Maybe(i32),
	n: i32,
	u: Maybe(Mb_U),
	l: [dynamic]Mc_H,
}

@(initial)
MC_KEPT :: Mc_Kept {
	u = Mb_U{},
}

mc_fi :: proc(v: Mc_FI) -> i32 {
	switch x in v {
	case f32:
		return 1
	case i32:
		return 2
	}
	return 0
}

mc_if :: proc(v: Mc_IF) -> i32 {
	switch x in v {
	case i32:
		return 1
	case f32:
		return 2
	}
	return 0
}

mc_bi :: proc(v: Mc_BI) -> i32 {
	switch x in v {
	case u8:
		return 1
	case i32:
		return 2
	}
	return 0
}

mc_ff :: proc(v: Mc_FF) -> i32 {
	switch x in v {
	case f32:
		return 1
	case f64:
		return 2
	}
	return 0
}

mc_ir :: proc(v: Mc_IR) -> i32 {
	switch x in v {
	case i32:
		return 1
	case rune:
		return 2
	}
	return 0
}

mc_vs :: proc(v: Mc_VS) -> i32 {
	switch x in v {
	case [2]f32:
		return i32(x.y)
	case string:
		return 2
	}
	return 0
}

mc_vv :: proc(v: Mc_VV) -> i32 {
	switch x in v {
	case [2]i32:
		return x.y
	case [3]f32:
		return 10 * i32(x.z)
	}
	return 0
}

mc_iu :: proc(v: Mc_IU) -> i32 {
	switch x in v {
	case int:
		return 1
	case u64:
		return 2
	}
	return 0
}

mc_or :: proc(v: Maybe(i32)) -> i32 {return v.? or_else -1}
mc_reset :: proc(p: ^Maybe(i32)) {p^ = {}}
mc_give :: proc(p: ^Maybe($X), v: X, n: ^i32) -> i32 {
	p^ = v
	n^ += 1
	return n^
}

mc_deeper :: proc(h: ^Mc_H) {
	mc_reset(&h.m)
	mc_give(&h.p, Mb_P{4}, &h.n)
}

mc_bump :: proc(n: ^i32) -> bool {
	n^ += 1
	return n^ > 0
}

MC_ZERO: Maybe(Mb_U) : Mb_U{}
MC_THREE: Maybe(i32) : 3
try_choices :: proc(o: ^[dynamic]i32, s: ^Mc_Kept) {
	c := len(o) > 0
	append(o, mb_hm(s.u))
	s.u = {}
	append(o, mb_hm(s.u))
	append(
		o,
		mc_fi(3),
		mc_fi(3.0),
		mc_fi(1.5),
		mc_fi(3 if c else f32(1.5)),
		mc_if(3),
		mc_if(3.0),
		mc_if(1.5 if c else 3),
		mc_bi(500),
		mc_bi(500 if c else 700),
	)
	append(o, mc_ff(1.5), mc_ir('a'), mc_vs(3), mc_vs("a"))
	h := Mc_H {
		m = 7,
	}
	mc_reset(&h.m)
	append(o, mb_hm(h.m), mc_give(&h.m, 5, &h.n), h.m.? or_else 9, h.n)
	mc_deeper(&h)
	append(o, mb_hm(h.m), h.p.?.x, h.n)
	append(o, mc_give(&s.q, 3, &s.h.n), s.q.? or_else 9, s.h.n)
	mc_reset(&s.q)
	append(o, mb_hm(s.q))
	append(&s.l, Mc_H{})
	append(o, mc_give(&s.l[0].m, 3, &s.n), s.l[0].m.? or_else 9)
	r := &s.h.p
	r^ = Mb_P{8}
	append(o, mc_give(r, Mb_P{6}, &s.n), s.h.p.?.x)
	y: Mb_U = {} if c else nil
	append(o, mb_hu(y))
	y = Mb_P{} if mc_bump(&s.n) else Mb_P{}
	append(o, mb_hu(y), s.n)
	e: Maybe(sim.Entity) = sim.Entity{} if c else sim.Entity{}
	append(o, mb_hm(e))
	for i in i32(0) ..< 2 {
		a: Maybe([5]i32) = [5]i32{1, 2, 3, 4, 5} if i == 0 else [5]i32{}
		b := a.?
		append(o, b[0], b[4])
		d := [5]i32{} if i == 0 else [5]i32{5, 4, 3, 2, 1}
		append(o, d[0], d[4])
	}
	k := MC_THREE
	append(o, mb_hm(MC_ZERO), i32(MC_ZERO != nil), mb_hm(MC_THREE), k.? or_else 9)
	KEPT: Maybe(i32) : 7
	ALIAS :: MC_THREE
	ZERO_HERE: Maybe(i32) : i32{}
	k = KEPT
	append(o, k.? or_else 9, mb_hm(ALIAS), mb_hm(ZERO_HERE), i32(KEPT != nil))
	k = ALIAS
	append(o, k.? or_else 9)
	turns: i32
	for i in 0 ..< mc_or(MC_THREE) do turns += i + 1
	for i in 0 ..< mc_or(KEPT) do turns += 10
	append(o, turns)
	one := u32(1)
	append(
		o,
		mc_vv(3),
		mc_vv(3.0),
		mc_iu(9223372036854775808),
		mc_iu(3),
		mc_fi(1 << one),
		mc_fi((1 << one) + 2),
		mc_fi(7 / 2),
		mc_fi(7.0 / 2.0),
		mc_fi(2 * 3 + 1),
	)
	lines: [dynamic]Mc_Line
	append(&lines, Mc_Line{}, {line = 42, x = 13})
	append(o, i32(len(lines)))
	l: [dynamic]Mb_U
	defer delete(l)
	append(&l, i32(3), Mb_U{})
	append(o, i32(len(l)))
	append(&l, 1, 2, {})
	append(o, i32(len(l)))
	append(&l, {})
	append(o, i32(len(l)))
}

// Text and lists inside what an array holds, as a command brings them
Seat :: struct {
	name:  string,
	tags:  [dynamic]i32,
	n:     i32,
	spare: Maybe(string),
}

Name_Or_Number :: union {
	string,
	i32,
	Seat,
}

@(singleton)
Seated :: struct {
	grid:  [2][2]string,
	seats: [2]Seat,
	line:  string,
	count: i32,
}

@(command)
seat_people :: proc(
	grid: [2][2]string,
	seats: [2]Seat,
	lists: [3][dynamic]i32,
	any: [4]Name_Or_Number,
	few: Maybe([2]Seat),
	by_suit: #sparse[Suit]Seat,
	_: sim.Sender,
	seated: ^Seated,
) {
	seated.count += 1
	seated.grid = grid
	for seat, i in seats {
		seated.seats[i] = Seat {
			name  = seat.name,
			tags  = sim.clone(seat.tags),
			n     = seat.n,
			spare = seat.spare,
		}
	}
	line := ""
	for row in grid {
		for name in row do line = sim.format("%s%s,", line, name)
	}
	for seat in seats do line = sim.format("%s %s", line, seat_line(seat))
	for list in lists {
		line = sim.format("%s [", line)
		for n in list do line = sim.format("%s%d,", line, n)
		line = sim.format("%s]", line)
	}
	for one in any {
		switch v in one {
		case string:
			line = sim.format("%s text %s", line, v)
		case i32:
			line = sim.format("%s number %d", line, v)
		case Seat:
			line = sim.format("%s seat %s", line, seat_line(v))
		case:
			line = sim.format("%s nothing", line)
		}
	}
	if few != nil {
		for seat in few.? do line = sim.format("%s few %s", line, seat_line(seat))
	}
	line = sim.format("%s clubs %s", line, seat_line(by_suit[.Clubs]))
	seated.line = line
}

seat_line :: proc(seat: Seat) -> string {
	line := sim.format("%s/%d/%s", seat.name, seat.n, seat.spare.? or_else "-")
	for tag in seat.tags do line = sim.format("%s/%d", line, tag)
	return line
}

// A union whose value is of another type every few ticks, as a view sees it between two of them
Mood :: union {
	f32,
	[2]f32,
}

@(component)
Moody :: struct {
	mood: Mood,
}

@(on)
begin_moody :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {sim.spawn(Moody{mood = f32(100)})}
@(system)
change_moods :: proc(time: sim.Time, moody: ^Moody) {
	turn := time.tick % 16
	switch {
	case turn == 0:
		moody.mood = f32(100)
	case turn == 8:
		moody.mood = [2]f32{200, 300}
	case turn < 8:
		if heat, ok := moody.mood.(f32); ok do moody.mood = heat + 1
	case:
		if at, ok := moody.mood.([2]f32); ok do moody.mood = at + 1
	}
}
