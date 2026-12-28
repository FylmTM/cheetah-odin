// `if`, `switch` and `sim.edit`.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

// A condition as text, whatever gives it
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

bare :: proc(cond: string) -> string {
	return(
		cond[1:len(cond) - 1] if len(cond) > 2 && cond[0] == '(' && cond[len(cond) - 1] == ')' && balanced(cond[1:len(cond) - 1]) else cond \
	)
}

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

// How the condition of `if enemy, ok := sim.edit(…); <condition>` asks for `ok`
@(private = "file")
Edit_Test :: enum {
	Wrong,
	There, // ok
	Missing, // !ok
	More, // ok && …
}

// if enemy, ok := sim.edit(world, id, Enemy); ok { ... }: false when it's another `if`
@(private = "file")
lower_edit :: proc(c: ^Compiler, x: ^ast.If_Stmt) -> bool {
	v, call, d := edit_of(c, x)
	if d == nil do return false
	if len(v.names) != 2 {
		fail(c, x.init, "sim.edit gives the component and whether it's there")
		return true
	}
	world, entity, component, ok := edit_arguments(c, call, d)
	if !ok do return true
	if c.f.instance != nil do append(&c.f.instance.reaches, Reach{component, true})
	it, _ := v.names[0].derived_expr.(^ast.Ident)
	found, _ := v.names[1].derived_expr.(^ast.Ident)
	test := edit_test(x.cond, found.name)
	if test == .Wrong {
		fail(
			c,
			x.cond,
			"the test of sim.edit begins with whether the component is there",
			fmt.aprintf("`%s`, `!%s` or `%s && ...`", found.name, found.name, found.name),
		)
		return true
	}
	there, gone := x.body, x.else_stmt
	if test == .Missing do there, gone = gone, there

	// Purr's Edit has a body for the component that's there, and says nothing when it isn't
	done := ""
	if gone != nil {
		done = temp_name(c)
		emit(c, "mut bool %s = false;", done)
	}
	name := fresh_name(c, it.name if it.name != "_" else "it")
	emit(c, "%s.Edit<%s>(%s, %s)", world.text, purr_type(c, component), entity.text, name)
	open(c)
	push_scope(c)
	if it.name != "_" {
		here := pointer_to(c, component)
		declare(c, {
			name = it.name,
			kind = .Pointer,
			type = here,
			place = {mode = .Place, type = here, text = name, reads = true},
			offset = it.pos.offset,
			file = c.f.env.file,
		})
	}
	declare_known(c, found, true)
	branch := len(c.f.writes)
	if test == .More {
		text, fine := lower_condition(c, x.cond)
		branch = len(c.f.writes)
		if fine {
			emit(c, "if (%s)", bare(text))
			open(c)
			if done != "" do emit(c, "%s = true;", done)
			lower_scope(c, stmts_of(there))
			close(c)
		}
	} else {
		if done != "" do emit(c, "%s = true;", done)
		if there != nil do lower_scope(c, stmts_of(there))
	}
	pop_scope(c)
	close(c)

	others := len(c.f.aside)
	put_aside(c, branch)
	defer take_back(c, others)
	if gone == nil do return true
	push_scope(c)
	declare_known(c, found, false)
	if test == .More && found.name != "_" && mentions(gone, found.name) {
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
	return true
}

// The parts of `if a, b := sim.edit(…); …`, with nil for its declaration when that isn't what this is
@(private = "file")
edit_of :: proc(c: ^Compiler, x: ^ast.If_Stmt) -> (v: ^ast.Value_Decl, call: ^ast.Call_Expr, d: ^Decl) {
	if x.init == nil do return
	is: bool
	v, is = x.init.derived_stmt.(^ast.Value_Decl)
	if !is || len(v.values) != 1 || !v.is_mutable do return
	call, is = ast.unparen_expr(v.values[0]).derived_expr.(^ast.Call_Expr)
	if !is do return
	d = decl_of(c, c.f.env.file, call.expr)
	if d == nil || !d.pkg.api || d.purr != "edit" do return v, call, nil
	return
}

@(private = "file")
edit_arguments :: proc(
	c: ^Compiler,
	call: ^ast.Call_Expr,
	d: ^Decl,
) -> (
	world, entity: Operand,
	component: ^Type,
	ok: bool,
) {
	bound: map[string]^Type
	given, fine := arguments(c, call, d, params_of(c, d, nil), &bound)
	if !fine do return
	world = given[0][0].op
	entity = convert(c, given[1][0].op, type_of_decl(c, c.sim.scope["Entity"]), given[1][0].node)
	component = bound["C"]
	if op_error(world, entity) do return
	if !is_component(component) {
		fail(c, given[2][0].node, fmt.aprintf("a %s isn't a component", component.odin))
		return
	}
	if world.type.kind != .Pointer || world.local != nil && world.local.kind == .Parameter {
		fail(c, given[0][0].node, "sim.edit needs a `world: ^sim.World`")
		return
	}
	return world, entity, component, true
}

// Only what's true with the component there can go before what's done with it; without it, the rest is never looked at
@(private = "file")
edit_test :: proc(cond: ^ast.Expr, found: string) -> Edit_Test {
	asks :: proc(x: ^ast.Expr, found: string) -> bool {
		id, _ := x.derived_expr.(^ast.Ident)
		return id != nil && id.name == found
	}
	x := ast.unparen_expr(cond)
	if asks(x, found) do return .There
	if u, is := x.derived_expr.(^ast.Unary_Expr); is && u.op.kind == .Not && asks(ast.unparen_expr(u.expr), found) {
		return .Missing
	}
	for {
		both, is := x.derived_expr.(^ast.Binary_Expr)
		if !is || both.op.kind != .Cmp_And do break
		x = ast.unparen_expr(both.left)
	}
	return .More if asks(x, found) else .Wrong
}

// A name for a bool that's known in this branch
@(private = "file")
declare_known :: proc(c: ^Compiler, name: ^ast.Ident, value: bool) {
	if name.name == "_" do return
	declare(c, {
		name   = name.name,
		kind   = .Constant,
		type   = c.basic[.Bool],
		place  = literal(c, value, c.basic[.Bool], name),
		offset = name.pos.offset,
		file   = c.f.env.file,
	})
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
		keep_in_order(c, ends[:]) // Both are worked out, wherever it is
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
