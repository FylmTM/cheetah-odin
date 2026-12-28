// Draws the match. All of it is read from there each frame, in the rules' own types
package example

import "cheetah:box2d"
import "cheetah:match"
import "cheetah:sim"
import "core:fmt"
import "core:math"
import "core:math/linalg"
import "rules"
import rl "vendor:raylib"

SIGNS := [rules.Station][2]string {
	.Range  = {"Range", "Shoot the targets: mouse, Ctrl"},
	.Crates = {"Crates", "Push them onto the plate. E: a blast"},
	.Lights = {"Lights", "E: start the show, or stop it"},
	.Cave   = {"Cave", "E: another cave"},
	.Carts  = {"Carts", "E: the next. 1, 2: order some. B: break one"},
	.Paint  = {"Paint", "Your feet paint. E: save it. R: read it back, in `cheetah purr run` alone"},
	.Board  = {"Board", "T: write on it"},
	.Cards  = {"Cards", "E: show yours to all, or hide it"},
	.Clock  = {"Clock", "E: slow the match down"},
	.Flock  = {"Flock", "E: scare the birds"},
	.Guard  = {"Guard", "Stay out of its sight"},
}

PETALS := [3]rl.Color{rl.PINK, rl.GOLD, rl.LIME}

color_of :: proc(c: sim.Color) -> rl.Color {return rl.ColorFromNormalized({c.r, c.g, c.b, c.a})}
text :: proc(words: string, at: [2]f32, size: f32 = 10, color := rl.RAYWHITE) {
	rl.DrawText(fmt.ctprint(words), i32(at.x * SCALE), i32(at.y * SCALE), i32(size), color)
}

disc :: proc(at: [2]f32, radius: f32, color: rl.Color) {rl.DrawCircleV(at * SCALE, radius * SCALE, color)}
line :: proc(a, b: [2]f32, width: f32, color: rl.Color) {rl.DrawLineEx(a * SCALE, b * SCALE, width, color)}
box :: proc(at, size: [2]f32, angle: f32, color: rl.Color) {
	rl.DrawRectanglePro(
		{at.x * SCALE, at.y * SCALE, size.x * SCALE, size.y * SCALE},
		size / 2 * SCALE,
		angle * math.DEG_PER_RAD,
		color,
	)
}

draw_world :: proc(s: ^State, m: ^match.Match) {
	for flower in match.rows(m, rules.Flower) do disc(flower.at, 0.08, PETALS[clamp(flower.kind, 0, 2)])
	for sign, station in SIGNS {
		at := rules.PLACES[station]
		rl.DrawRectangleV((at - rules.SIZE / 2) * SCALE, rules.SIZE * SCALE, {36, 41, 52, 255})
		text(sign[0], at - rules.SIZE / 2 + {0.2, 0.15}, 20)
		text(sign[1], at - rules.SIZE / 2 + {0.2, 0.65}, 10, rl.GRAY)
	}
	draw_paint(m)
	draw_cave(m)
	draw_carts(m)
	draw_crates(m)
	draw_targets(m)
	for spark in s.sparks do line(spark.from, spark.to, 2, rl.GOLD if spark.hit else rl.GRAY)
	draw_lights(m)
	draw_clock(m)
	draw_flock(m)
	draw_board(m)
	draw_guard(m)
	draw_cards(m)
	draw_players(m)
}

draw_crates :: proc(m: ^match.Match) {
	for plate in match.rows(m, rules.Plate) {
		if body, ok := match.get(m, plate.entity, box2d.Body); ok {
			box(body.position, 2.5, 0, {70, 90, 80, 255})
			text(fmt.tprintf("%d crates", plate.crates), body.position - {0.5, 1.6})
		}
	}
	// Two lists instead of rows, as a Box has nothing to say about whose it is
	boxes, places := match.values(m, box2d.Box)
	for shape, i in boxes {
		if !shape.sensor {
			entity := m.packet.entities[places[i]].entity
			body, _ := match.get(m, entity, box2d.Body)
			crate, is := match.get(m, entity, rules.Crate)
			box(
				body.position,
				shape.size,
				body.angle,
				rl.LIME if crate.on_plate else rl.BROWN if is else {90, 98, 115, 255},
			)
		}
	}
}

draw_targets :: proc(m: ^match.Match) {
	for target in match.rows(m, rules.Target) {
		if body, ok := match.get(m, target.entity, box2d.Body); ok {
			_, burns := match.get(m, target.entity, rules.Burning)
			disc(body.position, 0.6, rl.ORANGE if burns else rl.RED)
			disc(body.position, 0.2 * f32(target.health), rl.RAYWHITE)
		}
	}
}

