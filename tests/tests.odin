// The tests of the frontend, from the root of the repository:
//
//	cheetah odin test tests -debug -define:ODIN_TEST_THREADS=0
//
// Each test builds and runs rules in tests/games. See README.md for what each shows and how to run one alone.
package tests

import "../build"
import "base:runtime"
import "core:fmt"
import "core:os"
import "core:slice"
import "core:strings"
import "core:sync"
import "core:testing"

GAMES :: #directory + "games"
EXE :: build.EXE

// How the tests build their games. For a game that's built once this takes the least work: without -O0 its matches run faster,
// and Cheetah optimizes much of the C that it writes for it
QUICK :: build.Settings {
	optimization = .O0,
	dev          = true,
}

// Rules in tests/games, translated
rules_of :: proc(t: ^testing.T, game: string, folder := "", loc := #caller_location) -> (r: build.Rules, ok: bool) {
	at := folder if folder != "" else fmt.aprintf("%s/%s", GAMES, game)
	r = build.Rules {
		folder = fmt.aprintf("%s/sim", at),
		out    = fmt.aprintf("%s/.out", at),
	}
	r.collections["game"] = at
	fine(t, &r, build.open(&r) && native(&r) && build.translate(&r), loc) or_return
	return r, true
}

// All need Cheetah's own C, and one test at a time makes it
@(private = "file")
native_made: sync.Mutex
native :: proc(r: ^build.Rules) -> bool {
	sync.guard(&native_made)
	return build.native_objects(r)
}

fine :: proc(t: ^testing.T, r: ^build.Rules, ok: bool, loc := #caller_location) -> bool {
	if ok do return true
	b: strings.Builder
	for m in r.messages {
		if m.severity == .Error do fmt.sbprintln(&b, build.message_text(m))
	}
	testing.fail_now(t, strings.to_string(b), loc)
}

// What a match without a window prints, in lines
play :: proc(t: ^testing.T, r: ^build.Rules, args: ..string, loc := #caller_location) -> []string {
	code, out, said := build.run_rules(r, args)
	if code != 0 {
		for m in r.messages do said = fmt.aprintf("%s\n%s", build.message_text(m), said)
		testing.fail_now(t, fmt.aprintf("%s %v ended with %d\n%s", r.folder, args, code, said), loc)
	}
	return lines_of(fmt.aprintf("%s%s", out, said))
}

lines_of :: proc(text: string) -> []string {
	all := make([dynamic]string)
	rest := text
	for l in strings.split_lines_iterator(&rest) {
		if strings.trim_space(l) != "" do append(&all, strings.trim_right_space(l))
	}
	return all[:]
}

// Systems that touch nothing in common run at the same time, so what they print has no order
sorted :: proc(lines: []string) -> []string {
	slice.sort(lines)
	return lines
}

same_lines :: proc(t: ^testing.T, got, wanted: []string, what: string, loc := #caller_location) -> bool {
	wrong := 0
	for i in 0 ..< max(len(got), len(wanted)) {
		there, asked := i < len(got), i < len(wanted)
		a, b := got[i] if there else "nothing", wanted[i] if asked else "nothing"
		if there == asked && a == b do continue
		wrong += 1
		if wrong <= 5 do testing.expectf(t, false, "%s, line %d: `%s`, and not `%s`", what, i + 1, a, b, loc = loc)
	}
	return wrong == 0
}

slashes :: proc(path: string) -> string {
	s, _ := strings.replace_all(path, "\\", "/")
	return s
}

read :: proc(t: ^testing.T, path: string, loc := #caller_location) -> string {
	data, err := os.read_entire_file(path, context.allocator)
	if err != nil do testing.fail_now(t, fmt.aprintf("%s can't be read: %v", path, err), loc)
	return string(data)
}

write :: proc(t: ^testing.T, path, text: string, loc := #caller_location) {
	os.make_directory_all(path[:strings.last_index_byte(path, '/')])
	if e := os.write_entire_file(path, transmute([]u8)text); e != nil {
		testing.fail_now(t, fmt.aprintf("%s can't be written: %v", path, e), loc)
	}
}

// Runs a program, and gives what it printed
run :: proc(t: ^testing.T, command: ..string, dir := "", loc := #caller_location) -> string {
	state, out, err, e := os.process_exec({command = command, working_dir = dir}, context.allocator)
	if e != nil || state.exit_code != 0 {
		testing.fail_now(
			t,
			fmt.aprintf(
				"%s ended with %d\n%s%s",
				strings.join(command, " "),
				state.exit_code,
				string(out),
				string(err),
			),
			loc,
		)
	}
	return string(out)
}

// Runs Odin on a package of a game's
odin :: proc(
	t: ^testing.T,
	r: ^build.Rules,
	command, folder: string,
	more: ..string,
	loc := #caller_location,
) -> string {
	line := make([dynamic]string)
	append(&line, r.odin, command, fmt.aprintf("%s/%s", r.collections["game"], folder))
	append(&line, ..build.odin_flags(r^))
	append(&line, ..build.program_flags(r^))
	append(&line, ..more)
	return run(t, ..line[:], loc = loc)
}

// The rules' native/ package as an ordinary program
build_native :: proc(t: ^testing.T, r: ^build.Rules) -> (program: string) {
	program = fmt.aprintf("%s/native%s", r.out, EXE)
	odin(t, r, "build", "native", fmt.aprintf("-out:%s", program))
	return
}

// The game's own tests, which start its match themselves
game_tests :: proc(
	t: ^testing.T,
	r: ^build.Rules,
	settings := QUICK,
	misreads := false,
	more: []string = nil,
	loc := #caller_location,
) {
	to := fmt.aprintf("%s/match", r.out)
	tests := fmt.aprintf("%s/tests", r.collections["game"])
	fine(t, r, build.check(r) && build.compile(r, settings, to), loc)
	// Of a game that does so to see what's said then
	if ok := build.check_native(r, tests); misreads {
		marked_errors(t, r, tests)
	} else {
		fine(t, r, ok, loc)
	}
	line := make([dynamic]string)
	append(
		&line,
		fmt.aprintf("-out:%s/tests%s", r.out, EXE),
		fmt.aprintf("-define:CHEETAH_MATCH=%s", to),
		"-define:ODIN_TEST_THREADS=1",
	)
	append(&line, ..more)
	odin(t, r, "test", "tests", ..line[:], loc = loc)
}

// Everything that a test makes stays until the end: Odin's own allocator for tests would report it all
kept :: proc() -> runtime.Allocator {return runtime.heap_allocator()}
