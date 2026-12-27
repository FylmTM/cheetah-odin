package cli

import "core:fmt"
import "core:os"
import "core:time"
import "cheetah:match"

// Whether several programs' recordings are of one match that was the same for all of them: each tick's inputs, commands,
// comings and goings, and its world, by its hash
one_match :: proc(paths: []string) -> bool {
	first: map[u32][]u8
	for path, i in paths {
		data, err := os.read_entire_file(path, context.allocator)
		if err != nil { complain("%s can't be read: %v", path, err); return false }
		ticks, ok := match.recorded_ticks(data, context.allocator)
		if !ok { complain("%s isn't a whole recording of a game", path); return false }
		if i == 0 { first = ticks; continue }
		both := 0
		differs := max(u32)
		for tick, record in ticks do if other, there := first[tick]; there {
			both += 1
			if string(record) != string(other) do differs = min(differs, tick)
		}
		if both == 0 { tell("%s and %s have no tick in common", paths[0], path); return false }
		if differs != max(u32) { tell("%s: ANOTHER MATCH than %s from tick %d", path, paths[0], differs); return false }
		fmt.printfln("%s: THE SAME MATCH: %d ticks in both", path, both)
	}
	return true
}

// A recording is of the program that made it: the game with its window, whose library plays it here, or Cheetah's own runner.
// The two keep a tick differently, and neither reads the other's.
replay :: proc(p: Project, mode: Mode, path: string) -> int {
	data, err := os.read_entire_file(path, context.allocator)
	if err != nil { complain("%s can't be read: %v", path, err); return 1 }
	if !build_match(p, mode, tests_match(p)) do return 1
	unlock_build()
	start := time.tick_now()
	m: match.Match
	if why, started := match.start(&m, tests_match(p), nil, p.name); !started { complain("%s", why); return 1 }
	t, why, shown := match.check_recording(&m, data)
	match.stop(&m)
	of_the_game := shown && t.unreadable == 0 && t.other_build < 2 // 1: of other rules, whose worlds are laid out as these are
	if of_the_game && t.differs != 0 {
		tell("%s: DIFFERENT at tick %d: its world was %16x, and this build makes %16x", path, t.differs, t.expected, t.got)
		return 1
	}
	if of_the_game && t.last > t.first && t.checked == t.last {
		fmt.printfln("%s: SAME: %d ticks (%d to %d)%s, %s", path, t.checked - t.first, t.first, t.last, ", with rules that have changed since" if t.other_build == 1 else "", took(start))
		return 0
	}
	code := rules(p, mode, {"--replay-match", path})
	if code != 0 {
		if shown && t.unreadable != 0 do why = fmt.aprintf("tick %d can't be read", t.unreadable)
		else if shown && t.other_build != 0 do why = "it's of a build with other data"
		else if shown do why = fmt.aprintf("%d of its %d ticks were checked", t.checked - min(t.first, t.checked), t.last - t.first)
		tell("The game itself can't play it either: %s", why)
	}
	return code
}
