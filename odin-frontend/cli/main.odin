// cheetah: builds, runs and tests games written in Odin, whose simulation is a Cheetah match.
package cli

import "core:fmt"
import "core:hash"
import "core:os"
import "core:path/filepath"
import "core:strings"
import "core:time"
import "cheetah:match"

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
	if frontend := frontend_folder(); frontend != "" { // One that was built from sources there have been changes to since does what they said then
		exe, _ := os.get_executable_path(context.allocator)
		info, err := os.stat(exe, context.allocator)
		if err == nil && strings.has_prefix(slashes(exe), frontend) do for part in ([]string{"cli", "compiler"}) {
			if time.diff(info.modification_time, newest(join(frontend, part))) > 0 { tell("cheetah: its own sources have changed since it was built: `bash %s/dev-build.sh` builds it again", frontend); break }
		}
	}
	os.exit(run_command(command, rest))
}

usage :: proc() {
	fmt.println(`usage: cheetah <command> [game folder] [options]

  new         Begin a game in a new folder, with a title if you give one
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

// Runs the simulation in Cheetah's own runner
rules :: proc(p: Project, mode: Mode, rest: []string) -> int {
	if _, fine := lower(p); !fine do return 1
	line := make([dynamic]string)
	source := join(p.build, "purr")
	if !is_plain(p.build) { source = plain_copy(p); if source == "" do return 1 }
	append(&line, p.purr, "run", source)
	append(&line, "--release" if mode.release else mode.level if mode.level != "" else "-O0")
	if mode.release do append(&line, "--no-dev")
	plain, dir, brought := plain_paths(p, rest)
	if brought == nil do return 1
	append(&line, ..plain)
	unlock_build()
	ran := run_quietly(line[:], dir) // In the caller's folder, but for names it can't have: a file it names is one there
	ran.out, ran.err = as_given(brought^, ran.out), as_given(brought^, ran.err)
	building, playing := ran.err, ""
	playing_any := false
	if at := strings.index(ran.err, "purr: starting game"); at >= 0 {
		building = ran.err[:at]
		playing = ran.err[at:]
		playing_any = true
		if line_end := strings.index_byte(playing, '\n'); line_end >= 0 do playing = playing[line_end + 1:]
	}
	errors := translate(p, building)
	fmt.print(ran.out)
	for l in strings.split_lines_after_iterator(&playing) do fmt.print(l) // What the match says itself
	if ran.code != 0 && errors == 0 && !playing_any && len(strings.trim_space(ran.err)) > 0 do tell("%s", strings.trim_space(ran.err)) // Cheetah's own words for an argument it doesn't know
	if ran.code != 0 && errors == 0 && (ran.code < 0 || ran.code > 255) do complain("%s ended with 0x%08x", "the match" if playing_any || len(building) < len(ran.err) else "Cheetah's compiler", u32(ran.code))
	if !bring_back(brought^) do return ran.code if ran.code != 0 else 1
	return ran.code if errors == 0 else 1
}

// `files` go to these names. `names` are those that Cheetah's runner knows and the ones they were given for
Brought :: struct { files, names: [dynamic][2]string, folder: string }

// Cheetah's runner takes a file's name in the letters of this machine's own code page, and writes to another name for those it
// hasn't: such a file is read and written beside the build, whose folder it starts in, under a plain name.
is_plain :: proc(s: string) -> bool { for r in s do if r > 127 do return false; return true }

// A folder for this game whose path has no letters but plain ones: its .build, or one beside the frontend's or for passing files
plain_folder :: proc(p: Project) -> string {
	if is_plain(p.build) do return p.build
	passing, _ := os.temp_directory(context.allocator)
	for at in ([]string{join(p.frontend, ".build"), slashes(passing)}) do if at != "" && is_plain(at) do return fmt.aprintf("%s/cheetah-%s-%x", strings.trim_right(at, "/"), clean_name(p.name), hash.fnv64a(transmute([]u8)p.dir))
	complain("Cheetah's runner can't have the letters in %s in its path, and neither %s nor %s is without such", p.build, p.frontend, passing)
	return ""
}

// The lowered source there, where Cheetah's runner can start more programs of it. A file that's the same stays, and so does what was built
plain_copy :: proc(p: Project) -> string {
	folder := plain_folder(p)
	if folder == "" do return ""
	from, to := join(p.build, "purr"), join(folder, "purr")
	os.make_directory_all(to)
	ours, err := os.read_all_directory_by_path(from, context.allocator)
	if err != nil { complain("%s can't be read: %v", from, err); return "" }
	names: map[string]bool
	put :: proc(folder, name, text: string, names: ^map[string]bool) -> bool {
		names[name] = true
		old, e := os.read_entire_file(join(folder, name), context.allocator)
		if e == nil && string(old) == text do return true
		if os.write_entire_file(join(folder, name), transmute([]u8)text) != nil { complain("%s can't be written", join(folder, name)); return false }
		return true
	}
	for f in ours do if f.type != .Directory {
		data, e := os.read_entire_file(join(from, f.name), context.allocator)
		if e != nil { complain("%s can't be read: %v", join(from, f.name), e); return "" }
		text := string(data)
		if f.name == "game.purr" { // What it loads comes along: a path from here would be another there
			lines := strings.split_lines(text)
			for &l in lines do if strings.has_prefix(l, "asset ") && strings.has_suffix(l, "\";") {
				at := strings.index(l, " = \"")
				path := l[at + 4:len(l) - 2]
				whole, _ := filepath.clean(path if filepath.is_abs(path) else join(from, path), context.allocator)
				asset, e2 := os.read_entire_file(whole, context.allocator)
				if e2 != nil { complain("%s can't be read: %v", whole, e2); return "" }
				name := fmt.aprintf("loaded-%d", len(names))
				if !put(to, name, string(asset), &names) do return ""
				l = fmt.aprintf("%s = \"%s\";", l[:at], name)
			}
			text = strings.join(lines, "\n")
		}
		if f.name == "purr.packages" { // And so does a package that a runner can't name
			lines := strings.split_lines(text)
			for &l, i in lines do if whole := l if filepath.is_abs(l) || !strings.contains(l, "/") else slashes(filepath.clean(join(from, l), context.allocator) or_else l); !is_plain(whole) || whole != l {
				if is_plain(whole) && !strings.contains_any(whole, " \t#") { l = whole; continue }
				own := join(folder, fmt.aprintf("package-%d", i + 1))
				if !stands_alone(whole) do return ""
				count := 0
				if !copy_folder(whole, own, nil, nil, &count) do return ""
				l = fmt.aprintf("../package-%d", i + 1)
			}
			text = strings.join(lines, "\n")
		}
		if !put(to, f.name, text, &names) do return ""
	}
	theirs, _ := os.read_all_directory_by_path(to, context.allocator)
	for f in theirs do if f.type != .Directory && !names[f.name] do os.remove(join(to, f.name)) // An asset of before
	return to
}

plain_paths :: proc(p: Project, given: []string) -> (rest: []string, dir: string, brought: ^Brought) {
	READ :: []string{"--script", "--replay-match", "--replay-side"}
	WRITTEN :: []string{"--record-match", "--profile"}
	FOLDERS :: []string{"--data-dir", "--record-matches", "--shard-journal", "--assets"}
	brought = new(Brought)
	of :: proc(list: []string, a: string) -> bool { for l in list do if l == a do return true; return false }
	all_plain := true
	for a, i in given do if i > 0 && (of(READ, given[i - 1]) || of(WRITTEN, given[i - 1])) do all_plain &&= is_plain(absolute(a))
	if all_plain do return given, "", brought
	folder := plain_folder(p)
	if folder == "" do return nil, "", nil
	brought.folder = fmt.aprintf("%s/paths/%d-%x", folder, os.get_pid(), time.to_unix_nanoseconds(time.now())) // Its own: what couldn't be brought from another stays there
	if e := os.make_directory_all(brought.folder); e != nil && !os.is_dir(brought.folder) { complain("%s can't be made: %v", brought.folder, e); return nil, "", nil }
	out := make([dynamic]string)
	for a, i in given {
		switch {
		case i > 0 && of(READ, given[i - 1]):
			name := fmt.aprintf("read-%d", i)
			if e := os.copy_file(join(brought.folder, name), absolute(a)); e != nil { complain("%s can't be read: %v", a, e); return nil, "", nil }
			append(&brought.names, [2]string{name, a})
			append(&out, name)
		case i > 0 && of(WRITTEN, given[i - 1]):
			name := fmt.aprintf("made-%d", i)
			append(&brought.files, [2]string{name, absolute(a)})
			append(&brought.names, [2]string{fmt.aprintf("%s.rec", name), a})
			append(&out, fmt.aprintf("%s.rec", name))
		case i > 0 && of(FOLDERS, given[i - 1]): append(&out, absolute(a)) // From the caller's folder still
		case: append(&out, a)
		}
	}
	return out[:], brought.folder, brought
}

// What the runner made goes to the names that were asked for: `match ī.rec`, and with several players `match ī-1.rec` and `match ī.rec-1.side`.
// What can't be written there stays, and false says so
bring_back :: proc(b: Brought) -> (ok: bool) {
	ok = true
	if b.folder == "" do return
	made, _ := os.read_all_directory_by_path(b.folder, context.allocator)
	for m in made {
		there := true
		for f in b.files do if strings.has_prefix(m.name, f[0]) {
			after := m.name[len(f[0]):] // ".rec", "-1.rec", ".rec-1.side", ".rec.side"
			ext := filepath.ext(f[1])
			at := strings.index(after, ".rec")
			if at < 0 || after[0] != '.' && after[0] != '-' do continue // made-11 isn't of made-1
			to := fmt.aprintf("%s%s%s%s", f[1][:len(f[1]) - len(ext)], after[:at], ext, after[at + len(".rec"):])
			if e := os.copy_file(to, join(b.folder, m.name)); e != nil { complain("%s can't be written: %v. It's kept as %s", to, e, join(b.folder, m.name)); ok, there = false, false }
			else if ext != ".json" do fmt.printfln("%s", to)
		}
		if there do os.remove(join(b.folder, m.name))
	}
	if ok do os.remove(b.folder)
	return
}

// What Cheetah's runner says, with the names it was called with in place of the plain ones
as_given :: proc(b: Brought, text: string) -> string {
	text := text
	for f in b.files do if strings.contains(text, fmt.tprintf("%s-", f[0])) do for player in 1 ..= 64 { // `match ī-1.rec`
		ext := filepath.ext(f[1])
		name, to := fmt.tprintf("%s-%d.rec", f[0], player), fmt.tprintf("%s-%d%s", f[1][:len(f[1]) - len(ext)], player, ext)
		for at in ([]string{join(b.folder, name), name}) {
			other, _ := strings.replace_all(at, "/", "\\")
			text, _ = strings.replace_all(text, at, to)
			text, _ = strings.replace_all(text, other, to)
		}
	}
	#reverse for n in b.names { // read-11 before read-1
		for at in ([]string{join(b.folder, n[0]), n[0]}) {
			text, _ = strings.replace_all(text, at, n[1])
			other, _ := strings.replace_all(at, "/", "\\")
			text, _ = strings.replace_all(text, other, n[1])
		}
	}
	return text
}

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

server :: proc(p: Project, given: []string) -> int {
	if _, fine := lower(p); !fine do return 1
	line := make([dynamic]string)
	runs := false
	ends := false
	for a in given { if a == "--run" do runs = true; if a == "--frames" do ends = true }
	if runs do append(&line, p.purr, "run", join(p.build, "purr"), "--server", "--embedded-clients", "--anonymous", "--distribution")
	else do append(&line, p.purr, "build", join(p.build, "purr"), "--server", "--embedded-clients", "--distribution", "-o", join(p.build, "server"))
	for a in near(given) if runs else given do if a != "--run" do append(&line, a)
	if runs && !ends && os.get_env("PURR_HIDDEN", context.temp_allocator) == "1" do append(&line, "--frames", "1000000000") // Cheetah wants an end for one that only this machine reaches: this is after days
	if runs { unlock_build(); keep_children(); return run_here(line[:]) }
	start := time.tick_now()
	ran := run_quietly(line[:], p.dir)
	errors := translate(p, ran.err, ran_in = p.dir)
	fmt.print(ran.out)
	if ran.code != 0 { if errors == 0 do tell("%s", ran.err); return 1 }
	fmt.printfln("server      %s, in %s", took(start), join(p.build, "server"))
	return 0
}
