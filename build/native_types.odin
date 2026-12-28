// What the names and values in native files are, as far as Odin's export of its check and the source say it: for
// `check_native`.
package build

import "../compiler"
import "core:fmt"
import "core:odin/ast"
import "core:odin/parser"
import "core:odin/tokenizer"
import "core:os"
import "core:strings"

// A file, and what Odin says its names stand for
@(private)
Source :: struct {
	api:      bool, // Of a package of Cheetah's
	path:     string,
	tree:     ast.File,
	uses:     map[int]int, // Where a name stands -> the entity it is
	inactive: []int, // From and to, of each `when` branch that isn't taken
}

@(private)
Looked :: struct {
	at:      ^Source,
	sources: map[int]^Source,
	export:  compiler.Export,
	result:  compiler.Result,
	wrong:   int,
	needs:   map[[2]int]Need,
	rules:   ^Rules,
	looked:  map[string]bool, // The folders whose files are looked at
}

// What a procedure calls that only a match can run, and where, when it's by way of others. No `api`: nothing
@(private)
Need :: struct {
	api, by: string,
}

@(private)
parse :: proc(f: ^Source) -> bool {
	text, err := os.read_entire_file(f.path, context.allocator)
	if err != nil do return false
	f.tree = ast.File {
		src      = string(text),
		fullpath = f.path,
	}
	quiet := parser.Parser {
		flags = {.Optional_Semicolons},
		err = proc(pos: tokenizer.Pos, format: string, args: ..any) {},
		warn = proc(pos: tokenizer.Pos, format: string, args: ..any) {},
	}
	return parser.parse_file(&quiet, &f.tree)
}

// What a name stands for: Board, game.Board
@(private)
entity_of :: proc(l: ^Looked, file: ^Source, x: ^ast.Expr) -> (e: compiler.Export_Entity, ok: bool) {
	at := -1
	#partial switch n in ast.unparen_expr(x).derived_expr {
	case ^ast.Ident:
		at = n.pos.offset
	case ^ast.Selector_Expr:
		at = n.field.pos.offset
	case:
		return
	}
	i := file.uses[at] or_return
	if i < 0 || i >= len(l.export.entities) do return
	return l.export.entities[i], true
}

// In the branch of a `when` that isn't taken
@(private)
left_out :: proc(f: ^Source, node: ^ast.Node) -> bool {
	for i := 0; i + 1 < len(f.inactive); i += 2 {
		if node.pos.offset >= f.inactive[i] && node.end.offset <= f.inactive[i + 1] do return true
	}
	return false
}

@(private)
folder_of :: proc(l: ^Looked, e: compiler.Export_Entity) -> string {
	if e.file < 0 || e.file >= len(l.export.files) do return ""
	path := slashes(l.export.files[e.file])
	return path[:max(strings.last_index_byte(path, '/'), 0)]
}

@(private)
role_in :: proc(l: ^Looked, e: compiler.Export_Entity) -> (role: string, known: bool) {
	return l.result.roles[fmt.tprintf("%s|%s", folder_of(l, e), e.name)]
}

// Where a name is declared: its type, and its value
@(private)
declared :: proc(l: ^Looked, e: compiler.Export_Entity) -> (type, value: ^ast.Expr, file: ^Source) {
	file = l.sources[e.file] or_else nil
	// Only the game's own are there
	if file == nil &&
	   e.file >= 0 &&
	   e.file < len(l.export.files) &&
	   strings.has_prefix(slashes(l.export.files[e.file]), fmt.tprintf("%s/packages/", l.rules.home)) {
		file = new(Source)
		file.api, file.path = true, l.export.files[e.file]
		parse(file)
		l.sources[e.file] = file
	}
	if file == nil do return
	Search :: struct {
		offset:      int,
		type, value: ^ast.Expr,
	}
	search := Search {
		offset = e.offset,
	}
	context.user_ptr = &search
	for d in file.tree.decls {
		if e.offset >= d.pos.offset && e.offset <= d.end.offset {
			ast.inspect(d, proc(node: ^ast.Node) -> bool {
				if node == nil do return false
				s := (^Search)(context.user_ptr)
				#partial switch n in node.derived {
				case ^ast.Value_Decl:
					for name, i in n.names {
						if name.pos.offset == s.offset {
							s.type = n.type
							if len(n.values) == len(n.names) do s.value = n.values[i]
						}
					}
				case ^ast.Field:
					for name in n.names {
						if name.pos.offset == s.offset do s.type = n.type
					}
				}
				return true
			})
		}
	}
	return search.type, search.value, file
}

