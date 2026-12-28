package compiler

import "core:fmt"
import "core:odin/ast"
import "core:odin/tokenizer"
import "core:strings"

Jump :: enum {
	Return,
	Break,
	Continue,
}

// A loop, a switch or a labelled block that `break` and `continue` can leave. Switches become chains of `if`, so what
// Purr can't jump to by itself sets a flag, and what's between here and there is stepped over by it.
Target :: struct {
	label:  string,
	loop:   bool,
	choice: bool, // A switch, which a `break` without a label leaves too
	defers: int, // How many were there when it began
	flags:  [Jump]string,
	holder: int, // Where its flags are declared, if there turn out to be any
	since:  int, // How much had been changed when it began
	gone:   [Jump][dynamic]string, // What was changed on the ways that jump here
}

Raised :: struct {
	target: ^Target,
	jump:   Jump,
	serial: int,
}

Deferred :: struct {
	stmt:   ^ast.Stmt,
	scopes: [dynamic]map[string]^Local,
	types:  map[string]^Type,
}

// -------------------------------------------------------------------------------------------------------------- jumps

// Room for lines that are only known later
@(private = "file")
hold_place :: proc(c: ^Compiler) -> int {
	c.f.holders += 1
	emit(c, fmt.aprintf("\x01%d", c.f.holders))
	return c.f.holders
}

fill_place :: proc(c: ^Compiler, holder: int, text: string) {append(&c.f.held, Held{holder, text})}

Held :: struct {
	holder: int,
	text:   string,
}

// Puts in the places held what came of them, once the whole function is there
fill_places :: proc(c: ^Compiler) {
	lines := make([dynamic]Line, 0, len(c.out.lines))
	for l in c.out.lines {
		if len(l.text) == 0 || l.text[0] != 1 {
			append(&lines, l)
			continue
		}
		for h in c.f.held {
			if l.text == fmt.tprintf("\x01%d", h.holder) do append(&lines, Line{h.text, l.pos, l.indent})
		}
	}
	c.out.lines = lines
}

@(private = "file")
begin_target :: proc(c: ^Compiler, label: ^ast.Expr, loop: bool, choice := false) -> ^Target {
	t := new(Target)
	t.loop = loop
	t.choice = choice
	t.defers = len(c.f.defers)
	t.since = len(c.f.writes)
	if label != nil {
		if id, ok := label.derived_expr.(^ast.Ident); ok do t.label = id.name
	}
	t.holder = hold_place(c)
	append(&c.f.targets, t)
	return t
}

@(private = "file")
innermost_loop :: proc(c: ^Compiler) -> int {
	#reverse for t, i in c.f.targets {
		if t.loop do return i
	}
	return -1
}

@(private = "file")
index_of :: proc(c: ^Compiler, target: ^Target) -> int {
	for t, i in c.f.targets {
		if t == target do return i
	}
	return -1
}

// After what a target is for: jumps past it go on
@(private = "file")
end_target :: proc(c: ^Compiler) {
	popped := pop(&c.f.targets)
	append(&c.f.writes, ..popped.gone[.Continue][:])
	if !popped.loop {
		append(&c.f.writes, ..popped.gone[.Break][:])
	} else {
		// No turn comes after a break to see them (check_loop)
		c.f.late = popped.gone[.Break]
	}
	for i := 0; i < len(c.f.raised); {
		if c.f.raised[i].target == popped {
			unordered_remove(&c.f.raised, i)
		} else {
			i += 1
		}
	}
	if !popped.loop do return
	inner := innermost_loop(c)
	for r in c.f.raised {
		at := index_of(c, r.target)
		flag := r.target.flags[r.jump]
		if at == inner && r.target.loop {
			emit(c, "if (%s) %s;", flag, "break" if r.jump == .Break else "continue")
		} else if at < inner {
			emit(c, "if (%s) break;", flag)
		}
	}
}

emit_jump :: proc(c: ^Compiler, jump: Jump, label: string, node: ^ast.Node) {
	target: ^Target
	#reverse for t in c.f.targets {
		if label != "" ? t.label == label : (t.loop || jump == .Break && t.choice) {
			target = t
			break
		}
	}
	if target == nil {
		fail(c, node, "there is nothing here to leave")
		return
	}
	run_defers(c, target.defers)
	append(&target.gone[jump], ..c.f.writes[min(target.since, len(c.f.writes)):])
	inner, at := innermost_loop(c), index_of(c, target)
	if at == inner && target.loop {
		emit(c, "break;" if jump == .Break else "continue;")
		return
	}
	if target.flags[jump] == "" {
		target.flags[jump] = fmt.aprintf("odin_leave%d", len(c.f.held) + 1)
		fill_place(c, target.holder, fmt.aprintf("mut bool %s = false;", target.flags[jump]))
	}
	emit(c, "%s = true;", target.flags[jump])
	c.f.serial += 1
	known := false
	for &r in c.f.raised {
		if r.target == target && r.jump == jump {
			r.serial = c.f.serial
			known = true
		}
	}
	if !known do append(&c.f.raised, Raised{target, jump, c.f.serial})
	if inner > at do emit(c, "break;")
}

@(private = "file")
run_defers :: proc(c: ^Compiler, from: int) {
	if len(c.f.defers) <= from do return
	scopes, defers, types, outside := c.f.scopes, c.f.defers, c.f.env.types, len(c.f.outside)
	#reverse for d, i in defers {
		if i < from do break
		// It sees the names of where it was written
		c.f.scopes = copy_scopes(d.scopes[:])
		c.f.env.types = d.types
		c.f.defers = make([dynamic]Deferred)
		append(&c.f.defers, ..defers[:i])
		push_scope(c)
		lower_stmt(c, d.stmt)
		resize(&c.f.outside, outside)
	}
	c.f.scopes, c.f.defers, c.f.env.types = scopes, defers, types
}

// The names as they are now, whatever is declared later
@(private = "file")
copy_scopes :: proc(scopes: []map[string]^Local) -> [dynamic]map[string]^Local {
	result: [dynamic]map[string]^Local
	for s in scopes {
		names: map[string]^Local
		for k, v in s do names[k] = v
		append(&result, names)
	}
	return result
}

emit_return :: proc(c: ^Compiler, values: []Operand, node: ^ast.Node) {
	ops := make([]Operand, len(c.f.results))
	if len(values) == 0 {
		for l, i in c.f.named do ops[i] = value_of(l.type, l.text)
	}
	for v, i in values {
		ops[i] = convert(c, v, c.f.results[i], node)
		if ops[i].mode == .Invalid do return
		// A list of the procedure's own goes out with it
		own := v.local != nil && v.local.kind == .Variable && v.text == v.local.text
		if !own && !may_copy(c, ops[i], node) do return
		if own && holds_storage(v.type) {
			for other in values[:i] {
				if other.local == v.local {
					fail(
						c,
						v.node if v.node != nil else node,
						fmt.aprintf("both results would have the memory of %s", v.local.name),
						"sim.clone(x) makes one of its own",
					)
					return
				}
			}
		}
	}
	// They run once the results are known, named or not: a change they make to one is lost
	if len(c.f.defers) > 0 {
		for &op in ops {
			if op.mode != .Constant do op = keep(c, op)
		}
		// A defer sees what's returned in the results' names
		if len(values) > 0 {
			for l, i in c.f.named {
				emit(c, "%s = %s;", l.text, ops[i].text)
				wrote(c, l.text)
			}
		}
		mark := len(c.f.log)
		run_defers(c, 0)
		given := make([dynamic]^Local)
		for v in values {
			if v.local != nil do append(&given, v.local)
		}
		append(&given, ..c.f.named[:])
		for l in given {
			if holds_storage(l.type) {
				for w in c.f.log[mark:] {
					if overlap(w, l.text) {
						fail(
							c,
							node,
							fmt.aprintf(
								"a defer changes %s once it's given back, and Odin would change what the caller has",
								l.name,
							),
							"do it before the return",
						)
						return
					}
				}
			}
		}
	}
	switch len(ops) {
	case 0:
		emit(c, "return;")
	case 1:
		if t, wrapped := given_type(c, c.f.results[0]); wrapped {
			emit(c, "return %s {{ r0 = %s }};", purr_type(c, t), ops[0].text)
		} else {
			emit(c, "return %s;", ops[0].text)
		}
	case:
		b: strings.Builder
		for op, i in ops do fmt.sbprintf(&b, "%sr%d = %s", ", " if i > 0 else "", i, op.text)
		emit(c, "return %s {{ %s }};", purr_type(c, tuple_of(c, c.f.results)), strings.to_string(b))
	}
}

// --------------------------------------------------------------------------------------------------------- statements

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
@(private = "file")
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

@(private = "file")
lower_return :: proc(c: ^Compiler, x: ^ast.Return_Stmt) {
	n := len(c.f.results)
	if len(x.results) == 0 {
		emit_return(c, nil, x)
		return
	}
	if len(x.results) == 1 && n > 1 {
		op := lower_expr(c, x.results[0], nil)
		if op.mode == .Invalid do return
		if op.mode != .Tuple || len(op.parts) != n {
			fail(c, x, fmt.aprintf("this returns %d values", n))
			return
		}
		emit_return(c, op.parts, x)
		return
	}
	pending := make([]Pending, len(x.results))
	for r, i in x.results do pending[i] = {r, c.f.results[i], false}
	ops := lower_list(c, pending)
	for op in ops {
		if op.mode == .Invalid do return
	}
	emit_return(c, ops, x)
}

// ------------------------------------------------------------------------------------------------------- declarations

