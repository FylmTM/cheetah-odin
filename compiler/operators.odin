// Operators with one value, and those that choose: !, -, &, transmute, &&, ||, in, and `a if b else c`.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

lower_transmute :: proc(c: ^Compiler, x: ^ast.Type_Cast, t: ^Type) -> Operand {
	op := convert(c, lower_expr(c, x.expr, nil), nil, x.expr)
	if op_error(op) || is_invalid(t) do return invalid(c)
	from := op.type
	result := value_of(t, "")
	join(&result, op)
	b32 :: proc(t: ^Type) -> bool {return is_basic(t, .I32) || is_basic(t, .U32)}
	switch {
	case is_basic(from, .F32) && b32(t):
		result.text = number_cast(c, c.basic[.I32], t, fmt.aprintf("Math.AsInt(%s)", text_of(c, op)))
	case b32(from) && is_basic(t, .F32):
		result.text = fmt.aprintf("Math.AsFloat(%s)", number_cast(c, from, c.basic[.I32], text_of(c, op)))
	case is_integer(from) &&
	     is_integer(t) &&
	     (in_long(from) == in_long(t) || b32(from) && b32(t)) &&
	     !is_basic(from, .U8) &&
	     !is_basic(t, .U8):
		result.text = number_cast(c, from, t, text_of(c, op))
	case (is_basic(from, .U8) && is_basic(t, .I8)) || (is_basic(from, .I8) && is_basic(t, .U8)):
		result.text = number_cast(c, from, t, text_of(c, op))
	case from.kind == .Bit_Set && is_integer(t):
		low, _ := set_bits(from) // Odin has the first value at bit 0
		x := text_of(c, op)
		if low > 0 {
			x =
				fmt.aprintf("(%s >> %d)", x, low) if !wide_set(from) else fmt.aprintf("((%s >> %d) & %s)", x, low, integer_text(i128(max(i64)) >> uint(low - 1), true))
		}
		result.text = number_cast(c, c.basic[.I64 if wide_set(from) else .I32], t, x)
	case is_integer(from) && t.kind == .Bit_Set:
		low, end := set_bits(t)
		x := number_cast(c, from, c.basic[.I64 if wide_set(t) else .I32], text_of(c, op))
		if end - low < 32 || end - low == 32 && wide_set(t) {
			x = fmt.aprintf("(%s & %s)", x, integer_text(1 << uint(end - low) - 1, wide_set(t)))
		}
		if low > 0 do x = fmt.aprintf("(%s << %d)", x, low)
		result.text = x
	case:
		return fail(
			c,
			x,
			fmt.aprintf("a simulation can't read a %s as a %s", from.odin, t.odin),
			"it can between f32 and i32 or u32, integers of one size, and bit sets and integers",
		)
	}
	return result
}

