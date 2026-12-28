// min, max, abs and clamp: of constants, of an enum's values and of numbers known only in the match.
package compiler

import "core:fmt"
import "core:odin/ast"

is_min_max :: proc(c: ^Compiler, x: ^ast.Call_Expr) -> bool {
	id, ok := x.expr.derived_expr.(^ast.Ident)
	if !ok do return false
	switch id.name {
	case "min", "max", "abs", "clamp":
		return find_local(c, id.name) == nil && find_decl(c, c.f.env.file, id.name) == nil
	}
	return false
}

lower_min_max :: proc(c: ^Compiler, x: ^ast.Call_Expr, name: string, hint: ^Type) -> Operand {
	own := type_alone(c, ..x.args) if len(x.args) > 1 || name == "abs" else nil
	if own != nil && hint != nil && hint != own {
		for a in x.args {
			if takes_type_by_shift(c, a) {
				return fail(
					c,
					a,
					"what type Odin shifts this in isn't clear",
					"give the number in it a type: int(1) << n",
				)
			}
		}
	}
	op := lower_least(c, x, name, own if own != nil else hint)
	if own == nil ||
	   hint == nil ||
	   op.mode != .Value ||
	   hint == op.type ||
	   hint.kind != .Basic ||
	   op.type.kind != .Basic ||
	   !is_number(hint) {
		return op
	}
	// Bare numbers are worked with as the ints or f64s they'd be alone, and what comes of it goes to the type it's for
	op.text, op.type, op.narrow = number_cast(c, op.type, hint, op.text), hint, ""
	return op
}

@(private = "file")
lower_least :: proc(c: ^Compiler, x: ^ast.Call_Expr, name: string, hint: ^Type) -> Operand {
	n := len(x.args)
	if n == 1 && name != "abs" do return end_of_type(c, x, name)
	hint := hint
	// It takes the type of the others
	for a in x.args {
		if takes_type(c, a) || is_implicit(a) {
			for other in x.args {
				if t := quiet_type(c, other);
				   !takes_type(c, other) && !is_implicit(other) && t != nil && !is_untyped(t) {
					hint = t
				}
			}
			break
		}
	}
	pending := make([]Pending, n)
	for a, i in x.args do pending[i] = {a, hint, false}
	ops := lower_list(c, pending)
	type: ^Type
	constants, special := true, false
	for &op, i in ops {
		if op.mode == .Tuple do op = convert(c, op, nil, x.args[i])
		if op.mode == .Invalid do return op
		special |= op.mode == .Constant && is_special(op.value)
		constants &= op.mode == .Constant
		if !is_untyped(op.type) do type = op.type
	}
	if type == nil {
		type = ops[0].type
		for op in ops do type = wider_untyped(c, type, op.type)
	}
	if constants {
		if is_string(type) && (name == "min" || name == "max") do return least_text(c, x, name, ops, type)
		if special {
			return fail(
				c,
				x,
				fmt.aprintf(
					"this can't be worked out when the game is built: Odin's %s has rules of its own here",
					name,
				),
				"put one of them in a variable first",
			)
		}
		if type.kind == .Basic && is_integer(type) || is_basic(type, .Untyped_Rune) || type.kind == .Enum {
			return least_whole(c, x, name, ops, type)
		}
		return least_fraction(c, x, name, ops, type)
	}
	if type.kind == .Enum && name != "abs" do return least_enum(c, x, name, ops, type)
	if type.kind != .Basic || !is_number(type) {
		return fail(
			c,
			x,
			fmt.aprintf("%s takes numbers", name),
			"sim.min, sim.max, sim.abs and sim.clamp take vectors too",
		)
	}
	if is_unsigned64(type) do return fail(c, x, fmt.aprintf("a simulation has no %s of u64", name))
	return least_number(c, x, name, ops, type)
}

