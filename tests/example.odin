// The example: it shows every part of the API, builds, and passes its own tests.
package tests

import "core:fmt"
import "core:odin/ast"
import "core:odin/parser"
import "core:os"
import "core:strings"
import "core:testing"

ROOT :: #directory + ".."

// What of `sim` and `match` the example can do without
NOT_SHOWN := []string {
	// In three dimensions: tests/games/{packages,cars,animated}
	"sim.next_float3",
	"sim.next_direction3",
	"sim.next_rotation",
	// Types that nobody has to name
	"sim.Prediction",
	"sim.Rect",
	"match.Mouse_Button",
	"match.Session_State",
	"match.Status",
	"match.Travel_State",
	"match.Can",
	"match.Travel",
	"match.Checkpoint",
	"match.Profile",
	"match.Handle",
	"match.Api",
	"match.Console_Mode",
	"match.Entity_Flag",
	"match.Entity_Row",
	"match.Packet",
	"match.Hearing",
	"match.Heard",
	"match.Any_Event",
	// The packages' own
	"sim.only_in_a_match",
	// For an editor of whatever a match has, by its schema, and a program that loads its own code anew: tests/games/kinds
	"match.Shape_Kind",
	"match.Shape",
	"match.Field",
	"match.Type",
	"match.Enum",
	"match.Schema",
	"match.Binding",
	"match.bind",
	"match.type_of",
	"match.type_named",
	"match.bytes_of",
	"match.poke_field",
	"match.send_command",
	"match.forget_types",
	"match.names_file",
	"match.library_mark",
	"match.take_build",
}

ATTRIBUTES := []string {
	"component",
	"sparse",
	"singleton",
	"event",
	"shown",
	"input",
	"scene",
	"prefab",
	"row",
	"system",
	"after=",
	"before=",
	"on",
	"each",
	"field=",
	"task",
	"prepare",
	"command",
	"channel=",
	"dev",
	"initial",
	"rodata",
	"settings",
}

// The example has all that a game could use, builds, and is right by its own tests. Its program runs, too
@(test)
example :: proc(t: ^testing.T) {
	context.allocator = kept()
	shown := strings.concatenate(
		{sources(t, ROOT + "/example"), sources(t, ROOT + "/example/rules"), sources(t, ROOT + "/example/tests")},
	)
	for package_ in ([]string{"sim", "match"}) {
		for name in public_names(t, fmt.aprintf("%s/packages/%s", ROOT, package_)) {
			full := fmt.aprintf("%s.%s", package_, name)
			testing.expectf(
				t,
				uses(shown, full) != listed(NOT_SHOWN, full),
				"the example uses %s, or NOT_SHOWN says why not: one of the two",
				full,
			)
		}
	}
	entries, _ := os.read_all_directory_by_path(ROOT + "/packages", context.allocator)
	for e in entries {
		three := e.name == "box3d" || e.name == "vehicles" || e.name == "animator" // In tests/games
		if e.name != "native" && !three {
			testing.expectf(
				t,
				strings.contains(shown, fmt.aprintf("\"cheetah:%s\"", e.name)),
				"the example has nothing of %s",
				e.name,
			)
		}
	}
	attributes: strings.Builder
	for l in strings.split_lines(shown) {
		if strings.has_prefix(l, "@(") do fmt.sbprint(&attributes, strings.concatenate({" ", l[2:]}))
	}
	compact, _ := strings.replace_all(strings.to_string(attributes), " = ", "=")
	for a in ATTRIBUTES {
		testing.expectf(t, has_word(compact, a), "the example has no @(%s)", a)
	}

	into := "-into:.build/tested"
	cheetah(t, "build", "example/rules", into, dir = ROOT)
	cheetah(
		t,
		"odin",
		"test",
		"example/tests",
		"-vet",
		"-out:.build/tested/tests" + EXE,
		"-define:ODIN_TEST_THREADS=1",
		"-define:CHEETAH_MATCH=.build/tested/match",
		into,
		dir = ROOT,
	)
	cheetah(
		t,
		"odin",
		"build",
		"example",
		"-vet",
		"-out:.build/tested/example" + EXE,
		"-define:CHEETAH_MATCH=.build/tested/match",
		into,
		dir = ROOT,
	)
	os.remove(ROOT + "/.build/tested/last.png")
	said := run(
		t,
		ROOT + "/.build/tested/example" + EXE,
		"--hidden",
		"--frames",
		"60",
		"--picture",
		".build/tested/last.png",
		dir = ROOT,
	)
	testing.expect(t, !strings.contains(said, "cheetah:"), said)
	testing.expect(t, os.exists(ROOT + "/.build/tested/last.png"))
}

sources :: proc(t: ^testing.T, folder: string) -> string {
	b: strings.Builder
	entries, _ := os.read_all_directory_by_path(folder, context.allocator)
	for e in entries {
		if strings.has_suffix(e.name, ".odin") do fmt.sbprintln(&b, read(t, fmt.aprintf("%s/%s", folder, e.name)))
	}
	return strings.to_string(b)
}

listed :: proc(list: []string, name: string) -> bool {
	for l in list {
		if l == name do return true
	}
	return false
}

is_letter :: proc(c: u8) -> bool {return c == '_' || c >= '0' && c <= '9' || c | 32 >= 'a' && c | 32 <= 'z'}

// `sim.keep` isn't in `sim.keep_loaded`
uses :: proc(source, name: string) -> bool {
	from := 0
	for {
		at := strings.index(source[from:], name)
		if at < 0 do return false
		from += at + len(name)
		before := from - len(name) - 1
		if (before < 0 || !is_letter(source[before])) && (from == len(source) || !is_letter(source[from])) {
			return true
		}
	}
}

has_word :: proc(source, name: string) -> bool {
	return strings.contains(source, name) if strings.has_suffix(name, "=") else uses(source, name)
}

// What a package offers, without the procedures that a group has: those are used by the group's name. The mathematics is
// tests/games/language's, and what a player's devices are is used by its fields
public_names :: proc(t: ^testing.T, folder: string) -> []string {
	names := make([dynamic]string)
	grouped: map[string]bool
	entries, _ := os.read_all_directory_by_path(folder, context.allocator)
	for e in entries {
		if !strings.has_suffix(e.name, ".odin") do continue
		if folder[strings.last_index_byte(folder, '/'):] == "/sim" &&
		   (e.name == "math.odin" || e.name == "native.odin" || e.name == "devices.odin") {
			continue
		}
		file := ast.File {
			fullpath = e.fullpath,
			src      = read(t, slashes(e.fullpath)),
		}
		pkg := ast.Package {
			fullpath = folder,
		}
		file.pkg = &pkg
		p := parser.default_parser()
		testing.expect(t, parser.parse_file(&p, &file), e.name)
		for d in file.decls {
			v, is := d.derived_stmt.(^ast.Value_Decl)
			if !is do continue
			hidden := false
			for a in v.attributes {
				for x in a.elems {
					hidden |= strings.has_prefix(file.src[x.pos.offset:], "private")
				}
			}
			for value in v.values {
				if group, ok := value.derived_expr.(^ast.Proc_Group); ok {
					for m in group.args do grouped[file.src[m.pos.offset:m.end.offset]] = true
				}
			}
			if hidden do continue
			for n in v.names {
				if id, ok := n.derived_expr.(^ast.Ident); ok do append(&names, id.name)
			}
		}
	}
	alone := make([dynamic]string)
	for n in names {
		if !grouped[n] && n != "_" do append(&alone, n)
	}
	return alone[:]
}
