package cli

import "core:fmt"
import "core:odin/ast"
import "core:odin/parser"
import "core:odin/tokenizer"
import "core:os"
import "core:strings"
import compiler "../compiler"

// What each procedure of cheetah:match reads, whose type Odin can't tell apart: any struct is a `$T: typeid` to it. `at` is
// which argument has it, and `called` its name
READS :: []struct { name, role: string, at: int, called: string }{
	{"rows", "component", 1, "T"}, {"values", "component", 1, "T"}, {"get", "component", 2, "T"},
	{"singleton", "singleton", 1, "T"}, {"events", "event", 1, "T"}, {"set_input", "input", 1, "input"},
}

// Runs Odin's check of a native package, and looks at whether it and those it imports read each type of the match as what it
// is, and whether they call what only a match can run. A program would say so only when it comes there. Odin tells which
// procedure and which type a name stands for.
check_native :: proc(p: Project, line: []string, result: compiler.Result) -> bool {
	files := make([dynamic]string) // Those that are looked at, and then those of the rules, where a name can be from
	reads := false
	find :: proc(p: Project, folder: string, files: ^[dynamic]string, reads: ^bool) {
		entries, err := os.read_all_directory_by_path(folder, context.allocator)
		if err != nil do return
		for e in entries {
			path := join(folder, e.name)
			if strings.has_prefix(e.name, ".") || folder != join(p.dir, p.simulation) && path == join(p.dir, p.simulation) || path == join(p.dir, p.assets) do continue
			if e.type == .Directory { find(p, path, files, reads); continue }
			if !strings.has_suffix(e.name, ".odin") do continue
			append(files, path)
			if text, e2 := os.read_entire_file(path, context.allocator); e2 == nil do reads^ |= strings.contains(string(text), "\"cheetah:") || strings.contains(string(text), "\"game:")
		}
	}
	find(p, p.dir, &files, &reads)
	if !reads do return odin(line)
	find(p, join(p.dir, p.simulation), &files, &reads)
	l := Looked{result = result, cheetah = slashes(join(p.frontend, "cheetah"))}
	l.export = semantics(line, files[:], join(p.build, "native-semantics.json")) or_return
	for x in l.export.exported { // Those that aren't in it are of no program
		f := new(Source)
		f.path, f.inactive = l.export.files[x.file], x.inactive
		for i := 0; i + 1 < len(x.uses); i += 2 do if x.uses[i] not_in f.uses do f.uses[x.uses[i]] = x.uses[i + 1]
		if parse(f) do l.sources[x.file] = f
	}
	rules := make(map[string]bool) // The folders of the simulation's packages
	for folder in result.packages do rules[strings.to_lower(slashes(folder))] = true
	rules[strings.to_lower(slashes(join(p.dir, p.simulation)))] = true
	ours := make([dynamic]^Source)
	for x in l.export.exported do if f, there := l.sources[x.file]; there {
		folder := slashes(f.path)[:max(strings.last_index_byte(slashes(f.path), '/'), 0)]
		if strings.to_lower(folder) not_in rules { append(&ours, f); l.looked[folder] = true }
	}
	for f in ours { l.at = f; check_source(&l) }
	return l.wrong == 0
}

// A file, and what Odin says its names stand for
@(private="file")
Source :: struct { api: bool, path: string, tree: ast.File, uses: map[int]int, inactive: []int }

@(private="file")
Looked :: struct { at: ^Source, sources: map[int]^Source, export: compiler.Export, result: compiler.Result, wrong: int, needs: map[[2]int]string, cheetah: string, looked: map[string]bool }

@(private="file")
parse :: proc(f: ^Source) -> bool {
	text, err := os.read_entire_file(f.path, context.allocator)
	if err != nil do return false
	f.tree = ast.File{src = string(text), fullpath = f.path}
	quiet := parser.Parser{flags = {.Optional_Semicolons}, err = proc(pos: tokenizer.Pos, format: string, args: ..any) {}, warn = proc(pos: tokenizer.Pos, format: string, args: ..any) {}}
	return parser.parse_file(&quiet, &f.tree)
}