// `min(i32)`, `max(Direction)`: the least and the greatest that a type has
@(private = "file")
end_of_type :: proc(c: ^Compiler, x: ^ast.Call_Expr, name: string) -> Operand {
	t := type_of_expr(c, c.f.env, x.args[0])
	if t != nil && !is_invalid(t) {
		if t.kind == .Enum {
			low, high := enum_range(t)
			return literal(c, low if name == "min" else high, t, x)
		}
		if is_integer(t) {
			low, high := integer_range(t.basic)
			return literal(c, low if name == "min" else high, t, x)
		}
		if is_basic(t, .F32) do return literal(c, f64(max(f32)) if name == "max" else f64(min(f32)), t, x)
		if is_basic(t, .F64) do return literal(c, max(f64) if name == "max" else min(f64), t, x)
	}
	return fail(c, x, fmt.aprintf("%s takes two numbers or more here", name))
}

// ---------------------------------------------------------------------------------------------------------- constants

@(private = "file")
least_text :: proc(c: ^Compiler, x: ^ast.Call_Expr, name: string, ops: []Operand, type: ^Type) -> Operand {
	best, _ := ops[0].value.(string)
	for op in ops {
		s, is := op.value.(string)
		if !is do return fail(c, x, "this isn't a text")
		if s < best if name == "min" else s > best do best = s
	}
	return constant(type, best) if is_untyped(type) else literal(c, best, type, x)
}

@(private = "file")
least_whole :: proc(c: ^Compiler, x: ^ast.Call_Expr, name: string, ops: []Operand, type: ^Type) -> Operand {
	v := make([]i128, len(ops))
	for op, i in ops {
		k, ok := whole_of(op.value)
		if !ok do return fail(c, x.args[i], "this isn't a whole number")
		v[i] = k
	}
	r := v[0]
	switch name {
	case "min":
		for k in v do r = min(r, k)
	case "max":
		for k in v do r = max(r, k)
	case "abs":
		r = abs(r)
	case "clamp":
		r = v[1] if v[0] < v[1] else min(v[0], v[2])
	}
	return constant(type, r) if is_untyped(type) else literal(c, r, type, x)
}

// The one of them that it is, as it is: a `$F: f32` stays the fraction that was given
@(private = "file")
least_fraction :: proc(c: ^Compiler, x: ^ast.Call_Expr, name: string, ops: []Operand, type: ^Type) -> Operand {
	// Two exact ones are compared exactly, and others as f64s; of those that are the same then it's the last one
	less :: proc(a, b: Value) -> bool {
		_, one := a.(Exact)
		_, two := b.(Exact)
		if one && two do return exact_compare(exact_of(a), exact_of(b)) < 0
		return exact_f64(exact_of(a)) < exact_f64(exact_of(b))
	}
	v := make([]Value, len(ops))
	for op, i in ops do v[i] = op.value if is_untyped(type) else rounded(op.value, type, op.type)
	best := v[0]
	switch name {
	case "min":
		for o in v[1:] {
			if !less(best, o) do best = o
		}
	case "max":
		for o in v[1:] {
			if !less(o, best) do best = o
		}
	case "abs":
		if less(best, i128(0)) do best, _ = exact_op(exact_of(i128(0)), exact_of(best), .Sub)
		if !is_untyped(type) do return literal(c, best, type, x) // Rounded here, once
	case "clamp":
		// Odin has it so, whichever end is the greater, and otherwise where they aren't constants
		if less(best, v[1]) {
			best = v[1]
		} else if less(v[2], best) {
			best = v[2]
		}
	}
	return constant(type, exact_of(best) if is_untyped(type) else best)
}

// ---------------------------------------------------------------------------------------------------- in the match

// Each as a `type`, and what they do together
@(private = "file")
least_operands :: proc(
	c: ^Compiler,
	x: ^ast.Call_Expr,
	name: string,
	ops: []Operand,
	type: ^Type,
) -> (
	result: Operand,
	ok: bool,
) {
	result = value_of(type, "")
	for &op, i in ops {
		op = convert(c, op, type, x.args[i])
		if op.mode == .Invalid do return op, false
		join(&result, op)
	}
	if result.effects && own_order(name, ops) {
		return fail(c, x, "Odin works these out in an order of its own", "work them out in statements before"), false
	}
	return result, true
}

