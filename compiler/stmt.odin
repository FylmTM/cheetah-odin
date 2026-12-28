// Statements, and blocks of them.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

lower_block :: proc(c: ^Compiler, stmt: ^ast.Stmt) {
	open(c)
	lower_scope(c, stmts_of(stmt))
	close(c)
}

stmts_of :: proc(stmt: ^ast.Stmt) -> []^ast.Stmt {
	if stmt == nil do return nil
	if b, ok := stmt.derived_stmt.(^ast.Block_Stmt); ok && b.label == nil do return b.stmts
	one := make([]^ast.Stmt, 1)
	one[0] = stmt
	return one
}

// The statements in a scope of their own, with what it defers at its end
lower_scope :: proc(c: ^Compiler, stmts: []^ast.Stmt) {
	push_scope(c)
	defers := len(c.f.defers)
	all, ok := without_whens(c, stmts)
	if ok {
		declare_constants(c, all)
		lower_stmts(c, all, defers)
	}
	resize(&c.f.defers, defers)
	pop_scope(c)
}

// The statements of a block, with those of each `when` that the program has in its place: Odin takes them for the
// block's own, and knows their constants in all of it
@(private = "file")
without_whens :: proc(c: ^Compiler, stmts: []^ast.Stmt) -> (result: []^ast.Stmt, ok: bool) {
	some := false
	for s in stmts {
		_, is := s.derived_stmt.(^ast.When_Stmt)
		some |= is
	}
	if !some do return stmts, true
	Names :: map[string]bool
	declared :: proc(names: ^Names, stmts: []^ast.Stmt) {
		for s in stmts {
			if v, is := s.derived_stmt.(^ast.Value_Decl); is && !v.is_mutable {
				for n in v.names {
					if id, named := n.derived_expr.(^ast.Ident); named do names[id.name] = true
				}
			}
		}
	}
	// Which of the names an expression has in it, and what those are made of
	asks :: proc(names: ^Names, stmts: []^ast.Stmt, e: ^ast.Node, asked: ^Names) {
		Look :: struct {
			names, asked: ^Names,
			stmts:        []^ast.Stmt,
		}
		look := Look{names, asked, stmts}
		v := ast.Visitor {
			data = &look,
			visit = proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
				if node == nil do return nil
				look := (^Look)(v.data)
				id, is := node.derived.(^ast.Ident)
				if !is || look.asked[id.name] do return v
				look.asked[id.name] = true
				if look.names[id.name] {
					for s in look.stmts {
						if d, decl := s.derived_stmt.(^ast.Value_Decl); decl && !d.is_mutable {
							for n in d.names {
								if own, named := n.derived_expr.(^ast.Ident); named && own.name == id.name {
									asks(look.names, look.stmts, d, look.asked)
								}
							}
						}
					}
				}
				return v
			},
		}
		ast.walk(&v, e)
	}
	all: [dynamic]^ast.Stmt
	append(&all, ..stmts)
	names, asked: Names
	declared(&names, stmts)
	for i := 0; i < len(all); {
		w, is := all[i].derived_stmt.(^ast.When_Stmt)
		if !is {
			i += 1
			continue
		}
		if c.f.generic do asks(&names, all[:], w.cond, &asked)
		// With the block's constants that its condition is made of
		push_scope(c)
		needed: [dynamic]^ast.Stmt
		if c.f.generic {
			for s in all {
				if v, decl := s.derived_stmt.(^ast.Value_Decl); decl && !v.is_mutable {
					for n in v.names {
						if id, named := n.derived_expr.(^ast.Ident); named && asked[id.name] {
							append(&needed, s)
							break
						}
					}
				}
			}
		}
		if len(needed) > 0 do declare_constants(c, needed[:])
		errors := len(c.errors)
		body := taken(c, w)
		pop_scope(c)
		if len(c.errors) > errors do return nil, false
		more: []^ast.Stmt
		if body != nil {
			if _, nested := body.derived_stmt.(^ast.When_Stmt); nested {
				more = one_stmt(body)
			} else {
				more = stmts_of(body)
			}
		}
		added: Names
		declared(&added, more)
		if c.f.generic {
			for s in more {
				if v, decl := s.derived_stmt.(^ast.Value_Decl); decl && !v.is_mutable {
					for n in v.names do c.chosen[fmt.aprintf("%s:%d", c.f.env.file.path, n.pos.offset)] = true
				}
			}
		}
		for name in added {
			if asked[name] {
				fail(
					c,
					w,
					fmt.aprintf("a `when` of this block is chosen by %s, and this one declares it", name),
					"declare it outside of them",
				)
				return nil, false
			}
			names[name] = true
		}
		rest := make([]^ast.Stmt, len(all) - i - 1)
		copy(rest, all[i + 1:])
		resize(&all, i)
		append(&all, ..more)
		append(&all, ..rest)
	}
	return all[:], true
}

