// `cheetah check` of native packages, of what Odin's own check can't see: a type of the match that's read as something it
// isn't there, and a procedure of the simulation's called outside of it.
package build

import "../compiler"
import "core:fmt"
import "core:odin/ast"
import "core:os"
import "core:strings"

// What each procedure of cheetah:match reads, whose type Odin can't tell apart: any struct is a `$T: typeid` to it.
// `at` is which argument has it, and `called` its name
@(private = "file")
READS :: []struct {
	name, role: string,
	at:         int,
	called:     string,
} {
	{"rows", "component", 1, "T"},
	{"values", "component", 1, "T"},
	{"get", "component", 2, "T"},
	{"singleton", "singleton", 1, "T"},
	{"events", "event", 1, "T"},
	{"set_input", "input", 1, "input"},
}

// Checks a package of native code that uses a match, such as a view, a tool or a test: Odin's own check, and whether it
// reads each type of the match as what it is there and calls nothing that only a match can run. A program would say so
// only when it comes there. The files that are looked at are those of `package_folder` and of the folders `with` it,
// with all that's in them. It goes after `translate`.
check_native :: proc(r: ^Rules, package_folder: string, with: []string = nil, flags: []string = nil) -> bool {
	line := make([dynamic]string)
	append(&line, r.odin, "check", absolute(package_folder), "-no-entry-point", "-max-error-count:200")
	append(&line, ..odin_flags(r^))
	append(&line, ..flags)
	rules := make(map[string]bool) // The folders of the simulation's packages
	for folder in r.packages do rules[strings.to_lower(slashes(folder))] = true
	files := make([dynamic]string) // Those that are looked at, and then those of the rules, where a name can be from
	find_native(absolute(package_folder), rules, &files)
	for folder in with do find_native(absolute(folder), rules, &files)
	for folder in r.packages {
		entries, _ := os.read_all_directory_by_path(folder, context.allocator)
		for e in entries {
			if strings.has_suffix(e.name, ".odin") do append(&files, join(slashes(folder), e.name))
		}
	}
	l := Looked {
		result = r.translated,
		rules  = r,
	}
	l.export = semantics(r, line[:], files[:]) or_return
	// Those that aren't in it are of no program
	for x in l.export.exported {
		f := new(Source)
		f.path, f.inactive = l.export.files[x.file], x.inactive
		for i := 0; i + 1 < len(x.uses); i += 2 {
			if x.uses[i] not_in f.uses do f.uses[x.uses[i]] = x.uses[i + 1]
		}
		if !parse(f) {
			complain(r, "%s can't be read any more", f.path) // Odin has just read it
			return false
		}
		l.sources[x.file] = f
	}
	ours := make([dynamic]^Source)
	for x in l.export.exported {
		f := l.sources[x.file] or_else nil
		if f == nil do continue
		path := slashes(f.path)
		folder := path[:max(strings.last_index_byte(path, '/'), 0)]
		if strings.to_lower(folder) in rules do continue
		append(&ours, f)
		l.looked[folder] = true
	}
	for f in ours {
		l.at = f
		check_source(&l)
	}
	return l.wrong == 0
}

// The files of a folder and of those in it, but for the simulation's
@(private = "file")
find_native :: proc(folder: string, rules: map[string]bool, files: ^[dynamic]string) {
	if strings.to_lower(folder) in rules do return
	entries, _ := os.read_all_directory_by_path(folder, context.allocator)
	for e in entries {
		if strings.has_prefix(e.name, ".") do continue
		if e.type == .Directory {
			find_native(join(folder, e.name), rules, files)
		} else if strings.has_suffix(e.name, ".odin") {
			append(files, join(folder, e.name))
		}
	}
}

@(private = "file")
check_source :: proc(l: ^Looked) {
	context.user_ptr = l
	for d in l.at.tree.decls {
		ast.inspect(d, proc(node: ^ast.Node) -> bool {
			if node == nil do return false
			l := (^Looked)(context.user_ptr)
			if left_out(l.at, node) do return false
			named, further := names_procedure(l, l.at, node)
			if named != nil do check_outside(l, named)
			if named != nil || !further do return further
			if call, is := node.derived.(^ast.Call_Expr); is do check_reads(l, call)
			return true
		})
	}
}

// Whether a procedure that's used here runs outside of a match
@(private = "file")
check_outside :: proc(l: ^Looked, named: ^ast.Expr) {
	e, _ := entity_of(l, l.at, named)
	need := needs_match(l, e)
	// One of those that are looked at has it said where it does that
	if need.api == "" || folder_of(l, e) in l.looked do return
	l.wrong += 1
	error_in(
		l.rules,
		l.at.path,
		named.pos.line,
		named.pos.column,
		"%s runs only in a match%s",
		l.at.tree.src[named.pos.offset:named.end.offset],
		"" if need.by == "" else fmt.tprintf(": it calls %s", need.api),
	)
	if need.by != "" do note(l.rules, "at %s", need.by)
	note(
		l.rules,
		"Out here nothing can change a match but what it takes: a command (`commands.<name>(&m, …)`) or the input",
	)
}