// By their numbers
@(private = "file")
least_enum :: proc(c: ^Compiler, x: ^ast.Call_Expr, name: string, ops: []Operand, type: ^Type) -> Operand {
	result, ok := least_operands(c, x, name, ops, type)
	if !ok do return result
	keep_in_order(c, ops)
	texts := make([]string, len(ops))
	for op, i in ops {
		texts[i] = fmt.aprintf("int(%s)", op.text)
		join(&result, op)
	}
	result.text = fmt.aprintf("%s(%s)", purr_type(c, type), least_call(c, c.basic[.I32], name, texts))
	return result
}

@(private = "file")
least_number :: proc(c: ^Compiler, x: ^ast.Call_Expr, name: string, ops: []Operand, type: ^Type) -> Operand {
	result, ok := least_operands(c, x, name, ops, type)
	if !ok do return result
	// A list's length and the like stay in an int
	all_narrow := type.basic == .Int && name != "abs"
	texts := make([]string, len(ops))
	for op, i in ops {
		texts[i] = op.text
		all_narrow &= op.narrow != "" || op.mode == .Constant && fits_i32(op)
	}
	if all_narrow {
		for op, i in ops do texts[i] = op.narrow if op.narrow != "" else integer_text(op.value.(i128), false)
	}
	text := fmt.aprintf("Math.Abs(%s)", texts[0]) if name == "abs" else least_call(c, type, name, texts)
	if is_basic(type, .U8) || is_basic(type, .Rune) {
		text = number_cast(c, c.basic[.I32], type, text)
	} else if name == "abs" {
		text = wrap(type, text)
	}
	if all_narrow {
		op := narrow(c, text)
		op.effects, op.reads = result.effects, result.reads
		return op
	}
	result.text = text
	return result
}

// `Math.Min(Math.Min(a, b), c)`; and a clamp as Odin has it, whichever end is the greater
@(private = "file")
least_call :: proc(c: ^Compiler, type: ^Type, name: string, texts: []string) -> string {
	if name == "clamp" {
		low := fmt.aprintf("%s(%s, %s)", least_of_two(c, type, "max"), texts[0], texts[1])
		return fmt.aprintf("%s(%s, %s)", least_of_two(c, type, "min"), low, texts[2])
	}
	f := least_of_two(c, type, name)
	text := texts[0]
	for t in texts[1:] do text = fmt.aprintf("%s(%s, %s)", f, text, t)
	return text
}

// Two of a min or max, and the three of a clamp, are worked out in whatever order the C++ compiler that Odin was built
// with has for arguments: backwards on Windows. Three and more of a min go one after another
@(private = "file")
own_order :: proc(name: string, ops: []Operand) -> bool {
	if name != "clamp" && len(ops) != 2 do return false
	changing := 0
	for op in ops {
		if !settled(op) do changing += 1
	}
	return changing > 1
}

// Odin's min and max: of two that are equal, 0 and -0, the first; and what isn't a number loses to what is
least_of_two :: proc(c: ^Compiler, type: ^Type, name: string) -> string {
	if !is_float(type) do return "Math.Min" if name == "min" else "Math.Max"
	p := purr_type(c, type)
	return helper(
		c,
		fmt.aprintf("%s_%s", name, p),
		fmt.aprintf(
			"%s NAME(%s a, %s b)\n{{\n    return a %s b || a != a ? b : a;\n}}",
			p,
			p,
			p,
			">" if name == "min" else "<",
		),
	)
}

fits_i32 :: proc(op: Operand) -> bool {
	n, ok := op.value.(i128)
	return ok && n >= i128(min(i32)) && n <= i128(max(i32))
}