@(private = "file")
lower_local_decl :: proc(c: ^Compiler, x: ^ast.Value_Decl) {
	if x.is_using {
		fail(c, x, "a simulation has no `using` statement", "name the struct where its fields are used")
		return
	}
	if !x.is_mutable {
		lower_local_constants(c, x)
		return
	}
	for a in x.attributes {
		fail(c, a, "a simulation keeps nothing between two calls but its components and singletons")
		return
	}
	want: ^Type
	if x.type != nil {
		want = need_type(c, c.f.env, x.type)
		if is_invalid(want) {
			hide(c, x.names)
			return
		}
	}
	errors := len(c.errors)
	defer if len(c.errors) > errors && len(c.f.scopes) > 0 {
		// Those that weren't declared
		for n in x.names {
			if id, ok := n.derived_expr.(^ast.Ident); ok && id.name not_in c.f.scopes[len(c.f.scopes) - 1] {
				hide(c, {n})
			}
		}
	}
	if len(x.values) == 0 {
		for n in x.names {
			if want.kind == .Pointer {
				fail(c, x, "a pointer in a simulation always points at something")
				return
			}
			if want.kind == .Slice {
				fail(c, x, "a simulation keeps no slices", "keep a [dynamic] list")
				return
			}
			new_variable(c, n, value_of(want, zero_text(c, want)))
		}
		return
	}
	if len(x.values) == 1 && len(x.names) > 1 {
		op := lower_multi(c, x.values[0])
		if op.mode == .Invalid {
			hide(c, x.names)
			return
		}
		if op.mode != .Tuple || len(op.parts) != len(x.names) {
			fail(c, x, fmt.aprintf("this gives %d values", len(op.parts) if op.mode == .Tuple else 1))
			return
		}
		values := make([]Operand, len(op.parts))
		copy(values, op.parts)
		// What a later one reads can't have been changed by an earlier one: they're all new variables
		for part, i in values {
			value := part
			if part.type.kind != .Pointer {
				value = convert(c, part, want, x)
				if value.mode == .Invalid do return
				if !may_copy(c, value, x) do return
			}
			new_variable(c, x.names[i], value)
		}
		return
	}
	pending := make([]Pending, len(x.values))
	for v, i in x.values do pending[i] = {v, want, true}
	c.f.pin += 1
	ops := lower_list(c, pending)
	c.f.pin -= 1
	for op, i in ops {
		value := op
		if op.mode == .Invalid {
			hide(c, x.names[i:i + 1])
			continue
		}
		if op.type != nil && op.type.kind != .Pointer || op.mode == .Nil {
			value = convert(c, op, want, x.values[i])
			if value.mode == .Invalid {
				hide(c, x.names[i:i + 1])
				continue
			}
			if !may_copy(c, value, x.values[i]) {
				hide(c, x.names[i:i + 1])
				continue
			}
		}
		if op.mode != .Nil && op.type != nil && op.type.kind == .Pointer && want != nil && want != op.type {
			if want.kind != .Pointer {
				fail(
					c,
					x.values[i],
					fmt.aprintf("internal: a %s where a %s goes", op.type.odin, want.odin),
					"please report this",
				)
				continue
			}
			value = convert(c, deref(op), want.elem, x.values[i]) // `using at: [2]f32` makes a ^Box a ^[2]f32
			if value.mode == .Invalid {
				hide(c, x.names[i:i + 1])
				continue
			}
			value.type = want
		}
		// `a, b := b, a`: all are read before any is declared, and none can name another
		new_variable(c, x.names[i], value)
	}
}

// After an error: what names it later says nothing more
@(private = "file")
hide :: proc(c: ^Compiler, names: []^ast.Expr) {
	for n in names {
		if id, ok := n.derived_expr.(^ast.Ident); ok && id.name != "_" {
			declare(
				c,
				{name = id.name, kind = .Type, type = c.basic[.Invalid], offset = id.pos.offset, file = c.f.env.file},
			)
		}
	}
}

new_variable :: proc(c: ^Compiler, n: ^ast.Expr, value: Operand) {
	ident, ok := n.derived_expr.(^ast.Ident)
	if !ok {
		fail(c, n, "a name goes here")
		return
	}
	if ident.name == "_" {
		discard(c, value)
		return
	}
	errors := len(c.errors)
	defer if len(c.errors) > errors do hide(c, {n})
	type := value.type
	offset := ident.pos.offset
	if type.kind == .Pointer {
		if c.reassigned[offset] == c.f.env.file {
			fail(
				c,
				n,
				"a pointer in a simulation names one place for good",
				"declare another pointer, or keep an index",
			)
			return
		}
		cross_check(c, ident, type)
		l := declare(
			c,
			{name = ident.name, kind = .Pointer, type = type, place = value, offset = offset, file = c.f.env.file},
		)
		l.born = min(l.born, value.at) // `p, n := &a[0], f(&a)`: it was made before the rest
		return
	}
	if api_named(type, "World") || api_named(type, "Devices") {
		fail(c, n, fmt.aprintf("there is one %s, and it can't be copied", type.odin), "pass the parameter itself on")
		return
	}
	if type.kind == .Slice || value.name == "slice" {
		fail(c, n, "a simulation keeps no slices", "`p := &list` names the list itself")
		return
	}
	cross_check(c, ident, type)
	name := fresh_name(c, ident.name)
	if name == "world" do name = fresh_name(c, "world_") // `world.Edit` is the parameter's
	if is_device(type) && value.text == "default" {
		fail(c, n, fmt.aprintf("a %s comes from the player's devices", type.odin), "`keys := devices.keyboard`")
		return
	}
	emit(c, "%s %s = %s;", declares(c, type, c.f.mutated[offset]), name, value.text)
	declare(c, {
		name   = ident.name,
		kind   = .Variable,
		type   = type,
		text   = name,
		offset = offset,
		file   = c.f.env.file,
		steady = !c.f.mutated[offset],
	})
}

// The type found for a variable has to be the one Odin found
cross_check :: proc(c: ^Compiler, ident: ^ast.Ident, t: ^Type) {
	if c.f.generic || c.f.env.quiet do return
	i, has := c.f.env.file.defs[ident.pos.offset]
	if !has || i >= len(c.export.entities) do return
	e := c.export.entities[i]
	if e.type < 0 || e.type >= len(c.export.types) do return
	theirs := c.export.types[e.type]
	if same_type_text(theirs, t.odin) {
		c.checked += 1
		return
	}
	error_at(
		c,
		ident.pos,
		fmt.aprintf("internal: %s is taken for a %s, and Odin has it as a %s", ident.name, t.odin, theirs),
		"please report this",
	)
}

same_type_text :: proc(a, b: string) -> bool {
	if a == b do return true
	strip :: proc(s: string) -> string {
		b: strings.Builder
		for r in s {
			if r != ' ' do strings.write_rune(&b, r)
		}
		return strings.to_string(b)
	}
	return strip(a) == strip(b)
}

@(private = "file")
lower_local_constants :: proc(c: ^Compiler, x: ^ast.Value_Decl) {
	for v in x.values {
		if what := by_the_build(c, c.f.env.file, v); what != "" {
			fail(c, v, fmt.aprintf("%s isn't the same in every build", what), BY_THE_BUILD)
			return
		}
	}
	for n, i in x.names {
		ident, ok := n.derived_expr.(^ast.Ident)
		if !ok || i >= len(x.values) {
			fail(c, n, "a name goes here")
			return
		}
		value := x.values[i]
		local := Local {
			name   = ident.name,
			offset = ident.pos.offset,
			file   = c.f.env.file,
		}
		kind := kind_of_decl(c, c.f.env.file, x, value)
		#partial switch kind {
		case .Procedure, .Type, .Group:
			d := new(Decl)
			d.name, d.kind, d.pkg, d.file, d.node, d.ident, d.value =
				ident.name, kind, c.f.env.file.pkg, c.f.env.file, x, ident, value
			d.order = c.f.instance.decl.order if c.f.instance != nil else 1 << 30
			d.local = true
			d.parent = c.f.decl
			if c.f.instance != nil && c.f.generic do d.within = c.f.instance.key
			if kind == .Type {
				d.outer_types = c.f.env.types
				t := type_of_decl(c, d)
				if t == nil do t = need_type(c, c.f.env, value)
				if is_invalid(t) {
					hide(c, {n})
					know_type(c, ident.name, t)
					continue
				}
				local.kind, local.type = .Type, t
				know_type(c, ident.name, t)
			} else {
				local.kind, local.decl, local.type = .Procedure, d, c.basic[.Invalid]
				// It sees the constants, the types and the procedures around it
				d.outer = visible_constants(c)
				d.outer_types = c.f.env.types
			}
		case:
			want: ^Type
			if x.type != nil do want = need_type(c, c.f.env, x.type)
			mark := len(c.out.lines)
			outer := c.f.constant
			c.f.constant = true
			op := lower_expr(c, value, want)
			c.f.constant = outer
			if op.mode == .Type {
				local.kind, local.type = .Type, op.type
				know_type(c, ident.name, op.type)
				break
			}
			// Odin means the procedure itself
			if op.mode == .Proc {
				local.kind, local.decl, local.type, local.any_offset = .Procedure, op.decl, c.basic[.Invalid], true
				break
			}
			if want != nil && !(op.mode == .Constant && op.type == want) do op = convert(c, op, want, value)
			if op.mode == .Invalid do return
			if len(c.out.lines) > mark || op.effects || op.reads && !is_loaded(op) {
				fail(c, value, "a constant is known when the game is built")
				return
			}
			if op.mode == .Value &&
			   op.text != "default" &&
			   op.type.kind != .Maybe &&
			   !is_record(op.type) &&
			   !is_loaded(op) {
				if holds_storage(op.type) {
					fail(
						c,
						value,
						"a constant of a simulation can't hold a list or a map",
						"a slice can be in one: []T{...}",
					)
					return
				}
				// A constant of the match, so that a procedure written in this one has it too
				name := unique(
					c,
					safe_name(fmt.aprintf("%s_%s", c.f.instance.name if c.f.instance != nil else "local", ident.name)),
				)
				order := c.f.instance.decl.order if c.f.instance != nil else 1 << 30
				if op.type.kind == .Slice {
					local.kind, local.type = .Constant, op.type
					local.place = kept_slice(c, op, name, order, ident.pos)
					break
				}
				saved := c.out
				c.out = new_chunk(c, order, "", ident.pos)
				emit(c, "const %s %s = %s;", purr_type(c, op.type), name, op.text)
				c.out = saved
				op.text = name
			}
			local.kind, local.place, local.type = .Constant, op, op.type
			// For the types written after it
			if op.mode == .Constant do know_type(c, ident.name, number_type(c, op, nil))
		}
		declare(c, local)
	}
}

