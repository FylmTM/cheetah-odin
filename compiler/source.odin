// Lowers a simulation written in Odin to Purr, which the stock Cheetah compiler builds.
//
// Odin's own compiler checks the source first (`odin check`), and says with -export-semantics what every name is. This
// package parses the same files, types every expression again, compares what it finds with what Odin said, and writes
// Purr with a map back to the Odin lines. Whatever it can't translate exactly is an error at its Odin line: it never
// guesses.
//
// The way through it:
//
//	source, export      the files, and what Odin's checker says of them
//	program             from the packages to the whole result
//	attributes, roles, settings, input, rows, decl
//	                    declarations: what the simulation marks, and its types
//	types, type_syntax  types
//	procedures, scope, stmt, assignment, branches, loops, jumps
//	                    procedures and their statements
//	expr, operators, arithmetic, untyped, conversions, literals, constants, exact, bit_sets, matrices
//	                    expressions; `values` has what they come to
//	call, passing, overload, builtins, min_max, api_calls, api_special, format, read_back, results
//	                    calls: the simulation's own procedures, Odin's and those of `sim`
//	effects, places, evaluation, platforms
//	                    what keeps a match from differing from Odin: order, aliases, copies, the platform
//	emit                the lines of Purr, and where each comes from
//	bindings            what native code needs: names-*.json and the package `commands`
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:odin/parser"
import "core:odin/tokenizer"
import "core:os"
import "core:path/filepath"
import "core:slice"
import "core:strings"

Pos :: tokenizer.Pos

Diagnostic :: struct {
	pos:  Pos,
	text: string,
	note: string,
}

Source_File :: struct {
	path:     string, // Absolute, with '/'
	tree:     ^ast.File,
	pkg:      ^Package,
	imports:  map[string]string, // Name in this file -> package directory, or "core:math" of one that isn't read
	uses:     map[int]int, // Offset of a name -> its entity
	defs:     map[int]int, // ...of a declared one
	private:  map[string]^Decl, // What only this file knows
	inactive: [dynamic][2]int, // What an untaken `when` holds
	seen:     bool, // Whether Odin's checker had it: a file for another platform isn't the game's
}

Package :: struct {
	dir:     string,
	name:    string,
	files:   [dynamic]^Source_File,
	blank:   [dynamic]string, // Those with nothing in them, as while an editor writes one
	scope:   map[string]^Decl,
	private: [dynamic]^Decl, // Of its files, @(private="file")
	api:     bool, // One of the frontend's own, or a Purr package's, whose declarations carry `purr` attributes
	purr:    string, // The Purr package its declarations are of, as a game's purr.packages names it
	initial: map[string]^Decl, // An API's own: what its types begin with. See initial_of
	order:   int,
}

Decl_Kind :: enum {
	Type,
	Constant,
	Variable,
	Procedure,
	Group,
}

// Something declared by name at the top of a package.
Decl :: struct {
	name:       string,
	kind:       Decl_Kind,
	pkg:        ^Package,
	file:       ^Source_File,
	node:       ^ast.Value_Decl,
	ident:      ^ast.Ident,
	value:      ^ast.Expr, // nil for a variable with none
	attributes: map[string]^ast.Expr, // nil value: named alone
	purr:       string, // An API's name in Purr, from its attribute
	with:       string, // A procedure of Purr's own that `purr` calls as NAME: {T} in it is the type
	order:      int, // Its place among everything declared

	// Worked out when first asked
	busy:        bool,
	type:        ^Type,
	constant:    Maybe(Operand),
	emitted:     bool,
	purr_name:   string,
	local:       bool, // Declared in a procedure
	outer:       []^Local, // ...whose constants and procedures it sees
	outer_types: map[string]^Type,
	within:      string, // The instance of the generic procedure it's in: another has types of its own
	parent:      ^Decl, // The procedure it's written in
	private:     bool, // To its file or its package
	of_file:     bool, // Known in its file alone
	when_:       []^ast.Expr, // The conditions of the `when`s it's in
	asked:       bool, // ...which were looked at
	differs:     string, // ...and what in them isn't the same in every build
	differs_at:  Pos,
}

// ------------------------------------------------------------------------------------------------------------- loading

