// Operators on two values: arithmetic, comparisons and shifts, of constants and of what's known only in the match.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:odin/tokenizer"
import "core:strings"

operator_text :: proc(k: tokenizer.Token_Kind) -> string {
	#partial switch k {
	case .Add:
		return "+"
	case .Sub:
		return "-"
	case .Mul:
		return "*"
	case .Quo:
		return "/"
	case .Mod:
		return "%"
	case .Mod_Mod:
		return "%%"
	case .And:
		return "&"
	case .Or:
		return "|"
	case .Xor:
		return "^"
	case .And_Not:
		return "&~"
	case .Shl:
		return "<<"
	case .Shr:
		return ">>"
	case .Cmp_Eq:
		return "=="
	case .Not_Eq:
		return "!="
	case .Lt:
		return "<"
	case .Gt:
		return ">"
	case .Lt_Eq:
		return "<="
	case .Gt_Eq:
		return ">="
	}
	return ""
}

// What comes of two operands. Only `&&`, `||` and `in` are lowered elsewhere
binary :: proc(c: ^Compiler, a, b: Operand, k: tokenizer.Token_Kind, node: ^ast.Node) -> Operand {
	a, b := a, b
	if a.mode == .Nil || b.mode == .Nil do return with_nil(c, b if a.mode == .Nil else a, k, node)
	if a.mode == .Type && b.mode == .Type && (k == .Cmp_Eq || k == .Not_Eq) {
		return constant(c.basic[.Untyped_Bool], (a.type == b.type) == (k == .Cmp_Eq))
	}
	if a.mode == .Type || b.mode == .Type do return fail(c, node, "types can't be compared this way")
	if is_shift(k) do return shift(c, a, b, k, node)
	if a.mode == .Constant && b.mode == .Constant {
		if result, folded := of_constants(c, a, b, k, node); folded do return result
	}
	if k == .Mul {
		for t in ([]^Type{a.type, b.type}) {
			if t.kind == .Matrix || t.kind == .Quaternion do return multiply(c, a, b, node)
		}
	}
	a, b = to_one_type(c, a, b, k, node)
	if op_error(a, b) do return invalid(c)
	type := a.type if a.type.kind == .Array || b.type.kind != .Array else b.type
	if is_comparison(k) do return comparison(c, a, b, type, k, node)
	return calculate(c, a, b, type, k, node)
}

@(private = "file")
with_nil :: proc(c: ^Compiler, x: Operand, k: tokenizer.Token_Kind, node: ^ast.Node) -> Operand {
	if k != .Cmp_Eq && k != .Not_Eq do return fail(c, node, "nil can only be compared with == and !=")
	result := value_of(c.basic[.Untyped_Bool], "")
	join(&result, x)
	#partial switch x.type.kind {
	case .Maybe:
		result.text = fmt.aprintf("(%s %s null)", x.text, operator_text(k))
		return result
	case .Union:
		result.text = fmt.aprintf("(%s.tag %s 0)", x.text, operator_text(k))
		return result
	case .Pointer:
		return fail(
			c,
			node,
			"a pointer in a simulation always points at something",
			"for a component that may not be there, use `if c, ok := sim.edit(world, entity, C); ok`",
		)
	}
	return fail(c, node, fmt.aprintf("a %s is never nil in a match", x.type.odin), "ask for its len()")
}