@(private = "file")
know_type :: proc(c: ^Compiler, name: string, t: ^Type) {
	types: map[string]^Type
	for k, v in c.f.env.types do types[k] = v
	types[name] = t
	c.f.env.types = types
}

visible_constants :: proc(c: ^Compiler) -> []^Local {
	result: [dynamic]^Local
	for s in c.f.scopes {
		for _, l in s {
			if l.kind == .Type || l.kind == .Procedure || l.kind == .Constant do append(&result, l)
		}
	}
	return result[:]
}

// ----------------------------------------------------------------------------------------------------------- assigning

@(private = "file")
assign :: proc(c: ^Compiler, place, value: Operand, node: ^ast.Node) {
	value := value
	if place.refers != nil && value.text != "default" {
		value.text = fmt.aprintf("%s(%s)", purr_type(c, place.refers), value.text)
	}
	wrote(c, place.text if place.vector == nil else place.name[:max(strings.index_byte(place.name, 0), 0)])
	append(&c.f.whole, place.text)
	if value.name == "fields" {
		given := make(map[string]string)
		grids := 0
		for part in value.parts {
			part := part
			if is_grid(part.type) {
				grids += 1
				if part.effects || grids > 1 && strings.contains(part.text, place.text) {
					fail(
						c,
						node,
						"this grid can't be put in together with the rest",
						"set it by itself, after or before",
					)
					return
				}
			} else if !settled(part) {
				name := part.name
				part = keep(c, part)
				part.name = name
			}
			given[part.name] = part.text
		}
		// What makes a grid can still read the fields
		for grid in ([]bool{true, false}) {
			for f in place.type.fields {
				if f.name != "_" && is_grid(f.type) == grid {
					emit(c, "%s.%s = %s;", place.text, f.purr, given[f.purr] or_else zero_text(c, f.type))
				}
			}
		}
		return
	}
	// Purr can only set its fields
	if place.itself && place.type.kind == .Struct {
		if value.text != "default" do value = keep(c, value)
		for f in place.type.fields {
			if f.name != "_" {
				emit(
					c,
					"%s.%s = %s;",
					place.text,
					f.purr,
					zero_text(c, f.type) if value.text == "default" else fmt.tprintf("%s.%s", value.text, f.purr),
				)
			}
		}
		return
	}
	// A vector's number at a place known only now
	if place.name != "" && strings.contains_rune(place.name, 0) {
		cut_at := strings.index_byte(place.name, 0)
		vector, index := place.name[:cut_at], place.name[cut_at + 1:]
		t := place.vector
		p, e := purr_type(c, t), purr_type(c, t.elem)
		b: strings.Builder
		fmt.sbprintf(&b, "%s NAME(%s v, int i, %s x)\n{{\n    mut %s r = v;\n", p, p, e, p)
		// Its column, and the row in that
		if t.kind == .Matrix {
			comma := strings.index_byte(index, 0)
			column, row := index[:comma], index[comma + 1:]
			e = purr_type(c, t.elem)
			strings.builder_reset(&b)
			fmt.sbprintf(&b, "%s NAME(%s m, int c, int r, %s x)\n{{\n    mut %s to = m;\n", p, p, e, p)
			for k in 0 ..< t.count {
				for i in 0 ..< t.count {
					fmt.sbprintf(&b, "    if (c == %d && r == %d) to.c%d.%c = x;\n", k, i, k, AXES[i])
				}
			}
			strings.write_string(&b, "    return to;\n}")
			emit(
				c,
				"%s = %s(%s, %s, %s, %s);",
				vector,
				helper(c, fmt.aprintf("with_%s", p), strings.to_string(b)),
				vector,
				column,
				row,
				value.text,
			)
			return
		}
		for i in 0 ..< t.count do fmt.sbprintf(&b, "    if (i == %d) r.%c = x;\n", i, AXES[i])
		strings.write_string(&b, "    return r;\n}")
		emit(
			c,
			"%s = %s(%s, %s, %s);",
			vector,
			helper(c, fmt.aprintf("with_%s", p), strings.to_string(b)),
			vector,
			index,
			value.text,
		)
		return
	}
	emit(c, "%s = %s;", place.text, value.text)
}

@(private = "file")
lower_place :: proc(c: ^Compiler, e: ^ast.Expr) -> Operand {
	outer := c.f.target
	c.f.target = ast.unparen_expr(e)
	op := deref(lower_expr(c, e, nil))
	c.f.target = outer
	if op.mode == .Invalid do return op
	if op.mode != .Place {
		return fail(
			c,
			e,
			"this can't be changed here",
			"a parameter and a copy never change: take a pointer to change the caller's",
		)
	}
	if op.local != nil && op.local.read_only do return fail(c, e, "this can only be read here")
	op.at = len(c.f.writes)
	return op
}

@(private = "file")
is_blank :: proc(e: ^ast.Expr) -> bool {
	id, ok := e.derived_expr.(^ast.Ident)
	return ok && id.name == "_"
}

// Purr's fixed arrays keep a list as it's given, where all else takes a copy of it
@(private = "file")
shares :: proc(place: Operand) -> bool {
	return place.type != nil && holds_storage(place.type) && strings.has_suffix(place.text, "]")
}

lower_assign :: proc(c: ^Compiler, x: ^ast.Assign_Stmt) {
	if x.op.kind != .Eq {
		lower_op_assign(c, x)
		return
	}
	if len(x.rhs) == 1 && len(x.lhs) > 1 {
		places := make([]Operand, len(x.lhs))
		c.f.pin += 1
		for l, i in x.lhs {
			if !is_blank(l) {
				places[i] = lower_place(c, l)
				if places[i].mode == .Invalid {
					c.f.pin -= 1
					return
				}
			}
		}
		c.f.pin -= 1
		op := lower_multi(c, x.rhs[0])
		if op.mode == .Invalid do return
		for place in places {
			if key_changes(c, place, x) do return
		}
		if op.mode != .Tuple || len(op.parts) != len(x.lhs) {
			fail(c, x, fmt.aprintf("this gives %d values", len(op.parts) if op.mode == .Tuple else 1))
			return
		}
		values := make([]Operand, len(op.parts))
		for part, i in op.parts {
			if !is_blank(x.lhs[i]) {
				values[i] = convert(c, part, places[i].type, x)
				if values[i].mode == .Invalid || !may_copy(c, values[i], x) do return
				if !settled(values[i]) do values[i] = keep(c, values[i])
			}
		}
		assign_all(c, x, places, values)
		return
	}
	if len(x.lhs) == 1 {
		if is_blank(x.lhs[0]) {
			op := lower_expr(c, x.rhs[0], nil)
			if op.mode == .Tuple || op.mode == .Invalid do return
			discard(c, op)
			return
		}
		mark, temps := len(c.out.lines), c.f.temps
		place := lower_place(c, x.lhs[0])
		if place.mode == .Invalid do return
		middle := len(c.out.lines)
		if !shares(place) do c.f.copied = ast.unparen_expr(x.rhs[0])
		if lit, is := ast.unparen_expr(x.rhs[0]).derived_expr.(^ast.Comp_Lit);
		   is && place.itself && place.type.kind == .Struct && has_grid(place.type) {
			c.f.filled = lit
		}
		value := lower_as(c, x.rhs[0], place.type)
		c.f.filled = nil
		if value.mode == .Invalid do return
		if key_changes(c, place, x) do return
		if (len(c.out.lines) > middle || value.effects) && place.loose {
			// The place was worked out before those statements
			resize(&c.out.lines, mark)
			c.f.temps = temps
			c.f.pin += 1
			place = lower_place(c, x.lhs[0])
			c.f.pin -= 1
			if !shares(place) do c.f.copied = ast.unparen_expr(x.rhs[0])
			value = lower_as(c, x.rhs[0], place.type)
			if op_error(place, value) do return
		}
		// sim.clone of itself is another list: a pointer into the first is of no use then
		if value.text == place.text && value.mode == .Value && value.owned {
			value = keep(c, value, true)
		} else if value.text == place.text && len(place.lists) == 0 {
			// An element of a map is put there by it
			return
		}
		if value.effects && place.vector != nil do value = keep(c, value) // The vector is read after it
		if !may_copy(c, value, x.rhs[0]) do return
		assign(c, place, value, x)
		return
	}
	// a, b = b, a
	places, values := make([]Operand, len(x.lhs)), make([]Operand, len(x.lhs))
	c.f.pin += 1
	for l, i in x.lhs {
		if !is_blank(l) {
			places[i] = lower_place(c, l)
			if places[i].mode == .Invalid {
				c.f.pin -= 1
				return
			}
		}
	}
	c.f.pin -= 1
	pending := make([]Pending, len(x.rhs))
	for r, i in x.rhs do pending[i] = {r, places[i].type, !shares(places[i])}
	ops := lower_list(c, pending)
	for op, i in ops {
		for place in places {
			if key_changes(c, place, x) do return
		}
		values[i] = convert(c, op, places[i].type, x.rhs[i])
		if values[i].mode == .Invalid || !may_copy(c, values[i], x.rhs[i]) do return
	}
	for &v in values {
		if !settled(v) do v = keep(c, v)
	}
	assign_all(c, x, places, values)
}

