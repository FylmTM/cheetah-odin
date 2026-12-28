// Several results at once, or_else and or_return.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

// `v, ok := e` and what's made of it: a call with several results, `x.?`, `u.(T)`, `m[key]`
lower_multi :: proc(c: ^Compiler, e: ^ast.Expr) -> Operand {
	pair :: proc(c: ^Compiler, value, ok: Operand) -> Operand {
		parts := make([]Operand, 2)
		parts[0], parts[1] = value, ok
		result := Operand {
			mode        = .Tuple,
			type        = tuple_of(c, []^Type{value.type, ok.type}),
			parts       = parts,
			optional_ok = true,
		}
		return result
	}
	bool_of :: proc(c: ^Compiler, text: string) -> Operand {
		return {mode = .Value, type = c.basic[.Bool], text = text, reads = true}
	}
	#partial switch x in ast.unparen_expr(e).derived_expr {
	case ^ast.Type_Assertion:
		of := deref(lower_expr(c, x.expr, nil))
		if of.mode == .Tuple do of = convert(c, of, nil, x.expr)
		if of.mode == .Invalid do return of
		// It's asked twice
		if of.effects || of.mode == .Value && strings.contains_rune(of.text, '(') do of = keep(c, of)
		want: ^Type
		if u, is := x.type.derived_expr.(^ast.Unary_Expr); is && u.op.kind == .Question {
			want = nil
		} else {
			want = need_type(c, c.f.env, x.type)
		}
		if want != nil && is_invalid(want) do return invalid(c)
		#partial switch of.type.kind {
		case .Maybe:
			if want != nil && want != of.type.elem {
				return fail(c, x, fmt.aprintf("a %s never holds a %s", of.type.odin, want.odin))
			}
			value := of
			value.mode = .Value
			value.type = of.type.elem
			value.text = fmt.aprintf("%s!", of.text)
			// Its own `default` isn't zeros
			if starts_set(c, value.type) {
				value.text = fmt.aprintf("(%s != null ? %s : %s)", of.text, value.text, zero_text(c, value.type))
			}
			return pair(c, value, bool_of(c, fmt.aprintf("(%s != null)", of.text)))
		case .Union:
			for v, i in of.type.results {
				if v == want || want == nil && len(of.type.results) == 1 {
					value := of
					value.mode = .Value
					value.type = v
					value.text = fmt.aprintf("%s.v%d", of.text, i + 1)
					return pair(c, value, bool_of(c, fmt.aprintf("(%s.tag == %d)", of.text, i + 1)))
				}
			}
		}
		return fail(c, x, "this isn't a union that can hold it")
	case ^ast.Index_Expr:
		mark, temps := len(c.out.lines), c.f.temps
		of := deref(lower_expr(c, x.expr, nil))
		if of.mode == .Invalid do return of
		of = typed(c, of)
		if of.type.kind != .Map {
			return fail(c, x, "only a map says whether it has the element", "compare the index with len()")
		}
		if of.mode == .Value && !settled(of) do of = keep(c, of) // It's asked twice
		of.at = len(c.f.writes)
		middle := len(c.out.lines)
		key := lower_as(c, x.index, of.type.map_key)
		if key.mode == .Invalid do return key
		// `a[i][next(&i)]`: the map is the one it was before
		if of.loose && (key.effects || len(c.out.lines) > middle) {
			resize(&c.out.lines, mark)
			c.f.temps = temps
			c.f.pin += 1
			of = deref(lower_expr(c, x.expr, nil))
			c.f.pin -= 1
			of.at = len(c.f.writes)
			key = lower_as(c, x.index, of.type.map_key)
			if op_error(of, key) do return invalid(c)
		}
		if of.mode == .Place && moved(c, of, x) do return invalid(c)
		loose := !settled(key)
		if key.effects || c.f.pin > 0 && loose do key = keep(c, key)
		return pair(c, index_into(c, of, key, x), bool_of(c, fmt.aprintf("(%s.Has(%s))", of.text, key.text)))
	case ^ast.Unary_Expr:
		// `p, ok := &m[key]`
		if x.op.kind == .And {
			c.f.pin += 1
			both := lower_multi(c, x.expr)
			c.f.pin -= 1
			if op_error(both) do return both
			if both.mode == .Tuple && both.parts[0].mode == .Place {
				both.parts[0].type = pointer_to(c, both.parts[0].type)
				return both
			}
		}
	}
	return lower_expr(c, e, nil)
}

