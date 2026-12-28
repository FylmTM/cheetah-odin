// What procedures and expressions do beside giving a value: whether they change something, and what. Order matters only
// where they do.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

// ------------------------------------------------------------------------------- whether a procedure changes the match

// Whether calling it changes something it isn't given: the match
calls_the_match :: proc(c: ^Compiler, d: ^Decl) -> bool {
	key := proc_key(d)
	if known, ok := c.procs_seen[key]; ok do return known
	visited: map[string]bool
	found := reaches_the_match(c, d, &visited)
	if found {
		c.procs_seen[key] = true
	} else {
		// Nothing that it calls does either
		for other in visited do c.procs_seen[other] = false
	}
	return found
}

@(private = "file")
proc_key :: proc(d: ^Decl) -> string {return fmt.aprintf("%s#%s:%d", d.file.path, d.name, d.ident.pos.offset)}

@(private = "file")
reaches_the_match :: proc(c: ^Compiler, d: ^Decl, visited: ^map[string]bool) -> bool {
	key := proc_key(d)
	if known, ok := c.procs_seen[key]; ok do return known
	if visited[key] do return false
	visited[key] = true
	lit := proc_lit_of(d)
	if lit == nil || lit.body == nil do return false
	// Every procedure that's named in it is taken for one that it calls
	Scan :: struct {
		c:              ^Compiler,
		file:           ^Source_File,
		visited:        ^map[string]bool,
		within:         ^ast.Node,
		generic, found: bool,
	}
	scan := Scan {
		c       = c,
		file    = d.file,
		visited = visited,
		within  = lit,
		generic = len(generic_names(params_of(c, d, nil))) > 0,
	}
	reach :: proc(s: ^Scan, d: ^Decl) {
		if d == nil || s.found do return
		if d.pkg.api {
			s.found = changes_something(d)
			return
		}
		#partial switch d.kind {
		case .Procedure:
			s.found = reaches_the_match(s.c, d, s.visited)
		case .Group:
			if g, is := ast.unparen_expr(d.value).derived_expr.(^ast.Proc_Group); is {
				for a in g.args do reach(s, decl_of(s.c, d.file, a))
			}
		case .Constant:
			reach(s, next_name(s.c, d))
		}
	}
	v := ast.Visitor {
		data = &scan,
		visit = proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
			if node == nil do return nil
			s := (^Scan)(v.data)
			if s.found || !s.generic && is_inactive(s.file, node.pos.offset) do return nil
			#partial switch x in node.derived {
			case ^ast.Selector_Expr:
				if d := decl_of(s.c, s.file, x); d != nil {
					reach(s, d)
				} else {
					ast.walk(v, x.expr)
				}
				return nil
			case ^ast.Ident:
				e, known := entity_at(s.c, s.file, x.pos.offset)
				if known && !strings.has_prefix(e.kind, "Proc") do return nil
				d := find_decl(s.c, s.file, x.name)
				for d != nil {
					if other := next_name(s.c, d); other != nil {
						d = other
					} else {
						break
					}
				}
				if d != nil && d.kind == .Group {
					reach(s, d)
					return nil
				}
				// One inside a procedure: this one's is looked at with it
				if known && (d == nil || d.ident == nil || d.ident.pos.offset != e.offset) {
					if e.offset < s.within.pos.offset || e.offset > s.within.end.offset {
						s.found = s.found || e.offset >= 0 && e.file >= 0
					}
					return nil
				}
				reach(s, d)
			}
			return v
		},
	}
	ast.walk(&v, lit.body)
	return scan.found
}

// Whether a procedure of Cheetah's changes the match. One that returns something can do so too, unless it's marked `reads`
changes_something :: proc(d: ^Decl) -> bool {
	lit := proc_lit_of(d)
	if lit != nil && (lit.type.results == nil || len(lit.type.results.list) == 0) do return true
	return attribute(d, "simulation") && !attribute(d, "reads")
}

// ----------------------------------------------------------- which of its parameters and variables a procedure changes

// The variables that a procedure assigns to, by where they're declared
Assigned :: struct {
	any:   map[int]bool, // Those of which a part is changed or pointed at, too
	whole: map[int]bool, // Those that are given another value as a whole
}

// Those that it assigns to itself, or by calling something with them
assigned_in :: proc(c: ^Compiler, d: ^Decl) -> Assigned {return find_assigned(c, d, true)}
// Without what it calls
assigned_by_itself :: proc(c: ^Compiler, d: ^Decl) -> Assigned {return find_assigned(c, d, false)}