@(private = "file")
assign_all :: proc(c: ^Compiler, x: ^ast.Assign_Stmt, places, values: []Operand) {
	for v, i in values {
		if !is_blank(x.lhs[i]) {
			if moved(c, places[i], x) do return
			assign(c, places[i], v, x)
		}
	}
}

@(private = "file")
lower_op_assign :: proc(c: ^Compiler, x: ^ast.Assign_Stmt) {
	kind: tokenizer.Token_Kind
	#partial switch x.op.kind {
	case .Add_Eq:
		kind = .Add
	case .Sub_Eq:
		kind = .Sub
	case .Mul_Eq:
		kind = .Mul
	case .Quo_Eq:
		kind = .Quo
	case .Mod_Eq:
		kind = .Mod
	case .Mod_Mod_Eq:
		kind = .Mod_Mod
	case .And_Eq:
		kind = .And
	case .Or_Eq:
		kind = .Or
	case .Xor_Eq:
		kind = .Xor
	case .And_Not_Eq:
		kind = .And_Not
	case .Shl_Eq:
		kind = .Shl
	case .Shr_Eq:
		kind = .Shr
	case .Cmp_And_Eq, .Cmp_Or_Eq:
		before := len(c.out.lines)
		place := lower_place(c, x.lhs[0])
		if place.mode == .Invalid do return
		if place.effects || len(c.out.lines) > before {
			fail(
				c,
				x.lhs[0],
				"Odin works this place out twice, to read it and to write it",
				"work the index out in a statement before",
			)
			return
		}
		mark := len(c.out.lines)
		value := lower_as(c, x.rhs[0], place.type)
		if value.mode == .Invalid do return
		if place.loose && (value.effects || len(c.out.lines) > mark) {
			fail(c, x, "what's on the right could change which place this is", "work it out in a statement before")
			return
		}
		inner := cut(c, mark)
		// It's put there whatever it comes to, and a map has it from then on
		if len(place.lists) > 0 {
			whole := temp_name(c)
			emit(c, "mut bool %s = %s;", whole, place.text)
			emit(c, "if (%s%s)", "" if x.op.kind == .Cmp_And_Eq else "!", whole)
			open(c)
			paste(c, inner, 1)
			emit(c, "%s = %s;", whole, value.text)
			close(c)
			value.text = whole
			assign(c, place, value, x)
			return
		}
		emit(c, "if (%s%s)", "" if x.op.kind == .Cmp_And_Eq else "!", place.text)
		open(c)
		paste(c, inner, 1)
		assign(c, place, value, x)
		close(c)
		return
	case:
		fail(c, x, fmt.aprintf("a simulation has no %s", x.op.text))
		return
	}
	mark, temps := len(c.out.lines), c.f.temps
	place := lower_place(c, x.lhs[0])
	if place.mode == .Invalid do return
	middle := len(c.out.lines)
	hint := place.type
	shifts := kind == .Shl || kind == .Shr
	if shifts && shifted_count(c, x.rhs[0]) do return
	if place.type.kind == .Matrix || place.type.kind == .Quaternion do hint = nil
	value := lower_expr(c, x.rhs[0], hint if !shifts else nil)
	if value.mode == .Tuple do value = convert(c, value, nil, x.rhs[0])
	if value.mode == .Invalid do return
	if key_changes(c, place, x) do return
	if (len(c.out.lines) > middle || value.effects) && place.loose {
		resize(&c.out.lines, mark)
		c.f.temps = temps
		c.f.pin += 1
		place = lower_place(c, x.lhs[0])
		c.f.pin -= 1
		value = lower_expr(c, x.rhs[0], hint if !shifts else nil)
		if value.mode == .Tuple do value = convert(c, value, nil, x.rhs[0])
		if op_error(place, value) do return
	}
	// What it changes is changed before the sum is made
	if value.effects do value = keep(c, convert(c, value, nil, x.rhs[0]))
	current := place
	current.mode = .Value
	result := binary(c, current, value, kind, x)
	if result.mode == .Invalid do return
	// `x += y` where that's what it comes to
	prefix := fmt.aprintf("(%s %s ", place.text, operator_text(kind))
	plain := kind == .Add || kind == .Sub || kind == .Mul || kind == .Quo
	if place.name == "" &&
	   plain &&
	   strings.has_prefix(result.text, prefix) &&
	   (place.type.kind == .Basic || is_vector(place.type)) {
		rest := result.text[len(prefix):len(result.text) - 1]
		if balanced(rest) {
			wrote(c, place.text)
			append(&c.f.whole, place.text)
			emit(c, "%s %s= %s;", place.text, operator_text(kind), rest)
			return
		}
	}
	result = convert(c, result, place.type, x)
	if result.mode == .Invalid do return
	assign(c, place, result, x)
}

@(private = "file")
balanced :: proc(s: string) -> bool {
	depth := 0
	for r in s {
		if r == '(' do depth += 1
		if r == ')' {
			depth -= 1
			if depth < 0 do return false
		}
	}
	return depth == 0
}

// ---------------------------------------------------------------------------------------------------------- if, switch

// A condition as text, whatever gives it
@(private = "file")
lower_condition :: proc(c: ^Compiler, e: ^ast.Expr) -> (text: string, ok: bool) {
	op := lower_expr(c, e, nil)
	if op.mode == .Tuple do op = convert(c, op, nil, e)
	if op.mode == .Invalid do return
	if op.mode == .Constant {
		b := op.value.(bool) or_return
		return "true" if b else "false", true
	}
	text = op.text
	return text, true
}

@(private = "file")
bare :: proc(cond: string) -> string {
	return(
		cond[1:len(cond) - 1] if len(cond) > 2 && cond[0] == '(' && cond[len(cond) - 1] == ')' && balanced(cond[1:len(cond) - 1]) else cond \
	)
}

@(private = "file")
lower_if :: proc(c: ^Compiler, x: ^ast.If_Stmt) {
	if lower_edit(c, x) do return
	lower_init(c, x.init)
	cond, ok := lower_condition(c, x.cond)
	if !ok do cond = "false"
	emit(c, "if (%s)", bare(cond))
	branch := len(c.f.writes)
	lower_block(c, x.body)
	if x.else_stmt == nil do return
	others := len(c.f.aside)
	put_aside(c, branch)
	defer take_back(c, others)
	mark := len(c.out.lines)
	if other, nested := x.else_stmt.derived_stmt.(^ast.If_Stmt); nested && other.label == nil {
		saved := c.out.pos
		c.out.pos = other.pos
		push_scope(c)
		lower_if(c, other)
		pop_scope(c)
		c.out.pos = saved
		attach_else(c, mark)
	} else {
		emit(c, "else")
		lower_block(c, x.else_stmt)
	}
}

put_aside :: proc(c: ^Compiler, since: int) {
	from := min(since, len(c.f.writes))
	append(&c.f.aside, ..c.f.writes[from:])
	resize(&c.f.writes, from)
}

take_back :: proc(c: ^Compiler, from: int) {
	append(&c.f.writes, ..c.f.aside[from:])
	resize(&c.f.aside, from)
}

// Makes the lines since `mark` what an `if` before them has as its else
@(private = "file")
attach_else :: proc(c: ^Compiler, mark: int) {
	lines := cut(c, mark)
	if len(lines) == 0 do return
	chain := strings.has_prefix(lines[0].text, "if (")
	for l, i in lines {
		if i > 0 &&
		   l.indent == lines[0].indent &&
		   l.text != "{" &&
		   l.text != "}" &&
		   !strings.has_prefix(l.text, "else") {
			chain = false
		}
	}
	if chain {
		lines[0].text = fmt.aprintf("else %s", lines[0].text)
		paste(c, lines)
		return
	}
	emit(c, "else")
	open(c)
	paste(c, lines, 1)
	close(c)
}

