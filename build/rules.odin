// Builds the rules of a Cheetah match that are written in Odin. The `cheetah` command is one user of this package, and
// a game's own build tool can be another:
//
//	r := build.Rules{folder = "game/simulation", out = ".build"}
//	r.collections["game"] = "game"
//	ok := build.open(&r) && build.translate(&r)
//	if ok do ok = build.compile(&r, {dev = true}, ".build/match")
//	for m in r.messages do fmt.eprintln(build.message_text(m))
//
// Nothing is printed here, and nothing is kept outside of `Rules`. Steps that run at the same time each take a copy of
// it with messages of their own. Everything is allocated with context.allocator and nothing is freed: a tool that goes
// on for long gives each build an arena.
package build

import "../compiler"
import "core:fmt"
import "core:os"
import "core:slice"
import "core:strconv"
import "core:strings"

SDK :: "0.54.0" // The Cheetah that this is written for and tested with
ODIN :: "dev-2026-12" // And the oldest Odin

Rules :: struct {
	folder:      string, // The package with the rules
	out:         string, // What's made goes here: .build if it's empty
	collections: map[string]string, // Odin's collections and their folders, beside `cheetah` and `gen`

	using tools: Tools, // What's empty is looked for by `open`

	messages:         [dynamic]Message, // What was wrong, from every step
	// From `translate`: among others the `packages` that the rules are made of, and the `loads`
	using translated: compiler.Result,
}

Tools :: struct {
	home: string, // The folder of cheetah-odin
	sdk:  string, // Cheetah's
	purr: string, // Its compiler
	odin: string,
}

Severity :: enum {
	Error,
	Warning,
	Note,
}

// What a compiler said: Odin, Cheetah's or this one. The places are always those in the Odin sources
Message :: struct {
	file:         string, // "" if it's about none
	line, column: int,
	severity:     Severity,
	text:         string,
	note:         string, // More lines: the source, a hint
}

// Finds what the other steps need, and makes the paths absolute
open :: proc(r: ^Rules) -> bool {
	if r.home == "" do r.home = home_folder()
	if r.home == "" || !os.exists(join(r.home, "cheetah/sim/sim.odin")) {
		complain(r, "the folder of cheetah-odin isn't known: set CHEETAH_ODIN to it")
		return false
	}
	r.home = absolute(r.home)
	if r.sdk == "" do r.sdk = find_sdk(SDK)
	if r.sdk == "" {
		complain(r, "Cheetah %s isn't installed: set CHEETAH_SDK to its folder", SDK)
		return false
	}
	if r.purr == "" do r.purr = join(r.sdk, "bin/purr.exe" when ODIN_OS == .Windows else "bin/purr")
	if r.odin == "" do r.odin = "odin"
	// "odin version dev-2026-12:1234567". Another one gives errors about anything but its age
	version := run({r.odin, "version"})
	if version.code != 0 {
		complain(r, "%s doesn't run: Odin %s has to be on the PATH", r.odin, ODIN)
		return false
	}
	if at := strings.last_index(version.out, " dev-"); at >= 0 && version.out[at + 1:] < ODIN {
		complain(r, "%s is on the PATH, and %s or newer is needed", strings.trim_space(version.out), ODIN)
		return false
	}
	r.out = absolute(r.out if r.out != "" else ".build")
	for _, &path in r.collections do path = absolute(path)
	if r.folder != "" {
		r.folder = absolute(r.folder)
		if !has_sources(r.folder) {
			complain(r, "%s has no Odin sources", r.folder)
			return false
		}
	}
	// Odin wants the folder of every collection to be there
	if gen := join(generated(r^), "commands"); !os.is_dir(gen) {
		if e := os.make_directory_all(gen); e != nil {
			complain(r, "%s can't be made: %v", gen, e)
			return false
		}
	}
	return true
}

// Where `gen:` is: the package `commands`
@(private)
generated :: proc(r: Rules) -> string {return join(r.out, "gen")}

