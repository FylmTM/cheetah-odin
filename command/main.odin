// cheetah: checks, builds and runs the rules of a Cheetah match that are written in Odin. What it does is in ../build,
// which a game's own build tool can use in its place.
package command

import "../build"
import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:strings"

USAGE :: `usage: cheetah <command> [<rules>] [options]

<rules> is the folder of the Odin package with the rules: the folder rules here, if none is given.

  build [<rules>]                Build the rules as a library, for match.start: .out/match
      --release                  Optimized. -O0 to -O3 say how far, for the rules and Cheetah's engine. Without any, the rules
                                 aren't and the engine is
      --distribution             For others: optimized, with no paths of this machine in it
      --no-dev                   Without what's marked @(…, dev). So are --release and --distribution
  odin <run|build|test> <package> [options]
                                 Run Odin for a package that uses the rules or cheetah:match, with the flags it needs.
                                 The program goes to .out/bin, and tests run one after another. What's given counts:
                                 -out:<file>, -define:ODIN_TEST_THREADS=<n>, and any other option of Odin's
  check [<rules>] [<package>...] Check the rules, and native packages that use them: a view, tests, tools
  run [<rules>]                  Run the rules without a window, in Cheetah's own runner: --frames <n>, --seed <n>, --script <file>,
                                 --players <n> on a simulated network, --record-match <file>, --replay-match <file>.
                                 What they save goes to .out/saved, or to --data-dir <folder>.
                                 --lan: others can join
  profile [<rules>]              Run them optimized and show where a tick's time goes. --frames <n>, 1200 without it
  schedule [<rules>]             Show which systems run at the same time, and why the others wait
  server [<rules>]               Build a dedicated server: .out/server. --linux: for Linux
  replay <recording>...          Play what match.save_recording kept with the library in .out/match, and check that each tick
                                 comes out the same. With more of them, check that all are of one match
  bind <package> [<folder>]      Write a Purr package's types and functions as Odin: Cheetah's own by name (box2d), or a folder

For all of them:
  -collection:<name>=<folder>    A collection that the rules or the native packages import from
  -into:<folder>                 Where everything that's made goes, .out without it`

RULES :: "rules" // The folder with the rules, where none is given

main :: proc() {
	if code, done := update(); done do os.exit(code)
	os.exit(command(os.args[1:]))
}

command :: proc(args: []string) -> int {
	if len(args) == 0 || args[0] == "help" || args[0] == "--help" || args[0] == "-h" {
		fmt.println(USAGE)
		return 0 if len(args) > 0 else 2
	}
	r := build.Rules {
		tools = {say = proc(text: string) {fmt.eprintfln("cheetah: %s", text)}},
	}
	rest := make([dynamic]string)
	for a, i in args[1:] {
		if a == "--" {
			append(&rest, ..args[1 + i:]) // What comes after it is another program's
			break
		} else if strings.has_prefix(a, "-into:") {
			r.out = a[len("-into:"):]
		} else if at := strings.index_byte(a, '='); at > 0 && strings.has_prefix(a, "-collection:") {
			r.collections[a[len("-collection:"):at]] = a[at + 1:]
		} else {
			append(&rest, a)
		}
	}
	ok := false
	switch args[0] {
	case "odin":
		return odin(&r, rest[:])
	case "replay":
		return replay(&r, rest[:])
	case "bind":
		if len(rest) == 0 {
			fmt.eprintln("cheetah bind <package> [<folder>]")
			return 2
		}
		said: string
		if ok = build.open(&r); ok do said, ok = build.bind(&r, rest[0], rest[1] if len(rest) > 1 else "")
		if ok do fmt.println(said)
		return finish(&r, ok)
	case "check", "build", "run", "profile", "server", "schedule":
	case:
		fmt.eprintfln("cheetah has no command %s\n\n%s", args[0], USAGE)
		return 2
	}
	if len(rest) == 0 || strings.has_prefix(rest[0], "-") {
		if !os.is_dir(RULES) {
			fmt.eprintfln("cheetah %s needs the folder with the rules, as there's none here called %s", args[0], RULES)
			return 2
		}
		inject_at(&rest, 0, RULES)
	}
	r.folder = rest[0]
	if !build.open(&r) || !build.translate(&r) do return finish(&r, false)
	options := rest[1:]
	switch args[0] {
	case "check":
		ok = build.check(&r)
		if ok {
			for folder in options do ok &= build.check_native(&r, folder)
		}
		if ok {
			fmt.printfln(
				"%s is fine: %d systems, %d variables checked against Odin's types",
				r.folder,
				r.systems,
				r.checked,
			)
		}
	case "build":
		settings, wrong := build_settings(options)
		if wrong != "" {
			fmt.eprintfln("cheetah build %s", wrong)
			return 2
		}
		to := fmt.aprintf("%s/match", r.out)
		ok = build.native_objects(&r) && build.compile(&r, settings, to)
		if ok do fmt.printfln("%s: %d systems, %d variables checked against Odin's types", to, r.systems, r.checked)
	case "run":
		return finish(&r, true, run(&r, options))
	case "profile":
		return finish(&r, true, profile(&r, options))
	case "server":
		ok = build.server(&r, options)
	case "schedule":
		return finish(&r, true, pass_on({r.purr, "schedule", fmt.aprintf("%s/purr", r.out)}, options))
	}
	return finish(&r, ok)
}