// Whether a call of cheetah:match reads a type as what it is in the match
@(private = "file")
check_reads :: proc(l: ^Looked, call: ^ast.Call_Expr) {
	called, known := entity_of(l, l.at, call.expr)
	if !known || called.kind != "Procedure" || called.pkg != "match" do return
	if !strings.has_suffix(folder_of(l, called), "/packages/match") do return
	for r in READS {
		if r.name != called.name do continue
		for a, i in call.args {
			if fv, named := a.derived_expr.(^ast.Field_Value); named {
				if id, is := fv.field.derived_expr.(^ast.Ident); !is || id.name != r.called do continue
			} else if i != r.at {
				continue
			}
			what, role, ok := type_given(l, l.at, a)
			if !ok || role == r.role do continue
			l.wrong += 1
			error_in(
				l.rules,
				l.at.path,
				a.pos.line,
				a.pos.column,
				"match.%s reads %s, and %s is %s",
				r.name,
				a_or_an(r.role),
				what,
				a_or_an(role) if role != "" else "nothing that a match has by itself",
			)
			for other in READS {
				if other.role != role do continue
				note(l.rules, "match.%s(…, %s) reads it", other.name, what)
				break
			}
		}
	}
}

@(private = "file")
a_or_an :: proc(role: string) -> string {
	return "the input" if role == "input" else fmt.tprintf("%s %s", "an" if role == "event" else "a", role)
}

// A procedure's name that this node uses: to call it, or to keep it or pass it on, as for a call later. `further`:
// what's in the node is looked at too. Another name for a procedure (`kill :: sim.destroy`) uses it where that is
// called, and one that's declared inside another runs when it's called
@(private = "file")
names_procedure :: proc(l: ^Looked, file: ^Source, node: ^ast.Node) -> (named: ^ast.Expr, further: bool) {
	#partial switch n in node.derived {
	case ^ast.Assign_Stmt:
		// `_ = helper` only says that it's not used
		if id, is := n.lhs[0].derived_expr.(^ast.Ident); is && id.name == "_" && len(n.rhs) == 1 {
			if e, known := entity_of(l, file, n.rhs[0]); known && e.kind == "Procedure" do return nil, false
		}
	case ^ast.Value_Decl:
		if !n.is_mutable {
			for v in n.values {
				if _, group := ast.unparen_expr(v).derived_expr.(^ast.Proc_Group); group do return nil, false
				if e, known := entity_of(l, file, v); known && e.kind == "Procedure" do return nil, false
			}
		}
	case ^ast.Selector_Expr:
		if e, known := entity_of(l, file, n); known && e.kind == "Procedure" do return n, false
	case ^ast.Ident:
		if e, known := entity_of(l, file, n); known && e.kind == "Procedure" do return n, false
	}
	return nil, true
}

// What a procedure calls that only a match can run, itself or by way of others
@(private = "file")
needs_match :: proc(l: ^Looked, e: compiler.Export_Entity) -> (need: Need) {
	if e.kind != "Procedure" && e.kind != "Procedure Group" do return
	name := fmt.aprintf("%s.%s", e.pkg, e.name)
	if l.result.simulation_only[fmt.tprintf("%s|%s", folder_of(l, e), e.name)] do return {api = name}
	key := [2]int{e.file, e.offset}
	if known, seen := l.needs[key]; seen do return known
	l.needs[key] = {} // One that calls itself is being looked at
	defer l.needs[key] = need
	_, value, file := declared(l, e)
	if file == nil || value == nil do return
	lit, is := ast.unparen_expr(value).derived_expr.(^ast.Proc_Lit)
	if !is do return
	// One of a package of Cheetah's that the rules don't use
	if file.api {
		if lit.body != nil &&
		   strings.contains(file.tree.src[lit.body.pos.offset:lit.body.end.offset], "only_in_a_match()") {
			return {api = name}
		}
		return
	}
	Walk :: struct {
		l:    ^Looked,
		file: ^Source,
		need: Need,
	}
	w := Walk {
		l    = l,
		file = file,
	}
	was := context.user_ptr
	context.user_ptr = &w
	ast.inspect(
		lit.body,
		proc(node: ^ast.Node) -> bool {
			w := (^Walk)(context.user_ptr)
			if node == nil || w.need.api != "" || left_out(w.file, node) do return false
			// It runs when it's called
			if d, declares := node.derived.(^ast.Value_Decl); declares && !d.is_mutable {
				for v in d.values {
					if _, inner := ast.unparen_expr(v).derived_expr.(^ast.Proc_Lit); inner do return false
				}
			}
			named, further := names_procedure(w.l, w.file, node)
			if named == nil do return further
			called, _ := entity_of(w.l, w.file, named)
			if w.need = needs_match(w.l, called); w.need.api != "" && w.need.by == "" {
				w.need.by = fmt.aprintf("%s(%d:%d)", w.file.path, named.pos.line, named.pos.column)
			}
			return further
		},
	)
	context.user_ptr = was
	return w.need
}