// The type of a value, as it's written somewhere, and the file it's written in. nil when that isn't clear here
@(private)
type_of_value :: proc(l: ^Looked, file: ^Source, given: ^ast.Expr, depth := 0) -> (type: ^ast.Expr, at: ^Source) {
	if given == nil || depth > 20 do return
	x := ast.unparen_expr(given)
	#partial switch n in x.derived_expr {
	case ^ast.Comp_Lit:
		return n.type, file
	case ^ast.Type_Cast:
		return n.type, file
	case ^ast.Ternary_If_Expr:
		return type_of_value(l, file, n.x, depth + 1)
	case ^ast.Deref_Expr:
		if e, known := entity_of(l, file, n.expr); known {
			if written, value, theirs := declared(l, e); written == nil && value != nil {
				if u, is := ast.unparen_expr(value).derived_expr.(^ast.Unary_Expr); is && u.op.kind == .And {
					return type_of_value(l, theirs, u.expr, depth + 1)
				}
			}
		}
		type, at = built_as(l, type_of_value(l, file, n.expr, depth + 1))
		if type != nil {
			if p, is := type.derived_expr.(^ast.Pointer_Type); is do return p.elem, at
		}
		return nil, nil
	case ^ast.Index_Expr:
		type, at = built_as(l, type_of_value(l, file, n.expr, depth + 1))
		if type != nil {
			#partial switch t in type.derived_expr {
			case ^ast.Array_Type:
				return t.elem, at
			case ^ast.Dynamic_Array_Type:
				return t.elem, at
			case ^ast.Map_Type:
				return t.value, at
			}
		}
		return nil, nil
	case ^ast.Call_Expr:
		e := entity_of(l, file, n.expr) or_else {}
		switch e.kind {
		case "Type":
			return n.expr, file // A conversion
		case "Procedure":
			_, value, theirs := declared(l, e)
			if value == nil do return
			lit, is := ast.unparen_expr(value).derived_expr.(^ast.Proc_Lit)
			if !is || lit.type.results == nil do return
			if one := len(lit.type.results.list) == 1 && len(lit.type.results.list[0].names) <= 1;
			   !one && .Optional_Ok not_in lit.tags {
				return
			}
			return lit.type.results.list[0].type, theirs
		}
		return
	case ^ast.Ident, ^ast.Selector_Expr:
		e := entity_of(l, file, x) or_else {}
		if e.kind != "Variable" && e.kind != "Constant" && e.kind != "Field" do return
		written, value, theirs := declared(l, e)
		if written != nil do return written, theirs
		return type_of_value(l, theirs, value, depth + 1)
	}
	return
}

// A type's own form, whatever names it has
@(private)
built_as :: proc(l: ^Looked, type: ^ast.Expr, at: ^Source) -> (^ast.Expr, ^Source) {
	type, at := type, at
	for _ in 0 ..< 20 {
		if type == nil do break
		type = ast.unparen_expr(type)
		#partial switch _ in type.derived_expr {
		case ^ast.Ident, ^ast.Selector_Expr:
			e, known := entity_of(l, at, type)
			if !known || e.kind != "Type" do return nil, nil
			_, type, at = declared(l, e)
		case:
			return type, at
		}
	}
	return nil, nil
}

// The struct of a type or a value that's given, and what it is in the match. Not ok when that isn't clear here: then
// the program says so as it runs
@(private)
type_given :: proc(l: ^Looked, file: ^Source, given: ^ast.Expr, depth := 0) -> (name, role: string, ok: bool) {
	if given == nil || depth > 20 do return
	x := ast.unparen_expr(given)
	#partial switch n in x.derived_expr {
	case ^ast.Field_Value:
		return type_given(l, file, n.value, depth + 1)
	case ^ast.Basic_Lit, ^ast.Binary_Expr:
		return source_text(file, x), "", true // A number, a text or a bool
	case ^ast.Unary_Expr:
		if n.op.kind == .And do return source_text(file, x), "", true
	case ^ast.Array_Type,
	     ^ast.Dynamic_Array_Type,
	     ^ast.Map_Type,
	     ^ast.Struct_Type,
	     ^ast.Union_Type,
	     ^ast.Enum_Type,
	     ^ast.Bit_Set_Type,
	     ^ast.Matrix_Type,
	     ^ast.Proc_Type,
	     ^ast.Pointer_Type,
	     ^ast.Multi_Pointer_Type:
		return source_text(file, x), "", true
	case ^ast.Call_Expr:
		if id, is := n.expr.derived_expr.(^ast.Ident); is && id.name == "type_of" && len(n.args) == 1 {
			return type_given(l, file, n.args[0], depth + 1)
		}
	}
	e, known := entity_of(l, file, x)
	if id, is := x.derived_expr.(^ast.Ident); is && (!known || e.file < 0) {
		if id.name == "true" || id.name == "false" do return id.name, "", true
		for basic in compiler.BASIC_NAMES {
			if basic == id.name do return id.name, "", true
		}
	}
	if known && e.kind == "Type" {
		if role, ok = role_in(l, e); ok do return e.name, role, true
		_, value, at := declared(l, e)
		if value == nil do return // Of a generic procedure, or from elsewhere
		#partial switch _ in ast.unparen_expr(value).derived_expr {
		case ^ast.Ident, ^ast.Selector_Expr:
			// Another name
			_, role, ok = type_given(l, at, value, depth + 1)
			return e.name, role, ok
		case ^ast.Call_Expr, ^ast.Helper_Type:
			return // A generic one's
		}
		return e.name, "", true // The view's own
	}
	if type, at := type_of_value(l, file, x); type != nil do return type_given(l, at, type, depth + 1)
	// `p := &x`
	if known && (e.kind == "Variable" || e.kind == "Constant") {
		if written, value, theirs := declared(l, e); written == nil && value != nil {
			#partial switch v in ast.unparen_expr(value).derived_expr {
			case ^ast.Unary_Expr, ^ast.Basic_Lit, ^ast.Binary_Expr, ^ast.Ident:
				if name, role, ok = type_given(l, theirs, value, depth + 1); ok do return
			}
		}
	}
	if !known || e.type < 0 || e.type >= len(l.export.types) || e.kind == "Procedure" do return
	called := l.export.types[e.type] // Its type is said by its name alone
	found := false
	for other in l.export.entities {
		if other.kind == "Type" && other.name == called {
			theirs, there := role_in(l, other)
			if !there || found && theirs != role do return called, "", false
			found, role = true, theirs
		}
	}
	return called, role, found
}

@(private)
source_text :: proc(file: ^Source, x: ^ast.Expr) -> string {
	return strings.trim_space(file.tree.src[x.pos.offset:x.end.offset])
}
