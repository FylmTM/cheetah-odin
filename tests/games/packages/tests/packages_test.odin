// The native side of packages: a component of a Purr package's is read as any other.
package tests

import "cheetah:box2d"
import "cheetah:match"
import "cheetah:statemachines"
import "core:testing"
import game "game:sim"

// What a package keeps is read like the game's own
@(test)
reads_a_package :: proc(t: ^testing.T) {
	m: match.Match
	why, ok := match.start(&m, match.FOLDER, nil)
	if !testing.expectf(t, ok, "it didn't start: %s", why) do return
	for _ in 0 ..< 60 {
		match.run_ticks(&m, 1)
		if m.packet.in_match && m.packet.tick >= 30 do break
	}
	report, has := match.singleton(&m, game.Report)
	testing.expect(t, has)
	body, found := match.get(&m, report.ball, box2d.Body)
	testing.expect(t, found)
	testing.expect_value(t, body.type, box2d.Body_Type.Dynamic)
	testing.expect_value(t, body.gravity_scale, 1)
	testing.expectf(
		t,
		body.position.y > 0.5 && body.position.y < 5 && body.velocity.x > 0,
		"the ball is at %v",
		body.position,
	)
	circle, round := match.get(&m, report.ball, box2d.Circle)
	testing.expect(t, round)
	testing.expect_value(t, circle.bounce, 0.5)
	testing.expect_value(t, circle.radius, 0.5)
	physics, there := match.singleton(&m, box2d.Physics)
	testing.expect(t, there)
	testing.expect_value(t, physics.gravity, [2]f32{0, -20})
	guards := match.rows(&m, game.Guard)
	testing.expect_value(t, len(guards), 2)
	for g in guards do testing.expect_value(t, g.component.machine.entered, 1)
	_ = statemachines.MACHINE
	testing.expect_value(t, m.problems, 0)
	match.stop(&m)
}