Compiler :: struct {
	sources:     map[string]^Source_File,
	packages:    map[string]^Package, // By directory
	ordered:     [dynamic]^Package,
	collections: map[string]string, // "cheetah" -> directory
	root:        ^Package,
	sim:         ^Package,
	export:      Export,
	errors:      [dynamic]Diagnostic,
	decl_count:  int,

	types: map[string]^Type,
	basic: [Basic]^Type,

	names:       map[string]^Decl, // Purr's name of a declaration -> which
	taken:       map[string]bool, // Every name at the top of the Purr file
	inside:      map[string]bool, // Every name that some function has given
	// By a generic procedure and its constants as f64s, the instance it is
	by_rounding: map[string]struct {
		key: string,
		pos: Pos,
	},
	chunks:      [dynamic]^Chunk,
	instances:   map[string]^Instance,
	queue:       [dynamic]^Instance,
	task_asks:   [dynamic]Task_Ask,
	helpers:     map[string]string,
	procs_seen:  map[string]bool,
	// The generic names that only bare numbers have said a type for so far, while a call's arguments say them
	bare:        ^map[string]bool,
	decls:       []^Decl, // See declarations

	f:            ^Function, // The one being lowered
	out:          ^Chunk,
	rows:         map[^Type]^Row,
	initial:      map[^Type]^Decl,
	initial_read: bool,
	// What a singleton's values are where they're kept by themselves: a struct beside it
	singles:      map[^Type]string,
	inputs:       map[^Type]string, // An input's own name in Purr; its values are a struct beside it
	assigned:     map[string]Assigned, // By procedure, see assigned_in
	anonymous:    int,
	in_slice:     int, // Above 0: a type that's asked for is the elements of a slice
	rows_made:    int, // Of records
	// What a record's row was given, by the text that names the row and by the field
	given:        map[string]map[string]Operand,
	elements:     map[string][]string, // A constant list's, by its text
	loaded:       map[string]string, // Files that #load names -> their names in Purr
	declared:     [dynamic]^Type, // In Purr, in this order
	// Constants of a `when` in a generic: which instance has which, the checker's export doesn't say
	chosen:       map[string]bool,
	commands:     [dynamic]Command,
	world_ways:   [dynamic]World_Way,
	prepared:     map[^Type]Prepared,
	trace:        bool, // Say each statement before it's lowered, to find where the translator itself fails
	checked:      int, // Variables whose type agreed with Odin's
}

normal :: proc(path: string) -> string {
	clean, _ := filepath.clean(path)
	result, _ := strings.replace_all(clean, "\\", "/")
	return result
}

same_path :: proc(a, b: string) -> bool {return strings.equal_fold(a, b) when ODIN_OS == .Windows else a == b}
path_key :: proc(path: string) -> string {
	return strings.to_lower(normal(path)) when ODIN_OS == .Windows else normal(path)
}

error_at :: proc(c: ^Compiler, pos: Pos, text: string, note := "") {
	// One a place says enough
	for e in c.errors {
		if e.pos.file == pos.file && e.pos.offset == pos.offset do return
	}
	append(&c.errors, Diagnostic{pos, text, note})
}