// The options of `cheetah build`. `wrong` is what the user hears about one that can't be
build_settings :: proc(options: []string) -> (settings: build.Settings, wrong: string) {
	settings.dev = true
	optimized := "" // The option that said how far
	for o in options {
		if o == "--no-dev" {
			settings.dev = false
			continue
		}
		switch o {
		case "--release":
			settings.optimization = .Release
		case "--distribution":
			settings.optimization = .Distribution
		case "-O0":
			settings.optimization = .O0
		case "-O1":
			settings.optimization = .O1
		case "-O2":
			settings.optimization = .O2
		case "-O3":
			settings.optimization = .O3
		case:
			return {}, fmt.aprintf("doesn't take %s", o)
		}
		if optimized != "" && optimized != o do return {}, fmt.aprintf("takes one of %s and %s", optimized, o)
		optimized = o
	}
	if settings.optimization >= .Release do settings.dev = false
	return
}

// Says what was wrong. `code` is that of a program that ran
finish :: proc(r: ^build.Rules, ok: bool, code := 0) -> int {
	for m in r.messages do fmt.eprintln(build.message_text(m))
	return code if ok else 1
}

// Runs another program in this console
pass_on :: proc(command: []string, more: []string = nil) -> int {
	line := make([dynamic]string)
	append(&line, ..command)
	append(&line, ..more)
	p, e := os.process_start({command = line[:], stdout = os.stdout, stderr = os.stderr, stdin = os.stdin})
	if e != nil {
		fmt.eprintfln("%s didn't start: %v", command[0], e)
		return 1
	}
	state, _ := os.process_wait(p)
	return state.exit_code
}

// Odin itself, with the flags that the package needs, and defaults for what isn't given
odin :: proc(r: ^build.Rules, args: []string) -> int {
	if len(args) == 0 {
		fmt.eprintln("cheetah odin <build, run, test or check> <package> [options]")
		return 2
	}
	into := r.out // As it was given: a program finds its match from the folder it's started in
	if !build.open(r) || !build.native_objects(r) do return finish(r, false)
	line := make([dynamic]string)
	append(&line, r.odin)
	after := len(args) // What comes after `--` is the program's
	for a, i in args {
		if a == "--" {
			after = i
			break
		}
	}
	given := args[:after]
	append(&line, ..given)
	append(&line, ..build.odin_flags(r^))
	if args[0] == "build" || args[0] == "run" || args[0] == "test" {
		append(&line, ..build.program_flags(r^))
		names_package := len(given) > 1 && !strings.has_prefix(given[1], "-")
		if names_package && !has_option(given, "-out:") && !has_option(given, "-build-mode:") {
			bin := fmt.aprintf("%s/bin", r.out)
			os.make_directory_all(bin)
			append(&line, fmt.aprintf("-out:%s/%s%s", bin, program_name(given[1]), build.EXE))
		}
		// Odin removes it after a run otherwise, and it's often started once more: by a second player, or in a debugger
		if args[0] == "run" && !has_option(given, "-keep-executable") do append(&line, "-keep-executable")
		if into != "" && !has_option(given, "-define:CHEETAH_MATCH=") {
			append(&line, fmt.aprintf("-define:CHEETAH_MATCH=%s/match", into))
		}
		// A program has one match at a time, and tests share theirs
		if args[0] == "test" && !has_option(given, "-define:ODIN_TEST_THREADS=") {
			append(&line, "-define:ODIN_TEST_THREADS=1")
		}
	}
	append(&line, ..args[after:])
	return pass_on(line[:])
}

has_option :: proc(args: []string, option: string) -> bool {
	for a in args {
		if strings.has_prefix(a, option) do return true
	}
	return false
}

// What a package's program is called: example/tests is example-tests, and `.` has the name of the folder it's in
program_name :: proc(package_: string) -> string {
	path, _ := filepath.clean(package_, context.allocator)
	path, _ = strings.replace_all(path, "\\", "/")
	if filepath.is_abs(path) || strings.has_prefix(path, "..") || path == "." {
		whole, _ := filepath.abs(path, context.allocator)
		path = filepath.base(whole)
	}
	path = strings.trim_suffix(path, ".odin") // With -file it's one
	path, _ = strings.replace_all(path, "/", "-")
	return path
}
