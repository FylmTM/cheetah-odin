// What the game looks and sounds like. It reads the match and draws it: nothing here can change it.
package view

import "cheetah:app"
import "cheetah:match"
import game "game:sim"
import rl "vendor:raylib"

SCALE :: 40 // Pixels a unit

Spark :: struct { at: [2]f32, age: f32 }

State :: struct { sparks: [dynamic]Spark }

@(export)
cheetah_view :: proc() -> app.View { return app.view(State, start, frame, stop) }

start :: proc(s: ^State, a: ^app.App) {}
stop :: proc(s: ^State, a: ^app.App) { delete(s.sparks) }

frame :: proc(s: ^State, a: ^app.App) {
	rl.ClearBackground({24, 26, 34, 255})
	middle := a.size / 2
	field := game.FIELD * SCALE
	rl.DrawRectangleV(middle - field, field * 2, {34, 38, 50, 255})

	for coin in match.rows(a.m, game.Coin) do rl.DrawCircleV(middle + coin.at * SCALE, 9, rl.GOLD)
	for player in match.rows(a.m, game.Player) {
		at := middle + player.at * SCALE
		rl.DrawCircleV(at, 16, rl.SKYBLUE if player.mine else rl.ORANGE)
		rl.DrawText(rl.TextFormat("%d", player.coins), i32(at.x) - 4, i32(at.y) - 40, 20, rl.WHITE)
	}

	for taken in match.events(a.m, game.Taken) do append(&s.sparks, Spark{at = taken.at})
	for i := 0; i < len(s.sparks); {
		spark := &s.sparks[i]
		spark.age += a.dt
		if spark.age > 0.4 { unordered_remove(&s.sparks, i); continue }
		rl.DrawCircleLinesV(middle + spark.at * SCALE, 10 + spark.age * 80, rl.Fade(rl.GOLD, 1 - spark.age / 0.4))
		i += 1
	}
}
