package tests

import "core:testing"
import "cheetah:match"
import game "game:sim"

// A procedure of the rules, by itself
@(test)
nobody_moves_faster_than_allowed :: proc(t: ^testing.T) {
	controls := game.Controls{move = {3, 4}}
	game.sanitize(&controls)
	testing.expect_value(t, controls.move, [2]f32{0.6, 0.8})
}

// The match itself, a tick at a time
@(test)
walking_right :: proc(t: ^testing.T) {
	m: match.Match
	if why, ok := match.start(&m, match.FOLDER, {"--seed", "1"}); !ok do testing.fail_now(t, why)
	defer match.stop(&m)
	input: match.Input
	match.key_set(&input, .D, true)
	match.run_ticks(&m, 60, &input)
	players := match.rows(&m, game.Player)
	testing.expect_value(t, len(players), 1)
	testing.expect(t, players[0].at.x > 4 && players[0].at.x < 6.5)
	testing.expect_value(t, m.problems, 0)
}