@(private="file")
check_source :: proc(l: ^Looked) {
	context.user_ptr = l
	for d in l.at.tree.decls do ast.inspect(d, proc(node: ^ast.Node) -> bool {
		if node == nil do return false
		l := (^Looked)(context.user_ptr)
		if left_out(l.at, node) do return false
		if named, further := names_procedure(l, l.at, node); named != nil {
			e, _ := entity_of(l, l.at, named)
			// One of those that are looked at has it said where it does that
			if api, by := needs_match(l, e); api != "" && folder_of(l, e) not_in l.looked {
				l.wrong += 1
				what := l.at.tree.src[named.pos.offset:named.end.offset]
				tell("%s(%d:%d) Error: %s runs only in a match%s", l.at.path, named.pos.line, named.pos.column, what, "" if by == "" else fmt.tprintf(": it calls %s", api))
				if by != "" do tell("\tat %s", by)
				tell("\tOut here nothing can change a match but what it takes: a command (`commands.<name>(a.m, …)`) or the input")
			}
			return further
		} else if !further do return false
		call, is_call := node.derived.(^ast.Call_Expr)
		if !is_call do return true
		called, known := entity_of(l, l.at, call.expr)
		if !known || called.kind != "Procedure" || called.pkg != "match" || !strings.has_suffix(folder_of(l, called), "/cheetah/match") do return true
		for r in READS do if r.name == called.name do for a, i in call.args {
			if fv, named := a.derived_expr.(^ast.Field_Value); named {
				if id, is := fv.field.derived_expr.(^ast.Ident); !is || id.name != r.called do continue
			} else if i != r.at do continue
			what, role, ok := type_given(l, l.at, a)
			if !ok || role == r.role do continue
			l.wrong += 1
			tell("%s(%d:%d) Error: match.%s reads %s, and %s is %s", l.at.path, a.pos.line, a.pos.column, r.name, a_or_an(r.role), what, a_or_an(role) if role != "" else "nothing that a match has by itself")
			for other in READS do if other.role == role { tell("\tmatch.%s(…, %s) reads it", other.name, what); break }
		}
		return true
	})
}

@(private="file")
a_or_an :: proc(role: string) -> string { return "the input" if role == "input" else fmt.tprintf("%s %s", "an" if role == "event" else "a", role) }

// What a name stands for: Board, game.Board
@(private="file")
entity_of :: proc(l: ^Looked, file: ^Source, x: ^ast.Expr) -> (e: compiler.Export_Entity, ok: bool) {
	at := -1
	#partial switch n in ast.unparen_expr(x).derived_expr {
	case ^ast.Ident: at = n.pos.offset
	case ^ast.Selector_Expr: at = n.field.pos.offset
	case: return
	}
	i := file.uses[at] or_return
	if i < 0 || i >= len(l.export.entities) do return
	return l.export.entities[i], true
}

// A procedure's name that this node uses: to call it, or to keep it or pass it on, as for a call later. `further`: what's in
// the node is looked at too. Another name for a procedure (`kill :: sim.destroy`) uses it where that is called, and one that's
// declared inside another runs when it's called
@(private="file")
names_procedure :: proc(l: ^Looked, file: ^Source, node: ^ast.Node) -> (named: ^ast.Expr, further: bool) {
	#partial switch n in node.derived {
	case ^ast.Assign_Stmt: // `_ = helper` only says that it's not used
		if id, is := n.lhs[0].derived_expr.(^ast.Ident); is && id.name == "_" && len(n.rhs) == 1 do if e, known := entity_of(l, file, n.rhs[0]); known && e.kind == "Procedure" do return nil, false
	case ^ast.Value_Decl:
		if !n.is_mutable do for v in n.values {
			if _, group := ast.unparen_expr(v).derived_expr.(^ast.Proc_Group); group do return nil, false
			if e, known := entity_of(l, file, v); known && e.kind == "Procedure" do return nil, false
		}
	case ^ast.Selector_Expr:
		if e, known := entity_of(l, file, n); known && e.kind == "Procedure" do return n, false
	case ^ast.Ident:
		if e, known := entity_of(l, file, n); known && e.kind == "Procedure" do return n, false
	}
	return nil, true
}