// Reads the package in `dir` and every one it imports that a simulation can use.
load_package :: proc(c: ^Compiler, dir: string) -> ^Package {
	key := path_key(dir)
	if p, ok := c.packages[key]; ok do return p
	pkg := new(Package)
	pkg.dir = normal(dir)
	pkg.order = len(c.ordered)
	c.packages[key] = pkg
	if strings.has_prefix(key, fmt.tprintf("%s/", path_key(c.collections["cheetah"]))) do pkg.api = true

	paths := make([dynamic]string)
	entries, _ := os.read_all_directory_by_path(dir, context.allocator)
	for e in entries {
		if e.type != .Directory && strings.has_suffix(e.name, ".odin") {
			append(&paths, fmt.aprintf("%s/%s", dir, e.name))
		}
	}
	slice.sort(paths[:])
	for path in paths {
		data, err := os.read_entire_file(path, context.allocator)
		if err != nil {
			error_at(c, {file = path, line = 1, column = 1}, fmt.aprintf("can't be read: %v", err))
			continue
		}
		if strings.trim_space(string(data)) == "" {
			append(&pkg.blank, path)
			continue
		}
		file := new(Source_File)
		file.path = normal(path)
		file.pkg = pkg
		file.tree = ast.new(ast.File, tokenizer.Pos{}, tokenizer.Pos{})
		file.tree.src = string(data)
		file.tree.fullpath = file.path
		context.user_ptr = c
		p := parser.default_parser()
		p.err = proc(pos: Pos, msg: string, args: ..any) {
			error_at((^Compiler)(context.user_ptr), pos, fmt.aprintf(msg, ..args))
		}
		p.warn = proc(pos: Pos, msg: string, args: ..any) {}
		parser.parse_file(&p, file.tree)
		pkg.name = file.tree.pkg_name
		// `cheetah bind` says which package it bound
		for s in file.tree.decls {
			if v, is := s.derived_stmt.(^ast.Value_Decl); is && !v.is_mutable && len(v.values) == 1 {
				if id, named := v.names[0].derived_expr.(^ast.Ident); named && id.name == "PURR_PACKAGE" {
					pkg.api = true
					pkg.purr = string_literal(v.values[0])
					// A package's folder is said from this one's
					if strings.contains(pkg.purr, "/") && !filepath.is_abs(pkg.purr) {
						pkg.purr = normal(fmt.tprintf("%s/%s", dir, pkg.purr))
					}
				}
			}
		}
		append(&pkg.files, file)
		c.sources[path_key(file.path)] = file
	}
	append(&c.ordered, pkg)
	for file in pkg.files {
		for imp in file.tree.imports {
			path := strings.trim(imp.relpath.text, "\"`")
			target, name := path, ""
			if colon := strings.index_byte(path, ':'); colon >= 0 {
				if root, known := c.collections[path[:colon]]; known {
					target = fmt.aprintf("%s/%s", root, path[colon + 1:])
					name = load_package(c, target).name
				}
			} else {
				target, _ = filepath.join({dir, path})
				name = load_package(c, target).name
			}
			if name == "" {
				last := strings.last_index_any(path, "/:")
				name = path[last + 1:]
			}
			if imp.name.text != "" do name = imp.name.text
			file.imports[name] = path_key(target) if path_key(target) in c.packages else path
		}
	}
	return pkg
}

// ------------------------------------------------------------------------------------------------------------ indexing

index_package :: proc(c: ^Compiler, pkg: ^Package) {
	for file in pkg.files {
		left_out := strings.has_suffix(file.path, "_test.odin") // On every system alike
		if !pkg.api {
			for t in file.tree.tags {
				words := strings.fields(strings.trim_prefix(t.text, "#"))
				if len(words) < 2 || words[0] != "+build" do continue
				if words[1] == "ignore" {
					left_out = true
				} else {
					error_at(
						c,
						t.pos,
						"a simulation is the same on every system, and #+build leaves this file out on some",
						BY_THE_BUILD,
					)
				}
			}
		}
		// Odin sees it on one system alone, so that it has to be refused on the others as well
		if system := system_in_name(file.path); system != "" && !pkg.api && (file.seen || !left_out) {
			error_at(
				c,
				{file = file.path, line = 1, column = 1},
				fmt.aprintf(
					"a simulation is the same on every system, and Odin takes a file whose name ends with _%s only there",
					system,
				),
				BY_THE_BUILD,
			)
		}
		if !file.seen && !pkg.api do continue
		for d in file.tree.decls do index_decl(c, file, d)
	}
}

index_decl :: proc(c: ^Compiler, file: ^Source_File, stmt: ^ast.Stmt, when_: []^ast.Expr = nil) {
	#partial switch s in stmt.derived_stmt {
	case ^ast.When_Stmt:
		inner := slice.concatenate([][]^ast.Expr{when_, {s.cond}})
		for body in ([]^ast.Stmt{s.body, s.else_stmt}) {
			if body == nil || is_inactive(file, body.pos.offset) do continue
			if b, ok := body.derived_stmt.(^ast.Block_Stmt); ok {
				for d in b.stmts do index_decl(c, file, d, inner)
			} else {
				index_decl(c, file, body, inner)
			}
		}
	case ^ast.Value_Decl:
		for name, i in s.names {
			ident, ok := name.derived_expr.(^ast.Ident)
			if !ok || ident.name == "_" do continue
			d := new(Decl)
			d.name = ident.name
			d.pkg = file.pkg
			d.file = file
			d.node = s
			d.ident = ident
			d.order = c.decl_count
			d.when_ = when_
			c.decl_count += 1
			if i < len(s.values) do d.value = s.values[i]
			for a in s.attributes {
				for elem in a.elems {
					#partial switch e in elem.derived_expr {
					case ^ast.Ident:
						d.attributes[e.name] = nil
					case ^ast.Field_Value:
						if key, is := e.field.derived_expr.(^ast.Ident); is do d.attributes[key.name] = e.value
					}
				}
			}
			if v, has := d.attributes["purr"]; has && file.pkg.api do d.purr = string_literal(v)
			if v, has := d.attributes["with"]; has && file.pkg.api do d.with = string_literal(v)
			d.kind = kind_of_decl(c, file, s, d.value)
			whose := d.attributes["private"] or_else nil
			d.private = "private" in d.attributes || tagged(file, "+private")
			d.of_file =
				"private" in d.attributes && string_literal(whose) == "file" ||
				"private" not_in d.attributes && tagged(file, "+private file")
			if d.of_file {
				file.private[d.name] = d
				append(&file.pkg.private, d)
			} else {
				file.pkg.scope[d.name] = d
			}
		}
	}
}