// Two constants. Not `folded` when their type has none that can be worked out here
@(private = "file")
of_constants :: proc(
	c: ^Compiler,
	a, b: Operand,
	k: tokenizer.Token_Kind,
	node: ^ast.Node,
) -> (
	result: Operand,
	folded: bool,
) {
	bool_type := c.basic[.Untyped_Bool]
	type := a.type
	if is_untyped(a.type) && is_untyped(b.type) {
		type = wider_untyped(c, a.type, b.type)
	} else if is_untyped(a.type) {
		type = b.type
	}
	if type.kind != .Basic && type.kind != .Enum && type.kind != .Bit_Set do return
	av, bv := a.value, b.value
	// 2.0 as an integer
	if type.kind == .Basic && is_integer(type) {
		if n, ok := whole_of(av); ok do av = n
		if n, ok := whole_of(bv); ok do bv = n
	} else if type.kind == .Basic && is_float(type) {
		if is_untyped(type) {
			av, bv = untyped_float(av), untyped_float(bv)
		} else {
			av, bv = rounded(av, type, a.type), rounded(bv, type, b.type)
			_, exact_a := av.(Exact)
			_, exact_b := bv.(Exact)
			if exact_a != exact_b do av, bv = to_f64(av), to_f64(bv)
		}
	}
	kind := k
	if type.kind == .Bit_Set {
		#partial switch k {
		case .Add:
			kind = .Or
		case .Sub:
			kind = .And_Not
		case .Lt_Eq, .Gt_Eq, .Lt, .Gt:
			x, y := av.(i128), bv.(i128)
			if k == .Gt_Eq || k == .Gt do x, y = y, x
			return constant(bool_type, x & y == x && (k == .Lt_Eq || k == .Gt_Eq || x != y)), true
		}
	}
	v, ok := fold(c, av, bv, kind, node)
	if !ok do return fail(c, node, "this can't be worked out"), true
	if is_comparison(k) do return constant(bool_type, v), true
	return constant(type, v) if is_untyped(type) else literal(c, v, type, node), true
}

// Both as values of one type; of an array and a number, the number stays one
@(private = "file")
to_one_type :: proc(c: ^Compiler, a, b: Operand, k: tokenizer.Token_Kind, node: ^ast.Node) -> (Operand, Operand) {
	a, b := a, b
	if a.type != b.type {
		switch {
		case is_untyped(a.type) && is_untyped(b.type):
			t :=
				default_type(c, wider_untyped(c, a.type, b.type)) if a.mode == .Constant || b.mode == .Constant else a.type
			a, b = convert(c, a, t, node), convert(c, b, t, node)
		case is_untyped(a.type) || a.type == scalar_of(b.type) && b.type.kind == .Array:
			// Purr has number op vector
			if b.type.kind == .Array && is_vector(b.type) && !is_comparison(k) {
				a = convert(c, a, b.type.elem, node)
			} else {
				a = convert(c, a, b.type, node)
			}
		case is_untyped(b.type) || b.type == scalar_of(a.type) && a.type.kind == .Array:
			if a.type.kind == .Array && is_vector(a.type) && !is_comparison(k) {
				b = convert(c, b, a.type.elem, node)
			} else {
				b = convert(c, b, a.type, node)
			}
		case is_entity(a.type) && is_entity(b.type): // A Ref and an Entity
		case a.type.kind == .Union || a.type.kind == .Maybe || b.type.kind == .Union || b.type.kind == .Maybe:
			return fail(c, node, "take the value out before comparing it", "`v, ok := x.?`"), b
		case:
			return fail(
					c,
					node,
					fmt.aprintf("internal: %s %s %s", a.type.odin, operator_text(k), b.type.odin),
					"please report this",
				),
				b
		}
	} else if is_untyped(a.type) && !is_bool(a.type) {
		t := default_type(c, a.type)
		a, b = convert(c, a, t, node), convert(c, b, t, node)
	}
	return a, b
}

scalar_of :: proc(t: ^Type) -> ^Type {return t.elem if t.kind == .Array else nil}

@(private = "file")
calculate :: proc(c: ^Compiler, a, b: Operand, type: ^Type, k: tokenizer.Token_Kind, node: ^ast.Node) -> Operand {
	result := value_of(type, "")
	join(&result, a, b)
	at, bt, op := text_of(c, a), text_of(c, b), operator_text(k)
	#partial switch type.kind {
	case .Basic:
		if is_string(type) {
			return fail(c, node, "text can't be added in Odin", "sim.format(\"%s%s\", a, b) joins two")
		}
		if is_bool(type) {
			#partial switch k {
			case .And:
				op = "&&"
			case .Or:
				op = "||"
			case .Xor:
				op = "!="
			case:
				return fail(c, node, "bools can't be calculated with")
			}
			// Both sides are always worked out, as in Odin
			if b.effects do at, bt = keep(c, a).text, keep(c, b).text
			result.text = fmt.aprintf("(%s %s %s)", at, op, bt)
			return result
		}
		result.text = integer_or_float(c, type, at, bt, k)
		if result.text == "" do return fail(c, node, fmt.aprintf("%s has no %s in a simulation", type.odin, op))
		return result
	case .Array:
		if !is_vector(type) do return array_op(c, a, b, op, node, false)
		if k == .Mod || k == .Mod_Mod || k == .And || k == .Or || k == .Xor || k == .And_Not {
			return array_op(c, a, b, op, node, false)
		}
		result.text = fmt.aprintf("(%s %s %s)", at, op, bt)
		return result
	case .Bit_Set:
		#partial switch k {
		case .Add, .Or:
			result.text = fmt.aprintf("(%s | %s)", at, bt)
		case .Sub, .And_Not:
			result.text = fmt.aprintf("(%s & ~%s)", at, bt)
		case .And:
			result.text = fmt.aprintf("(%s & %s)", at, bt)
		case .Xor:
			result.text = fmt.aprintf("(%s ^ %s)", at, bt)
		case:
			return fail(c, node, fmt.aprintf("a bit_set has no %s", op))
		}
		return result
	case .Matrix, .Quaternion:
		return componentwise(c, a, b, op, node)
	case .Enum:
		return fail(c, node, "an enum can't be calculated with", "make it a number first: i32(kind)")
	}
	return fail(c, node, fmt.aprintf("a %s can't be calculated with", type.odin))
}

