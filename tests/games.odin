// Tests that run whole matches. Most have their checks beside the game, in tests/games/<name>/tests.
package tests

import "../build"
import "core:fmt"
import "core:os"
import "core:strings"
import "core:testing"

// Every kind of value between a match and native code, commands, input, time travel, checkpoints, wrong types
@(test)
kinds :: proc(t: ^testing.T) {
	context.allocator = kept()
	r, _ := rules_of(t, "kinds")
	game_tests(t, &r, misreads = true)
}

// JSON, several inputs, the console, results, preparation
@(test)
more :: proc(t: ^testing.T) {
	context.allocator = kept()
	r, _ := rules_of(t, "more")
	game_tests(t, &r)
	game_tests(t, &r, {optimization = .Release}, more = {"-o:speed"})
}

// Cheetah's packages by way of `cheetah bind`: what the match prints is what is known of them
@(test)
packages :: proc(t: ^testing.T) {
	context.allocator = kept()
	r, _ := rules_of(t, "packages")
	for level in ([]string{"-O0", "-O2"}) {
		same_lines(
			t,
			sorted(play(t, &r, "--frames", "200", level)),
			lines_of(read(t, GAMES + "/packages/expected.txt")),
			level,
		)
	}
	game_tests(t, &r)
}

// The same game in Purr and in Odin: every number that both print. The first is Cheetah's own test of its vehicles, for
// each of the things that a car does there
@(test)
cars :: proc(t: ^testing.T) {
	context.allocator = kept()
	r, _ := rules_of(t, "cars")
	for seed in ([]string{"0", "1", "2", "3", "4", "5"}) {
		ours := as_the_original(t, &r, 120, "--frames", "480", "--seed", seed)
		if seed == "4" do testing.expect(t, has_line(ours, "stands true"), "no wheel stood on the floor")
	}
}

// Someone who walks, jabs and falls out of step
@(test)
animated :: proc(t: ^testing.T) {
	context.allocator = kept()
	r, _ := rules_of(t, "animated")
	as_the_original(t, &r, 75, "--frames", "400", "--seed", "0")
	game_tests(t, &r)
}

// Scenes that take each other's place, and what else goes by the entity or the clock
@(test)
scenes :: proc(t: ^testing.T) {
	context.allocator = kept()
	r, _ := rules_of(t, "scenes")
	ours := as_the_original(t, &r, 29, "--frames", "110", "--seed", "0")
	testing.expect(
		t,
		has_line(ours, "2 again false true") && has_line(ours, "5 tick 6 tasks 3 burns 2"),
		"it lost what it's about",
	)
}

// Cheetah's own test of a world in regions
@(test)
regions :: proc(t: ^testing.T) {
	context.allocator = kept()
	r, _ := rules_of(t, "shards")
	one := as_the_original(t, &r, 100, "--frames", "800", "--seed", "0", "--shards", "1", "--shard-width", "20")
	as_the_original(t, &r, 100, "--frames", "800", "--seed", "0", "--shards", "2", "--shard-width", "20")
	four := as_the_original(t, &r, 100, "--frames", "800", "--seed", "0", "--shards", "4", "--shard-width", "20")
	testing.expect(t, strings.join(one, "\n") != strings.join(four, "\n"), "the world was never in regions")
}

as_the_original :: proc(
	t: ^testing.T,
	r: ^build.Rules,
	fewest: int,
	args: ..string,
	loc := #caller_location,
) -> []string {
	// Cheetah writes beside the sources that it builds, so they're copied
	original := fmt.aprintf("%s/original", r.out)
	copy_files(t, fmt.aprintf("%s/original", r.collections["game"]), original)
	if clips := fmt.aprintf("%s/clips", r.folder); os.is_dir(clips) {
		copy_files(t, clips, fmt.aprintf("%s/clips", original))
	}
	line := make([dynamic]string)
	append(&line, r.purr, "run", original)
	append(&line, ..args)
	theirs := make([dynamic]string)
	build.can_run_again(original)
	state, out, err, _ := os.process_exec({command = line[:]}, context.allocator)
	for l in lines_of(fmt.aprintf("%s%s", string(out), string(err))) {
		if l[0] >= '0' && l[0] <= '9' do append(&theirs, l)
	}
	testing.expectf(
		t,
		state.exit_code == 0 && len(theirs) >= fewest,
		"%s in Purr ended with %d after %d lines\n%s",
		original,
		state.exit_code,
		len(theirs),
		string(err),
		loc = loc,
	)
	ours := sorted(play(t, r, ..args, loc = loc))
	same_lines(t, ours, sorted(theirs[:]), fmt.aprint(args), loc)
	return ours
}

has_line :: proc(lines: []string, part: string) -> bool {
	for l in lines {
		if strings.contains(l, part) do return true

	}
	return false
}

copy_files :: proc(t: ^testing.T, from, to: string) {
	os.make_directory_all(to)
	entries, _ := os.read_all_directory_by_path(from, context.allocator)
	for e in entries {
		if e.type == .Directory {
			if e.name[0] != '.' do copy_files(t, e.fullpath, fmt.aprintf("%s/%s", to, e.name))
			continue
		}
		if err := os.copy_file(fmt.aprintf("%s/%s", to, e.name), e.fullpath); err != nil {
			testing.fail_now(t, fmt.aprintf("%s can't be copied: %v", e.fullpath, err))
		}
	}
}
