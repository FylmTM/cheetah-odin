// The native side of animated: a view reads what the animators show.
package tests

import "cheetah:animator"
import "cheetah:match"
import "core:testing"
import game "game:sim"

@(test)
a_view_reads_animators :: proc(t: ^testing.T) {
	m: match.Match
	why, ok := match.start(&m, match.FOLDER)
	if !testing.expectf(t, ok, "%s", why) do return
	defer match.stop(&m)
	match.run_ticks(&m, 60)
	rows := match.rows(&m, animator.Animated)
	testing.expect_value(t, len(rows), 3)
	fastest: f32
	for row in rows {
		fastest = max(fastest, row.speed)
		testing.expect_value(t, len(row.values), 2)
		testing.expect_value(t, len(row.layers), 1)
	}
	testing.expect_value(t, fastest, 2)
	testing.expect_value(t, len(match.rows(&m, game.Someone)), 3)
	// The controller is a constant of the match's own: a view has none there, and leaves it as it is when it writes the
	// rest
	testing.expect_value(t, len(rows[0].controller.states), 0)
	changed := rows[1].component
	changed.speed = 5
	testing.expect(t, match.poke(&m, changed, rows[1].entity))
	match.run_ticks(&m, 2)
	after, _ := match.get(&m, rows[1].entity, animator.Animated)
	testing.expect_value(t, after.speed, 5)
	testing.expect_value(t, len(after.values), 2)
	testing.expect_value(t, m.problems, 0)
}
