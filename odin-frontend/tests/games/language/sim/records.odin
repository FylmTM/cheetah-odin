package language

import "cheetah:sim"

// Constants with slices in them, tables of them, and files

Cost :: struct { what: Good, amount: i32 }
Good :: enum { Wood, Iron, Sword, Cart }
Recipe :: struct { name: string, costs: []Cost, tags: []string, steps: []Stage_Step, place: [2]f32, first: Cost }
Stage_Step :: struct { says: string, times: []f32, after: []Stage_Step }

NAILS :: Cost{.Iron, 3}
SWORD :: Recipe{name = "sword", costs = {{.Iron, 2}, {what = .Wood}}, tags = {"sharp", ""}, place = {1, 2}, first = NAILS}
@(rodata) RECIPES := [Good]Recipe{
	.Wood = {},
	.Iron = {name = "iron", steps = {{says = "dig", times = {0.5, 1.5}}, {says = "melt", after = {{says = "cool"}, {says = "hit", times = {9}}}}}},
	.Sword = SWORD,
	.Cart = {name = "cart", costs = {NAILS, {.Wood, 20}}, tags = {"wheels"}},
}
PRIMES :: []i32{2, 3, 5, 7}
@(rodata) SQUARES := []i32{1, 4, 9}
WORDS :: []string{"one", "", "three"}
POINTS :: [][2]f32{{1, 2}, {3, 4}}
COSTS :: []Cost{NAILS, {amount = 8}}
@(rodata) KEPT := COSTS
NOTES :: #load("notes.txt", string)
BYTES :: #load("bytes.bin")

worth :: proc(costs: []Cost) -> (n: i32) { for c in costs do n += c.amount; return }

recipe_name :: proc(r: Recipe) -> string { return r.name if r.name != "" else "nothing" }
pick :: proc(sharp: bool) -> Recipe { return SWORD if sharp else RECIPES[.Cart] }

records :: proc(out: ^Out) {
	for r, good in RECIPES {
		say(out, "recipe", recipe_name(r))
		say(out, "good", i32(good))
		say(out, "costs", worth(r.costs))
		say(out, "many", i32(len(r.costs) * 100 + len(r.tags) * 10 + len(r.steps)))
		say(out, "x", r.place.x)
		say(out, "first", r.first.amount)
		for tag, i in r.tags { say(out, "tag", tag); say(out, "at", i32(i)) }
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
		HERE :: Recipe{name = "here", tags = {"t"}}
		say(out, "near", sum(NEAR))
		say(out, "here", HERE.tags[0])
	}
	say(out, "notes", NOTES)
	say(out, "notes", sim.index_of(NOTES, "second"))
	n: i32
	for b in BYTES do n = n * 3 + i32(b)
	say(out, "bytes", n)
	say(out, "bytes", i32(len(BYTES)))
}
