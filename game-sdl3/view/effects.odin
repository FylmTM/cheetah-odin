// What the match's Fx events look and sound like: short things of this machine's own, that nothing depends on
package view

import "core:fmt"
import "core:math"
import "core:math/rand"
import "cheetah:match"
import game "game:sim"

DOTS_MOST :: 2000
NUMBERS_MOST :: 50 // More can't be read anyway
NUMBER_LASTS :: 0.6
RED_LASTS :: 0.3
GRAVITY :: 14 // Tiles

Dot :: struct { at, velocity: [2]f32, height, rise, age, lasts: f32, color: Color } // They fly apart and fall
Show :: struct { sprite: Sprite, at: [2]f32, age, lasts: f32 } // A sprite whose frames play once
Number :: struct { value: i32, at: [2]f32, age: f32 }

Effects :: struct {
	dots:    [dynamic]Dot,
	shows:   [dynamic]Show,
	numbers: [dynamic]Number,
	red:     f32, // Seconds left of the red edge
	tick:    int,
}

effects_stop :: proc(e: ^Effects) { delete(e.dots); delete(e.shows); delete(e.numbers) }

effects_hear :: proc(e: ^Effects) {
	if m.packet.tick < e.tick { clear(&e.dots); clear(&e.shows); clear(&e.numbers); e.red = 0 } // Another match, or gone back in time
	e.tick = m.packet.tick
	heard: bit_set[Sound]
	for fx in match.events(m, game.Fx) {
		above := fx.at - {0, 0.4}
		switch fx.kind {
		case .Shoot: heard += {.Shoot}
		case .Hit:
			heard += {.Hit}
			append(&e.shows, Show{.spark, above, 0, 0.18})
			count(e, fx.value, fx.at - {0, 0.9})
		case .Kill:
			heard += {.Kill}
			look := KINDS[game.Kind(fx.value)] if fx.value >= 0 && fx.value < len(game.Kind) else KINDS[.Bat]
			append(&e.shows, Show{.puff, above, 0, 0.35})
			burst(e, fx.at, 40 if look.big else 7, look.blood, 9 if look.big else 4, 0.6)
			if look.big { append(&e.shows, Show{.ring, fx.at, 0, 0.4}); shake(4) }
		case .Hurt:
			heard += {.Hurt}
			burst(e, fx.at, 10, RED, 4, 0.6)
			if me < 0 do continue
			away := places[players[me].place] - fx.at // This machine's player's alone: a friend's isn't felt here
			if away.x * away.x + away.y * away.y < 1 { shake(2.5); e.red = RED_LASTS }
		case .Down:
			heard += {.Down}
			append(&e.shows, Show{.puff, fx.at, 0, 0.5})
		case .Pickup, .Heal:
			heard += {.Pickup}
			size := game.Gem_Size.Heart if fx.kind == .Heal || fx.value < 0 || fx.value >= len(game.Gem_Size) else game.Gem_Size(fx.value)
			burst(e, fx.at, 3, GEMS[size].color, 2.5, 0.35)
		case .Level_Up:
			heard += {.Levelup}
			append(&e.shows, Show{.ring, above, 0, 0.45})
			burst(e, fx.at, 24, GOLD, 5, 0.8)
		case .Game_Over: heard += {.Gameover}
		}
	}
	PITCH :: 0.12 // Octaves up or down, so that many of one don't sound like a machine
	if a.mute do return
	for sound in heard do play(sound, math.pow(2, rand.float32_range(-PITCH, PITCH))) // Each once a frame
}

// `speed` and `lasts` are the most that one has
burst :: proc(e: ^Effects, at: [2]f32, count: int, color: Color, speed, lasts: f32) {
	for _ in 0 ..< count {
		if len(e.dots) >= DOTS_MOST do return
		sin, cos := math.sincos(rand.float32() * math.TAU)
		fast := speed * (0.3 + 0.7 * rand.float32())
		append(&e.dots, Dot{at, {cos * fast, sin * fast * 0.6}, 0.4, fast * 0.7, 0, lasts * (0.5 + 0.5 * rand.float32()), color})
	}
}

// A number that rises. The next one right beside it is added to it, as nobody can read two in one place
count :: proc(e: ^Effects, value: i32, at: [2]f32) {
	for &n in e.numbers do if n.age < 0.15 && abs(n.at.x - at.x) < 0.5 && abs(n.at.y - at.y) < 0.5 { n.value += value; return }
	if len(e.numbers) < NUMBERS_MOST do append(&e.numbers, Number{value, at, 0})
}

effects_frame :: proc(e: ^Effects, dt: f32) {
	#reverse for &d, i in e.dots {
		d.age += dt
		if d.age >= d.lasts { unordered_remove(&e.dots, i); continue }
		d.at += d.velocity * dt
		d.height += d.rise * dt
		d.rise -= GRAVITY * dt
		if d.height < 0 do d.height, d.rise, d.velocity = 0, -d.rise * 0.4, d.velocity * 0.5
		see(.dot, d.at, .Flying, lift = d.height, color = times(d.color, 0.6) if d.age > d.lasts * 0.7 else d.color)
	}
	#reverse for &x, i in e.shows {
		x.age += dt
		if x.age >= x.lasts { ordered_remove(&e.shows, i); continue }
		see(x.sprite, x.at, .Above, int(x.age / x.lasts * f32(s.art.sprites[x.sprite].count)))
	}
	#reverse for &n, i in e.numbers {
		n.age += dt
		if n.age >= NUMBER_LASTS { ordered_remove(&e.numbers, i); continue }
		left := 1 - n.age / NUMBER_LASTS
		p := on_screen(n.at - {0, 0.7 * (1 - left * left)})
		if !seen(p, 50) do continue
		text(fmt.tprint(n.value), p, ui, {LIGHT.r, LIGHT.g, LIGHT.b, u8(255 * min(1, 2 * left))}, .Middle)
	}
	e.red = max(0, e.red - dt)
	s.scene.red = e.red / RED_LASTS
}