integer_or_float :: proc(c: ^Compiler, type: ^Type, a, b: string, k: tokenizer.Token_Kind) -> string {
	op := operator_text(k)
	if is_float(type) {
		#partial switch k {
		case .Add, .Sub, .Mul, .Quo:
			return fmt.aprintf("(%s %s %s)", a, op, b)
		}
		return ""
	}
	// Purr's chars aren't calculated with
	if is_basic(type, .Rune) {
		text := integer_or_float(c, c.basic[.I32], fmt.aprintf("int(%s)", a), fmt.aprintf("int(%s)", b), k)
		return fmt.aprintf("char(%s)", text) if text != "" else ""
	}
	p := purr_type(c, type) if !is_basic(type, .U8) else "int"
	#partial switch k {
	case .Add, .Sub, .Mul:
		return wrap(type, fmt.aprintf("(%s %s %s)", a, op, b))
	case .And, .Or, .Xor:
		text := fmt.aprintf("(%s %s %s)", a, op, b)
		return text if !is_basic(type, .U8) else wrap(type, text)
	case .And_Not:
		text := fmt.aprintf("(%s & ~%s)", a, b)
		return text if !is_basic(type, .U8) else wrap(type, text)
	case .Quo, .Mod:
		// By zero: x / 0 == 0 and x % 0 == x, which the native side is built for too
		if is_unsigned64(type) {
			name := helper(
				c,
				"u64_div",
				"long NAME(long a, long b)\n{\n    if (b == 0L) return 0L;\n    if (b < 0L) return (a ^ (-9223372036854775807L - 1L)) < (b ^ (-9223372036854775807L - 1L)) ? 0L : 1L;\n    if (a >= 0L) return a / b;\n    var q = (((a >> 1) & 9223372036854775807L) / b) << 1;\n    var r = a - q * b;\n    return (r ^ (-9223372036854775807L - 1L)) < (b ^ (-9223372036854775807L - 1L)) ? q : q + 1L;\n}",
			)
			if k == .Quo do return fmt.aprintf("%s(%s, %s)", name, a, b)
			mod := helper(
				c,
				"u64_mod",
				fmt.aprintf("long NAME(long a, long b)\n{{\n    return b == 0L ? a : a - %s(a, b) * b;\n}}", name),
			)
			return fmt.aprintf("%s(%s, %s)", mod, a, b)
		}
		if k == .Mod && !not_zero(b) {
			name := helper(
				c,
				fmt.aprintf("rem_%s", p),
				fmt.aprintf(
					"%s NAME(%s a, %s b)\n{{\n    return b == %s ? a : a %% b;\n}}",
					p,
					p,
					p,
					"0L" if p == "long" else "0",
				),
			)
			return wrap(type, fmt.aprintf("%s(%s, %s)", name, a, b))
		}
		return wrap(type, fmt.aprintf("(%s %s %s)", a, op, b))
	case .Mod_Mod:
		if is_unsigned64(type) || type.basic == .U8 || type.basic == .U16 || type.basic == .U32 {
			return integer_or_float(c, type, a, b, .Mod)
		}
		zero := "0L" if p == "long" else "0"
		name := helper(
			c,
			fmt.aprintf("mod_%s", p),
			fmt.aprintf(
				"%s NAME(%s a, %s b)\n{{\n    if (b == %s) return a;\n    var r = a %% b;\n    return r != %s && (r ^ b) < %s ? r + b : r;\n}}",
				p,
				p,
				p,
				zero,
				zero,
				zero,
			),
		)
		return(
			wrap(type, fmt.aprintf("%s(%s, %s)", name, a, b)) if type.basic != .I32 && !in_long(type) else fmt.aprintf("%s(%s, %s)", name, a, b) \
		)
	}
	return ""
}