@(private = "file")
find_assigned :: proc(c: ^Compiler, d: ^Decl, calls: bool) -> Assigned {
	key := fmt.aprintf("%s:%d:%v", d.file.path, d.ident.pos.offset, calls)
	if known, ok := c.assigned[key]; ok do return known
	Walk :: struct {
		c:     ^Compiler,
		d:     ^Decl,
		calls: bool,
		found: Assigned,
	}
	w := Walk {
		c     = c,
		d     = d,
		calls = calls,
	}
	root :: proc(w: ^Walk, e: ^ast.Expr) {
		e := e
		// A pointer must never be one of these
		if id, whole := ast.unparen_expr(e).derived_expr.(^ast.Ident); whole {
			if i, ok := w.d.file.uses[id.pos.offset]; ok && i < len(w.c.export.entities) {
				w.found.whole[w.c.export.entities[i].offset] = true
			}
		}
		for {
			#partial switch x in e.derived_expr {
			case ^ast.Paren_Expr:
				e = x.expr
				continue
			case ^ast.Selector_Expr:
				e = x.expr
				continue
			case ^ast.Index_Expr:
				e = x.expr
				continue
			case ^ast.Slice_Expr:
				e = x.expr
				continue
			case ^ast.Matrix_Index_Expr:
				e = x.expr
				continue
			case ^ast.Deref_Expr:
				e = x.expr
				continue
			case ^ast.Type_Assertion:
				e = x.expr
				continue
			case ^ast.Ident:
				if i, ok := w.d.file.uses[x.pos.offset]; ok && i < len(w.c.export.entities) {
					w.found.any[w.c.export.entities[i].offset] = true
				} else if at, found := declared_name(w.d, x.name, x.pos.offset); found {
					w.found.any[at] = true
				}
			}
			return
		}
	}
	v := ast.Visitor {
		data = &w,
		visit = proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
			if node == nil do return nil
			w := (^Walk)(v.data)
			#partial switch x in node.derived {
			case ^ast.Assign_Stmt:
				if x.op.kind != .In {
					for l in x.lhs do root(w, l)
				}
			case ^ast.Unary_Expr:
				if x.op.kind == .And do root(w, x.expr)
			case ^ast.Range_Stmt:
				for val in x.vals {
					if u, ref := val.derived_expr.(^ast.Unary_Expr); ref {
						root(w, x.expr)
						if id, ok := u.expr.derived_expr.(^ast.Ident); ok do w.found.any[id.pos.offset] = true
					}
				}
			case ^ast.Type_Switch_Stmt:
				if tag, ok := x.tag.derived_stmt.(^ast.Assign_Stmt); ok && len(tag.lhs) == 1 && len(tag.rhs) == 1 {
					if _, ref := tag.lhs[0].derived_expr.(^ast.Unary_Expr); ref do root(w, tag.rhs[0])
				}
			case ^ast.Call_Expr:
				// A list passed to something that writes through its slice
				if !w.calls do break
				callee := proc_named(w.c, w.d, x.expr, nil)
				if callee != nil && callee.pkg.api do break
				for a in x.args {
					value := a
					if fv, named := a.derived_expr.(^ast.Field_Value); named do value = fv.value
					_, slice := ast.unparen_expr(value).derived_expr.(^ast.Slice_Expr)
					// One it's given, which can be any
					if callee == nil {
						if slice do root(w, value)
						continue
					}
					visited: map[string]bool
					if (slice || root_name(value) != nil) && call_writes(w.c, w.d, x, a, nil, &visited) {
						root(w, value)
					}
				}
			}
			return v
		},
	}
	if lit := proc_lit_of(d); lit != nil && lit.body != nil do ast.walk(&v, lit.body)
	c.assigned[key] = w.found
	return w.found
}

// Whether a procedure writes through a slice it's given: itself, or a procedure that it passes it on to
writes_through :: proc(c: ^Compiler, d: ^Decl, param: int, procs: Given_Procs) -> bool {
	visited: map[string]bool
	return writes_on(c, d, param, procs, &visited)
}

