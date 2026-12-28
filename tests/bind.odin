// `cheetah bind`: Cheetah's own packages, each of whose procedures is called, and a small one with every form that a
// declaration can have.
package tests

import "../build"
import "cheetah:match"
import "core:fmt"
import "core:odin/ast"
import "core:odin/parser"
import "core:odin/tokenizer"
import "core:os"
import "core:slice"
import "core:strings"
import "core:sync"
import "core:testing"

BOUND := []string {
	"animator",
	"behaviortrees",
	"box2d",
	"box3d",
	"chunks",
	"cornerculling",
	"geometry",
	"navigation",
	"statemachines",
	"vehicles",
}

// The packages in packages/ are what `cheetah bind` writes of this version of Cheetah, and its compiler takes a call of
// each of their procedures
@(test)
bound :: proc(t: ^testing.T) {
	context.allocator = kept()
	folder := fmt.aprintf("%s/packages/.build/bound", GAMES)
	for name in BOUND {
		r: build.Rules
		written := fmt.aprintf("%s/%s", folder, name)
		fine(t, &r, build.open(&r))
		_, ok := build.bind(&r, name, written)
		fine(t, &r, ok)
		testing.expectf(
			t,
			words_of(read(t, fmt.aprintf("%s/%s.odin", written, name))) ==
			words_of(read(t, fmt.aprintf("%s/packages/%s/%s.odin", r.home, name, name))),
			"packages/%s isn't what `cheetah bind %s` writes",
			name,
			name,
		)
		game := fmt.aprintf("%s/call-%s", folder, name)
		calls := call_each(
			t,
			fmt.aprintf("%s/packages/%s/%s.odin", r.home, name, name),
			name,
			fmt.aprintf("%s/sim/calls.odin", game),
		)
		testing.expectf(t, calls > 0, "%s has no procedures", name)
		rules, _ := rules_of(t, "", game)
		fine(t, &rules, build.check(&rules))
	}
}

// Writes rules that call each procedure of a package once, with zeros
call_each :: proc(t: ^testing.T, path, name, to: string) -> (count: int) {
	file := ast.File {
		src      = read(t, path),
		fullpath = path,
	}
	quiet := parser.Parser {
		flags = {.Optional_Semicolons},
		err = proc(pos: tokenizer.Pos, format: string, args: ..any) {},
		warn = proc(pos: tokenizer.Pos, format: string, args: ..any) {},
	}
	testing.expect(t, parser.parse_file(&quiet, &file))
	source :: proc(f: ast.File, node: ^ast.Expr) -> string {return f.src[node.pos.offset:node.end.offset]}
	own := make([dynamic]string)
	for d in file.decls {
		if v, is := d.derived_stmt.(^ast.Value_Decl); is && len(v.values) == 1 {
			#partial switch _ in v.values[0].derived_expr {
			case ^ast.Struct_Type, ^ast.Enum_Type:
				append(&own, source(file, v.names[0]))
			}
		}
	}
	single := "" // Only the match has one of these
	for one in ([]string{"Physics", "Streaming"}) {
		if slice.contains(own[:], one) do single = one
	}
	b, calls: strings.Builder
	fmt.sbprintf(&b, "package bound\nimport \"cheetah:sim\"\nimport \"cheetah:%s\"\n", name)
	for i in file.imports {
		if needs := strings.trim(i.relpath.text, "\"");
		   needs != "cheetah:sim" && strings.has_prefix(needs, "cheetah:") {
			fmt.sbprintfln(&b, "import \"%s\"", needs)
		}
	}
	fmt.sbprintln(&b, "@(singleton) Once :: struct { ran: bool }")
	more := fmt.aprintf(", single: ^%s.%s", name, single) if single != "" else ""
	for d in file.decls {
		v, is := d.derived_stmt.(^ast.Value_Decl)
		if !is || len(v.values) != 1 do continue
		p, procedure := v.values[0].derived_expr.(^ast.Proc_Lit)
		if !procedure ||
		   p.body == nil ||
		   !strings.contains(file.src[p.body.pos.offset:p.body.end.offset], "only_in_a_match()") {
			continue
		}
		called := source(file, v.names[0])
		args := make([dynamic]string)
		fmt.sbprintf(&b, "use_%s :: proc(world: ^sim.World%s) {{\n", called, more)
		for f in p.type.params.list {
			for _ in f.names {
				type := of_package(source(file, f.type) if f.type != nil else "", name, own[:])
				// `more := 2`
				if f.type == nil {
					value := source(file, f.default_value)
					append(&args, value)
					continue
				}
				switch {
				case type == "sim.World":
					append(&args, "world^")
					continue
				case type == "^sim.World":
					append(&args, "world")
					continue
				case single != "" && strings.trim_prefix(type, "^") == fmt.tprintf("%s.%s", name, single):
					append(&args, "single" if type[0] == '^' else "single^")
					continue
				}
				local := fmt.aprintf("a%d", len(args))
				switch {
				case strings.has_prefix(type, "^"):
					fmt.sbprintfln(&b, "\t%s: %s", local, type[1:])
					append(&args, fmt.aprintf("&%s", local))
				case strings.has_prefix(type, "[]"):
					fmt.sbprintfln(&b, "\t%s: [dynamic]%s", local, type[2:])
					append(&args, fmt.aprintf("%s[:]", local))
				case:
					fmt.sbprintfln(&b, "\t%s: %s", local, type)
					append(&args, local)
				}
			}
		}
		results := 0
		if p.type.results != nil {
			for f in p.type.results.list do results += max(1, len(f.names))
		}
		for i in 0 ..< results do strings.write_string(&b, "\t_" if i == 0 else ", _")
		fmt.sbprintfln(
			&b,
			"%s%s.%s(%s)\n}}",
			" = " if results > 0 else "\t",
			name,
			called,
			strings.join(args[:], ", "),
		)
		fmt.sbprintfln(&calls, "\tuse_%s(world%s)", called, ", single" if single != "" else "")
		count += 1
	}
	fmt.sbprintf(
		&b,
		"@(system) all :: proc(once: ^Once, world: ^sim.World%s) {{\n\tif !once.ran do return\n%s}}\n",
		more,
		strings.to_string(calls),
	)
	write(t, to, strings.to_string(b))
	return
}

