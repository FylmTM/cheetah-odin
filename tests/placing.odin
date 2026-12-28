// What a build puts in the folder that a match takes it from: in which order, and which old ones it leaves there; and
// what the options of `cheetah build` make of it.
package tests

import "../build"
import "cheetah:match"
import "core:fmt"
import "core:os"
import "core:strings"
import "core:sync"
import "core:testing"

// A match that runs takes a library as soon as it's there, so it comes last, and what's there already isn't written again
@(test)
places :: proc(t: ^testing.T) {
	context.allocator = kept()
	folder := fmt.aprintf("%s/small/.build/places", GAMES)
	os.remove_all(folder)
	r, _ := rules_of(t, "", GAMES + "/small")
	r.out = fmt.aprintf("%s/out", folder)
	fine(t, &r, build.open(&r) && build.translate(&r))
	work, to := fmt.aprintf("%s/work", folder), fmt.aprintf("%s/match", folder)
	fine(t, &r, build.compile(&r, {dev = true, work = work}))
	files, ok := build.files_to_place(&r, work, to)
	fine(t, &r, ok)
	is_library :: proc(path: string) -> bool {
		name := path[strings.last_index_byte(path, '/') + 1:]
		return strings.has_prefix(name, "game-") && strings.has_suffix(name, build.LIBRARY)
	}
	testing.expect(t, len(files) >= 3 && strings.contains(files[0].to, "/names-"), fmt.aprint(files))
	for f, i in files do testing.expect_value(t, is_library(f.to), i == len(files) - 1)
	// Those that no match takes any more go, and what isn't a library stays
	for n in 1 ..= 30 do write(t, fmt.aprintf("%s/game-%d%s", to, n, build.LIBRARY), "an old one")
	write(t, fmt.aprintf("%s/game-notes.txt", to), "mine")
	testing.expect_value(t, build.library_number(to), 30)
	files, ok = build.files_to_place(&r, work, to)
	fine(t, &r, ok && build.place(&r, files))
	testing.expect_value(t, build.library_number(to), 31)
	left := 0
	for e in os.read_all_directory_by_path(to, context.allocator) or_else nil {
		if is_library(slashes(e.fullpath)) do left += 1
		testing.expectf(t, !strings.has_suffix(e.name, ".new"), "%s was left there", e.name)
	}
	testing.expect_value(t, left, 20)
	testing.expect(t, !os.exists(fmt.aprintf("%s/game-11%s", to, build.LIBRARY)))
	testing.expect(t, os.exists(fmt.aprintf("%s/game-notes.txt", to)))
	files, ok = build.files_to_place(&r, work, to)
	fine(t, &r, ok)
	testing.expect_value(t, len(files), 0)
	// It says which names it was built with, and the match that runs it can tell
	library := fmt.aprintf("%s/game-31%s", to, build.LIBRARY)
	names := build.names_of(library)
	testing.expect(t, strings.has_prefix(names, "names-") && os.exists(fmt.aprintf("%s/%s", to, names)), names)
	testing.expect(t, match.library_mark(to) != 0 && match.library_mark(folder) == 0)
	// A build of other rules than the ones that were translated last isn't taken for theirs
	write(t, fmt.aprintf("%s/purr/names.json", r.out), "[]")
	_, ok = build.files_to_place(&r, work, to)
	testing.expect(t, !ok && strings.contains(r.messages[len(r.messages) - 1].text, "isn't of the rules"))
}

// What's marked `dev` is in a build unless its options say otherwise
@(test)
options :: proc(t: ^testing.T) {
	context.allocator = kept()
	cases := []struct {
		option: string,
		dev:    bool,
	}{{"", true}, {"-O0", true}, {"-O2", true}, {"--no-dev", false}, {"--release", false}, {"--distribution", false}}
	for one in cases {
		into := fmt.aprintf(".build/options/%s", strings.trim_left(one.option, "-") if one.option != "" else "none")
		line := make([dynamic]string)
		append(&line, "build", "sim", "-collection:game=.", fmt.aprintf("-into:%s", into))
		if one.option != "" do append(&line, one.option)
		cheetah(t, ..line[:], dir = GAMES + "/more")
		sync.guard(&one_match)
		m: match.Match
		if why, ok := match.start(&m, fmt.aprintf("%s/more/%s/match", GAMES, into)); !ok do testing.fail_now(t, why)
		testing.expectf(
			t,
			match.has_command(&m, "cheat") == one.dev && match.has_console(&m) == one.dev,
			"cheetah build %s: dev is %v",
			one.option,
			!one.dev,
		)
		testing.expect(t, match.has_command(&m, "say"))
		match.stop(&m)
	}
}