// Whether it's a number written out, and not 0
@(private = "file")
not_zero :: proc(text: string) -> bool {
	s := strings.trim_suffix(strings.trim(text, "()-"), "L")
	some := false
	for r in s {
		if r < '0' || r > '9' do return false
		some |= r != '0'
	}
	return some
}

shift :: proc(c: ^Compiler, a, b: Operand, k: tokenizer.Token_Kind, node: ^ast.Node) -> Operand {
	a, b := a, b
	if a.mode == .Constant && b.mode == .Constant {
		v, ok := fold(c, a.value, b.value, k, node)
		if !ok do return fail(c, node, "this can't be worked out")
		if is_untyped(a.type) do return constant(a.type, v)
		if n, whole := v.(i128); whole do v = wrapped(n, a.type.basic)
		return literal(c, v, a.type, node)
	}
	a = convert(c, a, nil, node)
	if op_error(a) do return a
	if !is_integer(a.type) do return fail(c, node, fmt.aprintf("a %s can't be shifted", a.type.odin))
	long := in_long(a.type)
	bits := 64 if long else 32
	logical := is_unsigned64(a.type) && k == .Shr
	result := value_of(a.type, "")
	join(&result, a, b)
	p := "long" if long else "int"
	if logical {
		name := helper(
			c,
			"u64_shr",
			"long NAME(long x, long n)\n{\n    if (n < 0L || n >= 64L) return 0L;\n    return n == 0L ? x : ((x >> 1) & 9223372036854775807L) >> int(n - 1L);\n}",
		)
		count := number_cast(c, default_type(c, b.type), c.basic[.I64], text_of(c, b))
		result.text = fmt.aprintf("%s(%s, %s)", name, a.text, count)
		return result
	}
	if b.mode == .Constant {
		n := b.value.(i128) or_else -1
		if n < 0 do return fail(c, node, "nothing can be shifted by this")
		// Every bit is out: Purr would go round and start again
		if n >= i128(bits) {
			if k == .Shl {
				discard(c, a)
				return literal(c, i128(0), a.type, node)
			}
			n = i128(bits - 1)
		}
		result.text = fmt.aprintf("(%s %s %d)", a.text, operator_text(k), n)
	} else {
		b = convert(c, b, nil, node)
		if op_error(b) do return b
		count := number_cast(c, b.type, c.basic[.I64], b.text)
		zero := "0L" if long else "0"
		name: string
		if k == .Shl {
			name = helper(
				c,
				fmt.aprintf("shl_%s", p),
				fmt.aprintf(
					"%s NAME(%s x, long n)\n{{\n    return n < 0L || n >= %dL ? %s : x << int(n);\n}}",
					p,
					p,
					bits,
					zero,
				),
			)
		} else {
			name = helper(
				c,
				fmt.aprintf("shr_%s", p),
				fmt.aprintf(
					"%s NAME(%s x, long n)\n{{\n    return x >> (n < 0L || n >= %dL ? %d : int(n));\n}}",
					p,
					p,
					bits,
					bits - 1,
				),
			)
		}
		result.text = fmt.aprintf("%s(%s, %s)", name, a.text, count)
	}
	if k == .Shl || is_basic(a.type, .U8) do result.text = wrap(a.type, result.text)
	return result
}