// if enemy, ok := sim.edit(world, id, Enemy); ok { ... }
@(private = "file")
lower_edit :: proc(c: ^Compiler, x: ^ast.If_Stmt) -> bool {
	if x.init == nil do return false
	v, is := x.init.derived_stmt.(^ast.Value_Decl)
	if !is || len(v.values) != 1 || !v.is_mutable do return false
	call, calls := ast.unparen_expr(v.values[0]).derived_expr.(^ast.Call_Expr)
	if !calls do return false
	d := decl_of(c, c.f.env.file, call.expr)
	if d == nil || !d.pkg.api || d.purr != "edit" do return false
	if len(v.names) != 2 {
		fail(c, x.init, "sim.edit gives the component and whether it's there")
		return true
	}

	bound: map[string]^Type
	params := params_of(c, d, nil)
	given, ok := arguments(c, call, d, params, &bound)
	if !ok do return true
	world, entity :=
		given[0][0].op, convert(c, given[1][0].op, type_of_decl(c, c.sim.scope["Entity"]), given[1][0].node)
	component := bound["C"]
	if op_error(world, entity) do return true
	if !is_component(component) {
		fail(c, given[2][0].node, fmt.aprintf("a %s isn't a component", component.odin))
		return true
	}
	if world.type.kind != .Pointer || world.local != nil && world.local.kind == .Parameter {
		fail(c, given[0][0].node, "sim.edit needs a `world: ^sim.World`")
		return true
	}

	if c.f.instance != nil do append(&c.f.instance.reaches, Reach{component, true})
	name_of :: proc(e: ^ast.Expr) -> ^ast.Ident {
		id, _ := e.derived_expr.(^ast.Ident)
		return id
	}
	it, found := name_of(v.names[0]), name_of(v.names[1])
	cond, _ := ast.unparen_expr(x.cond).derived_expr.(^ast.Ident)
	simple := cond != nil && cond.name == found.name
	// Only what's true with the component there can go before what's done with it; without it, the rest is never looked
	// at
	missing := false
	if u, is_not := ast.unparen_expr(x.cond).derived_expr.(^ast.Unary_Expr); is_not && u.op.kind == .Not {
		id, _ := ast.unparen_expr(u.expr).derived_expr.(^ast.Ident)
		missing = id != nil && id.name == found.name
	}
	if !simple && !missing {
		left := ast.unparen_expr(x.cond)
		for {
			both, is_both := left.derived_expr.(^ast.Binary_Expr)
			if !is_both || both.op.kind != .Cmp_And do break
			left = ast.unparen_expr(both.left)
		}
		id, _ := left.derived_expr.(^ast.Ident)
		if id == nil || id.name != found.name {
			fail(
				c,
				x.cond,
				"the test of sim.edit begins with whether the component is there",
				fmt.aprintf("`%s`, `!%s` or `%s && ...`", found.name, found.name, found.name),
			)
			return true
		}
	}
	there, gone := x.body, x.else_stmt
	if missing do there, gone = gone, there
	done := ""
	if gone != nil {
		done = temp_name(c)
		emit(c, "mut bool %s = false;", done)
	}
	name := fresh_name(c, it.name if it.name != "_" else "it")
	emit(c, "%s.Edit<%s>(%s, %s)", world.text, purr_type(c, component), entity.text, name)
	open(c)
	push_scope(c)
	here := pointer_to(c, component)
	if it.name != "_" {
		declare(c, {
			name = it.name,
			kind = .Pointer,
			type = here,
			place = {mode = .Place, type = here, text = name, reads = true},
			offset = it.pos.offset,
			file = c.f.env.file,
		})
	}
	if found.name != "_" {
		declare(c, {
			name   = found.name,
			kind   = .Constant,
			type   = c.basic[.Bool],
			place  = literal(c, true, c.basic[.Bool], found),
			offset = found.pos.offset,
			file   = c.f.env.file,
		})
	}
	branch := len(c.f.writes)
	if simple || missing {
		if done != "" do emit(c, "%s = true;", done)
		if there != nil do lower_scope(c, stmts_of(there))
	} else {
		text, fine := lower_condition(c, x.cond)
		branch = len(c.f.writes)
		if fine {
			emit(c, "if (%s)", bare(text))
			open(c)
			if done != "" do emit(c, "%s = true;", done)
			lower_scope(c, stmts_of(there))
			close(c)
		}
	}
	pop_scope(c)
	close(c)
	others := len(c.f.aside)
	put_aside(c, branch)
	defer take_back(c, others)
	if gone != nil {
		push_scope(c)
		if found.name != "_" {
			declare(c, {
				name   = found.name,
				kind   = .Constant,
				type   = c.basic[.Bool],
				place  = literal(c, false, c.basic[.Bool], found),
				offset = found.pos.offset,
				file   = c.f.env.file,
			})
		}
		if !simple && !missing && found.name != "_" && mentions(gone, found.name) {
			fail(
				c,
				gone,
				fmt.aprintf("whether %s is true isn't known in this else", found.name),
				"test it alone in the `if`, and the rest inside",
			)
		}
		emit(c, "if (!%s)", done)
		lower_block(c, gone)
		pop_scope(c)
	}
	return true
}

mentions :: proc(s: ^ast.Node, name: string) -> bool {
	Look :: struct {
		name:  string,
		found: bool,
	}
	look := Look{name, false}
	v := ast.Visitor {
		data = &look,
		visit = proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
			if node == nil do return nil
			look := (^Look)(v.data)
			if id, ok := node.derived.(^ast.Ident); ok && id.name == look.name do look.found = true
			return v
		},
	}
	ast.walk(&v, s)
	return look.found
}

@(private = "file")
clauses_of :: proc(body: ^ast.Stmt) -> []^ast.Case_Clause {
	result: [dynamic]^ast.Case_Clause
	if b, ok := body.derived_stmt.(^ast.Block_Stmt); ok {
		for s in b.stmts {
			if clause, is := s.derived_stmt.(^ast.Case_Clause); is do append(&result, clause)
		}
	}
	return result[:]
}

@(private = "file")
lower_clause :: proc(c: ^Compiler, clause: ^ast.Case_Clause, clauses: []^ast.Case_Clause, done := "") {
	c.f.next_clause = nil
	for other, i in clauses {
		if other == clause && i + 1 < len(clauses) do c.f.next_clause = clauses[i + 1]
	}
	saved_defers, saved_scopes, saved_types := c.f.clause_defers, c.f.clause_scopes, c.f.clause_types
	c.f.clause_defers, c.f.clause_scopes, c.f.clause_types = len(c.f.defers), len(c.f.scopes), c.f.env.types
	branch := len(c.f.writes)
	open(c)
	if done != "" do emit(c, "%s = true;", done)
	lower_scope(c, clause.body)
	close(c)
	put_aside(c, branch)
	c.f.clause_defers, c.f.clause_scopes, c.f.clause_types = saved_defers, saved_scopes, saved_types
}

// A switch is a chain of ifs: Odin leaves it by itself after each case
@(private = "file")
lower_switch :: proc(c: ^Compiler, x: ^ast.Switch_Stmt) {
	saved_next, saved_clauses := c.f.next_clause, c.f.clauses
	others := len(c.f.aside)
	defer {
		c.f.next_clause = saved_next
		c.f.clauses = saved_clauses
		take_back(c, others)
	}
	begin_target(c, x.label, false, true)
	defer end_target(c)
	push_scope(c)
	defer pop_scope(c)
	lower_init(c, x.init)
	subject: Operand
	if x.cond != nil {
		subject = lower_expr(c, x.cond, nil)
		if subject.mode == .Tuple do subject = convert(c, subject, nil, x.cond)
		if subject.mode == .Constant || subject.mode == .Value || subject.mode == .Place {
			subject = convert(c, subject, nil, x.cond)
		}
		if subject.mode == .Invalid do return
		subject = read_from(c, subject)
		if !settled(subject) do subject = keep(c, subject)
	}
	clauses := clauses_of(x.body)
	c.f.clauses = clauses
	default: ^ast.Case_Clause
	tests: [dynamic]^ast.Case_Clause
	for clause in clauses {
		if len(clause.list) == 0 {
			default = clause
		} else {
			append(&tests, clause)
		}
	}

	chain :: proc(
		c: ^Compiler,
		x: ^ast.Switch_Stmt,
		subject: Operand,
		tests: []^ast.Case_Clause,
		default: ^ast.Case_Clause,
		done := "",
	) {
		if len(tests) == 0 {
			if default != nil do lower_clause(c, default, c.f.clauses)
			return
		}
		clause := tests[0]
		c.out.pos = clause.pos
		text: strings.Builder
		start := len(c.out.lines)
		for e, i in clause.list {
			mark := len(c.out.lines)
			one := case_test(c, subject, x.cond != nil, e)
			if one == "" do return
			if len(c.out.lines) > mark && i > 0 {
				fail(c, e, "work this out before the switch")
				return
			}
			fmt.sbprintf(&text, "%s%s", " || " if i > 0 else "", one)
		}
		_ = start
		emit(c, "if (%s)", bare(strings.to_string(text)) if len(clause.list) == 1 else strings.to_string(text))
		lower_clause(c, clause, c.f.clauses, done)
		if len(tests) == 1 && default == nil do return
		if len(tests) == 1 {
			emit(c, "else")
			lower_clause(c, default, c.f.clauses)
			return
		}
		mark := len(c.out.lines)
		chain(c, x, subject, tests[1:], default, done)
		attach_else(c, mark)
	}
	// Cheetah's compiler has ended without a word at some three hundred, each inside the one before for it
	LONGEST :: 100
	if len(tests) <= LONGEST {
		chain(c, x, subject, tests[:], default)
		return
	}
	done := temp_name(c)
	emit(c, "mut bool %s = false;", done)
	for from := 0; from < len(tests); from += LONGEST {
		to := min(from + LONGEST, len(tests))
		if from > 0 {
			emit(c, "if (!%s)", done)
			open(c)
		}
		chain(c, x, subject, tests[from:to], default if to == len(tests) else nil, done)
		if from > 0 do close(c)
	}
}

@(private = "file")
case_test :: proc(c: ^Compiler, subject: Operand, has_subject: bool, e: ^ast.Expr) -> string {
	if !has_subject {
		text, ok := lower_condition(c, e)
		return text if ok else ""
	}
	CHANGED :: "this changes what the switch is about"
	subject := subject
	subject.at = len(c.f.writes) // The cases before have been looked at, and what they do is done when they're left
	if r, is := ast.unparen_expr(e).derived_expr.(^ast.Binary_Expr);
	   is && (r.op.kind == .Range_Half || r.op.kind == .Range_Full || r.op.kind == .Ellipsis) {
		both := [2]Pending{{r.left, subject.type, false}, {r.right, subject.type, false}}
		ends := lower_list(c, both[:])
		low, high := convert(c, ends[0], subject.type, r.left), convert(c, ends[1], subject.type, r.right)
		if op_error(low, high) || !seen_as_it_was(c, subject, e, CHANGED) do return ""
		ends[0], ends[1] = low, high
		once(c, ends[:]) // Both are worked out, wherever it is
		low, high = ends[0], ends[1]
		a := binary(c, subject, low, .Gt_Eq, e)
		b := binary(c, subject, high, .Lt if r.op.kind == .Range_Half else .Lt_Eq, e)
		if op_error(a, b) do return ""
		return fmt.aprintf("(%s && %s)", text_of(c, a), text_of(c, b))
	}
	value := lower_expr(c, e, subject.type)
	if value.mode == .Tuple do value = convert(c, value, nil, e)
	if value.mode == .Invalid || !seen_as_it_was(c, subject, e, CHANGED) do return ""
	test := binary(c, subject, value, .Cmp_Eq, e)
	return text_of(c, test) if test.mode != .Invalid else ""
}