lower_unary :: proc(c: ^Compiler, x: ^ast.Unary_Expr, hint: ^Type) -> Operand {
	#partial switch x.op.kind {
	case .And:
		// A place, for a `^T` parameter or a local pointer
		c.f.pin += 1 // It's this place whatever its indices are later
		op := lower_expr(c, x.expr, nil)
		c.f.pin -= 1
		if op.mode == .Invalid do return op
		if op.mode != .Place {
			return fail(
				c,
				x,
				"only a variable, a field or an element has a place of its own",
				"give it a variable first",
			)
		}
		if op.type.kind == .Pointer do return op
		op.type = pointer_to(c, op.type)
		return op
	case .Question:
		return fail(c, x, "a simulation can't have this expression")
	}
	op := lower_expr(c, x.expr, hint)
	if op.mode == .Tuple do op = convert(c, op, nil, x.expr)
	if op.mode == .Invalid do return op
	if op.mode == .Constant {
		v := op.value
		#partial switch x.op.kind {
		case .Add:
			// Another is rounded, as all that's worked out is
			if !is_float(op.type) || is_untyped(op.type) do return op
		case .Sub:
			#partial switch n in v {
			case i128:
				v = -n
			case f64:
				v = -n
			case Exact:
				if whole, is := whole_of(n); is && whole == 0 {
					v = transmute(f64)(u64(1) << 63)
				} else {
					v, _ = exact_op(exact_of(i128(0)), n, .Sub)
				}
			}
		case .Not:
			if b, ok := v.(bool); ok do v = !b
		case .Xor:
			if n, ok := v.(i128); ok {
				if op.type.kind == .Bit_Set {
					v = set_mask(op.type) &~ n
				} else {
					v = wrapped(~n, op.type.basic) if !is_untyped(op.type) else ~n
				}
			}
		}
		if is_untyped(op.type) do return constant(op.type, v)
		if x.op.kind == .Sub && is_integer(op.type) do v = wrapped(v.(i128), op.type.basic)
		return literal(c, v, op.type, x)
	}
	result := value_of(op.type, "")
	join(&result, op)
	#partial switch x.op.kind {
	case .Add:
		result.text = op.text
	case .Sub:
		if op.type.kind == .Array && !is_vector(op.type) {
			if op.effects do op = keep(c, op)
			return array_op(c, op, op, "-", x, true)
		}
		if op.type.kind == .Quaternion && op.effects {
			op = keep(c, op)
			result.effects = false
		}
		if op.type.kind == .Quaternion {
			result.text = fmt.aprintf(
				"quaternion(-%s.value.x, -%s.value.y, -%s.value.z, -%s.value.w)",
				op.text,
				op.text,
				op.text,
				op.text,
			)
			return result
		}
		if op.type.kind == .Matrix do return matrix_from_zero(c, op)
		result.text = wrap(op.type, fmt.aprintf("(-%s)", op.text))
	case .Not:
		result.text = fmt.aprintf("(!%s)", op.text)
	case .Xor:
		if op.type.kind == .Bit_Set {
			result.text = fmt.aprintf("(%s & ~%s)", literal(c, set_mask(op.type), op.type, x).text, op.text)
		} else if op.type.kind == .Basic {
			result.text = wrap(op.type, fmt.aprintf("(~%s)", op.text))
		} else {
			return fail(c, x, "this can't be turned around")
		}
	case:
		return fail(c, x, fmt.aprintf("a simulation has no unary %s", x.op.text))
	}
	return result
}

lower_binary :: proc(c: ^Compiler, x: ^ast.Binary_Expr, hint: ^Type) -> Operand {
	k := x.op.kind
	if k == .Cmp_And || k == .Cmp_Or do return lower_logic(c, x)
	if k == .In || k == .Not_In {
		// The key first, as Odin does, but which enum `.A` is of is the other side's to say
		mark := len(c.out.lines)
		set := deref(lower_expr(c, x.right, nil))
		if set.mode == .Invalid do return set
		if len(c.out.lines) > mark || set.effects {
			return fail(c, x.right, "this has to be a variable or a constant here")
		}
		set = typed(c, set)
		return lower_in(c, x, set)
	}
	if k == .Ellipsis || k == .Range_Half || k == .Range_Full {
		return fail(c, x, "a range is for loops, cases and literals")
	}
	if is_shift(k) && refuse_loose_count(c, x.right) do return invalid(c)
	sides: [2]Operand
	pair_hint := hint if !is_comparison(k) else nil
	if pair_hint == nil && !is_shift(k) do pair_hint = type_alone(c, x.left, x.right)
	left_waits, right_waits := is_implicit(x.left), is_implicit(x.right)
	if one, two := is_quaternion(x.left), is_quaternion(x.right); one != two && !left_waits && !right_waits {
		left_waits, right_waits = one, two
	}
	if is_shift(k) {
		left_waits, right_waits = false, false
	} else if !left_waits && !right_waits {
		left_waits, right_waits = takes_type(c, x.left), takes_type(c, x.right)
	}
	if left_waits && right_waits && takes_type(c, x.left) do left_waits, right_waits = false, false
	if left_waits && !right_waits {
		right := lower_expr(c, x.right, pair_hint)
		if right.mode == .Tuple do right = convert(c, right, nil, x.right)
		if right.mode == .Invalid do return right
		mark := len(c.out.lines)
		sides = {lower_expr(c, x.left, pair_hint if is_untyped(right.type) && pair_hint != nil else right.type), right}
		if (len(c.out.lines) > mark || right.effects) && !settled(sides[0]) && sides[0].mode != .Invalid {
			return fail(
				c,
				x.left,
				"write the type here",
				"what this is of is known from the other side, which would have to be worked out first",
			)
		}
	} else if right_waits {
		left := lower_expr(c, x.left, pair_hint)
		if left.mode == .Invalid do return left
		if left.mode == .Tuple do left = convert(c, left, nil, x.left)
		if left.mode == .Invalid do return left
		left = read_from(c, left)
		mark := len(c.out.lines)
		type := deref(left).type
		sides = {left, lower_expr(c, x.right, pair_hint if is_untyped(type) && pair_hint != nil else type)}
		if len(c.out.lines) > mark do keep_before(c, sides[:1], mark)
		if !seen_as_it_was(c, sides[0], x.left) do return invalid(c)
	} else {
		both := lower_list(c, {{x.left, pair_hint, false}, {x.right, pair_hint if !is_shift(k) else nil, false}})
		sides = {both[0], both[1]}
	}
	for &s in sides {
		if s.mode == .Tuple do s = convert(c, s, nil, x)
		if s.mode == .Invalid do return s
	}
	if is_shift(k) && sides[0].type != nil && is_float(sides[0].type) && sides[1].mode != .Constant ||
	   is_shift(k) && sides[1].mode != .Constant && hint != nil && is_float(hint) && is_bare(c, x.left) {
		return fail(c, x.left, "this would be a float here, and one can't be shifted", "give it a type: int(1) << n")
	}
	if is_shift(k) && sides[0].mode == .Constant && is_untyped(sides[0].type) && sides[1].mode != .Constant {
		of := hint
		if of != nil && of.kind == .Maybe do of = of.elem
		if of != nil && of.kind == .Union do of = variant_of(c, sides[0], of)
		sides[0] = convert(c, sides[0], of if of != nil && is_integer(of) && !is_untyped(of) else c.basic[.Int], x)
		if sides[0].mode == .Invalid do return sides[0]
	}
	return binary(c, sides[0], sides[1], k, x)
}