comparison :: proc(c: ^Compiler, a, b: Operand, type: ^Type, k: tokenizer.Token_Kind, node: ^ast.Node) -> Operand {
	a, b := a, b
	if type.kind == .Bit_Set && k != .Cmp_Eq && k != .Not_Eq {
		both := [2]Operand{a, b}
		keep_in_order(c, both[:])
		a, b = both[0], both[1]
	}
	result := value_of(c.basic[.Untyped_Bool], "")
	join(&result, a, b)
	at, bt, op := text_of(c, a), text_of(c, b), operator_text(k)
	if is_basic(type, .Int) &&
	   type.purr == "" &&
	   (a.narrow != "" || a.mode == .Constant && fits_i32(a)) &&
	   (b.narrow != "" || b.mode == .Constant && fits_i32(b)) {
		at = a.narrow if a.narrow != "" else integer_text(a.value.(i128), false)
		bt = b.narrow if b.narrow != "" else integer_text(b.value.(i128), false)
	}
	equality := k == .Cmp_Eq || k == .Not_Eq
	#partial switch type.kind {
	case .Basic:
		if is_string(type) && !equality {
			result.text = fmt.aprintf("(%s.CompareTo(%s) %s 0)", at, bt, op)
			return result
		}
		if is_unsigned64(type) && !equality {
			result.text = fmt.aprintf(
				"((%s ^ (-9223372036854775807L - 1L)) %s (%s ^ (-9223372036854775807L - 1L)))",
				at,
				op,
				bt,
			)
			return result
		}
		if is_basic(type, .Rune) && !equality {
			result.text = fmt.aprintf("(int(%s) %s int(%s))", at, op, bt)
			return result
		}
		if type.purr != "" && !equality {
			result.text = fmt.aprintf("(int(%s) %s int(%s))", at, op, bt)
			return result
		}
		result.text = fmt.aprintf("(%s %s %s)", at, op, bt)
		return result
	case .Enum:
		result.text =
			fmt.aprintf("(%s %s %s)", at, op, bt) if equality else fmt.aprintf("(int(%s) %s int(%s))", at, op, bt)
		return result
	case .Bit_Set:
		switch op {
		case "==", "!=":
			result.text = fmt.aprintf("(%s %s %s)", at, op, bt)
		case "<=":
			result.text = fmt.aprintf("((%s & %s) == %s)", at, bt, at)
		case ">=":
			result.text = fmt.aprintf("((%s & %s) == %s)", at, bt, bt)
		case "<":
			result.text = fmt.aprintf("((%s & %s) == %s && %s != %s)", at, bt, at, at, bt)
		case ">":
			result.text = fmt.aprintf("((%s & %s) == %s && %s != %s)", at, bt, bt, at, bt)
		}
		return result
	}
	if !equality do return fail(c, node, fmt.aprintf("a %s has no order", type.odin))
	same := equal_text(c, type, at, bt, node)
	if same == "" do return invalid(c)
	result.text = same if k == .Cmp_Eq else fmt.aprintf("(!%s)", same)
	return result
}

// a == b, whatever they are: Purr compares numbers, vectors, texts and ids, and the rest is made of those
equal_text :: proc(c: ^Compiler, t: ^Type, a, b: string, node: ^ast.Node) -> string {
	if purr_compares(t) do return fmt.aprintf("(%s == %s)", a, b)
	#partial switch t.kind {
	case .Struct:
		if t.purr != "" {
			fail(c, node, fmt.aprintf("two %ss can't be compared", t.odin))
			return ""
		}
	case .Quaternion:
		return fmt.aprintf("(%s.value == %s.value)", a, b)
	case .Maybe, .Union, .Matrix, .Dynamic, .Map, .Slice, .Pointer, .Proc, .Tuple:
		fail(c, node, fmt.aprintf("two %ss can't be compared in a simulation", t.odin))
		return ""
	}
	p := purr_type(c, t)
	b_: strings.Builder
	fmt.sbprintf(&b_, "bool NAME(%s a, %s b)\n{{\n", p, p)
	if t.kind == .Struct {
		for f in t.fields {
			if f.name == "_" {
				fail(
					c,
					node,
					fmt.aprintf("two %ss can't be compared: Odin compares the field without a name too", t.odin),
					"give it a name",
				)
				return ""
			}
			inner := equal_text(c, f.type, fmt.aprintf("a.%s", f.purr), fmt.aprintf("b.%s", f.purr), node)
			if inner == "" do return ""
			fmt.sbprintf(&b_, "    if (!%s) return false;\n", inner)
		}
	} else {
		inner := equal_text(c, t.elem, "a[i]", "b[i]", node)
		if inner == "" do return ""
		fmt.sbprintf(
			&b_,
			"    for (mut int i = 0; i < %d; i += 1)\n    {{\n        if (!%s) return false;\n    }}\n",
			t.count,
			inner,
		)
	}
	strings.write_string(&b_, "    return true;\n}")
	return fmt.aprintf("%s(%s, %s)", helper(c, fmt.aprintf("same_%s", identifier(p)), strings.to_string(b_)), a, b)
}

