// Running a match for a number of ticks, as fast as it goes: for tests and tools.
package match

import "core:slice"
import "core:time"

// Runs ticks with the same input, a tick a frame: for tests and tools. A match that this machine has begun and that
// isn't there yet gets the frames it needs first, which count for none: `run_ticks(&m, 60)` right after `start` ends at
// tick 60. While a scene's @(prepare) procedure is at work the match has no ticks, and this waits for it, for a minute
// at most: the input counts for a tick or a few more then. As the guest of another machine's match it's a tick at
// least, for what this machine guesses ahead goes by the network.
run_ticks :: proc(m: ^Match, ticks: int, input: ^Input = nil) {
	if !runs(m) do return
	if ticks > 0 {
		for began := time.tick_now(); !m.packet.in_match; {
			if s := status(m); !s.server || s.state != .Connecting || time.tick_since(began) > time.Minute do break
			if time.tick_since(began) > 50 * time.Millisecond do time.sleep(time.Millisecond)
			frame(m, 1 / f32(rate(m)), input)
		}
	}
	for _ in 0 ..< ticks {
		before, there := m.packet.tick, m.packet.in_match
		frame(m, 1 / f32(rate(m)), input)
		if !there || !m.packet.in_match || m.packet.tick != before || m.still == before + 1 do continue
		s := status(m)
		if s.state == .None do continue // It's over
		t := travel(m)
		if t.state == .Replay {
			// A tick's time can be a hair short of the recording's, and Cheetah takes no more than a quarter of a
			// second
			if t.playing && int(t.shown) == before && t.shown < t.last && show(m, before + 1) {
				frame(m, 0, input)
				if before + 1 < int(t.last) do pause(m, false) // It ends there, and going on would begin it anew
			}
			continue
		}
		stepping := t.state == .Paused
		if stepping && m.stepped == 0 do continue
		// Fractions of a second add up to a hair less than they should, at 50 a second soon: a hundredth of a tick's
		// time puts that right, for a long while
		if !stepping && s.server {
			frame(m, 0.01 / f32(rate(m)), input)
			if !m.packet.in_match || m.packet.tick != before do continue
		}
		wait_for_tick(m, before, input, stepping, s.server)
	}
}

// Runs frames until the tick after `before` is there. Each tick's time that a match gets while it waits queues one more
// input before the ones to come. So it gets one when what it shows is another, as it is when the scene is there, and,
// for a scene that shows nothing new, now and then: after each wait four times as long as the one before. A step that's
// asked for again does the same. On another machine's match the time is for the network too, and that takes the time it
// takes.
@(private)
wait_for_tick :: proc(m: ^Match, before: int, input: ^Input, stepping, server: bool) {
	began := time.tick_now()
	last := began
	shown := unstamped(&m.packet, m.allocator)
	defer delete(shown, m.allocator)
	changes, give := 0, false
	next := 250 * time.Millisecond
	defer m.waiting = false
	for m.packet.in_match && m.packet.tick == before && (!stepping || m.stepped > 0) {
		waited := time.tick_since(began)
		if waited > time.Minute {
			m.still = before + 1
			problem(
				m,
				"a tick after %d was asked for, and none has come for a minute: a scene is still being prepared, or the match waits for others",
				before,
			)
			break
		}
		time.sleep(200 * time.Microsecond if waited < 50 * time.Millisecond else time.Millisecond)
		if waited >= next {
			give = true
			next *= 4
		}
		m.waiting = !give
		seconds: f32
		if !server {
			seconds = f32(time.duration_seconds(time.tick_lap_time(&last)))
		} else if give {
			seconds = 1.01 / f32(rate(m)) // A hair more than a tick's, which could be a hair short
		}
		give = false
		frame(m, seconds, input)
		if now := unstamped(&m.packet, m.allocator); !slice.equal(shown, now) {
			delete(shown, m.allocator)
			shown = now
			if changes += 1; changes <= 4 do give = true // Not for one that shows how far it is
		} else {
			delete(now, m.allocator)
		}
	}
}
