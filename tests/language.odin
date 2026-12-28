// The language: what rules do in a match is what the same code does natively, and what can't be is refused with the
// expected text.
package tests

import "../build"
import "core:fmt"
import "core:os"
import "core:slice"
import "core:strings"
import "core:testing"

// The same Odin natively and in a match: every line has to be the same
@(test)
language :: proc(t: ^testing.T) {
	context.allocator = kept()
	r, _ := rules_of(t, "language")
	native := lines_of(run(t, build_native(t, &r)))
	for level in ([]string{"-O0", "--release"}) do same_lines(t, play(t, &r, "--frames", "2", level), native, level)
	// Both run the same list, so what's no longer in it is missed on both sides: how many of each part there are is
	// written down
	parts := make([dynamic]string)
	count := 0
	for l, i in native {
		count += 1
		part :: proc(l: string) -> string {
			at := strings.index_byte(l, '.')
			return l[:at] if at >= 0 else l
		}
		if i + 1 < len(native) && part(native[i + 1]) == part(l) do continue
		append(&parts, fmt.aprintf("%d %s", count, part(l)))
		count = 0
	}
	same_lines(t, parts[:], lines_of(read(t, GAMES + "/language/parts.txt")), "parts.txt")
}

// Every function of Cheetah's math: the bits of what they give have to be the same natively and in a match
@(test)
maths :: proc(t: ^testing.T) {
	context.allocator = kept()
	r, _ := rules_of(t, "maths")
	native := lines_of(run(t, build_native(t, &r)))
	for level in ([]string{"-O0", "--release"}) do same_lines(t, play(t, &r, "--frames", "2", level), native, level)
	names := make([]string, len(native))
	for l, i in native do names[i] = l[:strings.index(l, " = ")]
	same_lines(t, names, lines_of(read(t, GAMES + "/maths/functions.txt")), "functions.txt")
}

// Every role of the rules: what the match prints was worked out by hand
@(test)
roles :: proc(t: ^testing.T) {
	context.allocator = kept()
	r, _ := rules_of(t, "roles")
	wanted := lines_of(read(t, GAMES + "/roles/expected.txt"))
	for level in ([]string{"-O0", "--release"}) {
		stored := fmt.aprintf("%s/stored", r.out)
		os.remove_all(stored)
		same_lines(t, sorted(play(t, &r, "--frames", "16", "--data-dir", stored, level)), wanted, level)
	}
}

// Each loop that changes what it goes through gives what native Odin gives, or stops at its line where the case says so
@(test)
loops :: proc(t: ^testing.T) {
	context.allocator = kept()
	r, _ := rules_of(t, "loops")
	program := build_native(t, &r)
	n := 0
	lines := strings.split_lines(read(t, GAMES + "/loops/sim/loops.odin"))
	for l, i in lines {
		if !strings.has_prefix(l, "back_") && !strings.has_prefix(l, "map_") || !strings.contains(l, " :: proc") {
			continue
		}
		n += 1
		script := fmt.aprintf("%s/case.txt", r.out)
		write(t, script, fmt.aprintf("5 mouse %d 0\n", n))
		code, out, said := build.run_rules(&r, {"--frames", "20", "--script", script})
		all := fmt.aprintf("%s%s", out, said)
		if i > 0 && lines[i - 1] == "// stops" {
			loop := i
			for !strings.contains(lines[loop], "for ") do loop += 1
			place := fmt.aprintf("loops.odin:%d: Debug.Assert", loop + 1)
			testing.expectf(
				t,
				strings.contains(all, place) &&
				(strings.contains(all, "#reverse") || strings.contains(all, "over a map")),
				"%s didn't stop there: %s",
				l,
				all,
			)
			continue
		}
		native := strings.trim_space(run(t, program, fmt.aprint(n)))
		testing.expectf(
			t,
			code == 0 && slice.contains(lines_of(all), native),
			"%s: natively %s, and in a match %s",
			l,
			native,
			all,
		)
	}
	testing.expect_value(t, n, 43)
}

// What Odin takes and rules can't have: each line marked `//! text` is refused there with that text, and no other is.
// The first by the frontend, and the others by Cheetah's compiler, whose places are those in the Odin sources all the
// same
@(test)
refused :: proc(t: ^testing.T) {
	context.allocator = kept()
	for game in ([]string{"refused", "refused_commands", "rejected", "rejected_order"}) {
		r := build.Rules {
			folder = fmt.aprintf("%s/%s/sim", GAMES, game),
			out    = fmt.aprintf("%s/%s/.out", GAMES, game),
		}
		r.collections["game"] = fmt.aprintf("%s/%s", GAMES, game)
		fine(t, &r, build.open(&r))
		testing.expectf(t, !(build.translate(&r) && build.check(&r)), "%s is taken", game)
		marked_errors(t, &r, r.folder)
	}
}

// The same for native code, which can only read a match and send it commands
@(test)
misread :: proc(t: ^testing.T) {
	context.allocator = kept()
	r, _ := rules_of(t, "misread")
	testing.expect(
		t,
		!build.check_native(&r, GAMES + "/misread/native", {GAMES + "/misread/unused"}),
		"all of it is taken",
	)
	marked_errors(t, &r, GAMES + "/misread/native")
}

// Each mark is said at its line and nothing else is anywhere: one mistake is one message, unless the line has two marks
marked_errors :: proc(t: ^testing.T, r: ^build.Rules, folder: string) {
	wanted: map[string]string
	read_marks(t, slashes(folder), &wanted)
	testing.expect(t, len(wanted) > 0, "nothing is marked")
	found: map[string]string
	for m in r.messages {
		if m.severity != .Error do continue
		place := fmt.aprintf("%s:%d", m.file, m.line)
		found[place] = fmt.aprintf("%s%s\n", found[place], m.text)
		is_wanted := false
		for text in marks_of(wanted[place]) do is_wanted |= strings.contains(m.text, text)
		if !is_wanted do testing.expectf(t, false, "not wanted: %s", build.message_text(m))
	}
	for place, marks in wanted {
		for text in marks_of(marks) {
			testing.expectf(
				t,
				strings.contains(found[place], text),
				"%s: wanted `%s`, and got `%s`",
				place,
				text,
				found[place],
			)
		}
	}
	clear(&r.messages)
}

// `one //! two`
marks_of :: proc(marks: string) -> []string {
	all := make([dynamic]string)
	for text in strings.split(marks, "//!") {
		if strings.trim_space(text) != "" do append(&all, strings.trim_space(text))
	}
	return all[:]
}

read_marks :: proc(t: ^testing.T, folder: string, marks: ^map[string]string) {
	entries, _ := os.read_all_directory_by_path(folder, context.allocator)
	for e in entries {
		path := fmt.aprintf("%s/%s", folder, e.name)
		if e.type == .Directory {
			read_marks(t, path, marks)
			continue
		}
		if !strings.has_suffix(path, ".odin") do continue
		for l, i in strings.split_lines(read(t, path)) {
			at := strings.index(l, "//! ")
			if at < 0 || strings.has_prefix(l, "// ") do continue
			alone := strings.trim_space(l[:at]) == "" // odinfmt puts it under a line that ends with a brace
			marks[fmt.aprintf("%s:%d", path, i if alone else i + 1)] = strings.trim_space(l[at + 4:])
		}
	}
}