@(private = "file")
lower_type_switch :: proc(c: ^Compiler, x: ^ast.Type_Switch_Stmt) {
	saved_next, saved_clauses := c.f.next_clause, c.f.clauses
	defer {
		c.f.next_clause = saved_next
		c.f.clauses = saved_clauses
	}
	tag, is := x.tag.derived_stmt.(^ast.Assign_Stmt)
	if !is || len(tag.lhs) != 1 || len(tag.rhs) != 1 {
		fail(c, x, "write `switch v in value`")
		return
	}
	name := tag.lhs[0]
	by_place := false
	if u, ref := name.derived_expr.(^ast.Unary_Expr); ref {
		name = u.expr
		by_place = true
	}
	ident, _ := name.derived_expr.(^ast.Ident)
	begin_target(c, x.label, false, true)
	defer end_target(c)
	push_scope(c)
	defer pop_scope(c)
	c.f.pin += 1
	of := deref(lower_expr(c, tag.rhs[0], nil))
	c.f.pin -= 1
	if of.mode == .Tuple do of = convert(c, of, nil, tag.rhs[0])
	if of.mode == .Invalid do return
	maybe := of.type.kind == .Maybe
	if of.type.kind != .Union && !maybe {
		fail(c, tag.rhs[0], fmt.aprintf("a %s holds one type only", of.type.odin))
		return
	}
	if by_place && maybe {
		fail(
			c,
			tag.rhs[0],
			fmt.aprintf("what a %s holds has no place of its own", of.type.odin),
			"`if v, ok := m.?; ok { ...; m = v }` changes it",
		)
		return
	}
	if by_place && of.mode != .Place {
		fail(c, tag.rhs[0], "this can't be changed here")
		return
	}
	whole := of
	if !by_place && !settled(of) do of = keep(c, of)
	clauses := clauses_of(x.body)
	c.f.clauses = nil
	c.f.next_clause = nil
	first := true
	default: ^ast.Case_Clause
	others := len(c.f.aside)
	defer take_back(c, others)
	body :: proc(
		c: ^Compiler,
		clause: ^ast.Case_Clause,
		ident: ^ast.Ident,
		whole, of: Operand,
		variant: int,
		by_place: bool,
	) {
		branch, logged := len(c.f.writes), len(c.f.log)
		defer put_aside(c, branch)
		type := of.type
		open(c)
		push_scope(c)
		if ident != nil && ident.name != "_" {
			value := of
			value.lists = make([]string, len(of.lists) + 1)
			copy(value.lists, of.lists)
			value.lists[len(of.lists)] = of.text // Another value in the union leaves this one behind
			if variant > 0 && of.type.kind == .Union {
				value.type = of.type.results[variant - 1]
				value.text = fmt.aprintf("%s.v%d", of.text, variant)
			}
			if variant > 0 && of.type.kind == .Maybe {
				value.type = of.type.elem
				value.text = fmt.aprintf("%s!", of.text)
				if starts_set(c, value.type) {
					value.text = fmt.aprintf("(%s != null ? %s : %s)", of.text, value.text, zero_text(c, value.type))
				}
			}
			local := Local {
				name       = ident.name,
				type       = value.type,
				text       = value.text,
				offset     = ident.pos.offset,
				file       = c.f.env.file,
				any_offset = true,
			}
			type = value.type
			if by_place {
				local.kind = .Pointer
				local.place = value
			} else {
				local.kind = .Parameter
			}
			declare(c, local)
		}
		lower_scope(c, clause.body)
		pop_scope(c)
		close(c)
		if ident == nil || by_place || whole.mode != .Place || !holds_storage(type) do return
		for w in c.f.log[logged:] {
			if overlap(w, whole.text) {
				fail(
					c,
					ident,
					fmt.aprintf("this has the memory of %s's own lists, which a case changes", readable(whole.text)),
					"`switch &v in value` names the value itself",
				)
				return
			}
		}
	}
	for clause in clauses {
		c.out.pos = clause.pos
		if len(clause.list) == 0 {
			default = clause
			continue
		}
		test: strings.Builder
		variant := 0
		for e, i in clause.list {
			at := -1
			if id, named := e.derived_expr.(^ast.Ident); named && id.name == "nil" {
				at = 0
			} else {
				t := need_type(c, c.f.env, e)
				if is_invalid(t) do return
				if maybe && t == of.type.elem do at = 1
				for v, k in of.type.results {
					if v == t do at = k + 1
				}
			}
			if at < 0 {
				fail(c, e, fmt.aprintf("a %s never holds this", of.type.odin))
				return
			}
			if len(clause.list) == 1 do variant = at
			if maybe {
				fmt.sbprintf(&test, "%s%s %s null", " || " if i > 0 else "", of.text, "!=" if at > 0 else "==")
			} else {
				fmt.sbprintf(&test, "%s%s.tag == %d", " || " if i > 0 else "", of.text, at)
			}
		}
		emit(c, "%sif (%s)", "" if first else "else ", strings.to_string(test))
		first = false
		body(c, clause, ident, whole, of, variant, by_place)
	}
	if default != nil {
		if !first do emit(c, "else")
		body(c, default, ident, whole, of, 0, by_place)
	}
}

// --------------------------------------------------------------------------------------------------------------- loops

@(private = "file")
lower_for :: proc(c: ^Compiler, x: ^ast.For_Stmt) {
	push_scope(c)
	defer pop_scope(c)
	lower_init(c, x.init)
	writes, uses, made, logged := len(c.f.writes), len(c.f.uses), c.f.made, len(c.f.log)
	defer check_loop(c, writes, uses, made)
	mark := len(c.out.lines)
	_ = logged
	cond, ok := "", true
	if x.cond != nil do cond, ok = lower_condition(c, x.cond)
	if !ok do return
	before := cut(c, mark)
	post: []Line
	if x.post != nil {
		lower_stmt(c, x.post)
		post = cut(c, mark)
	}
	simple := len(post) == 0 || len(post) == 1 && strings.has_suffix(post[0].text, ";")
	if len(before) == 0 && simple {
		switch {
		case len(post) == 1:
			emit(c, "for (; %s; %s)", bare(cond) if cond != "" else "true", strings.trim_suffix(post[0].text, ";"))
		case:
			emit(c, "while (%s)", bare(cond) if cond != "" else "true")
		}
		open(c)
	} else {
		again := ""
		if len(post) > 0 {
			again = temp_name(c)
			emit(c, "mut bool %s = false;", again)
		}
		emit(c, "while (true)")
		open(c)
		if len(post) > 0 {
			emit(c, "if (%s)", again)
			open(c)
			paste(c, post, 2)
			close(c)
			emit(c, "%s = true;", again)
		}
		paste(c, before, 1)
		if cond != "" do emit(c, "if (!%s) break;", cond)
	}
	begin_target(c, x.label, true)
	lower_scope(c, stmts_of(x.body))
	c.out.indent -= 1
	emit(c, "}")
	end_target(c)
}

@(private = "file")
loop_variable :: proc(c: ^Compiler, e: ^ast.Expr, type: ^Type, text: string, narrow_text := "") {
	ident, ok := e.derived_expr.(^ast.Ident)
	if !ok {
		fail(c, e, "a name goes here")
		return
	}
	if ident.name == "_" do return
	cross_check(c, ident, type)
	declare(c, {
		name   = ident.name,
		kind   = .Parameter,
		type   = type,
		text   = text,
		narrow = narrow_text,
		offset = ident.pos.offset,
		file   = c.f.env.file,
	})
}

