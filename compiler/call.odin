// Calls of the simulation's own procedures: which argument is for which parameter, and in what order they're looked at.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:slice"

lower_call :: proc(c: ^Compiler, x: ^ast.Call_Expr, hint: ^Type) -> Operand {
	if x.expr != nil {
		if b, is := x.expr.derived_expr.(^ast.Basic_Directive); is {
			if b.name == "assert" do return {mode = .None, type = c.basic[.None]} // The checker has done it
			if b.name == "load" do return lower_load(c, x)
			return fail(c, x, fmt.aprintf("a simulation has no #%s", b.name))
		}
	}
	callee := lower_expr(c, x.expr, nil)
	name_at := x.expr.pos.offset
	if s, is := ast.unparen_expr(x.expr).derived_expr.(^ast.Selector_Expr); is do name_at = s.field.pos.offset
	d := callee.decl
	#partial switch callee.mode {
	case .Invalid:
		return callee
	case .Type:
		t := type_of_expr(c, c.f.env, x) // A generic type's instance where an expression goes
		if t != nil && (callee.type == nil || is_invalid(callee.type)) do return {mode = .Type, type = t, node = x}
		if len(x.args) != 1 do return fail(c, x, "a conversion takes one value")
		return cast_to(c, lower_expr(c, x.args[0], callee.type), callee.type, x)
	case .Builtin:
		if t := type_of_expr(c, c.f.env, x); t != nil do return {mode = .Type, type = t, node = x} // Maybe(T)
		return lower_builtin(c, x, callee.built_in, hint)
	case .Group:
		d = pick_from_group(c, callee.decl, x, name_at)
		if d == nil do return not_clear(c, x, callee.decl.name)
	case .Proc:
	case:
		return fail(
			c,
			x,
			"only a procedure can be called",
			"a simulation has no procedure variables: pass the procedure to a parameter",
		)
	}
	if d.pkg.api do return lower_api_call(c, x, d)
	return lower_own_call(c, x, d)
}

Argument :: struct {
	op:     Operand,
	node:   ^ast.Expr,
	spread: bool, // `..list`
}

// Works the arguments out in the order they're written and puts them in the parameters' places
arguments :: proc(
	c: ^Compiler,
	x: ^ast.Call_Expr,
	d: ^Decl,
	params: []Param,
	bound: ^map[string]^Type,
	first_is_place := false,
) -> (
	result: [][dynamic]Argument,
	ok: bool,
) {
	result = make([][dynamic]Argument, len(params))
	ops := make([]Argument, len(x.args))
	places := make([]int, len(x.args))
	bare: map[string]bool
	for a, i in x.args {
		value, at := parameter_of(params, a, i)
		if at < 0 {
			fail(c, a, fmt.aprintf("%s doesn't take this", d.name))
			return result, false
		}
		mark := len(c.out.lines)
		op := lower_argument(c, value, d, params[at], bound) or_return
		if len(c.out.lines) > mark {
			earlier := make([]Operand, i)
			for k in 0 ..< i do earlier[k] = ops[k].op
			keep_before(c, earlier, mark)
			for k in 0 ..< i {
				if ops[k].op.mode != .Type do ops[k].op = earlier[k]
			}
		}
		ops[i] = {op, value, x.ellipsis.kind == .Ellipsis && i == len(x.args) - 1}
		places[i] = at
		bind_types(c, value, op, d, params[at], bound, &bare)
	}
	for a, i in ops do check_still_that(c, a, d, params[places[i]], bound^) or_return
	for a, i in ops[:max(len(ops) - 1, 0)] do check_later_changes(c, a, x.args[i]) or_return
	// Named out of order: they're worked out as written all the same
	if !slice.is_sorted(places) {
		for &o, i in ops {
			if !settled(o.op) &&
			   !(first_is_place && places[i] == 0) &&
			   o.op.type.kind != .Pointer &&
			   !(o.op.mode == .Place && takes_slice(params[places[i]])) {
				o.op = keep(c, o.op)
			}
		}
	}
	for o, i in ops do append(&result[places[i]], o)
	return result, true
}

// Which parameter the argument `i` goes into, -1 for none, and its value without the parameter's name
@(private = "file")
parameter_of :: proc(params: []Param, a: ^ast.Expr, i: int) -> (value: ^ast.Expr, at: int) {
	if fv, named := a.derived_expr.(^ast.Field_Value); named {
		if id, is := fv.field.derived_expr.(^ast.Ident); is {
			for p, k in params {
				if p.name == id.name do return fv.value, k
			}
		}
		return fv.value, -1
	}
	if i < len(params) do return a, i
	return a, len(params) - 1 if len(params) > 0 && params[len(params) - 1].variadic else -1
}

