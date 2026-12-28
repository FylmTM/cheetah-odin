// docs/FEATURES.md and docs/LIMITS.md: the code in them is of sources that build, in each of the three languages, and README.md's
// tables have the same features in the same state.
package tests

import "../build"
import "core:fmt"
import "core:os"
import "core:strings"
import "core:testing"

STATES := []string{"✅", "🟡", "❌"}
// What can stand in the way of a feature that isn't there, or not whole. docs/FEATURES.md says what each means
REASONS := []string{"Language", "Upstream", "Not implemented", "Not needed", "Out of scope", "Untested"}

// The folders in tests/games/features, each a game with packages for the three languages: sim, native, purr and unity
FEATURE_PARTS := []string{"language", "world", "input", "network", "tools", "limits"}

Feature :: struct {
	name, state: string,
	text:        string, // Of its part of docs/FEATURES.md, without the heading
}

// The sources that the features' code is from: rules and native code in Odin, the same in Purr, and in C# for Unity
@(test)
features :: proc(t: ^testing.T) {
	context.allocator = kept()
	odin, purr, cs: strings.Builder
	for folder in ([]string{"example", "example/rules", "example/tests"}) {
		fmt.sbprintln(&odin, sources(t, fmt.aprintf("%s/%s", ROOT, folder)))
	}
	for part in FEATURE_PARTS {
		folder := fmt.aprintf("%s/features/%s", GAMES, part)
		r, _ := rules_of(t, "", folder)
		fine(t, &r, build.check(&r))
		fmt.sbprintln(&odin, sources(t, fmt.aprintf("%s/sim", folder)))
		if native := fmt.aprintf("%s/native", folder); os.is_dir(native) {
			fine(t, &r, build.check_native(&r, native))
			fmt.sbprintln(&odin, sources(t, native))
		}
		if source := fmt.aprintf("%s/purr", folder); os.is_dir(source) {
			copied := fmt.aprintf("%s/purr-source", r.out) // Cheetah writes beside what it builds
			os.remove_all(copied)
			copy_files(t, source, copied)
			compiles(t, &r, copied)
			fmt.sbprintln(&purr, all_files(t, source, ".purr"))
		}
		if source := fmt.aprintf("%s/unity", folder); os.is_dir(source) {
			unity(t, &r, source)
			fmt.sbprintln(&cs, all_files(t, source, ".cs"))
		}
	}
	shown: map[string]string
	shown["odin"] = without_indent(strings.to_string(odin))
	shown["csharp purr"] = without_indent(strings.to_string(purr))
	shown["csharp unity"] = without_indent(strings.to_string(cs))
	for doc in ([]string{"docs/FEATURES.md", "docs/LIMITS.md"}) {
		for b in code_blocks(t, doc) {
			if b.language == "odin refused" || b.language == "sh" do continue
			if name := label_of(b.language); doc == "docs/FEATURES.md" {
				testing.expectf(
					t,
					b.label == name,
					"%s:%d: `%s` isn't above this block, but `%s`",
					doc,
					b.line,
					name,
					b.label,
				)
			}
			source, known := shown[b.language]
			if !testing.expectf(t, known, "%s:%d: no source has code in `%s`", doc, b.line, b.language) do continue
			for part in strings.split(without_indent(b.code), "\n\n") {
				if text := strings.trim(part, "\n"); text != "" {
					testing.expectf(
						t,
						strings.contains(source, fmt.aprintf("\n%s\n", text)),
						"%s:%d: no source has\n%s",
						doc,
						b.line,
						text,
					)
				}
			}
		}
	}
}

