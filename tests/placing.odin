// What a build puts in the folder that a match takes it from: in which order, and which old ones it leaves there; and
// what the options of `cheetah build` make of it.
package tests

import "../build"
import command_ "../command"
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
	folder := fmt.aprintf("%s/small/.out/places", GAMES)
	os.remove_all(folder)
	r, _ := rules_of(t, "", GAMES + "/small")
	r.out = fmt.aprintf("%s/out", folder)
	fine(t, &r, build.open(&r) && build.translate(&r))
	work, to := fmt.aprintf("%s/work", folder), fmt.aprintf("%s/match", folder)
	fine(t, &r, build.compile(&r, {optimization = .O0, dev = true, work = work}))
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
		option:       string,
		optimization: build.Optimization,
		dev:          bool,
	} {
		{"", .Debug, true},
		{"-O0", .O0, true},
		{"-O1", .O1, true},
		{"-O2", .O2, true},
		{"-O3", .O3, true},
		{"--no-dev", .Debug, false},
		{"--release", .Release, false},
		{"--distribution", .Distribution, false},
	}
	for c in cases {
		settings, wrong := command_.build_settings({c.option} if c.option != "" else {})
		testing.expect_value(t, wrong, "")
		testing.expect_value(t, settings, build.Settings{optimization = c.optimization, dev = c.dev})
	}
	for dev in ([]bool{true, false}) {
		into := "-into:.out/options/with" if dev else "-into:.out/options/without"
		os.remove_all(fmt.aprintf("%s/more/%s", GAMES, into[len("-into:"):]))
		line := make([dynamic]string)
		append(&line, "build", "sim", "-collection:game=.", into)
		if !dev do append(&line, "--no-dev")
		cheetah(t, ..line[:], dir = GAMES + "/more")
		// Cheetah's compiler writes this only when it takes the engine that comes with the SDK, and compiles none
		taken := fmt.aprintf("%s/more/%s/purr/.purr/native-debug/editor-engine.check", GAMES, into[len("-into:"):])
		if os.get_env("CHEETAH_SDK", context.allocator) == "" do testing.expect(t, os.exists(taken), taken)
		sync.guard(&one_match)
		m: match.Match
		folder := fmt.aprintf("%s/more/%s/match", GAMES, into[len("-into:"):])
		if why, ok := match.start(&m, folder); !ok do testing.fail_now(t, why)
		testing.expect_value(t, match.has_command(&m, "cheat"), dev)
		testing.expect_value(t, match.has_console(&m), dev)
		testing.expect(t, match.has_command(&m, "say"))
		match.stop(&m)
	}
}

// Cheetah's engine is compiled for the first game, and the next one gets it without a compiler. What doesn't go with the
// SDK is made anew. No other test builds with these options, as this one spoils what's kept for them
@(test)
engine_kept :: proc(t: ^testing.T) {
	context.allocator = kept()
	if os.get_env("CHEETAH_SDK", context.allocator) != "" do return // Of that one nothing is kept
	MADE :: "native-release-O0/engine"
	MARK :: "after the end of an object, where no linker looks"
	run_in :: proc(t: ^testing.T, name: string) -> (engine: string) {
		r, _ := rules_of(t, "", GAMES + "/small")
		r.out = fmt.aprintf("%s/small/.out/engine/%s", GAMES, name)
		os.remove_all(r.out)
		fine(t, &r, build.open(&r) && build.translate(&r))
		play(t, &r, "--frames", "2", "--release", "-O0")
		return fmt.aprintf("%s/purr/.purr/%s", r.out, MADE)
	}
	is_marked :: proc(t: ^testing.T, engine: string) -> bool {
		return strings.has_suffix(read(t, fmt.aprintf("%s/log.c.o", engine)), MARK)
	}
	shared := slashes(fmt.aprintf("%s/.out/sdk/engine-%s/%s", ROOT, build.SDK, MADE))
	os.remove_all(shared)
	first := run_in(t, "first")
	stamp := read(t, fmt.aprintf("%s/stamp", first))
	testing.expect_value(t, read(t, fmt.aprintf("%s/stamp", shared)), stamp)
	write(t, fmt.aprintf("%s/log.c.o", shared), fmt.aprintf("%s%s", read(t, fmt.aprintf("%s/log.c.o", shared)), MARK))
	testing.expect(t, is_marked(t, run_in(t, "second")), "the second game compiled an engine of its own")
	// Of another SDK
	write(t, fmt.aprintf("%s/stamp", shared), "of something else")
	testing.expect(t, !is_marked(t, run_in(t, "third")), "the third game took an engine that doesn't fit")
	testing.expect_value(t, read(t, fmt.aprintf("%s/stamp", shared)), stamp)
	testing.expect(t, !is_marked(t, shared), "what doesn't fit is still kept")
}