// Whether Purr has a == for them
@(private = "file")
purr_compares :: proc(t: ^Type) -> bool {
	#partial switch t.kind {
	case .Basic, .Enum, .Bit_Set:
		return true
	case .Array:
		return is_vector(t)
	case .Struct:
		for name in ([]string{"Player_Id", "Prefab", "Audience", "Visibility_Group"}) {
			if api_named(t, name) do return true
		}
		return is_entity(t)
	}
	return false
}

// Arrays that aren't vectors, element by element
array_op :: proc(c: ^Compiler, a, b: Operand, op: string, node: ^ast.Node, unary: bool) -> Operand {
	a, b := a, b
	t := a.type if a.type.kind == .Array else b.type
	if t.elem.kind != .Basic {
		return fail(c, node, fmt.aprintf("a %s can't be calculated with in a simulation", t.odin), "write a loop")
	}
	k: tokenizer.Token_Kind
	for kind in ([]tokenizer.Token_Kind{.Add, .Sub, .Mul, .Quo, .Mod, .Mod_Mod, .And, .Or, .Xor, .And_Not}) {
		if operator_text(kind) == op do k = kind
	}
	if !unary {
		a, b =
			convert(c, a, t.elem if a.type.kind != .Array else t, node),
			convert(c, b, t.elem if b.type.kind != .Array else t, node)
		if op_error(a, b) do return invalid(c)
	}
	p, e := purr_type(c, t), purr_type(c, t.elem)
	a_all, b_all := a.type.kind == .Array, b.type.kind == .Array
	source: strings.Builder
	at := proc(t: ^Type, name: string, i: int) -> string {
		return fmt.aprintf("%s.%c", name, AXES[i]) if is_vector(t) else fmt.aprintf("%s[%d]", name, i)
	}
	fmt.sbprintf(
		&source,
		"%s NAME(%s a, %s b)\n{{\n    mut %s r = default;\n",
		p,
		p if a_all else e,
		p if b_all else e,
		p,
	)
	for i in 0 ..< t.count {
		x, y := at(t, "a", i) if a_all else "a", at(t, "b", i) if b_all else "b"
		one := integer_or_float(c, t.elem, x, y, k) if !unary else wrap(t.elem, fmt.aprintf("(-%s)", x))
		if one == "" do return fail(c, node, fmt.aprintf("a %s has no %s", t.odin, op))
		fmt.sbprintf(&source, "    %s = %s;\n", at(t, "r", i), one)
	}
	strings.write_string(&source, "    return r;\n}")
	word: string
	switch op {
	case "+":
		word = "add"
	case "-":
		word = "sub"
	case "*":
		word = "mul"
	case "/":
		word = "div"
	case "%":
		word = "mod"
	case "%%":
		word = "floor_mod"
	case "&":
		word = "and"
	case "|":
		word = "or"
	case "^":
		word = "xor"
	case "&~":
		word = "and_not"
	}
	name := helper(
		c,
		fmt.aprintf(
			"%s_%s_%s%s",
			"neg" if unary else word,
			identifier(fmt.aprintf("%s_%s", p, t.elem.basic)),
			"a" if a_all else "n",
			"a" if b_all else "n",
		),
		strings.to_string(source),
	)
	result := value_of(t, fmt.aprintf("%s(%s, %s)", name, a.text, b.text))
	join(&result, a, b)
	return result
}