// What a procedure calls that only a match can run, itself or by way of others, and where. "" for nothing
@(private="file")
needs_match :: proc(l: ^Looked, e: compiler.Export_Entity) -> (api, by: string) {
	if e.kind != "Procedure" && e.kind != "Procedure Group" do return
	if l.result.only_there[fmt.tprintf("%s|%s", folder_of(l, e), e.name)] do return fmt.aprintf("%s.%s", e.pkg, e.name), ""
	key := [2]int{e.file, e.offset}
	if known, seen := l.needs[key]; seen {
		cut := strings.index_byte(known, '|')
		return known[:max(cut, 0)], known[cut + 1:]
	}
	l.needs[key] = "" // One that calls itself is being looked at
	_, value, file := declared(l, e)
	if file == nil || value == nil do return
	lit, is := ast.unparen_expr(value).derived_expr.(^ast.Proc_Lit)
	if !is do return
	if file.api { // One of a package of Cheetah's that the rules don't use
		if lit.body != nil && strings.contains(file.tree.src[lit.body.pos.offset:lit.body.end.offset], "only_in_a_match()") { l.needs[key] = fmt.aprintf("%s.%s|", e.pkg, e.name); return fmt.aprintf("%s.%s", e.pkg, e.name), "" }
		return
	}
	Walk :: struct { l: ^Looked, file: ^Source, api, by: string }
	w := Walk{l = l, file = file}
	was := context.user_ptr
	context.user_ptr = &w
	ast.inspect(lit.body, proc(node: ^ast.Node) -> bool {
		w := (^Walk)(context.user_ptr)
		if node == nil || w.api != "" || left_out(w.file, node) do return false
		if d, declares := node.derived.(^ast.Value_Decl); declares && !d.is_mutable do for v in d.values do if _, inner := ast.unparen_expr(v).derived_expr.(^ast.Proc_Lit); inner do return false // It runs when it's called
		named, further := names_procedure(w.l, w.file, node)
		if named == nil do return further
		called, _ := entity_of(w.l, w.file, named)
		if api, by := needs_match(w.l, called); api != "" do w.api, w.by = api, by if by != "" else fmt.aprintf("%s(%d:%d)", w.file.path, named.pos.line, named.pos.column)
		return further
	})
	context.user_ptr = was
	if w.api != "" do l.needs[key] = fmt.aprintf("%s|%s", w.api, w.by)
	return w.api, w.by
}

// In the branch of a `when` that isn't taken
@(private="file")
left_out :: proc(f: ^Source, node: ^ast.Node) -> bool {
	for i := 0; i + 1 < len(f.inactive); i += 2 do if node.pos.offset >= f.inactive[i] && node.end.offset <= f.inactive[i + 1] do return true
	return false
}

@(private="file")
folder_of :: proc(l: ^Looked, e: compiler.Export_Entity) -> string {
	if e.file < 0 || e.file >= len(l.export.files) do return ""
	path := slashes(l.export.files[e.file])
	return path[:max(strings.last_index_byte(path, '/'), 0)]
}

@(private="file")
role_in :: proc(l: ^Looked, e: compiler.Export_Entity) -> (role: string, known: bool) { return l.result.roles[fmt.tprintf("%s|%s", folder_of(l, e), e.name)] }

// Where a name is declared: its type, and its value
@(private="file")
declared :: proc(l: ^Looked, e: compiler.Export_Entity) -> (type, value: ^ast.Expr, file: ^Source) {
	file = l.sources[e.file] or_else nil
	if file == nil && e.file >= 0 && e.file < len(l.export.files) && strings.has_prefix(slashes(l.export.files[e.file]), fmt.tprintf("%s/", l.cheetah)) { // Only the game's own are there
		file = new(Source)
		file.api, file.path = true, l.export.files[e.file]
		parse(file)
		l.sources[e.file] = file
	}
	if file == nil do return
	Search :: struct { offset: int, type, value: ^ast.Expr }
	search := Search{offset = e.offset}
	context.user_ptr = &search
	for d in file.tree.decls do if e.offset >= d.pos.offset && e.offset <= d.end.offset do ast.inspect(d, proc(node: ^ast.Node) -> bool {
		if node == nil do return false
		s := (^Search)(context.user_ptr)
		#partial switch n in node.derived {
		case ^ast.Value_Decl: for name, i in n.names do if name.pos.offset == s.offset { s.type = n.type; if len(n.values) == len(n.names) do s.value = n.values[i] }
		case ^ast.Field: for name in n.names do if name.pos.offset == s.offset do s.type = n.type
		}
		return true
	})
	return search.type, search.value, file
}

