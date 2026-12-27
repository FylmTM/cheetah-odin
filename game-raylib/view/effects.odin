// What the match's Fx events show and sound like: short things of this machine's own, that nothing depends on
package view

import "core:fmt"
import "core:math"
import "core:math/rand"
import "cheetah:match"
import game "game:sim"
import rl "vendor:raylib"

Look :: enum { None, Spark, Puff, Ring, Glint }
LASTS := [Look]f32{.None = 0, .Spark = 0.18, .Puff = 0.35, .Ring = 0.45, .Glint = 0.25}
FRAMES := [Look]struct { first: Sprite, count: int }{
	.None = {.white, 1}, .Spark = {.spark0, 3}, .Puff = {.puff0, 4}, .Ring = {.ring0, 4}, .Glint = {.spark2, 1},
}
Effect :: struct { look: Look, at: [2]f32, age: f32 }
Number :: struct { value: i32, at: [2]f32, age: f32 } // value 0: none
NUMBER_LASTS :: 0.6

Effects :: struct {
	shown:       [256]Effect, // Rings: the newest takes the oldest's place
	numbers:     [60]Number,
	next:        int,
	next_number: int,
	shake, red:  f32, // Seconds left
}

effects_hear :: proc(e: ^Effects) {
	heard: bit_set[game.Fx_Kind]
	show :: proc(e: ^Effects, look: Look, at: [2]f32) {
		e.shown[e.next] = {look, at, 0}
		e.next = (e.next + 1) % len(e.shown)
	}
	for fx in match.events(m, game.Fx) {
		heard += {fx.kind}
		switch fx.kind {
		case .Shoot, .Down, .Game_Over:
		case .Hit:
			show(e, .Spark, fx.at - {0, 0.4})
			e.numbers[e.next_number] = {fx.value, fx.at + {rand.float32_range(-0.25, 0.25), -0.9}, 0}
			e.next_number = (e.next_number + 1) % len(e.numbers)
		case .Kill: show(e, .Puff, fx.at - {0, 0.4})
		case .Level_Up: show(e, .Ring, fx.at - {0, 0.4})
		case .Pickup, .Heal: show(e, .Glint, fx.at - {0, 0.3})
		case .Hurt: // This machine's player's alone: a friend's isn't felt here
			if me < 0 do continue
			away := places[players[me].place] - fx.at
			if away.x * away.x + away.y * away.y < 1 do e.shake, e.red = 0.15, 0.3
		}
	}
	loud :: proc(sound: Sound, volume: f32) { play(sound, volume, rand.float32_range(0.92, 1.08)) }
	for kind in heard do switch kind { // One of each kind a frame
	case .Shoot: loud(.Shoot, 0.25)
	case .Hit: loud(.Hit, 0.25)
	case .Kill: loud(.Kill, 0.5)
	case .Pickup, .Heal: loud(.Pickup, 0.5)
	case .Level_Up: loud(.Levelup, 0.9)
	case .Hurt: loud(.Hurt, 0.9)
	case .Down: loud(.Down, 1)
	case .Game_Over: loud(.Gameover, 1)
	}
}

effects_shake :: proc(e: ^Effects) -> [2]f32 {
	if e.shake <= 0 do return 0
	return {math.sin(e.shake * 190), math.cos(e.shake * 230)} * 2.5 * (e.shake / 0.15)
}

effects_draw :: proc(e: ^Effects, dt: f32) {
	for &x in e.shown {
		if x.look == .None do continue
		done := x.age / LASTS[x.look]
		x.age += dt
		if done >= 1 { x.look = .None; continue }
		f := FRAMES[x.look]
		float(sprite_at(f.first, min(int(done * f32(f.count)), f.count - 1)), x.at)
	}
	for &n in e.numbers {
		if n.value == 0 do continue
		done := n.age / NUMBER_LASTS
		n.age += dt
		if done >= 1 { n.value = 0; continue }
		p := on_screen(n.at - {0, 0.7 * (1 - (1 - done) * (1 - done))})
		if !inside(p, {-50, -50, size.x + 100, size.y + 100}) do continue
		text(fmt.tprint(n.value), p, ui, rl.Fade({255, 236, 150, 255}, min(1, 2 * (1 - done))), .Middle)
	}
	e.shake = max(0, e.shake - dt)
	e.red = max(0, e.red - dt)
	if e.red <= 0 do return
	STEPS :: 8
	wide := 6 * ui
	for i in 0 ..< STEPS {
		color := rl.Fade({220, 30, 50, 255}, 0.55 * (e.red / 0.3) * (1 - f32(i) / STEPS))
		x := f32(i) * wide
		rect({x, x, size.x - 2 * x, wide}, color)
		rect({x, size.y - x - wide, size.x - 2 * x, wide}, color)
		rect({x, x + wide, wide, size.y - 2 * (x + wide)}, color)
		rect({size.x - x - wide, x + wide, wide, size.y - 2 * (x + wide)}, color)
	}
}
