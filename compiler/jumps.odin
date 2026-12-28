// return, break, continue and defer. Purr has no labels and no defer, so what's skipped is put behind a test, and
// deferred statements are written out at each way out.
package compiler

import "core:fmt"
import "core:odin/ast"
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

// Room for lines that are only known later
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

innermost_loop :: proc(c: ^Compiler) -> int {
	#reverse for t, i in c.f.targets {
		if t.loop do return i
	}
	return -1
}

index_of :: proc(c: ^Compiler, target: ^Target) -> int {
	for t, i in c.f.targets {
		if t == target do return i
	}
	return -1
}

// After what a target is for: jumps past it go on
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
