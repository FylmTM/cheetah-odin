// What a build puts in the folder that a match takes it from: in which order, and which old ones it leaves there; and
// what the options of `cheetah build` make of it.
package tests

import "../build"
import command_ "../command"
import "base:runtime"
import "cheetah:match"
import "core:fmt"
import "core:os"
import "core:strings"
import "core:sync"
import "core:testing"
import "core:thread"
import "core:time"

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
	files, number, ok := build.files_to_place(&r, work, to)
	fine(t, &r, ok)
	testing.expect_value(t, number, 1)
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
	files, number, ok = build.files_to_place(&r, work, to)
	testing.expect_value(t, number, 31)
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
	files, number, ok = build.files_to_place(&r, work, to)
	fine(t, &r, ok)
	testing.expect_value(t, len(files), 0)
	testing.expect_value(t, number, 31)
	// It says which names it was built with, and the match that runs it can tell
	library := fmt.aprintf("%s/game-31%s", to, build.LIBRARY)
	names := build.names_of(library)
	testing.expect(t, strings.has_prefix(names, "names-") && os.exists(fmt.aprintf("%s/%s", to, names)), names)
	testing.expect(t, match.library_mark(to) != 0 && match.library_mark(folder) == 0)
	// A build of other rules than the ones that were translated last isn't taken for theirs
	// Nor is one whose names aren't as they were written
	translated := fmt.aprintf("%s/%s", build.source_folder(r), names)
	for there in ([]bool{true, false}) {
		if there do write(t, translated, "[]")
		else do os.remove(translated)
		clear(&r.messages)
		_, _, ok = build.files_to_place(&r, work, to)
		testing.expect(t, !ok && len(r.messages) == 1 && strings.contains(r.messages[0].text, "isn't of the rules"))
	}
}

// The number is of the build that runs, also when a newer one gets there while Cheetah is taking this one
@(test)
number_that_runs :: proc(t: ^testing.T) {
	context.allocator = kept()
	folder := fmt.aprintf("%s/small/.out/numbers", GAMES)
	os.remove_all(folder)
	r, _ := rules_of(t, "", GAMES + "/small")
	r.out = fmt.aprintf("%s/out", folder)
	fine(t, &r, build.open(&r) && build.translate(&r))
	to := fmt.aprintf("%s/match", folder)
	fine(t, &r, build.compile(&r, QUICK, to))
	library :: proc(folder: string, n: int) -> string {return fmt.aprintf("%s/game-%d%s", folder, n, build.LIBRARY)}
	// Another number is another build to Cheetah, whatever is in it. It gets there whole, as from `build.place`
	put :: proc(folder: string, n: int) {
		new := fmt.aprintf("%s/%d.new", folder, n)
		if os.copy_file(new, library(folder, 1)) == nil do os.rename(new, library(folder, n))
	}

	// Cheetah waits for a build that can't be read yet, as this folder can't, and takes a newer one instead
	os.make_directory(library(to, 2))
	sync.guard(&one_match)
	later := thread.create_and_start_with_poly_data(to, proc(to: string) {
		context.allocator = kept()
		time.sleep(200 * time.Millisecond)
		put(to, 3)
	})
	defer thread.destroy(later)
	m: match.Match
	if why, ok := match.start(&m, to); !ok do testing.fail_now(t, why)
	defer match.stop(&m)
	testing.expect_value(t, m.library_number, 3)

	// The fifth gets there right after the fourth took over, before the match has heard of that
	Log_Next :: proc "c" (e: match.Handle, out: [^]u32) -> bool // What's said begins with its weight and its kind
	@(static) log_next: Log_Next
	@(static) into: string
	log_next, into = transmute(Log_Next)m.api.log_next, to
	hooked: Log_Next = proc "c" (e: match.Handle, out: [^]u32) -> bool {
		log_next(e, out) or_return
		if (out[1] == 3 || out[1] == 4) && into != "" {
			context = runtime.default_context()
			put(into, 5)
			into = ""
		}
		return true
	}
	m.api.log_next = transmute(type_of(m.api.log_next))hooked
	put(to, 4)
	for reloads in 1 ..= 2 {
		for began := time.tick_now(); m.reloads < reloads && time.tick_since(began) < 20 * time.Second; {
			match.take_build(&m)
			match.frame(&m, 1.0 / 60)
		}
		testing.expect_value(t, m.reloads, reloads)
		testing.expect_value(t, m.library_number, 3 + reloads)
	}
}

// What's marked `dev` is in a build unless its options say otherwise, and no option gets to Cheetah that nobody gave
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
		said := cheetah(t, ..line[:], dir = GAMES + "/more")
		// It says what it starts, and adds nothing to it that nobody asked for
		started := ""
		for l in lines_of(said) do if strings.has_prefix(l, "> ") && strings.contains(l, " unity ") do started = l
		testing.expect(t, started != "" && strings.has_suffix(started, " --dev") == dev, said)
		testing.expect(t, !strings.contains(started, " -O") && !strings.contains(started, " --release"), started)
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