@(private = "file")
lower_range :: proc(
	c: ^Compiler,
	x: ^ast.Node,
	label: ^ast.Expr,
	vals: []^ast.Expr,
	looped: ^ast.Expr,
	body: ^ast.Stmt,
	reverse: bool,
	init: ^ast.Stmt,
) {
	push_scope(c)
	defer pop_scope(c)
	lower_init(c, init)
	writes, uses, made, logged, whole := len(c.f.writes), len(c.f.uses), c.f.made, len(c.f.log), len(c.f.whole)
	defer check_loop(c, writes, uses, made)
	by_place := false
	first, second: ^ast.Expr
	if len(vals) > 0 do first = vals[0]
	if len(vals) > 1 do second = vals[1]
	if len(vals) > 2 {
		fail(c, vals[2], "a loop has two variables at most")
		return
	}
	if first != nil {
		if u, ref := first.derived_expr.(^ast.Unary_Expr); ref {
			by_place = true
			first = u.expr
		}
	}
	if first != nil && is_blank(first) do first = nil
	if second != nil && is_blank(second) do second = nil
	name_for :: proc(c: ^Compiler, e: ^ast.Expr, other: string) -> string {
		if e != nil {
			if id, ok := e.derived_expr.(^ast.Ident); ok do return fresh_name(c, id.name)
		}
		return fresh_name(c, other)
	}
	// The loop goes on with the memory it began with, wherever the body puts another list
	still_there :: proc(c: ^Compiler, of: Operand, node: ^ast.Node, writes: int) {
		base := of
		base.at = writes
		if of.name == "slice" && of.type.kind != .Array && of.type.kind != .Enum_Array {
			base.lists = one_more(of.lists, of.text)
		}
		for w in c.f.writes[min(writes, len(c.f.writes)):] {
			for list in base.lists {
				if replaces(w, list) {
					fail(
						c,
						node,
						fmt.aprintf(
							"the loop changes %s, and Odin goes on with what was there when it began",
							readable(list),
						),
						"loop over the list itself, `for x in list`, or over a sim.clone of it",
					)
					return
				}
			}
		}
	}
	// The body, with its brace open already
	run :: proc(c: ^Compiler, label: ^ast.Expr, body: ^ast.Stmt) {
		begin_target(c, label, true)
		lower_scope(c, stmts_of(body))
		c.out.indent -= 1
		emit(c, "}")
		end_target(c)
	}
	over := ast.unparen_expr(looped)

	// for i in a ..< b
	if r, is := over.derived_expr.(^ast.Binary_Expr);
	   is && (r.op.kind == .Range_Half || r.op.kind == .Range_Full || r.op.kind == .Ellipsis) {
		lower_range_of_numbers(c, x, label, first, second, r, body, reverse)
		return
	}
	// for row in sim.parallel(rows)
	word := "foreach"
	source := over
	if call, is := over.derived_expr.(^ast.Call_Expr); is {
		if d := decl_of(c, c.f.env.file, call.expr);
		   d != nil && d.pkg.api && (d.purr == "parallel" || d.purr == "indexed" || d.purr == "parallel_places") {
			if d.purr == "parallel_places" {
				if by_place || reverse || second != nil {
					fail(
						c,
						x,
						fmt.aprintf("sim.%s gives places, in no order", d.name),
						fmt.aprintf("`for i in sim.%s(list)`", d.name),
					)
					return
				}
				places := lower_places(c, call, d)
				if places.mode == .Invalid do return
				name := name_for(c, first, "i")
				emit(c, "parallel (var %s in %s)", name, places.text)
				open(c)
				if first != nil do loop_variable(c, first, places.type.elem, name)
				run(c, label, body)
				return
			}
			word = "parallel" if d.purr == "parallel" else "indexed foreach"
			source = call.args[0]
		}
	}
	mark := len(c.out.lines)
	c.f.pin += 1
	of := deref(lower_expr(c, source, nil))
	c.f.pin -= 1
	if of.mode == .Invalid do return
	if of.mode == .Query {
		if second != nil {
			fail(c, second, "a query's rows have no numbers")
			return
		}
		if reverse {
			fail(c, x, "a query has no last row to begin with")
			return
		}
		name := name_for(c, first, "row")
		if by_place {
			fail(
				c,
				x,
				"a query's row is no variable of its own",
				"a component it can change is a pointer in the row's struct",
			)
			return
		}
		emit(c, "%s (var %s in %s)", word, name, of.text)
		if first != nil {
			id := first.derived_expr.(^ast.Ident)
			declare(c, {
				name   = id.name,
				kind   = .Row,
				type   = of.row.type,
				text   = name,
				row    = of.row,
				asked  = of.local.asked if of.local != nil else nil,
				offset = id.pos.offset,
				file   = c.f.env.file,
			})
		}
		open(c)
		run(c, label, body)
		return
	}
	if word != "foreach" {
		fail(c, x, "only a query's rows can be looped over this way")
		return
	}

	// for x, ok in next(&it)
	if of.mode == .Tuple {
		if by_place || reverse {
			fail(c, x, "what a procedure gives is a value of its own")
			return
		}
		n := len(of.parts)
		if n < 2 || !is_bool(of.parts[n - 1].type) {
			fail(c, over, "a loop over a procedure needs it to say whether there is more")
			return
		}
		resize(&c.out.lines, mark) // Again for each turn: what it lowered to above was only to know its type
		emit(c, "while (true)")
		open(c)
		of = lower_expr(c, over, nil)
		if of.mode == .Invalid do return
		emit(c, "if (!%s) break;", of.parts[n - 1].text)
		if first != nil do loop_variable(c, first, of.parts[0].type, of.parts[0].text)
		if second != nil do loop_variable(c, second, of.parts[1].type, of.parts[1].text)
		run(c, label, body)
		return
	}
	if of.mode == .Type {
		if of.type.kind != .Enum {
			fail(c, over, "only an enum's values can be looped over")
			return
		}
		values := of.type.values
		p := purr_type(c, of.type)
		i := fresh_name(c, "i")
		contiguous := true
		for v, k in values {
			if v.value != values[0].value + i128(k) do contiguous = false
		}
		if len(values) == 0 do return
		if reverse {
			emit(c, "for (mut int %s = %d; %s >= 0; %s -= 1)", i, len(values) - 1, i, i)
		} else {
			emit(c, "for (mut int %s = 0; %s < %d; %s += 1)", i, i, len(values), i)
		}
		open(c)
		text := i
		if !contiguous {
			b: strings.Builder
			fmt.sbprintf(&b, "int NAME(int i)\n{{\n")
			for v, k in values do fmt.sbprintf(&b, "    if (i == %d) return %s;\n", k, integer_text(v.value, false))
			strings.write_string(&b, "    return 0;\n}")
			text = fmt.aprintf("%s(%s)", helper(c, fmt.aprintf("nth_%s", identifier(p)), strings.to_string(b)), i)
		} else if values[0].value != 0 {
			text = fmt.aprintf("(%s + %s)", i, integer_text(values[0].value, false))
		}
		if first != nil {
			kept := name_for(c, first, "value")
			emit(c, "%s %s = %s(%s);", p, kept, p, text)
			loop_variable(c, first, of.type, kept)
		}
		if second != nil do loop_variable(c, second, c.basic[.Int], fmt.aprintf("long(%s)", i), i)
		run(c, label, body)
		return
	}
	of = convert(c, of, nil, over) if of.mode != .Place else of
	if of.mode == .Invalid do return
	if of.mode == .Value && !settled(of) && of.type.kind != .Slice {
		of = keep(c, of, true)
	} else {
		of = typed(c, of)
	}
	if by_place && of.mode != .Place {
		fail(c, x, "this can't be changed here")
		return
	}

	#partial switch of.type.kind {
	case .Array, .Enum_Array, .Dynamic, .Slice:
		i := fresh_name(c, "i") if second == nil || of.type.kind == .Enum_Array else name_for(c, second, "i")
		count :=
			fmt.aprintf("%d", of.type.count) if of.type.kind == .Array || of.type.kind == .Enum_Array else fmt.aprintf("%s.count", of.text)
		if reverse {
			emit(c, "for (mut int %s = %s - 1; %s >= 0; %s -= 1)", i, count, i, i)
		} else {
			emit(c, "for (mut int %s = 0; %s < %s; %s += 1)", i, i, count, i)
		}
		open(c)
		check := hold_place(c) if reverse && of.type.kind == .Dynamic else 0
		element := of
		element.type = of.type.elem
		element.indexed = true
		element.reads = true
		element.name = ""
		element.text = element_text(c, of, i)
		if by_place && is_vector(of.type) {
			element.name = fmt.aprintf("%s\x00%s", of.text, i)
			element.vector = of.type
		}
		if first != nil {
			id := first.derived_expr.(^ast.Ident)
			if by_place {
				cross_check(c, id, element.type)
				element.mode = .Place
				if of.type.kind == .Dynamic do element.lists = one_more(of.lists, of.text)
				declare(c, {
					name   = id.name,
					kind   = .Pointer,
					type   = element.type,
					place  = element,
					offset = id.pos.offset,
					file   = c.f.env.file,
				})
			} else {
				kept := name_for(c, first, "value")
				emit(c, "%s %s = %s;", declares(c, element.type), kept, element.text)
				loop_variable(c, first, element.type, kept)
			}
		}
		if second != nil {
			if of.type.kind == .Enum_Array {
				p := purr_type(c, of.type.map_key)
				loop_variable(
					c,
					second,
					of.type.map_key,
					fmt.aprintf("%s(%s)", p, i) if of.type.low == 0 else fmt.aprintf("%s(%s + %s)", p, i, integer_text(of.type.low, false)),
				)
			} else {
				loop_variable(c, second, c.basic[.Int], fmt.aprintf("long(%s)", i), i)
			}
		}
		run(c, label, body)
		if of.mode == .Place do still_there(c, of, over, writes)
		// With more than one taken out in a turn, Odin goes on with what's left in the memory behind the list's end
		if check > 0 {
			for w in c.f.log[logged:] {
				if replaces(w, of.text) {
					fill_place(
						c,
						check,
						fmt.aprintf(
							`Debug.Assert(%s < %s, "a #reverse loop came to an element that isn't there any more: a turn took more than one out");`,
							i,
							count,
						),
					)
					break
				}
			}
		}
		if !by_place && first != nil do shared_in_loop(c, of, logged, first)
	case .Map:
		if reverse {
			fail(c, x, "a map has no order to go back by")
			return
		}
		pair := fresh_name(c, "pair")
		keys := hold_place(c)
		emit(c, "foreach (var %s in %s)", pair, of.text)
		open(c)
		check := hold_place(c)
		if first != nil do loop_variable(c, first, of.type.map_key, fmt.aprintf("%s.key", pair))
		if second != nil {
			value := second
			if u, ref := second.derived_expr.(^ast.Unary_Expr); ref {
				id := u.expr.derived_expr.(^ast.Ident)
				place := of
				place.type, place.text, place.indexed = of.type.elem, fmt.aprintf("%s[%s.key]", of.text, pair), true
				place.lists = one_more(of.lists, of.text)
				declare(c, {
					name   = id.name,
					kind   = .Pointer,
					type   = of.type.elem,
					place  = place,
					offset = id.pos.offset,
					file   = c.f.env.file,
				})
			} else {
				loop_variable(c, value, of.type.elem, fmt.aprintf("%s.value", pair))
			}
		}
		run(c, label, body)
		// An element that's taken out and put back may come again or not: whether that happens is looked at while it
		// runs
		taken, put := false, false
		for w in c.f.log[logged:] {
			at_key, inside := element_of(w, of.text)
			put |= inside && at_key == fmt.tprintf("%s.key", pair)
			taken |= !inside && replaces(w, of.text)
		}
		if taken && put {
			seen := intern(c, {
				kind    = .Map,
				map_key = of.type.map_key,
				elem    = c.basic[.Bool],
				key     = fmt.aprintf("map[%s]bool", of.type.map_key.key),
				odin    = fmt.aprintf("map[%s]bool", of.type.map_key.odin),
			})
			name := fresh_name(c, "seen")
			fill_place(c, keys, fmt.aprintf("mut %s %s = %s;", purr_type(c, seen), name, zero_text(c, seen)))
			fill_place(
				c,
				check,
				fmt.aprintf(
					`Debug.Assert(!%s.Has(%s.key), "a loop over a map came to a key again that it had taken out and put there anew"); %s[%s.key] = true;`,
					name,
					pair,
					name,
					pair,
				),
			)
		}
		if of.mode == .Place do still_there(c, of, over, writes)
		// Taking elements out is the same in both. One more is met by the loop or not, by where Odin puts it
		key := first.derived_expr.(^ast.Ident).name if first != nil else ""
		added: for w in c.f.writes[min(writes, len(c.f.writes)):] {
			for other in c.f.whole[whole:] {
				if w == other {
					at_key, inside := element_of(w, of.text)
					inside &&= at_key != fmt.tprintf("%s.key", pair)
					if replaces(w, of.text) || inside {
						fail(
							c,
							over,
							fmt.aprintf(
								"the loop puts something in %s, which it may come to or not",
								readable(of.text),
							),
							fmt.aprintf(
								"collect what's new in a list, and put it there after the loop%s",
								fmt.aprintf("; `for %s, &value in` changes what's there", key) if key != "" else "",
							),
						)
						break added
					}
				}
			}
		}
		if second != nil {
			if _, ref := second.derived_expr.(^ast.Unary_Expr); !ref do shared_in_loop(c, of, logged, second)
		}
	case .Bit_Set:
		p := purr_type(c, of.type.elem)
		name := name_for(c, first, "value")
		if !settled(of) do of = keep(c, of) // As it was when the loop began
		if by_place || second != nil || reverse {
			fail(c, x, "a bit_set gives its values one after another, and no more")
			return
		}
		emit(c, "for (mut int %s = 0; %s < %d; %s += 1)", name, name, of.type.count, name)
		open(c)
		wide := wide_set(of.type)
		// A bit that's no value of the enum is passed over
		if mask := set_mask(of.type); mask != 1 << uint(of.type.count) - 1 {
			of.text = fmt.aprintf("(%s & %s)", of.text, literal(c, mask, of.type, over).text)
		}
		emit(c, "if ((%s & (%s << %s)) == %s) continue;", of.text, "1L" if wide else "1", name, "0L" if wide else "0")
		if first != nil do loop_variable(c, first, of.type.elem, fmt.aprintf("%s(%s)", p, name))
		run(c, label, body)
	case .Basic:
		if !is_string(of.type) {
			fail(c, over, fmt.aprintf("a %s can't be looped over", of.type.odin))
			return
		}
		if second != nil {
			fail(c, second, "Odin counts a text's bytes here, and a match counts characters", "count them yourself")
			return
		}
		if reverse {
			fail(c, x, "a simulation reads text from its start")
			return
		}
		name := name_for(c, first, "letter")
		emit(c, "foreach (var %s in %s)", name, of.text)
		open(c)
		if first != nil do loop_variable(c, first, c.basic[.Rune], name)
		run(c, label, body)
	case:
		fail(c, over, fmt.aprintf("a %s can't be looped over", of.type.odin))
	}
}

