#+feature dynamic-literals
// Starting and stopping a match, also after it failed, and what is left of it.
package tests

import "cheetah:match"
import "cheetah:sim"
import "core:fmt"
import "core:mem"
import "core:os"
import "core:strings"
import "core:testing"
import game "game:sim"

// Whatever stops it from starting, it can start afterwards
@(test)
starts_after_it_failed :: proc(t: ^testing.T) {
	m: match.Match
	for _ in 0 ..< 3 {
		why, ok := match.start(&m, "no/such/folder")
		testing.expect(t, !ok)
		testing.expect(t, strings.contains(why, "couldn't load"))
		testing.expect(t, m.library == nil && m.argv == nil && m.folder == "")
	}
	if begin(t, &m) {
		second: match.Match // One at a time: it says so and leaves the first alone
		why, ok := match.start(&second, match.FOLDER)
		testing.expect(t, !ok)
		testing.expect(t, strings.contains(why, "one at a time"))
		_, ok = match.start(&second, "no/such/folder")
		testing.expect(t, !ok)
		match.stop(&second) // It never had one
		_, ok = match.start(&second, match.FOLDER)
		testing.expect(t, !ok)
		why, ok = match.start(&m, match.FOLDER)
		testing.expect(t, !ok)
		testing.expect(t, strings.contains(why, "runs already"))
		match.run_ticks(&m, 3)
		testing.expect(t, m.packet.in_match)
	}
	done(t, &m)
	if begin(t, &m) do testing.expect(t, m.packet.in_match)
	done(t, &m)
	// One that another library of this program has begun, a view's
	os.set_env("CHEETAH_MATCH_RUNS_IN", fmt.tprint(os.get_pid()))
	why, ok := match.start(&m, match.FOLDER)
	testing.expect(t, !ok)
	testing.expect(t, strings.contains(why, "one at a time"))
	os.set_env("CHEETAH_MATCH_RUNS_IN", "1") // Of the program that started this one
	begin(t, &m)
	done(t, &m)
}

// What was asked of one match isn't of the next
@(test)
starts_anew :: proc(t: ^testing.T) {
	m: match.Match
	for n in 0 ..< 3 {
		if !begin(t, &m) do return
		match.run_ticks(&m, 5)
		data := match.recording(&m, context.temp_allocator)
		testing.expectf(t, len(data) == 0, "match %d recorded itself", n)
		if n == 1 {
			m.api.desync_check(m.handle, true)
			match.run_ticks(&m, 5)
			testing.expect(t, len(match.recording(&m, context.temp_allocator)) > 0)
		}
		done(t, &m)
	}
}

// Cheetah's threads begin when they get to it, which can be after a short match is over
@(test)
short_matches :: proc(t: ^testing.T) {
	for n in 0 ..< 30 {
		m: match.Match
		why, ok := match.start(&m, match.FOLDER)
		testing.expectf(t, ok, "match %d didn't start: %s", n, why)
		if n % 3 == 0 do match.run_ticks(&m, 2)
		done(t, &m)
	}
}

// What a match keeps is of the allocator it was started with, whatever is the context's later
@(test)
keeps_its_allocator :: proc(t: ^testing.T) {
	track: mem.Tracking_Allocator
	mem.tracking_allocator_init(&track, context.allocator)
	defer mem.tracking_allocator_destroy(&track)
	m: match.Match
	{
		context.allocator = mem.tracking_allocator(&track)
		if !begin(t, &m, {"--seed", "3"}) do return
	}
	{
		context.allocator = context.temp_allocator
		match.forget_types(&m)
	}
	free_all(context.temp_allocator)
	match.run_ticks(&m, 3)
	testing.expect(t, len(match.rows(&m, game.Everything)) == 1)
	m.quiet = true
	bad := transmute([]u8)string("not a recording")
	why, ok := match.watch(&m, bad)
	testing.expect(t, !ok)
	testing.expectf(t, strings.contains(why, "recording"), "%q", why)
	_, why, ok = match.check_recording(&m, bad)
	testing.expect(t, !ok)
	testing.expectf(t, strings.contains(why, "recording"), "%q", why)
	match.stop(&m)
	testing.expect_value(t, len(track.allocation_map), 0)
	testing.expect_value(t, len(track.bad_free_array), 0)
}

// A program whose match didn't start can go on as if it had none: nothing of it crashes, and nothing is there
@(test)
does_nothing_before_it_starts :: proc(t: ^testing.T) {
	m := match.Match {
		quiet = true,
	}
	input: match.Input
	NOT :: "isn't started"
	match.frame(&m, 1.0 / 60, &input)
	match.run_ticks(&m, 3)
	match.take_build(&m)
	match.keep(&m, 1)
	match.check_desync(&m)
	match.smooth_corrections(&m, 1)
	match.replay_end(&m)
	match.forget_types(&m)
	testing.expect(t, !m.packet.in_match && m.frames == 0)
	testing.expect_value(t, match.status(&m).state, match.Session_State.None)
	testing.expect_value(t, match.travel(&m).state, match.Travel_State.Off)
	testing.expect(t, match.tick(&m) == 0 && match.players(&m) == 0 && match.player(&m) == sim.NO_PLAYER)
	testing.expect(t, !match.pause(&m) && !match.step(&m) && !match.show(&m, 0) && !match.continue_from_here(&m))
	testing.expect(t, match.recording(&m) == nil && !match.save_recording(&m, "nothing.rec"))
	for hearing in match.Hearing {
		testing.expect(t, len(match.rows(&m, game.Counter, hearing)) == 0)
		values, places := match.values(&m, game.Counter, hearing)
		testing.expect(t, len(values) == 0 && len(places) == 0)
		_, one := match.get(&m, sim.NONE, game.Counter, hearing)
		_, single := match.singleton(&m, game.Heard, hearing)
		testing.expect(t, !one && !single && !match.exists(&m, sim.NONE, hearing))
		testing.expect(t, len(match.events(&m, game.Ping, hearing)) == 0)
	}
	testing.expect(t, len(match.all_events(&m)) == 0)
	testing.expect(t, !match.set_input(&m, game.Controls{}) && !match.poke(&m, game.Counter{1}))
	testing.expect(t, !match.has_command(&m, "count") && !match.has_console(&m))
	testing.expect(t, strings.contains(match.refused(&m), NOT))
	why, ok := match.request(&m, .Leave)
	testing.expect(t, !ok && strings.contains(why, NOT))
	why, ok = match.replay(&m, {})
	testing.expect(t, !ok && strings.contains(why, NOT))
	why, ok = match.watch(&m, {})
	testing.expect(t, !ok && strings.contains(why, NOT))
	why, ok = match.save_checkpoint(&m, "nowhere", "none")
	testing.expect(t, !ok && strings.contains(why, NOT))
	why, ok = match.load_checkpoint(&m, "nowhere", "none")
	testing.expect(t, !ok && strings.contains(why, NOT))
	match.stop(&m)
}
