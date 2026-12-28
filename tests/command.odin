package tests

import "../build"
import "cheetah:match"
import "core:fmt"
import "core:os"
import "core:strings"
import "core:sync"
import "core:testing"
import "core:time"

// Runs the cheetah command, which is built once
cheetah :: proc(t: ^testing.T, args: ..string, dir := "", fails := false, loc := #caller_location) -> string {
	@(static) built: sync.Mutex
	@(static) there: bool
	program := #directory + "../.build/cheetah-tested" + EXE
	if sync.guard(&built); !there {
		// As cheetah.cmd does
		run(
			t,
			"odin",
			"build",
			"command",
			"-out:.build/cheetah-tested" + EXE,
			"-debug",
			"-vet",
			"-collection:cheetah=cheetah",
			"-ignore-unknown-attributes",
			"-resource:cheetah/native/utf8.rc",
			dir = #directory + "..",
		)
		there = true
	}
	line := make([dynamic]string)
	append(&line, program)
	for a in args {
		if !strings.has_prefix(a, "-into:") do append(&line, a)
	}
	for a in args {
		if strings.has_prefix(a, "-into:") do append(&line, a)
	}
	state, out, err, e := os.process_exec({command = line[:], working_dir = dir}, context.allocator)
	said := fmt.aprintf("%s%s", string(out), string(err))
	testing.expectf(
		t,
		e == nil && (state.exit_code != 0) == fails,
		"cheetah %v ended with %d\n%s",
		args,
		state.exit_code,
		said,
		loc = loc,
	)
	return said
}

one_match: sync.Mutex // A program can run one at a time

// The command as somebody uses it who has only read the guide
@(test)
command :: proc(t: ^testing.T) {
	context.allocator = kept()
	folder := GAMES + "/small"
	says :: proc(t: ^testing.T, folder, what: string, args: ..string, fails := false, loc := #caller_location) {
		said := cheetah(t, ..args, dir = folder, fails = fails, loc = loc)
		testing.expectf(
			t,
			strings.contains(said, what),
			"cheetah %v says nothing of `%s`:\n%s",
			args,
			what,
			said,
			loc = loc,
		)
	}
	says(t, folder, "is fine: 1 systems", "check", "sim")
	says(t, folder, "1 systems", "build", "sim", "--release")
	says(t, folder, "2: bat hp 97 bag 3 at 12.00 total 882000000000 true", "run", "sim", "--frames", "60")
	says(t, folder, "ms a tick", "profile", "sim", "--frames", "120")
	says(t, folder, "tick", "schedule", "sim")
	says(t, folder, "", "server", "sim")
	testing.expect(t, os.is_dir(GAMES + "/small/.build/server"))
	says(t, folder, "usage: cheetah", "help")
	says(t, folder, "has no command nonsense", "nonsense", fails = true)
	says(t, folder, "needs the folder with the rules", "check", fails = true)
	says(t, folder, "has no Odin sources", "check", "nowhere", fails = true)
	says(t, folder, "doesn't take --bogus", "build", "sim", "--bogus", fails = true)
	says(t, folder, "bogus", "run", "sim", "--bogus", fails = true)
	// A native package that uses the rules, by `cheetah odin`
	more := []string{"-into:.build/command", "-collection:game=."} // Another folder than the test `more` builds in
	cheetah(t, "build", "sim", more[0], more[1], dir = GAMES + "/more")
	says(
		t,
		GAMES + "/more",
		"Finished 16 tests",
		"odin",
		"test",
		"tests",
		"-define:ODIN_TEST_THREADS=1",
		"-define:CHEETAH_MATCH=.build/command/match",
		more[0],
		more[1],
	)
}