// Vehicle, in another package: vehicles.Vehicle
of_package :: proc(type, name: string, own: []string) -> string {
	letter :: proc(c: u8) -> bool {
		return c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z' || c >= '0' && c <= '9' || c == '_'
	}
	b: strings.Builder
	for i := 0; i < len(type); {
		if !letter(type[i]) {
			strings.write_byte(&b, type[i])
			i += 1
			continue
		}
		end := i
		for end < len(type) && letter(type[end]) do end += 1
		if slice.contains(own, type[i:end]) && (i == 0 || type[i - 1] != '.') do fmt.sbprintf(&b, "%s.", name)
		strings.write_string(&b, type[i:end])
		i = end
	}
	return strings.to_string(b)
}

// A package of somebody else: what's bound of it, what isn't written over, and rules that use it
@(test)
own_package :: proc(t: ^testing.T) {
	context.allocator = kept()
	// Cheetah takes no space in a package's path, but one from where the rules are
	folder := fmt.aprintf("%s/small/.build/tiny user", GAMES)
	os.remove_all(folder)
	write(t, fmt.aprintf("%s/tiny/purr.packages", folder), "package Tiny\n")
	write(
		t,
		fmt.aprintf("%s/tiny/tiny.purr", folder),
		`namespace Tiny;
#if PACKAGE_BOX3D
struct Pair { int none; }
#elif !PACKAGE_BOX3D
struct Pair { int a; int b = 5; }
#else
struct Pair { int other; }
#endif
enum Way { Up, Down = 4 }
struct Tally { int total; }
int sum(Pair pair, int more = 2) { return pair.a + pair.b + more; }
void add(mut Tally tally, int by) { tally.total += by; }
Way turn(Way way) { return way == Way.Up ? Way.Down : Way.Up; }
`,
	)
	b: build.Rules
	fine(t, &b, build.open(&b))
	from, to := fmt.aprintf("%s/tiny", folder), fmt.aprintf("%s/tiny", folder)
	write(t, fmt.aprintf("%s/tiny/tiny.odin", folder), "package tiny\nMY_WORK :: 42\n")
	_, over := build.bind(&b, from, to)
	testing.expect(
		t,
		!over && strings.contains(read(t, fmt.aprintf("%s/tiny/tiny.odin", folder)), "MY_WORK"),
		"it wrote over somebody's work",
	)
	os.remove(fmt.aprintf("%s/tiny/tiny.odin", folder))
	clear(&b.messages)
	// Its own it does write again
	for _ in 0 ..< 2 {
		said, ok := build.bind(&b, from, to)
		fine(t, &b, ok)
		testing.expectf(t, strings.contains(said, "3 types and 3 functions of Tiny, 0 left out"), "%s", said)
	}
	_, there := build.bind(&b, "nonsense")
	testing.expect(t, !there && strings.contains(b.messages[0].text, "Cheetah has no package nonsense"))

	write(
		t,
		fmt.aprintf("%s/sim/uses.odin", folder),
		`package uses
import "cheetah:sim"
import "../tiny"
@(event) Said :: struct { sum, few: i32, way: tiny.Way, total: i32 }
@(system)
use_tiny :: proc() {
	pair := tiny.PAIR
	pair.a = 3
	tally: tiny.Tally
	for i in 1 ..= i32(4) do tiny.add(&tally, i)
	sim.send(Said{tiny.sum(pair), tiny.sum({a = 1}, 1), tiny.turn(.Up), tally.total})
}
`,
	)
	r, _ := rules_of(t, "", folder)
	fine(t, &r, build.compile(&r, {optimization = .Distribution}, fmt.aprintf("%s/match", r.out)))
	// Nothing in it says where it was built
	for e in os.read_all_directory_by_path(fmt.aprintf("%s/match", r.out), context.allocator) or_else nil {
		testing.expectf(
			t,
			!strings.contains(read(t, slashes(e.fullpath)), "tiny user"),
			"%s has this machine's folders in it",
			e.name,
		)
	}
	sync.guard(&one_match)
	m: match.Match
	if why, ok := match.start(&m, fmt.aprintf("%s/match", r.out)); !ok do testing.fail_now(t, why)
	defer match.stop(&m)
	match.run_ticks(&m, 5)
	for e in match.all_events(&m) {
		if strings.has_suffix(e.type, "Said") {
			testing.expect_value(t, (^[4]i32)(&e.bytes[0])^, [4]i32{10, 2, 4, 10})
			return
		}
	}
	testing.expect(t, false, "it said nothing")
}

// Without what odinfmt changes: where the lines end, and the commas and brackets that has to do with
words_of :: proc(source: string) -> string {
	b: strings.Builder
	for c in source {
		switch c {
		case ' ', '\t', '\r', '\n', ',', '(', ')', '/':
		case:
			strings.write_rune(&b, c)
		}
	}
	return strings.to_string(b)
}