draw_lights :: proc(m: ^match.Match) {
	for lamp in match.rows(m, rules.Lamp) {
		disc(
			rules.PLACES[.Lights] + {f32(lamp.number) * 1.5 - 5.25, 0},
			0.5,
			rl.ColorLerp({60, 60, 50, 255}, rl.YELLOW, lamp.light),
		)
	}
	if lights, ok := match.singleton(m, rules.Lights); ok {
		text(fmt.tprintf("%v, round %d", lights.how, lights.rounds), rules.PLACES[.Lights] + {-1, 1.5})
	}
}

draw_clock :: proc(m: ^match.Match) {
	for pendulum in match.rows(m, rules.Pendulum) {
		top := rules.PLACES[.Clock] - {0, 2}
		end := top + {math.sin(pendulum.angle), math.cos(pendulum.angle)} * 4
		line(top, end, 3, rl.GRAY)
		disc(end, 0.4, rl.GOLD)
	}
	if clock, ok := match.singleton(m, rules.Clock); ok {
		text(fmt.tprintf("%d steps", clock.steps), rules.PLACES[.Clock] + {-0.6, 3.5})
	}
}

draw_flock :: proc(m: ^match.Match) {
	for bird in match.rows(m, rules.Bird) {
		way := linalg.normalize0(bird.way) * 0.3
		line(bird.at - way, bird.at + way, 4, rl.ORANGE if bird.fear > 0 else rl.SKYBLUE)
	}
}

draw_players :: proc(m: ^match.Match) {
	for player in match.rows(m, rules.Player) {
		body, _ := match.get(m, player.entity, box2d.Body)
		disc(body.position, 0.5, color_of(player.color))
		line(body.position, body.position + player.facing * 0.7, 4, rl.RAYWHITE)
		waves := match.tick(m) - int(player.waved) < 60
		text(fmt.tprintf("%s%s", player.name, ": hello!" if waves else ""), body.position - {0.5, 0.9})
		// The rules' helpers are ordinary procedures
		text(rules.initials(player.name), body.position - {0.14, 0.1}, 10, rl.BLACK)
	}
}

draw_paint :: proc(m: ^match.Match) {
	paint, ok := match.singleton(m, rules.Paint)
	if !ok do return
	corner := rules.PLACES[.Paint] - rules.SIZE / 2
	for y in 0 ..< rules.CELLS.y {
		for x in 0 ..< rules.CELLS.x {
			if ink := sim.cell(paint.colors, {x, y}); ink > 0 {
				at := corner + {f32(x), f32(y)} * rules.CELL
				rl.DrawRectangleV(at * SCALE, rules.CELL * SCALE, rl.Fade(color_of(rules.COLORS[ink - 1]), 0.5))
			}
		}
	}
	text(fmt.tprintf("%s  %d bytes, %v", paint.said, paint.saved, paint.pages[:]), rules.PLACES[.Paint] + {-6.8, 3.9})
}

draw_cave :: proc(m: ^match.Match) {
	CELL :: rules.SIZE.y / rules.CAVE
	corner := rules.PLACES[.Cave] - rules.SIZE.y / 2
	for rock in match.rows(m, rules.Rock) {
		box(corner + ({f32(rock.at.x), f32(rock.at.y)} + 0.5) * CELL, CELL, 0, {75, 70, 80, 255})
	}
	for gem in match.rows(m, rules.Gem) do disc(gem.at, 0.2, rl.GOLD if gem.worth == 10 else rl.SKYBLUE)
	if caves, ok := match.singleton(m, rules.Caves); ok {
		text(
			fmt.tprintf("%d rocks, %d gems, %d visits", caves.rocks, caves.gems, caves.visits),
			rules.PLACES[.Cave] + {1.5, -4.2},
		)
	}
}