// Each setting gets to Cheetah, and what it has against one is said at the setting
@(test)
settings :: proc(t: ^testing.T) {
	context.allocator = kept()
	ALL :: `title = "Sets", tick_rate = 30, max_players = 3, timeout = 9, app_id = "com.sets.game", version = "1.2", host_migration = true, prediction_range = 12.5, max_rewind = 0.25, z_up = true, meter = 2, ticks_alongside_views = true`
	cases := []struct {
		name, odin, purr: string,
	} {
		{
			"all",
			ALL,
			`title = "Sets"; tickRate = 30; maxPlayers = 3; timeout = 9; appId = "com.sets.game"; version = "1.2"; hostMigration = true; predictionRange = 12.5; maxRewind = 0.25; zUp = true; meter = 2.0; ticksAlongsideViews = true;`,
		},
		{"delay", `prediction = .Delay`, `prediction = Prediction.Delay;`},
		{"owned", `prediction = .Owned`, `prediction = Prediction.Owned;`},
		{"shards", `shards = true, reach = 8`, `shards = true; reach = 8.0;`},
		{"zeros", `title = "", tick_rate = 0`, ``}, // Cheetah's own
		{"wrong", `app_id = "a-b"`, ``},
	}
	for c in cases {
		folder := fmt.aprintf("%s/small/.build/settings/%s", GAMES, c.name)
		write(
			t,
			fmt.aprintf("%s/sim/rules.odin", folder),
			fmt.aprintf(
				"package rules\nimport \"cheetah:sim\"\n@(settings)\nSETTINGS :: sim.Settings{{%s}}\n@(system) idle :: proc() {{}}\n",
				c.odin,
			),
		)
		r, _ := rules_of(t, "", folder)
		if c.name == "wrong" {
			testing.expect(t, !build.check(&r) && len(r.messages) > 0 && r.messages[0].line == 4, c.odin)
			continue
		}
		fine(t, &r, build.check(&r))
		got: string
		if at := strings.index(r.purr_source, "\nsettings"); at >= 0 {
			from := at + strings.index_byte(r.purr_source[at:], '{') + 1
			got = r.purr_source[from:][:strings.index_byte(r.purr_source[from:], '}')]
		}
		testing.expect_value(t, strings.join(strings.fields(got), " "), c.purr)
	}
}

// A game in a folder with letters that the machine's code page may not have, whose match runs in this program
@(test)
letters :: proc(t: ^testing.T) {
	context.allocator = kept()
	folder := fmt.aprintf("%s/small/.build/Rīga 空", GAMES)
	write(t, fmt.aprintf("%s/sim/lēvel.txt", folder), "as it was written")
	number :: proc(t: ^testing.T, folder: string, n: int) -> build.Rules {
		write(
			t,
			fmt.aprintf("%s/sim/rules.odin", folder),
			fmt.aprintf(
				`package rules
import "cheetah:sim"
@(event) Said :: struct {{ number: i32, length: i32 }}
@(system) say :: proc(time: sim.Time) {{ sim.send(Said{{%d, sim.char_count(#load("lēvel.txt", string))}}) }}
`,
				n,
			),
		)
		r, _ := rules_of(t, "", folder)
		fine(t, &r, build.compile(&r, {dev = true}, fmt.aprintf("%s/match", r.out)))
		return r
	}
	r := number(t, folder, 1)
	testing.expect(t, len(r.loads) == 1 && strings.has_suffix(r.loads[0], "lēvel.txt"), fmt.aprint(r.loads))
	sync.guard(&one_match)
	m: match.Match
	if why, ok := match.start(&m, fmt.aprintf("%s/match", r.out)); !ok do testing.fail_now(t, why)
	defer match.stop(&m)
	heard :: proc(m: ^match.Match) -> (number, length: i32) {
		match.run_ticks(m, 5)
		for e in match.all_events(m) {
			if strings.has_suffix(e.type, "Said") do return (^i32)(&e.bytes[0])^, (^i32)(&e.bytes[4])^
		}
		return
	}
	one, length := heard(&m)
	testing.expect_value(t, one, 1)
	testing.expect_value(t, length, 17)
	// It stands still while its rules are built again and again, as in a debugger, and takes the last of them then
	for n in 2 ..= 5 do number(t, folder, n)
	last: i32
	for began := time.tick_now(); last != 5 && time.tick_since(began) < 20 * time.Second; {
		if build.library_number(fmt.aprintf("%s/match", r.out)) != m.library_number do match.take_build(&m)
		last, _ = heard(&m)
	}
	testing.expect_value(t, last, 5)
	// The same rules again are no new build
	before := build.library_number(fmt.aprintf("%s/match", r.out))
	number(t, folder, 5)
	testing.expect_value(t, build.library_number(fmt.aprintf("%s/match", r.out)), before)
}

// As many files as a large game has: more than one command line takes
@(test)
many_files :: proc(t: ^testing.T) {
	context.allocator = kept()
	folder := fmt.aprintf("%s/misread/.build/many", GAMES)
	for n in 0 ..< 350 {
		write(t, fmt.aprintf("%s/sim/rules_that_are_not_there_yet_%d.odin", folder, n), "package misread\n")
	}
	write(t, fmt.aprintf("%s/sim/rules.odin", folder), read(t, GAMES + "/misread/sim/rules.odin"))
	for file in ([]string{"view.odin", "look.odin"}) {
		write(t, fmt.aprintf("%s/native/%s", folder, file), read(t, fmt.aprintf("%s/misread/native/%s", GAMES, file)))
	}
	r, _ := rules_of(t, "", folder)
	testing.expect(t, !build.check_native(&r, fmt.aprintf("%s/native", folder)))
	marked_errors(t, &r, fmt.aprintf("%s/native", folder))
}