@(private = "file")
writes_on :: proc(c: ^Compiler, d: ^Decl, param: int, procs: Given_Procs, visited: ^map[string]bool) -> bool {
	params := params_of(c, d, nil)
	lit := proc_lit_of(d)
	if param >= len(params) ||
	   !takes_slice(params[param]) ||
	   params[param].ident == nil ||
	   lit == nil ||
	   lit.body == nil {
		return false
	}
	key: strings.Builder
	fmt.sbprintf(&key, "%s:%d:%d", d.file.path, d.ident.pos.offset, param)
	for p in params {
		if other := procs[p.name]; other != nil do fmt.sbprintf(&key, "|%s:%d", other.file.path, other.ident.pos.offset)
	}
	if visited[strings.to_string(key)] do return false
	visited[strings.to_string(key)] = true
	if assigned_by_itself(c, d).any[params[param].ident.pos.offset] do return true

	Look :: struct {
		c:       ^Compiler,
		d:       ^Decl,
		name:    string,
		procs:   Given_Procs,
		visited: ^map[string]bool,
		found:   bool,
	}
	look := Look{c, d, params[param].name, procs, visited, false}
	v := ast.Visitor {
		data = &look,
		visit = proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
			look := (^Look)(v.data)
			if node == nil || look.found do return nil
			call, is := node.derived.(^ast.Call_Expr)
			if !is do return v
			for a in call.args {
				value := a
				if fv, named := a.derived_expr.(^ast.Field_Value); named do value = fv.value
				if root := root_name(value);
				   root != nil &&
				   root.name == look.name &&
				   call_writes(look.c, look.d, call, a, look.procs, look.visited) {
					look.found = true
					return nil
				}
			}
			return v
		},
	}
	ast.walk(&v, lit.body)
	return look.found
}

// Whether a procedure is seen to do nothing with a pointer it's given but read its fields or `p^`: it isn't changed,
// nor passed on
only_reads :: proc(c: ^Compiler, d: ^Decl, param: int) -> bool {
	params := params_of(c, d, nil)
	lit := proc_lit_of(d)
	if param >= len(params) ||
	   params[param].ident == nil ||
	   lit == nil ||
	   lit.body == nil ||
	   assigned_by_itself(c, d).any[params[param].ident.pos.offset] {
		return false
	}
	Look :: struct {
		name:        string,
		uses, reads: int,
	}
	look := Look {
		name = params[param].name,
	}
	v := ast.Visitor {
		data = &look,
		visit = proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
			look := (^Look)(v.data)
			if node == nil do return nil
			named :: proc(look: ^Look, e: ^ast.Expr) -> int {
				id, is := ast.unparen_expr(e).derived_expr.(^ast.Ident)
				return 1 if is && id.name == look.name else 0
			}
			#partial switch x in node.derived {
			case ^ast.Ident:
				if x.name == look.name do look.uses += 1
			case ^ast.Selector_Expr:
				look.reads += named(look, x.expr)
			case ^ast.Deref_Expr:
				look.reads += named(look, x.expr)
			case ^ast.Index_Expr:
				look.reads += named(look, x.expr)
			case ^ast.Slice_Expr:
				// Something may be written through it
				if root := root_name(x.expr); root != nil && root.name == look.name do look.uses += 1
			}
			return v
		},
	}
	ast.walk(&v, lit.body)
	return look.uses == look.reads
}

// Whether this call writes through what it gets for its argument `arg`
call_writes :: proc(
	c: ^Compiler,
	d: ^Decl,
	call: ^ast.Call_Expr,
	arg: ^ast.Expr,
	procs: Given_Procs,
	visited: ^map[string]bool,
) -> bool {
	members: [dynamic]^Decl
	callee := proc_named(c, d, call.expr, procs)
	if callee == nil || callee.pkg.api do return false
	if callee.kind == .Group {
		group_members(c, callee, &members)
	} else {
		append(&members, callee)
	}
	for m in members {
		params := params_of(c, m, nil)
		place_of :: proc(params: []Param, a: ^ast.Expr, i: int) -> int {
			fv, named := a.derived_expr.(^ast.Field_Value)
			if !named do return min(i, len(params) - 1)
			if id, ok := fv.field.derived_expr.(^ast.Ident); ok {
				for p, k in params {
					if p.name == id.name do return k
				}
			}
			return -1
		}
		inner: Given_Procs
		at := -1
		for a, i in call.args {
			k := place_of(params, a, i)
			if a == arg do at = k
			value := a
			if fv, named := a.derived_expr.(^ast.Field_Value); named do value = fv.value
			if k >= 0 && params[k].node != nil {
				if _, takes := params[k].node.derived_expr.(^ast.Proc_Type); takes {
					if f := proc_named(c, d, value, procs); f != nil do inner[params[k].name] = f
				}
			}
		}
		if at >= 0 && writes_on(c, m, at, inner, visited) do return true
	}
	return false
}

// The variable an expression is a part of
root_name :: proc(e: ^ast.Expr) -> ^ast.Ident {
	e := e
	for {
		#partial switch x in e.derived_expr {
		case ^ast.Paren_Expr:
			e = x.expr
			continue
		case ^ast.Selector_Expr:
			e = x.expr
			continue
		case ^ast.Index_Expr:
			e = x.expr
			continue
		case ^ast.Slice_Expr:
			e = x.expr
			continue
		case ^ast.Deref_Expr:
			e = x.expr
			continue
		case ^ast.Ident:
			return x
		}
		return nil
	}
}

