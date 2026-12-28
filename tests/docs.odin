// The Markdown files: their links lead somewhere, and the code in them is the example's.
package tests

import "../build"
import "core:fmt"
import "core:os"
import "core:strings"
import "core:testing"
import "core:unicode"

DOCS := []string {
	"README.md",
	"docs/FEATURES.md",
	"docs/LIMITS.md",
	"docs/GUIDE.md",
	"docs/DESIGN.md",
	"NOTICE.md",
	"example/README.md",
	"tests/README.md",
}

// The guide's code is that of the example, or a game that builds and passes its test, and links lead somewhere
@(test)
docs :: proc(t: ^testing.T) {
	context.allocator = kept()
	GUIDE :: GAMES + "/small/.out/guide"
	folder := GUIDE
	shown := strings.concatenate({sources(t, ROOT + "/example"), sources(t, ROOT + "/example/rules")})
	files := 0
	for doc in DOCS {
		text := read(t, fmt.aprintf("%s/%s", ROOT, doc))
		check_links(t, doc, text)
		quoted := doc == "docs/GUIDE.md" || doc == "README.md"
		for quoted {
			at := strings.index(text, "```odin")
			if at < 0 do break
			text = text[at + len("```odin"):]
			line := strings.index_byte(text, '\n')
			file := strings.trim_space(text[:line])
			end := strings.index(text, "\n```")
			code := text[line + 1:end + 1]
			text = text[end + len("\n```"):]
			if file != "" {
				// Where build/ is seen from here
				if file == "tool/main.odin" {
					code, _ = strings.replace(code, `"../../build"`, `"../../../../../../build"`, 1)
				}
				write(t, fmt.aprintf("%s/%s", folder, file), code)
				files += 1
				continue
			}
			for part in strings.split(code, "\n\n") {
				testing.expectf(
					t,
					strings.contains(shown, strings.trim(part, "\n")),
					"%s: the example has no\n%s",
					doc,
					part,
				)
			}
		}
	}
	testing.expect_value(t, files, 4)
	// As the guide says it, and its build tool instead of the command
	cheetah(t, "build", dir = folder)
	cheetah(t, "odin", "test", "tests", "-vet", dir = folder)
	cheetah(t, "odin", "build", ".", "-vet", dir = folder)
	os.remove_all(GUIDE + "/.out/match")
	// Without -debug: Odin optimizes then, and once crashed on the translator
	cheetah(t, "odin", "run", "tool", "-vet", dir = folder)
	testing.expect(t, os.exists(GUIDE + "/.out/match/game-1" + build.LIBRARY), "the guide's tool built nothing")

	testing.expect(
		t,
		strings.contains(read(t, ROOT + "/README.md"), "Odin " + build.ODIN + " and Cheetah " + build.SDK) &&
		strings.contains(read(t, ROOT + "/NOTICE.md"), "tree/v" + build.SDK) &&
		strings.contains(read(t, ROOT + "/cheetah.cmd"), "needed=" + build.ODIN) &&
		strings.contains(read(t, ROOT + "/cheetah"), "needed=" + build.ODIN) &&
		strings.contains(read(t, ROOT + "/.github/workflows/tests.yml"), "ODIN_RELEASE: " + build.ODIN),
		"a file is of other versions",
	)
	// Every test is in the list of them
	list := read(t, ROOT + "/tests/README.md")
	for name in test_names(t) {
		testing.expectf(t, strings.contains(list, fmt.aprintf("`%s`", name)), "tests/README.md: %s", name)
	}
}

test_names :: proc(t: ^testing.T) -> []string {
	names := make([dynamic]string)
	entries, _ := os.read_all_directory_by_path(ROOT + "/tests", context.allocator)
	for e in entries {
		if !strings.has_suffix(e.name, ".odin") do continue
		lines := strings.split_lines(read(t, e.fullpath))
		for l, i in lines {
			if l == "@(test)" do append(&names, lines[i + 1][:strings.index_byte(lines[i + 1], ' ')])
		}
	}
	return names[:]
}