draw_carts :: proc(m: ^match.Match) {
	Place :: struct {
		at:    [2]f32,
		angle: f32,
	}
	// Who is under whom is in the packet: `parent` is a place among its entities
	place_of :: proc(m: ^match.Match, index: u32) -> (p: Place) {
		row := m.packet.entities[index]
		own, _ := match.get(m, row.entity, sim.Transform)
		p = {own.position.xy, 2 * math.atan2(own.rotation.z, own.rotation.w)}
		if row.parent == match.NONE do return
		under := place_of(m, row.parent)
		sin, cos := math.sincos(under.angle)
		return {under.at + {p.at.x * cos - p.at.y * sin, p.at.x * sin + p.at.y * cos}, under.angle + p.angle}
	}
	middle := rules.PLACES[.Carts]
	for cart in match.rows(m, rules.Cart) {
		p := place_of(m, u32(cart.place))
		cargo, _ := match.get(m, cart.entity, rules.Cargo)
		box(middle + p.at, {2.2, 0.8}, p.angle, rl.DARKBROWN)
		text(fmt.tprintf("%s, %d kg", cargo.name, cargo.weight), middle + p.at - {0.9, 0.1})
	}
	for wheel in match.rows(m, rules.Wheel) {
		p := place_of(m, u32(wheel.place))
		if wheel.speed < 0 do disc(middle + p.at, 0.35, rl.GRAY)
		way := [2]f32{math.cos(p.angle), math.sin(p.angle)}
		line(middle + p.at, middle + p.at + way * (0.35 if wheel.speed < 0 else 1.2), 3, rl.RAYWHITE)
	}
}

draw_board :: proc(m: ^match.Match) {
	board, ok := match.singleton(m, rules.Board)
	if !ok do return
	at := rules.PLACES[.Board] + {-6.5, -3}
	for l in board.lines {
		text(
			fmt.tprintf("%s: %s", l.by, l.text),
			at,
			10,
			rl.ORANGE if l.mood == .Loud else rl.SKYBLUE if l.mood == .Asking else rl.RAYWHITE,
		)
		at.y += 0.6
	}
	text(
		fmt.tprintf(
			"%d words by %d writers, the sum is %.1f",
			len(board.words),
			sim.set_len(board.writers),
			board.sum,
		),
		rules.PLACES[.Board] + {-6.5, 2.5},
		10,
		rl.GRAY,
	)
	text(board.json, rules.PLACES[.Board] + {-6.5, 3.1}, 10, rl.GRAY)
}

draw_guard :: proc(m: ^match.Match) {
	for guard in match.rows(m, rules.Guard) {
		for i in 1 ..< len(guard.path) do line(guard.path[i - 1], guard.path[i], 1, rl.DARKGRAY)
		disc(guard.at, 0.4, rl.RED if guard.doing == .Hunting else rl.PURPLE)
		text(fmt.tprintf("%v, %d alarms", guard.doing, guard.alarms), guard.at + {-0.5, 0.6})
	}
}

// The machines of others aren't sent a card that's hidden, so there's no row for it there
draw_cards :: proc(m: ^match.Match) {
	at := rules.PLACES[.Cards] + {-6, -2}
	for card in match.rows(m, rules.Card) {
		rl.DrawRectangleV(at * SCALE, {1.6, 2.2} * SCALE, rl.RAYWHITE if card.mine else rl.LIGHTGRAY)
		text(fmt.tprint(card.value), at + {0.5, 0.8}, 30, rl.BLACK)
		at.x += 2
	}
	at = rules.PLACES[.Cards] + {-6, 1.5}
	for purse in match.rows(m, rules.Purse) {
		text(fmt.tprintf("%d coins of %s", purse.coins, "yours" if purse.mine else "another's"), at)
	}
	for secret in match.rows(m, rules.Secret) do text(secret.text, at + {0, 0.6})
}

draw_screen :: proc(s: ^State, m: ^match.Match, size: [2]f32) {
	y := i32(size.y / 2) - 60 if s.over != "" else 40
	for player in match.rows(m, rules.Player) {
		// What the server has confirmed: a score that's shown as a fact shouldn't be taken back
		sure, _ := match.get(m, player.entity, rules.Player, .Verified)
		rl.DrawText(fmt.ctprintf("%s  %d", player.name, sure.score), i32(size.x) - 160, y, 20, color_of(player.color))
		y += 24
	}
	rl.DrawText(fmt.ctprintf("%d hits", s.kills), i32(size.x) - 160, y, 10, rl.GRAY)
	if s.over != "" {
		rl.DrawText(
			fmt.ctprint(s.over),
			i32(size.x / 2) - rl.MeasureText(fmt.ctprint(s.over), 30) / 2,
			i32(size.y / 2),
			30,
			rl.GOLD,
		)
	}
	if s.writing do rl.DrawText(fmt.ctprintf("Write: %s_", text_of(s.line[:])), 20, i32(size.y) - 130, 20, rl.GOLD)
	if status := match.status(m); status.state == .Connecting {
		rl.DrawText("connecting...", 20, 40, 20, rl.GRAY)
	} else if !m.packet.in_match && s.over == "" {
		rl.DrawText("no match", 20, 40, 20, rl.GRAY)
	}
}
