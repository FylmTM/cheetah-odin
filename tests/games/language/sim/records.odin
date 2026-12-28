package language

import "cheetah:sim"

// Constants with slices in them, tables of them, and files

Cost :: struct {
	what:   Good,
	amount: i32,
}

Good :: enum {
	Wood,
	Iron,
	Sword,
	Cart,
}

Recipe :: struct {
	name:  string,
	costs: []Cost,
	tags:  []string,
	steps: []Stage_Step,
	place: [2]f32,
	first: Cost,
}

Stage_Step :: struct {
	says:  string,
	times: []f32,
	after: []Stage_Step,
}

NAILS :: Cost{.Iron, 3}
SWORD :: Recipe {
	name  = "sword",
	costs = {{.Iron, 2}, {what = .Wood}},
	tags  = {"sharp", ""},
	place = {1, 2},
	first = NAILS,
}

@(rodata)
RECIPES := [Good]Recipe {
	.Wood = {},
	.Iron = {
		name  = "iron",
		steps = {
			{says = "dig", times = {0.5, 1.5}},
			{says = "melt", after = {{says = "cool"}, {says = "hit", times = {9}}}},
		},
	},
	.Sword = SWORD,
	.Cart = {name = "cart", costs = {NAILS, {.Wood, 20}}, tags = {"wheels"}},
}

PRIMES :: []i32{2, 3, 5, 7}
@(rodata)
SQUARES := []i32{1, 4, 9}
WORDS :: []string{"one", "", "three"}
POINTS :: [][2]f32{{1, 2}, {3, 4}}
COSTS :: []Cost{NAILS, {amount = 8}}
@(rodata)
KEPT := COSTS
// What may not be there
Offer :: struct {
	name:  string,
	tags:  []string,
	price: Maybe(i32),
	place: Maybe([2]f32),
	sign:  Maybe(string),
	good:  Maybe(Good),
	open:  Maybe(bool),
	cost:  Maybe(Cost),
	marks: Maybe([3]i32),
	twice: i32,
	later: Later,
}

Later :: struct {
	worth: i32,
	half:  Maybe(f32),
	says:  []string,
}

SALE :: Offer {
	name  = "sale",
	price = 0,
	sign  = "",
	open  = false,
	good  = .Wood,
	twice = LATE.worth * 2,
	later = LATE,
}

LATE :: Later {
	worth = 21,
	half  = 0.5,
	says  = {"late"},
}

@(rodata)
OFFERS := []Offer {
	{},
	{
		name  = "all",
		tags  = {"a", "b"},
		price = 7,
		place = [2]f32{1, 2},
		sign  = "here",
		good  = .Cart,
		open  = true,
		cost  = Cost{.Sword, 4},
		marks = [3]i32{4, 5, 6},
	},
	SALE,
	{name = "none", price = nil, cost = NAILS, later = {half = 0}},
}

// Rows made of what other rows have, of fields and types declared before and after
Blend :: struct {
	sum:        i32,
	from:       string,
	inside:     i32,
	first:      i32,
	none:       i32,
	whole:      Tone,
	tags:       []string,
	maybe:      Maybe(i32),
	using tone: Tone,
	costs:      []Cost,
}

Tone :: struct {
	dark, light: i32,
}

RED :: Blend {
	sum   = 1,
	tone  = {5, 6},
	costs = {{.Iron, 30}, {.Wood, 40}},
	maybe = 8,
	tags  = {"red", "warm"},
}

PINK :: Blend {
	sum    = RED.light + RED.tone.dark * 10,
	from   = RED.tags[1],
	inside = RED.costs[1].amount,
	first  = SWORD.costs[0].amount,
	none   = RED.none + LATE.worth,
	whole  = RED.tone,
	tags   = RED.tags,
	maybe  = RED.maybe,
	costs  = RED.costs,
}

@(rodata)
BLENDS := [3]Blend{RED, PINK, SEVERAL[1]}
SEVERAL :: []Blend{{maybe = 3}, {sum = SQUARED[.Sword] + LATER_ONES[1].worth, tone = {dark = 2}}}
SQUARED :: [Good]i32 {
	.Wood  = 1,
	.Iron  = 4,
	.Sword = 9,
	.Cart  = 16,
}

