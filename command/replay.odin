// `cheetah replay`: plays recordings again, and compares those of several players of one match.
package command

import "../build"
import "cheetah:match"
import "core:fmt"
import "core:os"

// Plays the first with the library in .out/match, and compares the others with it
replay :: proc(r: ^build.Rules, paths: []string) -> int {
	if len(paths) == 0 {
		fmt.eprintln("cheetah replay <recording>...: match.save_recording makes one")
		return 2
	}
	first: map[u32][]u8
	for path, i in paths {
		data, err := os.read_entire_file(path, context.allocator)
		if err != nil {
			fmt.eprintfln("%s can't be read: %v", path, err)
			return 1
		}
		ticks, ok := match.recorded_ticks(data, context.allocator)
		if !ok {
			fmt.eprintfln("%s isn't a whole recording", path)
			return 1
		}
		if i == 0 {
			first = ticks
			if !plays_the_same(r, path, data) do return 1
			continue
		}
		// Each tick's inputs, commands, comings and goings, and its world by its hash
		both, differs := 0, max(u32)
		for tick, record in ticks {
			if other, there := first[tick]; there {
				both += 1
				if string(record) != string(other) do differs = min(differs, tick)
			}
		}
		if both == 0 {
			fmt.eprintfln("%s and %s have no tick in common", paths[0], path)
			return 1
		}
		if differs != max(u32) {
			fmt.eprintfln("%s: another match than %s from tick %d", path, paths[0], differs)
			return 1
		}
		fmt.printfln("%s: the same match, with %d ticks in both", path, both)
	}
	return 0
}

plays_the_same :: proc(r: ^build.Rules, path: string, data: []u8) -> bool {
	match.only_this_machine()
	m: match.Match
	if why, ok := match.start(&m, fmt.aprintf("%s/match", r.out if r.out != "" else build.OUT)); !ok {
		fmt.eprintln(why)
		return false
	}
	defer match.stop(&m)
	t, why, ok := match.check_recording(&m, data)
	switch {
	case !ok:
		fmt.eprintfln("%s: %s", path, why)
	case t.other_build == 2:
		fmt.eprintfln("%s is of a build with other data. Cheetah's runner has other data too:", path)
		fmt.eprintln("what it recorded it also plays, with `cheetah purr run .out/purr --replay-match <file>`")
	case t.unreadable != 0:
		fmt.eprintfln("%s: tick %d can't be read", path, t.unreadable)
	case t.differs != 0:
		fmt.eprintfln(
			"%s: different at tick %d: its world was %16x, and this build makes %16x",
			path,
			t.differs,
			t.expected,
			t.got,
		)
	case t.last <= t.first || t.checked != t.last:
		fmt.eprintfln(
			"%s: only %d of its %d ticks were checked",
			path,
			t.checked - min(t.first, t.checked),
			t.last - t.first,
		)
	case:
		fmt.printfln(
			"%s: all %d ticks come out the same%s",
			path,
			t.last - t.first,
			", with rules that have changed since" if t.other_build == 1 else "",
		)
		return true
	}
	return false
}