// The type of a value, as it's written somewhere, and the file it's written in. nil when that isn't clear here
@(private="file")
type_of_value :: proc(l: ^Looked, file: ^Source, given: ^ast.Expr, depth := 0) -> (type: ^ast.Expr, at: ^Source) {
	if given == nil || depth > 20 do return
	x := ast.unparen_expr(given)
	#partial switch n in x.derived_expr {
	case ^ast.Comp_Lit: return n.type, file
	case ^ast.Type_Cast: return n.type, file
	case ^ast.Ternary_If_Expr: return type_of_value(l, file, n.x, depth + 1)
	case ^ast.Deref_Expr:
		if e, known := entity_of(l, file, n.expr); known {
			if written, value, theirs := declared(l, e); written == nil && value != nil do if u, is := ast.unparen_expr(value).derived_expr.(^ast.Unary_Expr); is && u.op.kind == .And do return type_of_value(l, theirs, u.expr, depth + 1)
		}
		type, at = built_as(l, type_of_value(l, file, n.expr, depth + 1))
		if type != nil do if p, is := type.derived_expr.(^ast.Pointer_Type); is do return p.elem, at
		return nil, nil
	case ^ast.Index_Expr:
		type, at = built_as(l, type_of_value(l, file, n.expr, depth + 1))
		if type != nil do #partial switch t in type.derived_expr {
		case ^ast.Array_Type: return t.elem, at
		case ^ast.Dynamic_Array_Type: return t.elem, at
		case ^ast.Map_Type: return t.value, at
		}
		return nil, nil
	case ^ast.Call_Expr:
		e := entity_of(l, file, n.expr) or_else {}
		switch e.kind {
		case "Type": return n.expr, file // A conversion
		case "Procedure":
			_, value, theirs := declared(l, e)
			if value == nil do return
			lit, is := ast.unparen_expr(value).derived_expr.(^ast.Proc_Lit)
			if !is || lit.type.results == nil do return
			if one := len(lit.type.results.list) == 1 && len(lit.type.results.list[0].names) <= 1; !one && .Optional_Ok not_in lit.tags do return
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
@(private="file")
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
		case: return type, at
		}
	}
	return nil, nil
}

// The struct of a type or a value that's given, and what it is in the match. Not ok when that isn't clear here: then the
// program says so as it runs
@(private="file")
type_given :: proc(l: ^Looked, file: ^Source, given: ^ast.Expr, depth := 0) -> (name, role: string, ok: bool) {
	if given == nil || depth > 20 do return
	x := ast.unparen_expr(given)
	#partial switch n in x.derived_expr {
	case ^ast.Field_Value: return type_given(l, file, n.value, depth + 1)
	case ^ast.Basic_Lit, ^ast.Binary_Expr: return source_text(file, x), "", true // A number, a text or a bool
	case ^ast.Unary_Expr: if n.op.kind == .And do return source_text(file, x), "", true
	case ^ast.Array_Type, ^ast.Dynamic_Array_Type, ^ast.Map_Type, ^ast.Struct_Type, ^ast.Union_Type, ^ast.Enum_Type, ^ast.Bit_Set_Type, ^ast.Matrix_Type, ^ast.Proc_Type, ^ast.Pointer_Type, ^ast.Multi_Pointer_Type:
		return source_text(file, x), "", true
	case ^ast.Call_Expr:
		if id, is := n.expr.derived_expr.(^ast.Ident); is && id.name == "type_of" && len(n.args) == 1 do return type_given(l, file, n.args[0], depth + 1)
	}
	e, known := entity_of(l, file, x)
	if id, is := x.derived_expr.(^ast.Ident); is && (!known || e.file < 0) {
		if id.name == "true" || id.name == "false" do return id.name, "", true
		for basic in compiler.BASIC_NAMES do if basic == id.name do return id.name, "", true
	}
	if known && e.kind == "Type" {
		if role, ok = role_in(l, e); ok do return e.name, role, true
		_, value, at := declared(l, e)
		if value == nil do return // Of a generic procedure, or from elsewhere
		#partial switch _ in ast.unparen_expr(value).derived_expr {
		case ^ast.Ident, ^ast.Selector_Expr: // Another name
			_, role, ok = type_given(l, at, value, depth + 1)
			return e.name, role, ok
		case ^ast.Call_Expr, ^ast.Helper_Type: return // A generic one's
		}
		return e.name, "", true // The view's own
	}
	if type, at := type_of_value(l, file, x); type != nil do return type_given(l, at, type, depth + 1)
	if known && (e.kind == "Variable" || e.kind == "Constant") do if written, value, theirs := declared(l, e); written == nil && value != nil do #partial switch v in ast.unparen_expr(value).derived_expr { // `p := &x`
	case ^ast.Unary_Expr, ^ast.Basic_Lit, ^ast.Binary_Expr, ^ast.Ident: if name, role, ok = type_given(l, theirs, value, depth + 1); ok do return
	}
	if !known || e.type < 0 || e.type >= len(l.export.types) || e.kind == "Procedure" do return
	called := l.export.types[e.type] // Its type is said by its name alone
	found := false
	for other in l.export.entities do if other.kind == "Type" && other.name == called {
		theirs, there := role_in(l, other)
		if !there || found && theirs != role do return called, "", false
		found, role = true, theirs
	}
	return called, role, found
}

@(private="file")
source_text :: proc(file: ^Source, x: ^ast.Expr) -> string { return strings.trim_space(file.tree.src[x.pos.offset:x.end.offset]) }