lower_in :: proc(c: ^Compiler, x: ^ast.Binary_Expr, set: Operand) -> Operand {
	not := x.op.kind == .Not_In
	#partial switch set.type.kind {
	case .Bit_Set:
		key := lower_as(c, x.left, set.type.elem)
		if key.mode == .Invalid do return key
		if key.mode == .Constant && set.mode == .Constant {
			has := set.value.(i128) & set_bit(set.type, key.value.(i128)) != 0
			return constant(c.basic[.Untyped_Bool], has != not)
		}
		if key.effects do key = keep(c, key) // The set is read after it
		result := value_of(c.basic[.Untyped_Bool], "")
		join(&result, key, set)
		wide := wide_set(set.type)
		bit :=
			literal(c, set_bit(set.type, key.value.(i128)), set.type, x).text if key.mode == .Constant else set_bit_text(c, set.type, key.text)
		result.text = fmt.aprintf("((%s & %s) %s %s)", set.text, bit, "==" if not else "!=", "0L" if wide else "0")
		return result
	case .Map:
		key := lower_as(c, x.left, set.type.map_key)
		if key.mode == .Invalid do return key
		if key.effects do key = keep(c, key)
		result := value_of(
			c.basic[.Untyped_Bool],
			fmt.aprintf("(%s%s.Has(%s))", "!" if not else "", set.text, key.text),
		)
		join(&result, key, set)
		return result
	}
	return fail(c, x, fmt.aprintf("`in` works on bit sets and maps, not on a %s", set.type.odin))
}

lower_logic :: proc(c: ^Compiler, x: ^ast.Binary_Expr) -> Operand {
	and := x.op.kind == .Cmp_And
	left := lower_expr(c, x.left, nil)
	if left.mode == .Tuple do left = convert(c, left, nil, x.left)
	if left.mode == .Invalid do return left
	mark := len(c.out.lines)
	right := lower_expr(c, x.right, nil)
	if right.mode == .Tuple do right = convert(c, right, nil, x.right)
	if right.mode == .Invalid do return right
	if left.mode == .Constant && right.mode == .Constant {
		a, b := left.value.(bool) or_else false, right.value.(bool) or_else false
		return constant(left.type if !is_untyped(left.type) else right.type, a && b if and else a || b)
	}
	type := left.type if !is_untyped(left.type) else right.type
	if len(c.out.lines) == mark {
		result := value_of(type, fmt.aprintf("(%s %s %s)", text_of(c, left), "&&" if and else "||", text_of(c, right)))
		join(&result, left, right)
		return result
	}
	// The right side needs statements: they run only when it does
	inner := cut(c, mark)
	name := temp_name(c)
	emit(c, "mut bool %s = %s;", name, text_of(c, left))
	emit(c, "if (%s%s)", "" if and else "!", name)
	open(c)
	paste(c, inner, 1)
	emit(c, "%s = %s;", name, text_of(c, right))
	close(c)
	return value_of(type, name)
}