lower_or_else :: proc(c: ^Compiler, x: ^ast.Or_Else_Expr, hint: ^Type) -> Operand {
	both := lower_multi(c, x.x)
	if op_error(both) do return both
	if both.mode != .Tuple || len(both.parts) != 2 do return fail(c, x, "or_else needs a value and whether it's there")
	value, ok := both.parts[0], both.parts[1]
	mark := len(c.out.lines)
	other := lower_expr(c, x.y, value.type)
	_, calls := ast.unparen_expr(x.y).derived_expr.(^ast.Call_Expr)
	if !calls || other.mode != .None do other = convert(c, other, value.type, x.y)
	if op_error(other) do return other
	if strings.has_prefix(other.text, "[") do other = typed(c, other)
	result := value_of(value.type, "")
	join(&result, both, value, other)
	own :: proc(op: Operand) -> bool {return op.owned || op.mode == .Constant || op.text == "default"}
	result.owned = own(value) && own(other)
	if len(c.out.lines) == mark {
		// `x! ` of what isn't there is zero, so the test alone chooses
		result.text = fmt.aprintf("(%s ? %s : %s)", ok.text, value.text, other.text)
		return result
	}
	inner := cut(c, mark)
	name := temp_name(c)
	emit(c, "mut %s %s = %s;", local_type(c, value.type), name, value.text)
	emit(c, "if (!%s)", ok.text)
	open(c)
	paste(c, inner, 1)
	emit(c, "%s = %s;", name, other.text)
	close(c)
	result.text = name
	return result
}

lower_or_return :: proc(c: ^Compiler, e: ^ast.Expr, node: ^ast.Node, jump: Jump, label: string) -> Operand {
	op := lower_multi(c, e)
	if op.mode == .Invalid do return op
	parts := op.parts
	if op.mode != .Tuple {
		op = convert(c, op, nil, e)
		if op_error(op) do return op
		one := make([]Operand, 1)
		one[0] = keep(c, op) if op.effects || op.reads else op
		parts = one
	} else {
		for &p in parts {
			if p.effects || p.type.kind == .Basic && strings.contains_any(p.text, "[(") do p = keep(c, p)
		}
	}
	last := parts[len(parts) - 1]
	bad: string
	#partial switch last.type.kind {
	case .Basic:
		if is_bool(last.type) do bad = fmt.aprintf("!%s", last.text)
	case .Enum:
		bad = fmt.aprintf("%s != %s", last.text, enum_text(c, last.type, 0))
	case .Maybe:
		bad = fmt.aprintf("%s != null", last.text)
	case .Union:
		bad = fmt.aprintf("%s.tag != 0", last.text)
	}
	if bad == "" do return fail(c, node, fmt.aprintf("a %s doesn't say whether it went wrong", last.type.odin))
	emit(c, "if (%s)", bad)
	open(c)
	writes := len(c.f.writes)
	defer resize(&c.f.writes, min(writes, len(c.f.writes))) // What's done on the way out isn't seen by what comes after
	switch jump {
	case .Return:
		n := len(c.f.results)
		if n > 0 {
			error := convert(c, last, c.f.results[n - 1], node)
			if op_error(error) do return error
			if len(c.f.named) > 0 {
				emit(c, "%s = %s;", c.f.named[n - 1].text, error.text)
				emit_return(c, nil, node)
			} else {
				if n > 1 do return fail(c, node, "or_return needs this procedure's results to have names")
				values := make([]Operand, 1)
				values[0] = error
				emit_return(c, values, node)
			}
		} else {
			emit_return(c, nil, node)
		}
	case .Break, .Continue:
		emit_jump(c, jump, label, node)
	}
	close(c)
	if len(parts) == 1 do return {mode = .None, type = c.basic[.None]}
	if len(parts) == 2 {
		result := parts[0]
		return result
	}
	rest := parts[:len(parts) - 1]
	types := make([]^Type, len(rest))
	for p, i in rest do types[i] = p.type
	return {mode = .Tuple, type = tuple_of(c, types), parts = rest}
}