LATER_ONES :: [2]Later{LATE, {worth = 1000}}
blends :: proc(out: ^Out) {
	for b in BLENDS {
		say(out, "sum", b.sum)
		say(out, "from", b.from)
		say(out, "inside", b.inside)
		say(out, "first", b.first)
		say(out, "none", b.none)
		say(out, "whole", b.whole.dark + b.whole.light * 10)
		say(out, "tags", i32(len(b.tags)))
		say(out, "maybe", b.maybe.? or_else -1)
		say(out, "dark", b.dark)
		say(out, "costs", worth(b.costs))
	}
}

offers :: proc(out: ^Out) {
	for o, i in OFFERS {
		say(out, "offer", o.name)
		say(out, "tags", i32(len(o.tags)))
		say(out, "price", o.price.? or_else -1)
		if price, ok := o.price.?; ok do say(out, "priced", price)
		if place, ok := o.place.?; ok do say(out, "place", place.x + place.y * 10)
		say(out, "sign", o.sign.? or_else "no sign")
		say(out, "sold", i32(o.good.? or_else .Iron))
		say(out, "open", o.open == nil)
		say(out, "open", o.open.? or_else true)
		if cost, ok := o.cost.?; ok {
			say(out, "cost", cost.amount)
			say(out, "cost of", i32(cost.what))
		}
		if marks, ok := o.marks.?; ok {
			for m in marks do say(out, "mark", m)
		}
		say(out, "twice", o.twice)
		say(out, "half", o.later.half.? or_else 9)
		say(out, "later", i32(len(o.later.says)) + o.later.worth + i32(i))
	}
	one := OFFERS[1]
	price := one.price
	price = (price.? or_else 0) + 1
	say(out, "raised", price.? or_else 0)
	say(out, "kept", one.price.? or_else 0)
	sale := SALE
	say(out, "sale", sale.price.? or_else 5)
}

NOTES :: #load("notes.txt", string)
BYTES :: #load("bytes.bin")

worth :: proc(costs: []Cost) -> (n: i32) {
	for c in costs do n += c.amount
	return
}

recipe_name :: proc(r: Recipe) -> string {return r.name if r.name != "" else "nothing"}
pick :: proc(sharp: bool) -> Recipe {return SWORD if sharp else RECIPES[.Cart]}

records :: proc(out: ^Out) {
	for r, good in RECIPES {
		say(out, "recipe", recipe_name(r))
		say(out, "good", i32(good))
		say(out, "costs", worth(r.costs))
		say(out, "many", i32(len(r.costs) * 100 + len(r.tags) * 10 + len(r.steps)))
		say(out, "x", r.place.x)
		say(out, "first", r.first.amount)
		for tag, i in r.tags {
			say(out, "tag", tag)
			say(out, "at", i32(i))
		}
		for step in r.steps {
			say(out, "says", step.says)
			say(out, "times", sum(step.times))
			for next in step.after do say(out, "after", next.says)
		}
	}
	good := Good.Iron
	r := RECIPES[good]
	i := 1
	say(out, "indexed", r.steps[i].after[i].times[0])
	r = pick(true)
	say(out, "picked", r.name)
	r = pick(false)
	say(out, "picked", r.costs[i].amount)
	say(out, "constant", SWORD.costs[0].amount)
	say(out, "primes", sum(PRIMES))
	say(out, "primes", PRIMES[2])
	say(out, "squares", sum(SQUARES) + SQUARES[i])
	say(out, "kept", worth(KEPT) + KEPT[i].amount)
	say(out, "words", i32(len(WORDS)))
	for w in WORDS do say(out, "word", w)
	for p in POINTS do say(out, "point", p.x * p.y)
	{
		NEAR :: []i32{10, 20}
		HERE :: Recipe {
			name = "here",
			tags = {"t"},
		}
		say(out, "near", sum(NEAR))
		say(out, "here", HERE.tags[0])
	}
	offers(out)
	blends(out)
	say(out, "notes", NOTES)
	say(out, "notes", sim.index_of(NOTES, "second"))
	n: i32
	for b in BYTES do n = n * 3 + i32(b)
	say(out, "bytes", n)
	say(out, "bytes", i32(len(BYTES)))
}