// Its text, with a constant's written now
text_of :: proc(c: ^Compiler, op: Operand) -> string {
	if op.itself && op.type.kind == .Struct do return its_values(c, op).text
	if op.text != "" || op.mode != .Constant do return op.text
	node := op.node
	if node == nil {
		node = &ast.Expr{}
	}
	return literal(c, by_f64(op), default_type(c, op.type), node).text
}

lower_choice :: proc(c: ^Compiler, node: ^ast.Node, cond_e, yes_e, no_e: ^ast.Expr, hint: ^Type) -> Operand {
	cond := lower_expr(c, cond_e, nil)
	if cond.mode == .Tuple do cond = convert(c, cond, nil, cond_e)
	if cond.mode == .Invalid do return cond
	hint := hint if hint != nil else type_alone(c, yes_e, no_e)
	start, branch, others := len(c.out.lines), len(c.f.writes), len(c.f.aside)
	defer take_back(c, others) // What one side changes isn't changed for the other
	yes, no: Operand
	yes_lines, no_lines: []Line
	if (is_implicit(yes_e) || takes_type(c, yes_e) && !takes_type(c, no_e) && !is_bare(c, no_e)) && hint == nil {
		no = lower_expr(c, no_e, nil)
		no_lines = cut(c, start)
		put_aside(c, branch)
		yes = lower_expr(c, yes_e, no.type)
		yes_lines = cut(c, start)
	} else {
		yes = lower_expr(c, yes_e, hint)
		yes_lines = cut(c, start)
		put_aside(c, branch)
		no = lower_expr(c, no_e, hint if hint != nil else yes.type)
		no_lines = cut(c, start)
	}
	if yes.mode == .Tuple do yes = convert(c, yes, nil, yes_e)
	if no.mode == .Tuple do no = convert(c, no, nil, no_e)
	if op_error(yes, no) do return invalid(c)
	// Not a constant, even of constants: Odin works with what comes of it as with a variable. The one that has a type
	// gives it to the other
	type := yes.type
	if is_untyped(type) || yes.mode == .Nil {
		type = no.type if !is_untyped(no.type) else wider_untyped(c, yes.type, no.type)
	}
	if hint != nil && is_untyped(type) do type = hint
	// `P{} if c else {}`: each is made one of these
	if hint != nil && (hint.kind == .Maybe || hint.kind == .Union) && yes.type != no.type do type = hint
	type = default_type(c, type)
	if type.kind == .Pointer {
		return fail(
			c,
			node,
			"a pointer in a simulation names one place, known when the game is built",
			"choose the index or the Entity, and take the pointer after",
		)
	}
	yes, no = convert(c, yes, type, yes_e), convert(c, no, type, no_e)
	if op_error(yes, no) do return invalid(c)
	own := holds_storage(type)
	if own && (!may_copy(c, yes, yes_e) || !may_copy(c, no, no_e)) do return invalid(c)
	// Purr's own `?:` gives no T?
	if len(yes_lines) == 0 && len(no_lines) == 0 && !own && type.kind != .Maybe && !neither_typed(yes, no) {
		result := value_of(type, fmt.aprintf("(%s ? %s : %s)", text_of(c, cond), yes.text, no.text))
		join(&result, cond, yes, no)
		return result
	}
	name := temp_name(c)
	emit(c, "mut %s %s = %s;", purr_type(c, type), name, zero_text(c, type))
	emit(c, "if (%s)", text_of(c, cond))
	open(c)
	paste(c, yes_lines, 1)
	emit(c, "%s = %s;", name, yes.text)
	close(c)
	emit(c, "else")
	open(c)
	paste(c, no_lines, 1)
	emit(c, "%s = %s;", name, no.text)
	close(c)
	result := value_of(type, name)
	result.owned = own
	return result
}

// Two sides of which neither says to Purr what type it is
@(private = "file")
neither_typed :: proc(yes, no: Operand) -> bool {
	return(
		yes.text == "default" && no.text == "default" ||
		strings.has_prefix(yes.text, "[") ||
		strings.has_prefix(no.text, "[") \
	)
}
