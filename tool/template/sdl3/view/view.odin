// What the game looks and sounds like. It reads the match and draws it: nothing here can change it.
package view

import "core:math/linalg"
import "engine:app"
import "engine:sdl3"
import "cheetah:match"
import game "game:sim"
import sdl "vendor:sdl3"

SCALE :: 40 // Pixels a unit
DOT :: 64 // Pixels of the circle's picture

GOLD :: sdl3.Color{255, 203, 0, 255}
BLUE :: sdl3.Color{102, 191, 255, 255}
ORANGE :: sdl3.Color{255, 161, 0, 255}

Spark :: struct { at: [2]f32, age: f32 }

State :: struct {
	sparks: [dynamic]Spark,
	dot:    sdl3.Texture, // A white circle. Each quad gives it a color
	quads:  [dynamic]sdl3.Quad, // What this frame draws, from back to front
	stream: sdl3.Stream, // The same on the graphics card
}

@(export)
cheetah_view :: proc() -> app.View { return app.view(State, start, frame, stop) }

start :: proc(s: ^State, a: ^app.App) {
	pixels: [DOT * DOT]sdl3.Color
	for &pixel, i in pixels {
		from_middle := [2]f32{f32(i % DOT), f32(i / DOT)} - (DOT - 1) / 2.0
		pixel = sdl3.faded({255, 255, 255, 255}, DOT / 2 - linalg.length(from_middle)) // Its edge is a pixel wide
	}
	s.dot, _ = sdl3.make_texture(sdl3.of(a), DOT, pixels[:])
}

stop :: proc(s: ^State, a: ^app.App) {
	sdl3.free_texture(sdl3.of(a), &s.dot)
	sdl3.free_stream(sdl3.of(a), &s.stream)
	delete(s.quads)
	delete(s.sparks)
}

circle :: proc(s: ^State, middle: [2]f32, radius: f32, color: sdl3.Color) {
	append(&s.quads, sdl3.Quad{source = {0, 0, DOT, DOT}, middle = middle, scale = radius * 2 / DOT, color = color})
}

rectangle :: proc(s: ^State, middle, size: [2]f32, color: sdl3.Color) {
	append(&s.quads, sdl3.Quad{source = {DOT / 2, DOT / 2, 1, 1}, middle = middle, scale = size, color = color}) // One white pixel of the circle
}

frame :: proc(s: ^State, a: ^app.App) {
	clear(&s.quads)
	middle := a.size / 2
	rectangle(s, middle, game.FIELD * SCALE * 2, {34, 38, 50, 255})

	for coin in match.rows(a.m, game.Coin) do circle(s, middle + coin.at * SCALE, 9, GOLD)
	for player in match.rows(a.m, game.Player) {
		at := middle + player.at * SCALE
		circle(s, at, 16, BLUE if player.mine else ORANGE)
		for i in 0 ..< player.coins do circle(s, at + {f32(i % 10) * 9 - f32(min(player.coins, 10) - 1) * 4.5, -28 - f32(i / 10) * 9}, 3.5, GOLD) // The player's coins, ten in a row
	}

	for taken in match.events(a.m, game.Taken) do append(&s.sparks, Spark{at = taken.at})
	for i := 0; i < len(s.sparks); {
		spark := &s.sparks[i]
		spark.age += a.dt
		if spark.age > 0.4 { unordered_remove(&s.sparks, i); continue }
		circle(s, middle + spark.at * SCALE, 10 + spark.age * 80, sdl3.faded(GOLD, 0.5 - spark.age / 0.8))
		i += 1
	}

	g := sdl3.of(a)
	sdl3.upload(g, &s.stream, s.quads[:]) // Before a pass begins
	pass := sdl3.begin(g, g.target, sdl3.Color{24, 26, 34, 255})
	sdl3.draw(g, pass, g.blend, s.stream, s.dot, g.target.size, 0, len(s.quads), smooth = true)
	sdl.EndGPURenderPass(pass)
}