@(private = "file")
lower_argument :: proc(
	c: ^Compiler,
	value: ^ast.Expr,
	d: ^Decl,
	p: Param,
	bound: ^map[string]^Type,
) -> (
	op: Operand,
	ok: bool,
) {
	hint: ^Type
	if p.node != nil && (!p.typeid_ || p.number) do hint = type_of_expr(c, {d.file, bound^, true}, p.node)
	if p.node == nil && p.default != nil {
		hint = default_type(c, constant_expr(c, {file = d.file}, p.default, nil).type)
	}
	if hint != nil && (is_invalid(hint) || is_basic(hint, .Any) || hint.kind == .Pointer) do hint = nil
	if !p.typeid_ {
		op = read_from(c, lower_expr(c, value, hint))
		if op.mode == .Tuple do op = convert(c, op, nil, value)
		return op, op.mode != .Invalid
	}
	// A part of the instance: a type, or a number that's kept as one
	t: ^Type
	if p.number {
		op = constant_expr(c, c.f.env, value, hint)
		if op.mode == .Invalid do return op, false
		t = number_type(c, op, hint)
		if t == nil do return fail(c, value, fmt.aprintf("%s has to be a constant", p.name)), false
	} else {
		t = type_of_expr(c, c.f.env, value)
		if t == nil do return fail(c, value, "a type goes here"), false
		if is_invalid(t) do return invalid(c), false
	}
	bound[p.name] = t
	return {mode = .Type, type = t, node = value}, true
}

// Finds out what the generic names in the parameter's type are from what's given for it
@(private = "file")
bind_types :: proc(
	c: ^Compiler,
	value: ^ast.Expr,
	op: Operand,
	d: ^Decl,
	p: Param,
	bound: ^map[string]^Type,
	bare: ^map[string]bool,
) {
	if p.typeid_ || p.node == nil do return
	#partial switch op.mode {
	case .Type, .Nil, .Query, .Row:
	case .Proc:
		unify_proc(c, d.file, p.node, op.decl, bound)
	case:
		type := slice_of(c, op.type.elem) if op.sliced else op.type
		if is_number(type) && !is_untyped(type) {
			if bent := untyped_alone(c, value); bent != nil do type = bent
		}
		c.bare = bare
		unify(c, d.file, p.node, type, bound, true)
		c.bare = nil
	}
}

// `1 if ok else 2` has a type by now, and a later argument can have said another
@(private = "file")
check_still_that :: proc(c: ^Compiler, a: Argument, d: ^Decl, p: Param, bound: map[string]^Type) -> bool {
	if p.node == nil || p.typeid_ || a.op.type == nil || !is_number(a.op.type) || is_untyped(a.op.type) do return true
	if generic, _ := generics_of(p.node); !generic || untyped_alone(c, a.node) == nil do return true
	want := type_of_expr(c, {d.file, bound, true}, p.node)
	if want == nil || want.kind != .Basic || want == a.op.type do return true
	fail(
		c,
		a.node,
		fmt.aprintf("this is a %s here, and a later argument makes it a %s", a.op.type.odin, want.odin),
		"write its type: f32(1) if ok else 2",
	)
	return false
}

// Odin gives a pointer or a slice by its address, so what a later argument changes is seen through an earlier one
@(private = "file")
check_later_changes :: proc(c: ^Compiler, a: Argument, node: ^ast.Node) -> bool {
	t := a.op.type
	if a.op.origin == "" || t == nil || t.kind == .Basic && !is_string(t) || t.kind == .Enum do return true
	for w in c.f.writes[min(a.op.at, len(c.f.writes)):] {
		moved := false
		for list in a.op.lists do moved |= replaces(w, list)
		if moved || (t.kind != .Pointer || a.spread) && overlap(w, a.op.origin) {
			fail(
				c,
				node,
				"a later argument changes this, and the call may see it before or after",
				"work that argument out in a statement before",
			)
			return false
		}
	}
	return true
}

lower_own_call :: proc(c: ^Compiler, x: ^ast.Call_Expr, d: ^Decl) -> Operand {
	if attribute(d, "system") || attribute(d, "command") || attribute(d, "on") || attribute(d, "prepare") {
		return fail(
			c,
			x,
			fmt.aprintf("%s runs by itself: Cheetah calls it", d.name),
			"put what both need in a procedure of its own",
		)
	}
	if attribute(d, "task") {
		return fail(
			c,
			x,
			fmt.aprintf("%s waits, so it can't be called and gone on from", d.name),
			fmt.aprintf("sim.start(%s, ...) starts it", d.name),
		)
	}
	lit := proc_lit_of(d)
	if lit == nil || lit.body == nil {
		return fail(c, x, fmt.aprintf("%s has no body here", d.name), "a simulation can't call C or the system")
	}
	params := params_of(c, d, nil)
	bound := types_around(d, params)
	given, ok := arguments(c, x, d, params, &bound)
	if !ok do return invalid(c)
	return call_instance(c, x, d, params, given, bound)
}
