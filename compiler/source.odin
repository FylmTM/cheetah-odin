// Lowers a simulation written in Odin to Purr, which the stock Cheetah compiler builds.
//
// Odin's own compiler checks the source first (`odin check`), and says with -export-semantics what every name is. This
// package parses the same files, types every expression again, compares what it finds with what Odin said, and writes
// Purr with a map back to the Odin lines. Whatever it can't translate exactly is an error at its Odin line: it never
// guesses.
//
//	source.odin    files, packages, what Odin's checker exported, errors
//	types.odin     types
//	values.odin    constants, operands and conversions
//	exact.odin     whole numbers and fractions as Odin's constants have them
//	expr.odin      expressions
//	call.odin      calls: the game's own procedures, Odin's built-in ones, the `sim` package's
//	stmt.odin      statements
//	decl.odin      procedures and types as Purr declarations
//	program.odin   what the attributes mark, and the whole of it
//	emit.odin      the lines of Purr, and where each comes from
//	bindings.odin  what native code needs: the names of types and fields, and the package `commands`
package compiler

import "core:encoding/json"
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

// ---------------------------------------------------------------------------------------- what Odin's checker says

Export_Entity :: struct {
	name:   string,
	kind:   string,
	pkg:    string,
	file:   int,
	offset: int,
	type:   int,
	size:   int,
	align:  int,
	value:  string,
	fields: []struct {
		name:   string,
		offset: int,
	},
}

Export_File :: struct {
	file:        int,
	uses:        []int,
	definitions: []int,
	inactive:    []int,
}

