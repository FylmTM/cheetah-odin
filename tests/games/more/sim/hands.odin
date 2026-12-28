// Two inputs of one player, each with its own sanitizer, and the order in which a map is gone through
package more

import "cheetah:sim"

@(input)
Feet :: struct {
	left:  bool,
	speed: i32,
}

@(input)
Hands :: struct {
	pressed: bool,
	force:   i32,
}

@(sanitize)
feet_within :: proc(feet: ^Feet) {feet.speed = min(feet.speed, 5)}
@(sanitize)
hands_within :: proc(hands: ^Hands) {hands.force = min(hands.force, 7)}
@(component)
Climber :: struct {
	steps, holds, fast, strong: i32,
	order:                      [dynamic]i32,
}

@(on)
climb_in :: proc(joined: sim.Player_Joined) {sim.spawn(Climber{}, sim.Owner{joined.player})}
@(system)
walk :: proc(climber: ^Climber, feet: Feet) {
	if feet.left {
		climber.steps += 1
		climber.fast = max(climber.fast, feet.speed)
	}
}

@(system)
hold :: proc(climber: ^Climber, hands: Hands) {
	if hands.pressed {
		climber.holds += 1
		climber.strong = max(climber.strong, hands.force)
	}
}

@(system)
keep_order :: proc(climber: ^Climber) {
	if len(climber.order) > 0 do return
	seen: map[i32]bool
	for key in ([6]i32{50, 3, 80, -4, 17, 9}) do seen[key] = true
	delete_key(&seen, 80)
	seen[3] = false // Where it was
	seen[80] = true // At the end
	for key in seen do append(&climber.order, key)
}

// A scene that takes as long to prepare as it's told to
@(scene)
Slow :: struct {
	turns: i32,
}

@(singleton)
Turned :: struct {
	scenes, rest: i32,
}

@(command, dev)
load_slowly :: proc(_: sim.Sender, turns: i32) {sim.load_scene(Slow{turns})}
@(prepare)
make_slow :: proc(slow: Slow, turned: ^Turned) {
	rest := turned.rest
	for i in 0 ..< slow.turns do rest = (rest * 33 + i) % 5763
	turned.rest = rest
	turned.scenes += 1
}