// What an `if`, a `switch` or a `for` has before its `;`. Odin forgets a constant that's declared there.
lower_init :: proc(c: ^Compiler, s: ^ast.Stmt) {
	if s == nil do return
	if v, is := s.derived_stmt.(^ast.Value_Decl); is && !v.is_mutable do return
	lower_stmt(c, s)
}

@(private = "file")
one_stmt :: proc(s: ^ast.Stmt) -> []^ast.Stmt {
	one := make([]^ast.Stmt, 1)
	one[0] = s
	return one
}

// A block's constants, types and procedures are known in all of it, whatever the order they're written in
@(private = "file")
declare_constants :: proc(c: ^Compiler, stmts: []^ast.Stmt) {
	Work :: struct {
		decls: map[string]^ast.Value_Decl,
		done:  map[^ast.Value_Decl]bool,
		c:     ^Compiler,
	}
	work := Work {
		c = c,
	}
	for s in stmts {
		if v, ok := s.derived_stmt.(^ast.Value_Decl); ok && !v.is_mutable {
			for n in v.names {
				if id, named := n.derived_expr.(^ast.Ident); named do work.decls[id.name] = v
			}
		}
	}
	if len(work.decls) == 0 do return
	visit :: proc(work: ^Work, d: ^ast.Value_Decl) {
		if work.done[d] do return
		work.done[d] = true
		look := ast.Visitor {
			data = work,
			visit = proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
				if node == nil do return nil
				work := (^Work)(v.data)
				#partial switch x in node.derived {
				case ^ast.Proc_Lit:
					return nil // Made when it's called
				case ^ast.Ident:
					if other := work.decls[x.name]; other != nil do visit(work, other)
				}
				return v
			},
		}
		if d.type != nil do ast.walk(&look, d.type)
		for value in d.values do ast.walk(&look, value)
		saved := work.c.out.pos
		work.c.out.pos = d.pos
		lower_local_decl(work.c, d)
		work.c.out.pos = saved
	}
	for s in stmts {
		if v, ok := s.derived_stmt.(^ast.Value_Decl); ok && !v.is_mutable do visit(&work, v)
	}
	// They know each other
	for _, l in c.f.scopes[len(c.f.scopes) - 1] {
		if l.kind == .Procedure &&
		   l.decl != nil &&
		   l.decl.local &&
		   !l.any_offset &&
		   l.decl.ident.pos.offset == l.offset {
			l.decl.outer = visible_constants(c)
			l.decl.outer_types = c.f.env.types
		}
	}
}

lower_stmts :: proc(c: ^Compiler, stmts: []^ast.Stmt, defers: int) {
	start := len(c.f.writes)
	for s, i in stmts {
		if v, ok := s.derived_stmt.(^ast.Value_Decl); ok && !v.is_mutable do continue
		before := c.f.serial
		lower_stmt(c, s)
		if leaves(s) {
			// What's after the block isn't on this way: a jump has said what was changed to where it goes
			if !falls_through(s) && len(c.f.writes) > start do resize(&c.f.writes, start)
			return // Whatever is after it never runs
		}
		if c.f.serial == before do continue
		guard: strings.Builder
		inner := innermost_loop(c)
		for r in c.f.raised {
			if r.serial > before && !r.target.loop && index_of(c, r.target) > inner {
				fmt.sbprintf(&guard, "%s!%s", " && " if strings.builder_len(guard) > 0 else "", r.target.flags[r.jump])
			}
		}
		if strings.builder_len(guard) == 0 || i + 1 == len(stmts) && len(c.f.defers) == defers do continue
		emit(c, "if (%s)", strings.to_string(guard))
		open(c)
		lower_stmts(c, stmts[i + 1:], defers)
		close(c)
		return
	}
	run_defers(c, defers)
}

// Whether nothing after it in its block runs
leaves :: proc(s: ^ast.Stmt) -> bool {
	#partial switch x in s.derived_stmt {
	case ^ast.Return_Stmt, ^ast.Branch_Stmt:
		return true
	case ^ast.Block_Stmt:
		return x.label == nil && len(x.stmts) > 0 && leaves(x.stmts[len(x.stmts) - 1])
	}
	return false
}

falls_through :: proc(s: ^ast.Stmt) -> bool {
	#partial switch x in s.derived_stmt {
	case ^ast.Branch_Stmt:
		return x.tok.kind == .Fallthrough
	case ^ast.Block_Stmt:
		return falls_through(x.stmts[len(x.stmts) - 1])
	}
	return false
}