Export :: struct {
	version:  int,
	files:    []string,
	types:    []string,
	entities: []Export_Entity,
	exported: []Export_File,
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

	names:      map[string]^Decl, // Purr's name of a declaration -> which
	taken:      map[string]bool, // Every name at the top of the Purr file
	inside:     map[string]bool, // Every name that some function has given
	// By a generic procedure and its constants as f64s, the instance it is
	rough:      map[string]struct {
		key: string,
		pos: Pos,
	},
	chunks:     [dynamic]^Chunk,
	instances:  map[string]^Instance,
	queue:      [dynamic]^Instance,
	task_asks:  [dynamic]Task_Ask,
	helpers:    map[string]string,
	unions:     map[string]^Type,
	procs_seen: map[string]bool,
	// The generic names that only bare numbers have said a type for so far, while a call's arguments say them
	bare:       ^map[string]bool,
	decls:      []^Decl, // See declarations

	f:            ^Function, // The one being lowered
	out:          ^Chunk,
	rows:         map[^Type]^Row,
	initial:      map[^Type]^Decl,
	initial_read: bool,
	// What a singleton's values are where they're kept by themselves: a struct beside it
	singles:      map[^Type]string,
	inputs:       map[^Type]string, // An input's own name in Purr; its values are a struct beside it
	mutated:      map[string]map[int]bool,
	reassigned:   map[int]^Source_File, // Variables given another value whole, by where they're declared
	anonymous:    int,
	lowered_to:   string, // The folder that the Purr file goes to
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
	put_back:     [dynamic]Put_Back,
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

@(private = "file")
current: ^Compiler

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
		current = c
		p := parser.default_parser()
		p.err = proc(pos: Pos, msg: string, args: ..any) {error_at(current, pos, fmt.aprintf(msg, ..args))}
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

// Adds what Odin says of some files to what it said of others
add_export :: proc(into: ^Export, path: string) -> bool {
	data, err := os.read_entire_file(path, context.allocator)
	if err != nil do return false
	from: Export
	if e := json.unmarshal(data, &from); e != nil {
		fmt.eprintln("Odin's semantic export can't be read:", e)
		return false
	}
	if len(into.exported) == 0 {
		into^ = from
		return true
	}
	files := make([dynamic]string)
	append(&files, ..into.files)
	known := make(map[string]int)
	for f, i in files do known[f] = i
	now := make([]int, len(from.files))
	for f, i in from.files {
		if f not_in known {
			known[f] = len(files)
			append(&files, f)
		}
		now[i] = known[f]
	}
	types, entities := len(into.types), len(into.entities)
	for &e in from.entities {
		if e.file >= 0 && e.file < len(now) do e.file = now[e.file]
		if e.type >= 0 do e.type += types
	}
	for &x in from.exported {
		x.file = now[x.file]
		for i := 1; i < len(x.uses); i += 2 {
			if x.uses[i] >= 0 do x.uses[i] += entities
		}
		for i := 1; i < len(x.definitions); i += 2 {
			if x.definitions[i] >= 0 do x.definitions[i] += entities
		}
	}
	into.files = files[:]
	into.types = slice.concatenate([][]string{into.types, from.types})
	into.entities = slice.concatenate([][]Export_Entity{into.entities, from.entities})
	into.exported = slice.concatenate([][]Export_File{into.exported, from.exported})
	return true
}

take_export :: proc(c: ^Compiler, export: Export) {
	c.export = export
	for x in c.export.exported {
		file, ok := c.sources[path_key(c.export.files[x.file])]
		if !ok do continue
		file.seen = true
		for i := 0; i + 1 < len(x.uses); i += 2 {
			// A generic type is named by its instance first and then itself
			if x.uses[i] in file.uses do continue
			file.uses[x.uses[i]] = x.uses[i + 1]
		}
		for i := 0; i + 1 < len(x.definitions); i += 2 do file.defs[x.definitions[i]] = x.definitions[i + 1]
		for i := 0; i + 1 < len(x.inactive); i += 2 do append(&file.inactive, [2]int{x.inactive[i], x.inactive[i + 1]})
	}
}

is_inactive :: proc(file: ^Source_File, offset: int) -> bool {
	for r in file.inactive {
		if offset >= r[0] && offset < r[1] do return true
	}
	return false
}

// ------------------------------------------------------------------------------------------------------------ indexing

index_package :: proc(c: ^Compiler, pkg: ^Package) {
	for file in pkg.files {
		if !pkg.api {
			for t in file.tree.tags {
				if words := strings.fields(strings.trim_prefix(t.text, "#"));
				   len(words) > 1 && words[0] == "+build" && words[1] != "ignore" {
					error_at(
						c,
						t.pos,
						"a simulation is the same on every system, and #+build leaves this file out on some",
						BY_THE_BUILD,
					)
				}
			}
		}
		if !file.seen && !pkg.api do continue
		if system := system_in_name(file.path); system != "" && !pkg.api {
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

BY_THE_BUILD :: "the match is translated once, and native code is built for each system and with other flags: the two would have other rules. @(system, dev), @(on, dev) and @(command, dev) are only in builds for developing"

// The system that a file is of by its name: move_windows.odin, move_linux_amd64.odin
@(private = "file")
system_in_name :: proc(path: string) -> string {
	name := strings.to_lower(path[strings.last_index_byte(path, '/') + 1:])
	name = strings.trim_suffix(name, ".odin")
	name = strings.trim_suffix(name, "_test")
	parts := strings.split(name, "_")
	if len(parts) < 2 do return "" // The last word alone counts: main_windows_rules.odin is of no system
	switch part := parts[len(parts) - 1]; part {
	case "windows",
	     "linux",
	     "darwin",
	     "freebsd",
	     "openbsd",
	     "netbsd",
	     "wasi",
	     "js",
	     "orca",
	     "essence",
	     "freestanding",
	     "haiku",
	     "amd64",
	     "arm64",
	     "arm32",
	     "i386",
	     "wasm32",
	     "wasm64p32",
	     "riscv64":
		return part
	}
	return ""
}

// What in a `when`'s condition is another in another build, or on another system: a constant of the compiler's, or one
// that comes from it `inside`: it's written in the procedure that's translated now, whose own names come first
by_the_build :: proc(c: ^Compiler, file: ^Source_File, e: ^ast.Expr, inside := true) -> (what: string) {
	Look :: struct {
		c:      ^Compiler,
		file:   ^Source_File,
		seen:   map[^Decl]bool,
		what:   string,
		inside: bool,
	}
	look: Look
	look.c, look.file, look.inside = c, file, inside && c.f != nil
	inspect :: proc(l: ^Look, e: ^ast.Expr) {
		if e == nil do return
		context.user_ptr = l
		ast.inspect(
			e,
			proc(node: ^ast.Node) -> bool {
				l := (^Look)(context.user_ptr)
				if node == nil || l.what != "" do return false
				d: ^Decl
				#partial switch x in node.derived {
				case ^ast.Basic_Directive:
					if x.name == "config" || x.name == "defined" do l.what = fmt.aprintf("#%s", x.name)
				case ^ast.Ident:
					// One that is translated itself
					if l.inside && (find_local(l.c, x.name) != nil || x.name in l.c.f.env.types) do return true
					d = known_decl(l.file, x.name)
					// A field, a parameter or an enum's value of the same name isn't it: Odin knows which it is
					if e, known := entity_at(l.c, l.file, x.pos.offset);
					   known &&
					   d != nil &&
					   d.ident != nil &&
					   (e.kind == "Variable" || e.kind == "Constant" || e.kind == "Field") &&
					   e.file >= 0 &&
					   e.offset != d.ident.pos.offset {
						return true
					}
					if d == nil && strings.has_prefix(x.name, "ODIN_") do l.what = x.name
				case ^ast.Selector_Expr:
					if of, ok := x.expr.derived_expr.(^ast.Ident); ok {
						if dir, imported := l.file.imports[of.name]; imported {
							if p, read := l.c.packages[dir]; read {
								d = p.scope[x.field.name]
							} else if dir != "core:math" {
								// A package of Odin's has its own for each system
								l.what = fmt.aprintf("%s.%s", of.name, x.field.name)
							}
							follow(l, d)
							return false
						}
					}
					inspect(l, x.expr) // And not a field's name, which can be a constant's too
					return false
				case ^ast.Field:
					inspect(l, x.type)
					inspect(l, x.default_value)
					return false
				case ^ast.Bit_Field_Field:
					inspect(l, x.type)
					inspect(l, x.bit_size)
					return false
				case ^ast.Enum_Type:
					inspect(l, x.base_type)
					for f in x.fields {
						if fv, valued := f.derived_expr.(^ast.Field_Value); valued do inspect(l, fv.value)
					}
					return false
				case ^ast.Field_Value:
					inspect(l, x.field) // Which can be an array's index
					inspect(l, x.value)
					return false
				case ^ast.Implicit_Selector_Expr:
					return false
				case ^ast.Proc_Lit:
					// Its body is translated by itself
					if x.type.results != nil {
						for f in x.type.results.list do inspect(l, f.type)
					}
					return false
				}
				follow(l, d)
				return true
			},
		)
	}
	follow :: proc(l: ^Look, d: ^Decl) {
		if d == nil || d.pkg.api || l.seen[d] do return
		l.seen[d] = true
		file, inside := l.file, l.inside
		l.file, l.inside = d.file, false
		for w in d.when_ do inspect(l, w)
		// `size_of(T)` asks for what T has
		if (d.kind == .Constant || d.kind == .Type) && d.value != nil do inspect(l, d.value)
		if d.node != nil && d.kind != .Type do inspect(l, d.node.type) // ...and `len(v)` for the type of v
		if d.kind == .Variable && d.node != nil && d.node.type == nil do inspect(l, d.value)
		if lit := proc_lit_of(d); d.kind == .Procedure && lit != nil do inspect(l, lit)
		l.file, l.inside = file, inside
	}
	inspect(&look, e)
	return look.what
}

// A name of the simulation that's there only in some builds
same_in_all :: proc(c: ^Compiler, d: ^Decl) {
	if d == nil || d.pkg.api || len(d.when_) == 0 do return
	if !d.asked {
		d.asked = true
		for w in d.when_ {
			if d.differs = by_the_build(c, d.file, w, false); d.differs != "" {
				d.differs_at = w.pos
				break
			}
		}
	}
	if d.differs != "" {
		error_at(
			c,
			d.differs_at,
			fmt.aprintf("%s is by %s here, which isn't the same in every build", d.name, d.differs),
			BY_THE_BUILD,
		)
	}
}

// `#+private file` before the package's name
@(private = "file")
tagged :: proc(file: ^Source_File, what: string) -> bool {
	for t in file.tree.tags {
		words := strings.fields(strings.trim_prefix(t.text, "#"))
		if strings.has_prefix(strings.join(words, " "), what) do return true
	}
	return false
}

string_literal :: proc(e: ^ast.Expr) -> string {
	if e == nil do return ""
	lit, ok := e.derived_expr.(^ast.Basic_Lit)
	if !ok || lit.tok.kind != .String do return ""
	text, _, _ := unquote(lit.tok.text)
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
unquote :: proc(token: string) -> (text: string, allocated, ok: bool) {
	if len(token) >= 2 && token[0] == '`' do return token[1:len(token) - 1], false, true
	s := token[1:len(token) - 1]
	if strings.index_byte(s, '\\') < 0 do return s, false, true
	b: strings.Builder
	for i := 0; i < len(s); {
		if s[i] != '\\' {
			strings.write_byte(&b, s[i])
			i += 1
			continue
		}
		i += 1
		if i >= len(s) do return "", true, false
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
			return "", true, false
		}
		i += 1
		if digits == 0 do continue
		n := 0
		for _ in 0 ..< digits {
			if i >= len(s) do return "", true, false
			d: int
			switch s[i] {
			case '0' ..= '9':
				d = int(s[i] - '0')
			case 'a' ..= 'f':
				d = int(s[i] - 'a') + 10
			case 'A' ..= 'F':
				d = int(s[i] - 'A') + 10
			case:
				return "", true, false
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
	return strings.to_string(b), true, true
}
