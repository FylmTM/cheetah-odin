// Someone who stands, walks as fast as Speed says, and jabs: ../original/animated.purr is the same in Purr, and
// tests/packages.sh compares every number of the two.
package animated

import "cheetah:animator"
import "cheetah:sim"

@(settings)
SETTINGS :: sim.Settings {
	title     = "Animated",
	tick_rate = 60,
}

@(scene)
Main :: struct {}

IDLE :: animator.Clip {
	length   = 1,
	loop     = true,
	rate     = 4,
	frames   = 5,
	tracks   = 1,
	track_of = {-1, 0},
	samples  = #load("clips/Idle.clip"),
}

WALK :: animator.Clip {
	length          = 1,
	loop            = true,
	rate            = 4,
	frames          = 5,
	samples         = #load("clips/Walk.clip"),
	rooted          = true,
	events          = {{time = 0.5, kind = 2}},
	event_functions = {"Step"},
	event_strings   = {""},
}

JAB :: animator.Clip {
	length          = 0.5,
	rate            = 4,
	frames          = 3,
	tracks          = 1,
	track_of        = {-1, 0},
	samples         = #load("clips/Jab.clip"),
	events          = {{time = 0.25, kind = 1, float_parameter = 0.3, int_parameter = 7}},
	event_functions = {"HitboxOn"},
	event_strings   = {"RightHand"},
}

// A literal is zero where it says nothing, and what an animator doesn't have is -1
FIGHTER :: animator.Controller {
	parameters      = {{kind = .Float}, {kind = .Trigger}},
	parameter_names = {"Speed", "Punch"},
	layers          = {animator.LAYER},
	layer_names     = {"Base"},
	machines        = {{parent = -1}},
	states          = {
		{
			transitions            = 1,
			speed                  = 1,
			speed_parameter        = -1,
			cycle_offset_parameter = -1,
			mirror_parameter       = -1,
			time_parameter         = -1,
			time_scale             = 1,
			added                  = -1,
			group                  = -1,
		},
		{
			motion                 = 3,
			first_transition       = 1,
			transitions            = 1,
			speed                  = 1,
			speed_parameter        = -1,
			cycle_offset_parameter = -1,
			mirror_parameter       = -1,
			time_parameter         = -1,
			time_scale             = 1,
			added                  = -1,
			group                  = -1,
		},
	},
	state_names     = {"Move", "Jab"},
	transitions     = {
		{
			destination            = 1,
			conditions             = 1,
			duration               = 0.1,
			fixed_duration         = true,
			destination_machine    = -1,
			ordered_interruption   = true,
			can_transition_to_self = true,
			ease                   = -1,
		},
		{
			destination            = 0,
			has_exit_time          = true,
			exit_time              = 0.75,
			duration               = 0.25,
			fixed_duration         = true,
			destination_machine    = -1,
			ordered_interruption   = true,
			can_transition_to_self = true,
			ease                   = -1,
		},
	},
	conditions      = {{mode = .If, parameter = 1, against = -1}},
	motions         = {
		{kind = .Blend1D, parameter_y = -1, children = 2, plane = -1, first_mark = -1},
		{clip = IDLE, parameter_x = -1, parameter_y = -1, plane = -1, first_mark = -1},
		{clip = WALK, parameter_x = -1, parameter_y = -1, plane = -1, first_mark = -1},
		{clip = JAB, parameter_x = -1, parameter_y = -1, plane = -1, first_mark = -1},
	},
	children        = {
		{motion = 1, time_scale = 1, direct_parameter = -1},
		{motion = 2, position = {1, 0}, time_scale = 1, direct_parameter = -1},
	},
	bones           = {
		animator.BONE,
		{position = {0, 1, 0}, rotation = 1, scale = {1, 1, 1}, mirror = -1, mirror_fix = 1},
	},
	bone_names      = {"Root", "Hand"},
	forward         = {0, 0, 1},
}

@(component)
Someone :: struct {
	number, steps, hits: i32,
}

@(on)
setup :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	for i in i32(0) ..< 3 {
		animated, place := animator.ANIMATED, sim.TRANSFORM
		animated.controller, animated.apply_root_motion, animated.speed = FIGHTER, true, 1 + f32(i) * 0.5
		place.position = {f32(i * 2), 0, 0}
		sim.spawn(Someone{number = i}, animated, place)
	}
}

@(system, before = animator.Animator_Stages.Step)
lead :: proc(someone: Someone, animated: ^animator.Animated, time: sim.Time) {
	animator.set_value(animated, 0, 0 if someone.number == 0 else min(1, f32(time.tick) * 0.02))
	if time.tick % 90 == 40 + someone.number * 7 do animator.set_trigger(animated, 1)
	if time.tick == 200 && someone.number == 2 do animator.cross_fade(animated, 1, 0.2, true, 0, 0)
}

@(system, after = animator.Animator_Stages.Step)
look :: proc(someone: ^Someone, animated: animator.Animated, place: sim.Transform, time: sim.Time) {
	for fired in animated.fired {
		if fired.kind == 2 {
			someone.steps += 1
		} else {
			someone.hits += fired.int_parameter
		}
	}
	if time.tick % 15 != 0 do return
	now, hand := animator.info(animated, 0, false), animator.model_pose(animated, 1)
	sim.print(
		sim.format(
			"%d %d %.5f %.5f state %d %.5f %v hand %.5f %.5f %.5f %d %d %s",
			time.tick,
			someone.number,
			place.position.x,
			place.position.z,
			now.state,
			now.normalized_time,
			animator.in_transition(animated, 0),
			hand.position.x,
			hand.position.y,
			hand.position.z,
			someone.steps,
			someone.hits,
			animated.controller.state_names[now.state],
		),
	)
}