// The procedure an expression in `d` names: one written there, one that `d` was given, one of a procedure around it, or
// one of the package's
proc_named :: proc(c: ^Compiler, d: ^Decl, e: ^ast.Expr, procs: Given_Procs) -> ^Decl {
	made :: proc(c: ^Compiler, d: ^Decl, name: string, lit: ^ast.Expr, pos: Pos) -> ^Decl {
		key := fmt.aprintf("look:%s:%d", d.file.path, pos.offset)
		if known, ok := c.names[key]; ok do return known
		other := new(Decl)
		other.kind, other.name, other.file, other.pkg, other.value, other.local, other.parent =
			.Procedure, name, d.file, d.pkg, lit, true, d
		if _, group := lit.derived_expr.(^ast.Proc_Group); group do other.kind = .Group
		other.ident = new(ast.Ident)
		other.ident.pos, other.ident.name = pos, name
		c.names[key] = other
		return other
	}
	value := ast.unparen_expr(e)
	if lit, is := value.derived_expr.(^ast.Proc_Lit); is do return made(c, d, "", value, lit.pos)
	id, is := value.derived_expr.(^ast.Ident)
	if !is {
		other := decl_of(c, d.file, value)
		return other if other != nil && (other.kind == .Procedure || other.kind == .Group) else nil
	}
	for around := d; around != nil; around = around.parent {
		if around.value != nil {
			if name, what := declared_around(around.value, id.name, e.pos.offset); name != nil {
				// A parameter or a variable: whatever it's given
				if what == nil do return procs[id.name] if around == d else nil
				#partial switch _ in what.derived_expr {
				case ^ast.Proc_Lit, ^ast.Proc_Group:
					return made(c, around, id.name, what, name.pos)
				}
				if named, another := what.derived_expr.(^ast.Ident); another && named.name == id.name do return nil
				return proc_named(c, around, what, procs if around == d else nil)
			}
		}
	}
	other := decl_of(c, d.file, e)
	return other if other != nil && (other.kind == .Procedure || other.kind == .Group) else nil
}

// What `name` is declared as in the innermost block around a place in a procedure, with nil for a parameter or a
// variable
@(private = "file")
declared_around :: proc(root: ^ast.Expr, name: string, at: int) -> (ident: ^ast.Ident, value: ^ast.Expr) {
	Look :: struct {
		name:  string,
		at:    int,
		ident: ^ast.Ident,
		value: ^ast.Expr,
		depth: int,
	}
	In_Block :: struct {
		look:  ^Look,
		depth: int,
	}
	look := Look {
		name = name,
		at   = at,
	}
	visit :: proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
		if node == nil do return nil
		here := (^In_Block)(v.data)
		look := here.look
		note :: proc(look: ^Look, depth: int, e: ^ast.Expr, value: ^ast.Expr) {
			e := e
			if poly, is := e.derived_expr.(^ast.Poly_Type); is do e = poly.type
			if depth < look.depth do return
			if other, named := e.derived_expr.(^ast.Ident); named && other.name == look.name {
				look.ident, look.value, look.depth = other, value, depth
			}
		}
		#partial switch x in node.derived {
		case ^ast.Proc_Type:
			return nil
		case ^ast.Block_Stmt,
		     ^ast.Case_Clause,
		     ^ast.Proc_Lit,
		     ^ast.If_Stmt,
		     ^ast.For_Stmt,
		     ^ast.Range_Stmt,
		     ^ast.Switch_Stmt,
		     ^ast.Type_Switch_Stmt:
			if look.at < node.pos.offset || look.at >= node.end.offset do return nil
			inner := new(In_Block)
			inner^ = {look, here.depth + 1}
			if lit, is := node.derived.(^ast.Proc_Lit); is {
				if lit.type.params != nil {
					for f in lit.type.params.list {
						for n in f.names do note(look, inner.depth, n, nil)
					}
				}
				if lit.type.results != nil {
					for f in lit.type.results.list {
						for n in f.names do note(look, inner.depth, n, nil)
					}
				}
			}
			if loop, is := node.derived.(^ast.Range_Stmt); is {
				for n in loop.vals {
					if n != nil do note(look, inner.depth, n, nil)
				}
			}
			deeper := new(ast.Visitor)
			deeper^ = {visit, inner}
			return deeper
		case ^ast.Value_Decl:
			// A constant is seen in the whole block, a variable from there on
			if !x.is_mutable {
				for n, i in x.names {
					if i < len(x.values) do note(look, here.depth, n, ast.unparen_expr(x.values[i]))
				}
			} else {
				for n in x.names {
					if n.pos.offset < look.at do note(look, here.depth, n, nil)
				}
			}
		}
		return v
	}
	v := ast.Visitor{visit, &In_Block{&look, 0}}
	ast.walk(&v, root)
	return look.ident, look.value
}
