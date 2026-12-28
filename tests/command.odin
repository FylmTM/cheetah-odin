// The `cheetah` command as somebody uses it from a console.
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
	program := #directory + "../.out/cheetah-tested" + EXE
	if sync.guard(&built); !there {
		// As cheetah.cmd does
		r := build.Rules {
			home = slashes(#directory + ".."),
		}
		line := make([dynamic]string)
		append(&line, "odin", "build", "command", "-out:.out/cheetah-tested" + EXE, "-o:none", "-vet")
		append(&line, "-collection:cheetah=packages", "-ignore-unknown-attributes")
		append(&line, ..build.program_flags(r))
		run(t, ..line[:], dir = #directory + "..")
		there = true
	}
	line := make([dynamic]string)
	append(&line, program)
	append(&line, ..args)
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
	folder :: GAMES + "/small"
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
	says(t, folder, "/.out/purr: 1 systems", "translate", "sim")
	// Cheetah's own command line gets what's given, and nothing else
	os.remove(folder + "/.out/profile.json")
	RUN :: "run .out/purr --frames 60 --data-dir .out/saved --profile .out/profile.json"
	runs := make([dynamic]string)
	append(&runs, "purr")
	append(&runs, ..strings.split(RUN, " "))
	said := cheetah(t, ..runs[:], dir = folder)
	testing.expect(t, strings.contains(said, " " + RUN + "\n"), said)
	testing.expect(t, strings.contains(said, "2: bat hp 97 bag 3 at 12.00 total 882000000000 true"), said)
	testing.expect(t, strings.contains(read(t, folder + "/.out/profile.json"), "systems"))
	testing.expect(t, strings.contains(read(t, folder + "/.out/schedule.txt"), "tick"))
	says(t, folder, "usage: cheetah", "help")
	says(t, folder, "has no command nonsense", "nonsense", fails = true)
	says(t, folder, "needs the folder with the rules", "check", fails = true)
	says(t, folder, "has no Odin sources", "check", "nowhere", fails = true)
	says(t, folder, "doesn't take --bogus", "build", "sim", "--bogus", fails = true)
	says(
		t,
		folder,
		"takes one of --release and --distribution",
		"build",
		"sim",
		"--release",
		"--distribution",
		fails = true,
	)
	says(t, folder, "doesn't take --bogus", "translate", "sim", "--bogus", fails = true)
	// Names of an earlier translation go, and nothing else does
	NOTES, OLD :: folder + "/.out/purr/names-notes.json", folder + "/.out/purr/names-0123456789abcdef.json"
	write(t, NOTES, "mine")
	write(t, OLD, "[]")
	cheetah(t, "translate", "sim", dir = folder)
	testing.expect(t, os.exists(NOTES) && !os.exists(OLD))
	os.remove(NOTES)
	says(t, folder, "run doesn't take '--bogus'", "purr", "run", "--bogus", fails = true)
	// Without a folder it takes the one called rules
	NAMED :: folder + "/.out/named"
	write(t, NAMED + "/rules/game.odin", read(t, folder + "/sim/game.odin"))
	says(t, NAMED, "1 systems", "check")
	// What's after `--` is the program's, whatever it's called. It's called by its folder
	write(
		t,
		folder + "/.out/says/main.odin",
		"package says\nimport \"core:fmt\"\nimport \"core:os\"\nmain :: proc() {fmt.println(os.args[1:], #config(CHEETAH_MATCH, \"\"))}\n",
	)
	SAID :: `["-into:a", "-collection:b=c", "--"]`
	after := []string{"--", "-into:a", "-collection:b=c", "--"}
	line := make([dynamic]string)
	append(&line, "odin", "run", ".out/says")
	append(&line, ..after)
	says(t, folder, SAID, ..line[:])
	program := folder + "/.out/bin/.out-says" + EXE
	testing.expect(t, !os.exists(program), "Odin's own `run` leaves no program")
	cheetah(t, "odin", "build", ".out/says", dir = folder)
	testing.expect(t, os.exists(program), "the program isn't in .out/bin")
	clear(&line)
	append(&line, "odin", "run", ".out/says", "-into:.out/elsewhere", "-out:.out/says-here" + EXE, "-keep-executable")
	append(&line, ..after)
	says(t, folder, SAID + " .out/elsewhere/match", ..line[:])
	testing.expect(t, os.exists(folder + "/.out/says-here" + EXE))
	// Initial values that nothing needs are looked at all the same
	write(
		t,
		folder + "/.out/unused/rules.odin",
		"package rules\nimport \"cheetah:sim\"\nPlain :: struct {n: i32}\n@(initial)\nPLAIN :: Plain{n = 1}\n@(system) idle :: proc() {_ = sim.Time{}}\n",
	)
	says(t, folder, "initial values are of a component", "check", ".out/unused", fails = true)
	// A native package that uses the rules, by `cheetah odin`: it finds the match that was built into the same folder
	write(t, folder + "/.out/uses/uses_test.odin", USES)
	more := []string{"-into:.out/command", "-collection:game=."}
	cheetah(t, "build", "sim", "-O0", more[0], more[1], dir = folder)
	says(t, folder, "The test was successful", "odin", "test", ".out/uses", more[0], more[1])
}

USES :: `package uses
import "cheetah:match"
import "core:testing"
import game "game:sim"
@(test) starts :: proc(t: ^testing.T) {
	m: match.Match
	why, ok := match.start(&m, match.FOLDER)
	if !testing.expect(t, ok, why) do return
	defer match.stop(&m)
	match.run_ticks(&m, 3)
	testing.expect_value(t, len(match.rows(&m, game.Player)), 3)
}
`

// The scripts take the command as its sources are now, from any folder and several at once, and give on what they get
@(test)
launcher :: proc(t: ^testing.T) {
	context.allocator = kept()
	HOME :: #directory + "../.out/another home"
	for folder in ([]string{"command", "build", "compiler", "packages/match", "packages/sim", "packages/native"}) {
		os.remove_all(fmt.aprintf("%s/%s", HOME, folder)) // Of an earlier run
		copy_files(t, fmt.aprintf("%s/%s", ROOT, folder), fmt.aprintf("%s/%s", HOME, folder))
	}
	for name in ([]string{"cheetah", "cheetah.cmd"}) {
		write(t, fmt.aprintf("%s/%s", HOME, name), read(t, fmt.aprintf("%s/%s", ROOT, name)))
	}
	os.make_directory_all(HOME + "/else where")
	begin :: proc(t: ^testing.T, args: ..string) -> os.Process {
		line := make([dynamic]string)
		when ODIN_OS == .Windows {
			append(&line, "cmd", "/c", `..\cheetah.cmd`)
		} else {
			append(&line, "sh", "../cheetah")
		}
		append(&line, ..args)
		p, e := os.process_start({command = line[:], working_dir = HOME + "/else where"})
		if e != nil do testing.fail_now(t, fmt.aprint(e))
		return p
	}
	first, _ := os.process_wait(begin(t, "seven words", "a  b"))
	testing.expect_value(t, first.exit_code, 2)
	// From here on there's such a command
	main := HOME + "/command/main.odin"
	changed, _ := strings.replace(
		read(t, main),
		`case "bind":`,
		"case \"seven words\":\n\t\treturn 7 if rest[0] == \"a  b\" else 8\n\tcase \"bind\":",
		1,
	)
	write(t, main, changed)
	all := []os.Process {
		begin(t, "help"),
		begin(t, "seven words", "a  b"),
		begin(t, "nonsense"),
		begin(t, "seven words", "a b"),
	}
	for wanted, i in ([]int{0, 7, 2, 8}) {
		state, _ := os.process_wait(all[i])
		testing.expect_value(t, state.exit_code, wanted)
	}
	left, _ := os.read_all_directory_by_path(HOME + "/.out/run", context.allocator)
	testing.expect_value(t, len(left), 0)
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
		folder := fmt.aprintf("%s/small/.out/settings/%s", GAMES, c.name)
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
	folder := fmt.aprintf("%s/small/.out/Rīga 空", GAMES)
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
		fine(t, &r, build.compile(&r, QUICK, fmt.aprintf("%s/match", r.out)))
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
	testing.expect_value(t, m.library_number, build.library_number(fmt.aprintf("%s/match", r.out)))
	// The same rules again are no new build
	before := build.library_number(fmt.aprintf("%s/match", r.out))
	number(t, folder, 5)
	testing.expect_value(t, build.library_number(fmt.aprintf("%s/match", r.out)), before)
}

// As many files as a large game has: more than one command line takes
@(test)
many_files :: proc(t: ^testing.T) {
	context.allocator = kept()
	folder := fmt.aprintf("%s/misread/.out/many", GAMES)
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
