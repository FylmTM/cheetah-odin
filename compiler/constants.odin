// Expressions whose value is known while translating.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

// The whole number an expression stands for in the source, outside any procedure.
constant_int :: proc(c: ^Compiler, env: Env, e: ^ast.Expr) -> Maybe(i128) {
	op := constant_expr(c, env, e, nil)
	if op.mode == .Constant {
		if n, whole := whole_of(op.value); whole do return n
	}
	if op.mode != .Invalid && !env.quiet {
		error_at(c, e.pos, "this has to be a whole number known when the game is built")
	}
	return nil
}

constant_in_enum :: proc(c: ^Compiler, env: Env, e: ^ast.Expr, t: ^Type) -> Maybe(i128) {
	if id, ok := e.derived_expr.(^ast.Ident); ok {
		for v in t.values {
			if v.name == id.name do return v.value
		}
	}
	return constant_int(c, env, e)
}

constant_expr :: proc(c: ^Compiler, env: Env, e: ^ast.Expr, hint: ^Type) -> Operand {
	saved_f, saved_out := c.f, c.out
	defer {
		c.f = saved_f
		c.out = saved_out
	}
	f := Function {
		env      = env,
		constant = true,
	}
	c.f = &f
	c.out = new(Chunk)
	op := lower_expr(c, e, hint)
	if len(c.out.lines) > 0 && op.mode != .Invalid do return fail(c, e, "this has to be known when the game is built")
	return op
}

constant_as :: proc(c: ^Compiler, op: Operand, want: ^Type, node: ^ast.Node, kept := true) -> Operand {
	saved := c.f
	f := Function {
		env = {file = source_of(c, node.pos)},
		constant = kept,
	}
	c.f = &f
	defer c.f = saved
	return convert(c, op, want, node)
}

// A constant of a package. One number or text goes in where it's named; a struct or a table is a `const` of its own in
// Purr.
constant_of_decl :: proc(c: ^Compiler, d: ^Decl, node: ^ast.Expr) -> Operand {
	if known, ok := d.constant.?; ok {
		known.node = node
		return named_maybe(c, known)
	}
	if d.value == nil do return fail(c, node, fmt.aprintf("%s has no value", d.name))
	// The type has these values by itself in Purr
	if attribute(d, "initial") {
		if t := initial_type(c, d); t != nil && !is_record(t) && initial_of(c, t) == d {
			return {
				mode  = .Value,
				type  = t,
				text  = fmt.aprintf("%s {{ }}", purr_type(c, t)),
				owned = true,
				node  = node,
			}
		}
	}
	if d.busy do return fail(c, d.ident, fmt.aprintf("%s is made of itself", d.name))
	d.busy = true
	defer d.busy = false
	env := Env {
		file = d.file,
	}
	want: ^Type
	if d.node.type != nil do want = need_type(c, env, d.node.type)
	op := constant_expr(c, env, d.value, want)
	if op.mode == .Invalid {
		d.constant = op
		return op
	}
	if op.mode == .Constant {
		if want != nil do op = constant_as(c, op, want, d.value)
		d.constant = op
		return named_maybe(c, op)
	}
	if op.mode == .Nil {
		d.constant = op
		return op
	}
	if op.mode != .Value do return fail(c, node, fmt.aprintf("%s can't be used in a simulation", d.name))
	if want != nil do op = constant_as(c, op, want, d.value)
	if op.mode == .Invalid {
		d.constant = op
		return op
	}
	if holds_storage(op.type) {
		return fail(
			c,
			d.value,
			"a constant of a simulation can't hold a list or a map",
			"a slice can be in one: []T{...}",
		)
	}
	if op.effects do return fail(c, d.value, "this has to be known when the game is built")
	if op.type.kind == .Maybe {
		d.constant = op
		return named_maybe(c, op)
	}
	// #load, which has a name of its own
	if is_loaded(op) {
		d.constant = op
		return op
	}
	if op.type.kind == .Slice {
		// A part of another constant
		if c.f != nil && c.f.constant {
			op.node = node
			return op
		}
		result := kept_slice(c, op, global_name(c, d), d.order, d.ident.pos)
		d.constant = result
		result.node = node
		return result
	}
	// Which row it is
	if is_record(op.type) {
		op.owned = false
		d.constant = op
		return op
	}
	if attribute(d, "purr") && d.pkg.api {
		op.text = d.purr
		op.reads = false
		d.constant = op
		return op
	}
	// sim.NONE
	if op.text == "default" {
		d.constant = op
		return op
	}
	name := global_name(c, d)
	saved := c.out
	c.out = new_chunk(c, d.order, "", d.ident.pos)
	emit(c, "const %s %s = %s;", purr_type(c, op.type), name, op.text)
	c.out = saved
	result := Operand {
		mode = .Value,
		type = op.type,
		text = name,
	}
	d.constant = result
	result.node = node
	return result
}

// Purr has no constant of a T?, so its value goes in where it's named, by way of a function that says what it is
named_maybe :: proc(c: ^Compiler, op: Operand) -> Operand {
	if op.mode != .Value || op.type.kind != .Maybe || c.f == nil || c.f.constant do return op
	result := op
	p := purr_type(c, op.type)
	result.text = fmt.aprintf(
		"%s()",
		helper(c, fmt.aprintf("some_%s", identifier(p)), fmt.aprintf("%s NAME() {{ return %s; }}", p, op.text)),
	)
	return result
}

// What #load gives, which has a name of its own
is_loaded :: proc(op: Operand) -> bool {
	return op.mode == .Value && strings.has_prefix(op.text, "odin_file") && strings.last_index_any(op.text, " (+") < 0
}

// A constant slice, as the one row that holds it
kept_slice :: proc(c: ^Compiler, op: Operand, name: string, order: int, pos: Pos) -> Operand {
	holder := fmt.aprintf("odin_list_%s", identifier(purr_type(c, op.type.elem)))
	saved := c.out
	if !c.taken[holder] {
		c.taken[holder] = true
		c.out = new_chunk(c, 1 << 29, holder, pos)
		emit(c, "data %s {{ %s v; }}", holder, purr_type(c, op.type))
	}
	c.out = new_chunk(c, order, "", pos)
	emit(c, "data %s %s {{ v = %s }}", holder, name, op.text)
	c.out = saved
	return {mode = .Value, type = op.type, text = fmt.aprintf("%s.%s.v", holder, name)}
}