string_literal :: proc(e: ^ast.Expr) -> string {
	if e == nil do return ""
	lit, ok := e.derived_expr.(^ast.Basic_Lit)
	if !ok || lit.tok.kind != .String do return ""
	text, _ := unquote(lit.tok.text)
	return text
}

kind_of_decl :: proc(c: ^Compiler, file: ^Source_File, node: ^ast.Value_Decl, value: ^ast.Expr) -> Decl_Kind {
	if node.is_mutable do return .Variable
	if value == nil do return .Constant
	#partial switch v in ast.unparen_expr(value).derived_expr {
	case ^ast.Proc_Lit:
		return .Procedure
	case ^ast.Proc_Group:
		return .Group
	case ^ast.Struct_Type,
	     ^ast.Enum_Type,
	     ^ast.Union_Type,
	     ^ast.Bit_Set_Type,
	     ^ast.Distinct_Type,
	     ^ast.Pointer_Type,
	     ^ast.Array_Type,
	     ^ast.Dynamic_Array_Type,
	     ^ast.Map_Type,
	     ^ast.Matrix_Type,
	     ^ast.Proc_Type,
	     ^ast.Bit_Field_Type,
	     ^ast.Typeid_Type:
		return .Type
	}
	return .Constant // An alias is told apart when it's asked for (decl_operand)
}

attribute :: proc(d: ^Decl, name: string) -> bool {return name in d.attributes}

source_of :: proc(c: ^Compiler, pos: Pos) -> ^Source_File {return c.sources[path_key(pos.file)]}

source_text :: proc(c: ^Compiler, node: ^ast.Node) -> string {
	f := source_of(c, node.pos)
	if f == nil || node.end.offset > len(f.tree.src) do return ""
	return f.tree.src[node.pos.offset:node.end.offset]
}

// The text of a string literal: `ok` is false for an escape there is none of.
unquote :: proc(token: string) -> (text: string, ok: bool) {
	if len(token) >= 2 && token[0] == '`' do return token[1:len(token) - 1], true
	s := token[1:len(token) - 1]
	if strings.index_byte(s, '\\') < 0 do return s, true
	b: strings.Builder
	for i := 0; i < len(s); {
		if s[i] != '\\' {
			strings.write_byte(&b, s[i])
			i += 1
			continue
		}
		i += 1
		if i >= len(s) do return "", false
		digits, base := 0, 16
		switch s[i] {
		case 'n':
			strings.write_byte(&b, '\n')
		case 't':
			strings.write_byte(&b, '\t')
		case 'r':
			strings.write_byte(&b, '\r')
		case 'a':
			strings.write_byte(&b, 7)
		case 'b':
			strings.write_byte(&b, 8)
		case 'e':
			strings.write_byte(&b, 27)
		case 'f':
			strings.write_byte(&b, 12)
		case 'v':
			strings.write_byte(&b, 11)
		case '\\', '"', '\'':
			strings.write_byte(&b, s[i])
		case 'x':
			digits = 2
		case 'u':
			digits = 4
		case 'U':
			digits = 8
		case '0' ..= '7':
			digits, base = 3, 8
			i -= 1
		case:
			return "", false
		}
		i += 1
		if digits == 0 do continue
		n := 0
		for _ in 0 ..< digits {
			if i >= len(s) do return "", false
			d: int
			switch s[i] {
			case '0' ..= '9':
				d = int(s[i] - '0')
			case 'a' ..= 'f':
				d = int(s[i] - 'a') + 10
			case 'A' ..= 'F':
				d = int(s[i] - 'A') + 10
			case:
				return "", false
			}
			n = n * base + d
			i += 1
		}
		if digits == 2 || base == 8 {
			strings.write_byte(&b, byte(n))
		} else {
			strings.write_rune(&b, rune(n))
		}
	}
	return strings.to_string(b), true
}