// What docs/LIMITS.md says is refused is: each such line is one of those that the test `refused` has a mark at
@(test)
limits :: proc(t: ^testing.T) {
	context.allocator = kept()
	marked: map[string]bool
	collect :: proc(t: ^testing.T, folder: string, marked: ^map[string]bool) {
		entries, _ := os.read_all_directory_by_path(folder, context.allocator)
		for e in entries {
			path := fmt.aprintf("%s/%s", folder, e.name)
			if e.type == .Directory && e.name[0] != '.' do collect(t, path, marked)
			if !strings.has_suffix(e.name, ".odin") do continue
			before := ""
			for l in strings.split_lines(read(t, path)) {
				at := strings.index(l, "//! ")
				if at >= 0 {
					own := strings.trim_space(l[:at])
					marked[own if own != "" else before] = true
				}
				before = strings.trim_space(l)
			}
		}
	}
	for game in ([]string{"refused", "refused_commands", "rejected", "rejected_order", "misread"}) {
		collect(t, fmt.aprintf("%s/%s", GAMES, game), &marked)
	}
	n := 0
	for b in code_blocks(t, "docs/LIMITS.md") {
		if b.language != "odin refused" do continue
		for l, i in strings.split_lines(b.code) {
			// Lines without the mark only say where it stands
			at := strings.index(l, "// refused")
			if at < 0 do continue
			n += 1
			testing.expectf(
				t,
				strings.trim_space(l[:at]) in marked,
				"docs/LIMITS.md:%d: nothing in tests/games refuses `%s`",
				b.line + i + 1,
				strings.trim_space(l[:at]),
			)
		}
	}
	testing.expect(t, n > 0, "docs/LIMITS.md shows nothing that's refused")
}

// README.md has each feature of docs/FEATURES.md in a table, with its state, and none that isn't there
@(test)
overview :: proc(t: ^testing.T) {
	context.allocator = kept()
	listed_: map[string]string
	for l in strings.split_lines(read(t, ROOT + "/README.md")) {
		at := strings.index(l, "](docs/FEATURES.md#")
		cells := strings.split(l, "|")
		if at < 0 || len(cells) < 4 do continue
		rest := l[at + len("](docs/FEATURES.md#"):]
		anchor := rest[:strings.index_byte(rest, ')')]
		testing.expectf(t, !(anchor in listed_), "README.md has %s twice", anchor)
		listed_[anchor] = strings.trim_space(cells[1])
	}
	names := test_names(t)
	all := features_of(read(t, ROOT + "/docs/FEATURES.md"))
	testing.expect_value(t, len(all), len(listed_))
	for f in all {
		state, there := listed_[anchor_of(f.name)]
		testing.expectf(t, there, "README.md has no %s", f.name)
		testing.expectf(
			t,
			!there || state == f.state,
			"%s is %s in README.md, and %s in docs/FEATURES.md",
			f.name,
			state,
			f.state,
		)
		testing.expectf(t, listed(STATES, f.state), "docs/FEATURES.md: %s begins with its state", f.name)
		reason := part_after(f.text, "**Why:** ")
		if f.state == "✅" {
			testing.expectf(t, reason == "", "docs/FEATURES.md: %s is there, and needs no reason", f.name)
		} else {
			known := false
			for r in REASONS do known |= strings.has_prefix(reason, r)
			testing.expectf(t, known, "docs/FEATURES.md: %s has no reason that's one of %v", f.name, REASONS)
		}
		if f.state != "❌" {
			tested := part_after(f.text, "**Tested by:** ")
			testing.expectf(t, tested != "", "docs/FEATURES.md: %s doesn't say what tests it", f.name)
			for part, i in strings.split(tested, "`") {
				if i % 2 == 1 do testing.expectf(t, listed(names, part), "docs/FEATURES.md: there's no test %s", part)
			}
			for language in ([]string{"```odin\n", "```csharp purr\n", "```csharp unity\n"}) {
				// One that has nothing of the kind says so
				word :=
					"**Purr:** " if strings.contains(language, "purr") else "**Unity C#:** " if strings.contains(language, "unity") else "**Odin:** "
				testing.expectf(
					t,
					strings.contains(f.text, language) || strings.contains(f.text, word),
					"docs/FEATURES.md: %s has neither code after %s nor a word on it",
					f.name,
					strings.trim_space(language),
				)
			}
		}
	}
}