// CHEETAH_ODIN, or the folder that this program was built in: <home>/.build/cheetah.exe
@(private)
home_folder :: proc() -> string {
	if own := os.get_env("CHEETAH_ODIN", context.allocator); own != "" do return own
	when #exists(#directory + "/../cheetah/sim/sim.odin") {
		return #directory + "/.."
	} else {
		return ""
	}
}

// CHEETAH_SDK, or where Cheetah's installer puts this version
find_sdk :: proc(version: string) -> string {
	if own := os.get_env("CHEETAH_SDK", context.allocator); own != "" do return absolute(own)
	when ODIN_OS == .Windows {
		from := join(slashes(os.get_env("LOCALAPPDATA", context.allocator)), "PurrNet/Cheetah/purr")
	} else {
		from := join(os.get_env("HOME", context.allocator), ".local/share/PurrNet/Cheetah/purr")
	}
	found := make([dynamic]string)
	entries, _ := os.read_all_directory_by_path(from, context.allocator)
	// 0.54.0-63979c6d9872. The file says it as 0.54.0, or as 0.54.0-dev for one that this isn't written for
	for e in entries {
		folder := join(from, e.name)
		said, err := os.read_entire_file(join(folder, "VERSION"), context.allocator)
		if err == nil &&
		   strings.trim_space(string(said)) == version &&
		   os.exists(join(folder, "include/purr/embed.h")) {
			append(&found, folder)
		}
	}
	slice.sort(found[:])
	return found[len(found) - 1] if len(found) > 0 else ""
}

// ------------------------------------------------------------------------------------------------------------ messages

// As Odin prints its own: a place that editors and terminals can follow
message_text :: proc(m: Message) -> string {
	b: strings.Builder
	if m.file != "" do fmt.sbprintf(&b, "%s(%d:%d) ", m.file, m.line, m.column)
	if m.file != "" || m.severity == .Warning do fmt.sbprintf(&b, "%v: ", m.severity)
	strings.write_string(&b, m.text)
	if m.note != "" {
		note := m.note
		for l in strings.split_lines_iterator(&note) do fmt.sbprintf(&b, "\n\t%s", l)
	}
	return strings.to_string(b)
}

@(private)
complain :: proc(r: ^Rules, format: string, args: ..any) {
	append(&r.messages, Message{text = fmt.aprintf(format, ..args)})
}

@(private)
error_in :: proc(r: ^Rules, file: string, line, column: int, format: string, args: ..any) {
	append(&r.messages, Message{file = file, line = line, column = column, text = fmt.aprintf(format, ..args)})
}

// More about the last message
@(private)
note :: proc(r: ^Rules, format: string, args: ..any) {
	m := &r.messages[len(r.messages) - 1]
	text := fmt.aprintf(format, ..args)
	m.note = text if m.note == "" else fmt.aprintf("%s\n%s", m.note, text)
}

// Takes what Odin's compiler printed apart
@(private)
take_messages :: proc(r: ^Rules, text: string) {
	rest := text
	began := len(r.messages)
	for l in strings.split_lines_iterator(&rest) {
		if strings.trim_space(l) == "" do continue
		if m, ok := placed_message(l); ok {
			append(&r.messages, m)
			continue
		}
		if (l[0] == '\t' || l[0] == ' ') && len(r.messages) > began {
			note(r, "%s", strings.trim_right_space(l[1:]))
			continue
		}
		complain(r, "%s", strings.trim_space(l))
	}
}

// C:/game/rules.odin(12:3) Error: ...
@(private)
placed_message :: proc(line: string) -> (m: Message, ok: bool) {
	close := strings.index(line, ") ")
	if close < 0 do return
	open := strings.last_index_byte(line[:close], '(')
	colon := strings.last_index_byte(line[:close], ':')
	if open <= 0 || colon < open do return
	m.line = strconv.parse_int(line[open + 1:colon], 10) or_return
	m.column = strconv.parse_int(line[colon + 1:close], 10) or_return
	m.file = slashes(line[:open])
	m.text = strings.trim_space(line[close + 2:])
	if strings.has_prefix(m.text, "Warning: ") do m.severity, m.text = .Warning, m.text[len("Warning: "):]
	m.text = strings.trim_prefix(m.text, "Error: ")
	return m, true
}