check_links :: proc(t: ^testing.T, doc, text: string) {
	folder := doc[:strings.last_index_byte(doc, '/') + 1]
	rest := text
	for {
		at := strings.index(rest, "](")
		if at < 0 do return
		rest = rest[at + 2:]
		link := rest[:strings.index_byte(rest, ')')]
		if strings.has_prefix(link, "http") do continue
		path, anchor := link, ""
		if hash := strings.index_byte(link, '#'); hash >= 0 do path, anchor = link[:hash], link[hash + 1:]
		to := fmt.aprintf("%s/%s%s", ROOT, folder, path) if path != "" else fmt.aprintf("%s/%s", ROOT, doc)
		if !testing.expectf(t, os.exists(to), "%s: there's no %s", doc, link) do continue
		if anchor == "" do continue
		there := false
		for l in strings.split_lines(read(t, to)) {
			if strings.has_prefix(l, "#") do there |= anchor_of(strings.trim_left(l, "# ")) == anchor
		}
		testing.expectf(t, there, "%s: there's no heading for %s", doc, link)
	}
}

// As GitHub makes them
anchor_of :: proc(heading: string) -> string {
	b: strings.Builder
	for r in strings.to_lower(heading) {
		if r == ' ' {
			strings.write_byte(&b, '-')
		} else if unicode.is_letter(r) || unicode.is_digit(r) || r == '-' || r == '_' {
			strings.write_rune(&b, r)
		}
	}
	return strings.to_string(b)
}

// Which packages one may import, beside Odin's own: the simulation's packages know nothing of native code, `match` knows
// nothing of any window, and the translator nothing of either
IMPORTS := []struct {
	folder: string,
	of:     []string,
} {
	{"packages/sim", {}},
	{"packages/match", {"cheetah:sim"}},
	{"compiler", {}},
	{"build", {"../compiler", "cheetah:match"}},
	{"command", {"../build", "cheetah:match"}},
}

// Every file says at its top what it's for, and no package imports what it has no business with
@(test)
sources_in_order :: proc(t: ^testing.T) {
	context.allocator = kept()
	for folder in ([]string{"build", "command", "compiler", "example", "packages", "tests"}) {
		walk_sources(t, fmt.aprintf("%s/%s", slashes(ROOT), folder))
	}
	for rule in IMPORTS {
		entries, _ := os.read_all_directory_by_path(fmt.aprintf("%s/%s", ROOT, rule.folder), context.allocator)
		for e in entries {
			if !strings.has_suffix(e.name, ".odin") do continue
			for l in strings.split_lines(read(t, e.fullpath)) {
				if !strings.has_prefix(l, "import ") && !strings.has_prefix(l, "foreign import ") do continue
				path := l[strings.index_byte(l, '"') + 1:]
				path = path[:max(strings.index_byte(path, '"'), 0)]
				if strings.has_prefix(l, "foreign") || strings.has_prefix(path, "core:") || strings.has_prefix(path, "base:") do continue
				testing.expectf(t, listed(rule.of, path), "%s/%s imports %s", rule.folder, e.name, path)
			}
		}
	}
}

walk_sources :: proc(t: ^testing.T, folder: string) {
	entries, _ := os.read_all_directory_by_path(folder, context.allocator)
	for e in entries {
		path := fmt.aprintf("%s/%s", folder, e.name)
		if e.type == .Directory {
			if e.name[0] != '.' do walk_sources(t, path)
			continue
		}
		if !strings.has_suffix(e.name, ".odin") do continue
		for l in strings.split_lines(read(t, path)) {
			if strings.has_prefix(l, "#+") do continue
			// The first line of some in tests/games is a mark for the test `refused`
			testing.expectf(
				t,
				strings.has_prefix(l, "//") || strings.contains(l, "//!"),
				"%s doesn't say what it's for",
				path,
			)
			break
		}
	}
}