// C# as Unity takes it, by way of what comes with Cheetah's SDK: it needs .NET 8 or newer
unity :: proc(t: ^testing.T, r: ^build.Rules, source: string) {
	state, _, _, e := os.process_exec({command = {"dotnet", "--version"}}, context.allocator)
	if e != nil || state.exit_code != 0 {
		// The same as it was checked with elsewhere, unless somebody changed it
		fmt.eprintln("features: there's no dotnet here, so the C# in docs/FEATURES.md isn't checked")
		return
	}
	lowered := fmt.aprintf("%s/unity", r.out)
	os.remove_all(lowered)
	os.make_directory_all(lowered)
	if packages := fmt.aprintf("%s/purr.packages", source); os.exists(packages) {
		write(t, fmt.aprintf("%s/purr.packages", lowered), read(t, packages))
	}
	run(t, "dotnet", fmt.aprintf("%s/bin/purr-cs.dll", r.sdk), source, "-o", fmt.aprintf("%s/game.purr", lowered))
	write(t, fmt.aprintf("%s/main.purr", lowered), "scene Main { }\n") // Unity's own scene is the match's
	compiles(t, r, lowered)
}

// Whether Cheetah's compiler takes a folder with Purr
compiles :: proc(t: ^testing.T, r: ^build.Rules, folder: string, loc := #caller_location) {
	run(t, r.purr, "schedule", folder, "--write", fmt.aprintf("%s/schedule.txt", folder), loc = loc)
}

// GitHub doesn't show a block's language, so a line above it does
label_of :: proc(language: string) -> string {
	switch language {
	case "odin":
		return "**Odin**"
	case "csharp purr":
		return "**Purr**"
	case "csharp unity":
		return "**Unity C#**"
	}
	return ""
}

Block :: struct {
	language, code: string,
	label:          string, // The last line above it, or that of a block of the same language just before it
	line:           int,
}

code_blocks :: proc(t: ^testing.T, doc: string) -> []Block {
	text := read(t, fmt.aprintf("%s/%s", ROOT, doc))
	all := make([dynamic]Block)
	b: strings.Builder
	open := false
	above := ""
	for l, i in strings.split_lines(text) {
		if !strings.has_prefix(l, "```") {
			if open {
				fmt.sbprintln(&b, l)
			} else if strings.trim_space(l) != "" {
				above = l
			}
			continue
		}
		if open {
			all[len(all) - 1].code = strings.clone(strings.to_string(b))
			strings.builder_reset(&b)
		} else {
			append(&all, Block{language = strings.trim_space(l[3:]), label = above, line = i + 1})
		}
		open = !open
	}
	testing.expectf(t, !open, "%s: its last code block has no end", doc)
	return all[:]
}

features_of :: proc(text: string) -> []Feature {
	all := make([dynamic]Feature)
	rest := text
	for {
		at := strings.index(rest, "\n### ")
		if at < 0 do return all[:]
		rest = rest[at + len("\n### "):]
		line := strings.index_byte(rest, '\n')
		end := strings.index(rest, "\n## ")
		if next := strings.index(rest, "\n### "); next >= 0 && (end < 0 || next < end) do end = next
		if end < 0 do end = len(rest)
		body := strings.trim_space(rest[line:end])
		append(&all, Feature{rest[:line], body[:max(strings.index_byte(body, ' '), 0)], body})
	}
}

// The rest of the line after it, or ""
part_after :: proc(text, what: string) -> string {
	at := strings.index(text, what)
	if at < 0 do return ""
	rest := text[at + len(what):]
	end := strings.index_byte(rest, '\n')
	return rest if end < 0 else rest[:end]
}

// So that a part of a procedure is found, as deep as it stands there. It begins with an empty line, so that whole lines
// can be looked for
without_indent :: proc(text: string) -> string {
	b := strings.builder_make()
	fmt.sbprintln(&b)
	for l in strings.split_lines(text) do fmt.sbprintln(&b, strings.trim_space(l))
	return strings.to_string(b)
}

all_files :: proc(t: ^testing.T, folder, ending: string) -> string {
	b: strings.Builder
	entries, _ := os.read_all_directory_by_path(folder, context.allocator)
	for e in entries {
		if strings.has_suffix(e.name, ending) do fmt.sbprintln(&b, read(t, fmt.aprintf("%s/%s", folder, e.name)))
	}
	return strings.to_string(b)
}