// `for x in list`: x has the memory of the element's own lists, so a change to those is seen in it
@(private = "file")
shared_in_loop :: proc(c: ^Compiler, of: Operand, logged: int, node: ^ast.Node) {
	if of.type.elem == nil || !holds_storage(of.type.elem) do return
	for w in c.f.log[logged:] {
		if overlap(w, of.text) {
			fail(
				c,
				node,
				fmt.aprintf("this has the memory of %s's own lists, which the loop changes", readable(of.text)),
				"loop over the elements themselves, `for &x in list`",
			)
			return
		}
	}
}

@(private = "file")
lower_range_of_numbers :: proc(
	c: ^Compiler,
	x: ^ast.Node,
	label: ^ast.Expr,
	first, second: ^ast.Expr,
	r: ^ast.Binary_Expr,
	body: ^ast.Stmt,
	reverse: bool,
) {
	low := lower_expr(c, r.left, nil)
	mark := len(c.out.lines)
	high := lower_expr(c, r.right, nil)
	if len(c.out.lines) > mark && !reverse && high.mode != .Invalid {
		fail(c, r.right, "Odin works this out again before every turn: put it in a variable first")
		return
	}
	if low.mode == .Tuple do low = convert(c, low, nil, r.left)
	if high.mode == .Tuple do high = convert(c, high, nil, r.right)
	if op_error(low, high) do return
	type := low.type if !is_untyped(low.type) else high.type
	type = default_type(c, type)
	low, high = convert(c, low, type, r.left), convert(c, high, type, r.right)
	if op_error(low, high) do return
	full := r.op.kind != .Range_Half
	if type.kind == .Enum {
		i := fresh_name(c, "i")
		p := purr_type(c, type)
		if low.mode != .Constant && !settled(low) do low = keep(c, low)
		if reverse {
			emit(
				c,
				"for (mut int %s = int(%s)%s; %s >= int(%s); %s -= 1)",
				i,
				high.text,
				"" if full else " - 1",
				i,
				low.text,
				i,
			)
		} else {
			emit(
				c,
				"for (mut int %s = int(%s); %s %s int(%s)%s; %s += 1)",
				i,
				low.text,
				i,
				"<=" if full else "<",
				high.text,
				fmt.aprintf(" && %s >= int(%s)", i, low.text) if full else "",
				i,
			)
		}
		open(c)
		if first != nil do loop_variable(c, first, type, fmt.aprintf("%s(%s)", p, i))
	} else {
		if !is_integer(type) {
			fail(c, r, "a range counts whole numbers")
			return
		}
		if is_unsigned64(type) {
			fail(c, r, "a simulation counts no loop in u64", "count in an int")
			return
		}
		name := fresh_name(c, first.derived_expr.(^ast.Ident).name if first != nil else "i")
		lt, ht := low.text, high.text
		p := purr_type(c, type) if !is_basic(type, .U8) else "int"
		small := fits_int(low) && fits_int(high)
		narrow_loop := type.basic == .Int && type.purr == "" && small
		if narrow_loop {
			p = "int"
			lt = low.narrow if low.narrow != "" else integer_text(low.value.(i128), false)
			ht = high.narrow if high.narrow != "" else integer_text(high.value.(i128), false)
		}
		one := "1L" if p == "long" else "1"
		if is_basic(type, .U8) {
			lt, ht = fmt.aprintf("int(%s)", lt), fmt.aprintf("int(%s)", ht)
		}
		if reverse {
			if !settled(low) {
				kept := low
				kept.text = lt
				if narrow_loop do kept.type = c.basic[.I32]
				lt = keep(c, kept).text
			}
			emit(
				c,
				"for (mut %s %s = %s%s; %s >= %s; %s -= %s)",
				p,
				name,
				ht,
				"" if full else fmt.aprintf(" - %s", one),
				name,
				lt,
				name,
				one,
			)
		} else {
			// To the last number there is, one more is the first there is: the loop ends there as Odin's does
			guard := ""
			most := i128(max(i64)) if p == "long" else i128(max(i32))
			if end, known := high.value.(i128);
			   full &&
			   !(type.basic != .Int && type.basic != .I32 && type.basic != .I64) &&
			   !(high.mode == .Constant && known && end < most) {
				if low.mode != .Constant {
					kept := low
					kept.text = lt
					if narrow_loop do kept.type = c.basic[.I32]
					lt = keep(c, kept).text
				}
				guard = fmt.aprintf(" && %s >= %s", name, lt)
			}
			// Odin works the end out again before each turn, and so does this
			emit(
				c,
				"for (mut %s %s = %s; %s %s %s%s; %s += %s)",
				p,
				name,
				lt,
				name,
				"<=" if full else "<",
				ht,
				guard,
				name,
				one,
			)
		}
		open(c)
		if first != nil {
			if narrow_loop {
				loop_variable(c, first, type, fmt.aprintf("long(%s)", name), name)
			} else if is_basic(type, .U8) {
				loop_variable(c, first, type, fmt.aprintf("byte(%s)", name))
			} else {
				loop_variable(c, first, type, name)
			}
		}
	}
	if second != nil {
		fail(c, second, "count in one variable", "a second one is `i - first`")
		return
	}
	begin_target(c, label, true)
	lower_scope(c, stmts_of(body))
	c.out.indent -= 1
	emit(c, "}")
	end_target(c)
}

// Whether it always fits Purr's int
@(private = "file")
fits_int :: proc(op: Operand) -> bool {return op.narrow != "" || op.mode == .Constant && fits_i32(op)}
