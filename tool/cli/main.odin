// cheetah: builds, runs and tests games written in Odin, whose simulation is a Cheetah match.
package cli

import "core:fmt"
import "core:os"
import "core:strings"
import "core:time"

when ODIN_OS == .Windows {
	foreign import kernel32 "system:Kernel32.lib"
	@(default_calling_convention="system") foreign kernel32 { SetErrorMode :: proc(mode: u32) -> u32 --- }
}

main :: proc() {
	when ODIN_OS == .Windows do SetErrorMode(0x8003) // What crashes ends, here and in the programs it starts, and no window waits for an answer
	args := os.args[1:]
	if len(args) == 0 { usage(); os.exit(2) }
	command := args[0]
	rest := args[1:]
	if home := home_folder(); home != "" { // One that was built from sources there have been changes to since does what they said then
		exe, _ := os.get_executable_path(context.allocator)
		info, err := os.stat(exe, context.allocator)
		if err == nil && strings.has_prefix(slashes(exe), home) do for part in ([]string{"tool/cli", "frontend/compiler", "frontend/cheetah/match"}) {
			if time.diff(info.modification_time, newest(join(home, part))) > 0 { tell("cheetah: its own sources have changed since it was built. `bash %s/build.sh` builds it again, and so does cheetah.cmd once %s is deleted", home, slashes(exe)); break }
		}
	}
	os.exit(run_command(command, rest))
}

usage :: proc() {
	fmt.println(`usage: cheetah <command> [game folder] [options]

  new         Begin a game in a new folder, with a title if you give one. --graphics sdl3: drawn with SDL3 rather than raylib
  dev         Run the game and build what you change while it runs
  run         Build the game and run it. --release: optimized. --together <n>: as many programs in one match
  check       Check the whole game: Odin, the simulation's rules, the match's own compiler
  build       Build it. --release: optimized, as one program
  test        Build the simulation and run the game's tests. A name runs that one alone
  rules       Run the simulation with no window, as fast as it goes: --frames <n>, --seed <n>, --script <file>,
              --players <n> on a simulated network with --latency, --jitter and --loss, --record-match <file>
  replay      Play a recorded match again with no window, and check that every tick comes out the same. With the recordings of
              others who were in it, check that they all had one match
  profile     Run the simulation optimized for --frames <n> and show where the time went. --json <file>: all of it
  server      Build the match as a dedicated server. --linux: for Linux. --run: run it here
  package     The whole game in one folder, optimized, for others: .build/package. -o <folder>: there
  schedule    Show which systems run at the same time, and why the others wait
  bind        Write a Purr package's types and functions as Odin: a built-in one by name (box2d), or a folder
  native      Compile what cheetah:sim needs from Cheetah's own C, for programs that plain ` + "`odin build`" + ` makes
  lower       Write the simulation as Cheetah's own source, to look at: .build/purr/game.purr

-O0 to -O3 set how far the simulation is optimized. What follows run and dev goes to the game: cheetah run --help-game
lists what every game takes. The game's folder is this one, or the nearest above with a cheetah.json.`)
}

// The game's folder, if the first argument is one, and what's after it
project_of :: proc(args: []string) -> (p: Project, rest: []string, ok: bool) {
	from, others := ".", args
	if len(args) > 0 && !strings.has_prefix(args[0], "-") && os.is_dir(args[0]) { from = args[0]; others = args[1:] }
	p, ok = find_project(from)
	return p, others, ok
}

run_command :: proc(command: string, args: []string) -> int {
	switch command {
	case "help", "--help", "-h": usage(); return 0
	case "new": return new_game(args)
	case "bind": return bind(args)
	case "check", "build", "test", "rules", "schedule", "lower", "run", "dev", "replay", "profile", "server", "package", "native":
	case: complain("there is no command %s", command); usage(); return 2
	}
	p, given, ok := project_of(args)
	if !ok do return 1
	mode, rest := take_mode(given)
	if command == "test" || command == "replay" do lock_build(p, .Tests)
	if command != "dev" && command != "run" do lock_build(p) // It ends with the build, or with this program
	code :: proc(ok: bool) -> int { return 0 if ok else 1 }
	if (command == "check" || command == "build" || command == "lower" || command == "native") && len(rest) > 0 { complain("%s doesn't take %s", command, rest[0]); return 2 }
	switch command {
	case "check": return code(check_all(p))
	case "build": return code(build_all(p, mode))
	case "native": return code(ensure_native(p))
	case "test": return run_tests(p, mode, rest)
	case "schedule":
		if _, fine := lower(p); !fine do return 1
		line := make([dynamic]string)
		append(&line, p.purr, "schedule", join(p.build, "purr"))
		append(&line, ..rest)
		return run_here(line[:])
	case "lower":
		start := time.tick_now()
		result, fine := lower(p)
		if !fine do return 1
		fmt.printfln("%s: %d systems, %d variables agree with Odin's types, %s", p.name, result.systems, result.checked, took(start))
		return 0
	case "run":
		for &a in rest do if a == "--help-game" do a = "--help"
		return run_game(p, mode, rest)
	case "dev": return dev(p, mode, rest)
	case "package": return package_game(p, rest)
	case "replay":
		if len(rest) < 1 { complain("`cheetah replay <file>`: `cheetah run --record <file>` and `cheetah rules --record-match <file>` make one"); return 2 }
		for &path in rest {
			if strings.has_prefix(path, "-") { complain("replay takes recordings and nothing else, not %s", path); return 2 }
			path = absolute(path)
			if !os.exists(path) { complain("%s isn't there", path); return 1 }
		}
		result := replay(p, mode, rest[0])
		return result if result != 0 || len(rest) == 1 else code(one_match(rest))
	case "server": return server(p, rest)
	case "profile": return profile(p, rest)
	case "rules": return rules(p, mode, rest)
	}
	return 2
}

take_mode :: proc(args: []string) -> (mode: Mode, rest: []string) {
	others := make([dynamic]string)
	for a in args {
		switch a {
		case "--release": mode.release = true
		case "-O0", "-O1", "-O2", "-O3": mode.level = a
		case: append(&others, a)
		}
	}
	return mode, others[:]
}