componentwise :: proc(c: ^Compiler, a, b: Operand, op: string, node: ^ast.Node) -> Operand {
	if op != "+" && op != "-" do return fail(c, node, fmt.aprintf("a %s has no %s in a simulation", a.type.odin, op))
	p := purr_type(c, a.type)
	text: strings.Builder
	fmt.sbprintf(&text, "%s NAME(%s a, %s b)\n{{\n    return %s(", p, p, p, p)
	if a.type.kind == .Matrix {
		for i in 0 ..< a.type.count do fmt.sbprintf(&text, "%sa.c%d %s b.c%d", ", " if i > 0 else "", i, op, i)
	} else {
		for r, i in "xyzw" do fmt.sbprintf(&text, "%sa.value.%c %s b.value.%c", ", " if i > 0 else "", r, op, r)
	}
	strings.write_string(&text, ");\n}")
	result := value_of(
		a.type,
		fmt.aprintf(
			"%s(%s, %s)",
			helper(c, fmt.aprintf("%s_%s", "add" if op == "+" else "sub", p), strings.to_string(text)),
			a.text,
			b.text,
		),
	)
	join(&result, a, b)
	return result
}

// ----------------------------------------------------------------------------------------------------------- constants

// What comes of two constants. Not `ok` where it can't be worked out, or has been refused
fold :: proc(c: ^Compiler, a, b: Value, k: tokenizer.Token_Kind, node: ^ast.Node) -> (v: Value, ok: bool) {
	#partial switch x in a {
	case bool:
		y := b.(bool) or_return
		#partial switch k {
		case .Cmp_Eq:
			return x == y, true
		case .Not_Eq, .Xor:
			return x != y, true
		case .And:
			return x && y, true
		case .Or:
			return x || y, true
		}
		return
	case string:
		y := b.(string) or_return
		if k == .Add do return strings.concatenate({x, y}), true
		return fold_comparison(x, y, k)
	case i128:
		if y, both := b.(i128); both do return fold_whole(c, x, y, k, node)
	}
	#partial switch _ in b {
	case i128, f64, Exact:
	case:
		return
	}
	if k == .Quo && is_zero(b) {
		fail(c, node, "this divides by zero")
		return
	}
	// Untyped: exact until it gets a type
	_, exact_a := a.(Exact)
	_, exact_b := b.(Exact)
	if (exact_a || exact_b) && !((is_special(a) || is_special(b)) && is_comparison(k)) {
		#partial switch k {
		case .Add, .Sub, .Mul, .Quo:
			return exact_float(a, b, k)
		}
		return fold_comparison(exact_compare(exact_of(a), exact_of(b)), 0, k)
	}
	x, y := to_f64(a), to_f64(b)
	#partial switch k {
	case .Add:
		return x + y, true
	case .Sub:
		return x - y, true
	case .Mul:
		return x * y, true
	case .Quo:
		return x / y, true
	}
	return fold_comparison(x, y, k)
}

@(private = "file")
is_zero :: proc(v: Value) -> bool {
	x, is := v.(Exact)
	return exact_compare(x, exact_of(i128(0))) == 0 if is else to_f64(v) == 0
}

@(private = "file")
fold_comparison :: proc(x, y: $T, k: tokenizer.Token_Kind) -> (v: Value, ok: bool) {
	#partial switch k {
	case .Cmp_Eq:
		return x == y, true
	case .Not_Eq:
		return x != y, true
	case .Lt:
		return x < y, true
	case .Gt:
		return x > y, true
	case .Lt_Eq:
		return x <= y, true
	case .Gt_Eq:
		return x >= y, true
	}
	return
}

@(private = "file")
fold_whole :: proc(c: ^Compiler, x, y: i128, k: tokenizer.Token_Kind, node: ^ast.Node) -> (v: Value, ok: bool) {
	#partial switch k {
	case .Add, .Sub, .Mul:
		if abs(f64(x)) + abs(f64(y)) > 1e37 || k == .Mul && abs(f64(x) * f64(y)) > 1e37 do return
		return x + y if k == .Add else x - y if k == .Sub else x * y, true
	case .Quo, .Mod, .Mod_Mod:
		if y == 0 {
			fail(c, node, "this divides by zero")
			return
		}
		return x / y if k == .Quo else x % y if k == .Mod else x %% y, true
	case .And:
		return x & y, true
	case .Or:
		return x | y, true
	case .Xor:
		return x ~ y, true
	case .And_Not:
		return x &~ y, true
	case .Shl:
		if y < 0 || y > 124 || abs(x) >= 1 << uint(125 - y) do return
		return x << uint(y), true
	case .Shr:
		if y < 0 do return
		return x >> uint(min(y, 126)), true
	}
	return fold_comparison(x, y, k)
}