lower_stmt :: proc(c: ^Compiler, s: ^ast.Stmt) {
	saved := c.out.pos
	c.out.pos = s.pos
	if c.trace do fmt.eprintfln("%s(%d:%d)", s.pos.file, s.pos.line, s.pos.column)
	defer c.out.pos = saved
	#partial switch x in s.derived_stmt {
	case ^ast.Bad_Stmt, ^ast.Bad_Decl:
		fail(c, s, "this isn't a statement")
	case ^ast.Empty_Stmt:
	case ^ast.Expr_Stmt:
		lower_expr_stmt(c, x)
	case ^ast.Tag_Stmt:
		lower_stmt(c, x.stmt) // #no_bounds_check, #partial: Cheetah always checks
	case ^ast.Assign_Stmt:
		lower_assign(c, x)
	case ^ast.Block_Stmt:
		if x.label != nil {
			begin_target(c, x.label, false)
			open(c)
			lower_scope(c, x.stmts)
			close(c)
			end_target(c)
		} else {
			open(c)
			lower_scope(c, x.stmts)
			close(c)
		}
	case ^ast.If_Stmt:
		if x.label != nil do begin_target(c, x.label, false)
		push_scope(c)
		lower_if(c, x)
		pop_scope(c)
		if x.label != nil do end_target(c)
	case ^ast.When_Stmt:
		// Not of a block: what's in it is its own
		open(c)
		lower_scope(c, one_stmt(x))
		close(c)
	case ^ast.Return_Stmt:
		lower_return(c, x)
	case ^ast.Defer_Stmt:
		append(&c.f.defers, Deferred{x.stmt, copy_scopes(c.f.scopes[:]), c.f.env.types})
	case ^ast.For_Stmt:
		lower_for(c, x)
	case ^ast.Range_Stmt:
		lower_range(c, x, x.label, x.vals, x.expr, x.body, x.reverse, x.init)
	case ^ast.Case_Clause:
		fail(c, x, "this case is of no switch")
	case ^ast.Switch_Stmt:
		lower_switch(c, x)
	case ^ast.Type_Switch_Stmt:
		lower_type_switch(c, x)
	case ^ast.Branch_Stmt:
		label := x.label.name if x.label != nil else ""
		#partial switch x.tok.kind {
		case .Break:
			emit_jump(c, .Break, label, x)
		case .Continue:
			emit_jump(c, .Continue, label, x)
		case .Fallthrough:
			if c.f.next_clause == nil {
				fail(c, x, "there is no case after this one")
				return
			}
			next, saved_next := c.f.next_clause, c.f.next_clause
			run_defers(c, c.f.clause_defers) // This case ends here
			resize(&c.f.defers, c.f.clause_defers)
			scopes, base, types := c.f.scopes, c.f.clause_scopes, c.f.env.types
			c.f.scopes = copy_scopes(scopes[:base])
			c.f.env.types = c.f.clause_types
			lower_clause(c, next, c.f.clauses)
			c.f.scopes, c.f.env.types = scopes, types
			c.f.next_clause = saved_next
		}
	case ^ast.Using_Stmt:
		fail(c, x, "a simulation has no `using` statement", "name the struct where its fields are used")
	case ^ast.Value_Decl:
		lower_local_decl(c, x)
	case ^ast.Package_Decl, ^ast.Import_Decl, ^ast.Foreign_Block_Decl, ^ast.Foreign_Import_Decl:
		fail(c, s, "this goes at the top of a file")
	case:
		fail(c, s, "a simulation can't have this statement")
	}
}

// Which side of a `when` is the program's
taken :: proc(c: ^Compiler, x: ^ast.When_Stmt) -> ^ast.Stmt {
	if what := by_the_build(c, c.f.env.file, x.cond); what != "" {
		fail(c, x.cond, fmt.aprintf("%s isn't the same in every build", what), BY_THE_BUILD)
		return nil
	}
	if !c.f.generic {
		if is_inactive(c.f.env.file, x.body.pos.offset) do return x.else_stmt
		if x.else_stmt == nil || is_inactive(c.f.env.file, x.else_stmt.pos.offset) do return x.body
	}
	cond := constant_expr(c, c.f.env, x.cond, nil)
	b, ok := cond.value.(bool)
	if !ok {
		fail(c, x.cond, "a `when` condition is known when the game is built")
		return nil
	}
	return x.body if b else x.else_stmt
}

@(private = "file")
lower_expr_stmt :: proc(c: ^Compiler, x: ^ast.Expr_Stmt) {
	op := lower_expr(c, x.expr, nil)
	#partial switch op.mode {
	case .None:
		if op.text != "" do emit(c, "%s;", op.text)
	case .Value:
		if op.effects && strings.has_suffix(op.text, ")") && !strings.has_prefix(op.text, "(") {
			emit(c, "%s;", op.text)
		} else {
			discard(c, op)
		}
	}
}
