package compiler

import "core:fmt"
import "core:math"
import "core:odin/ast"
import "core:strconv"
import "core:strings"
import "core:unicode/utf8"

Value :: union {
	i128,
	f64,
	Exact,
	string,
	bool,
} // An untyped number with a fraction is Exact, a typed one f64

Mode :: enum {
	Invalid, // Already said why
	None, // A call that gives nothing
	Value,
	Place, // A variable or a part of one
	Constant,
	Nil,
	Type,
	Package,
	Proc,
	Group,
	Builtin,
	Tuple, // Several results: `parts`
	Query, // A `[]Row` parameter
	Row, // One of its rows
}

Operand :: struct {
	mode:        Mode,
	type:        ^Type,
	text:        string, // Purr, safe to put next to any operator
	value:       Value,
	node:        ^ast.Expr,
	effects:     bool, // Working it out changes something or draws a random number
	reads:       bool, // What it gives depends on something that can change
	indexed:     bool, // A place inside a list, an array or a map, which can't be passed to change
	loose:       bool, // One of its indices can still change, and it names another place then
	// It's in a map, and this variable is its key: Odin reads it once more when the element is put there
	key:         string,
	// A place's: the lists, maps and unions it's inside of. What replaces one leaves the place behind
	lists:       []string,
	origin:      string, // The place it was read from, whatever `text` is by now
	at:          int, // How much had been changed when it was worked out: what's in `writes` from there on came later
	local:       ^Local, // The variable a place is in
	owned:       bool, // A new value, whose lists nobody else has
	parts:       []Operand,
	decl:        ^Decl,
	name:        string, // A built-in procedure's
	row:         ^Row,
	split:       []string, // A row that a procedure was given: each field of it is a parameter of its own
	vector:      ^Type, // What `name` is a number of
	// A matrix's column at a place known only now: what `name` begins with for a number of it, and `text` while it's
	// still that
	column:      [2]string,
	narrow:      string, // An int's text that's in a Purr int, when it always fits one
	itself:      bool, // The match's singleton, not a value like it: Purr has no values of its type
	refers:      ^Type, // The Ref whose Entity a place is
	optional_ok: bool, // A tuple that can be used as its first alone
}

invalid :: proc(c: ^Compiler) -> Operand {return {mode = .Invalid, type = c.basic[.Invalid]}}

fail :: proc(c: ^Compiler, node: ^ast.Node, text: string, note := "") -> Operand {
	if !c.f.env.quiet do error_at(c, node.pos, text, note)
	return invalid(c)
}

value_of :: proc(type: ^Type, text: string) -> Operand {return {mode = .Value, type = type, text = text}}

join :: proc(into: ^Operand, parts: ..Operand) {
	for p in parts {
		into.effects |= p.effects
		into.reads |= p.reads
	}
}

constant :: proc(type: ^Type, value: Value) -> Operand {return {mode = .Constant, type = type, value = value}}

to_f64 :: proc(v: Value) -> f64 {
	#partial switch x in v {
	case i128:
		return f64(x)
	case f64:
		return x
	case Exact:
		return exact_f64(x)
	}
	return 0
}

// ----------------------------------------------------------------------------------------------------- constants alone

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

// ------------------------------------------------------------------------------------------------------------ literals

float_text :: proc(x: f64, double: bool) -> string {
	if math.is_nan(x) do return "Math.AsFloat(0x7fc00000)" if !double else "double(Math.AsFloat(0x7fc00000))"
	if math.is_inf(x) {
		bits := "0x7f800000" if x > 0 else "0xff800000"
		return fmt.aprintf("Math.AsFloat(%s)", bits) if !double else fmt.aprintf("double(Math.AsFloat(%s))", bits)
	}
	buffer: [512]byte
	text: string
	if double {
		text = strings.clone(strconv.write_float(buffer[:], x, 'g', 17, 64))
		short := strconv.write_float(buffer[:], x, 'g', -1, 64)
		if back, ok := strconv.parse_f64(strings.trim_prefix(short, "+")); ok && back == x {
			text = strings.clone(short)
		}
	} else {
		// The shortest that comes back as the same f32 even by way of an f64; else all of its digits
		text = strings.clone(strconv.write_float(buffer[:], f64(f32(x)), 'g', -1, 32))
		if back, ok := strconv.parse_f64(strings.trim_prefix(text, "+")); !ok || f32(back) != f32(x) {
			text = strings.clone(strconv.write_float(buffer[:], f64(f32(x)), 'g', 17, 64))
		}
	}
	text = strings.trim_prefix(text, "+")
	if !strings.contains_any(text, ".e") do text = fmt.aprintf("%s.0", text)
	if at := strings.index_byte(text, 'e'); at >= 0 && !strings.contains_rune(text[:at], '.') {
		text = fmt.aprintf("%s.0%s", text[:at], text[at:])
	}
	text, _ = strings.replace(text, "e+", "e", 1)
	if double do text = fmt.aprintf("%sd", text)
	return fmt.aprintf("(%s)", text) if text[0] == '-' else text
}

integer_text :: proc(v: i128, long: bool) -> string {
	v := v
	if long {
		if v > i128(max(i64)) do v -= 1 << 64 // A u64's upper half, as the bits it is
		if v == i128(min(i64)) do return "(-9223372036854775807L - 1L)"
		return fmt.aprintf("(-%dL)", -v) if v < 0 else fmt.aprintf("%dL", v)
	}
	if v == i128(min(i32)) do return "(-2147483647 - 1)"
	return fmt.aprintf("(-%d)", -v) if v < 0 else fmt.aprintf("%d", v)
}

string_text :: proc(s: string) -> (text: string, ok: bool) {
	if !utf8.valid_string(s) do return "", false
	b: strings.Builder
	strings.write_byte(&b, '"')
	for r in s {
		switch r {
		case '"':
			strings.write_string(&b, `\"`)
		case '\\':
			strings.write_string(&b, `\\`)
		case '\n':
			strings.write_string(&b, `\n`)
		case '\r':
			strings.write_string(&b, `\r`)
		case '\t':
			strings.write_string(&b, `\t`)
		case 0 ..< 32:
			return "", false
		case:
			strings.write_rune(&b, r)
		}
	}
	strings.write_byte(&b, '"')
	return strings.to_string(b), true
}

enum_text :: proc(c: ^Compiler, t: ^Type, value: i128) -> string {
	for v in t.values {
		if v.value == value do return fmt.aprintf("%s.%s", purr_type(c, t), v.purr)
	}
	return fmt.aprintf("%s(%s)", purr_type(c, t), integer_text(value, false))
}

integer_range :: proc(b: Basic) -> (low, high: i128) {
	#partial switch b {
	case .I8:
		return -128, 127
	case .I16:
		return -32768, 32767
	case .I32:
		return i128(min(i32)), i128(max(i32))
	case .I64, .Int:
		return i128(min(i64)), i128(max(i64))
	case .U8:
		return 0, 255
	case .U16:
		return 0, 65535
	case .U32:
		return 0, 4294967295
	case .U64, .Uint:
		return 0, i128(max(u64))
	}
	return
}

// The constant as a value of a type that isn't untyped. Its text is Purr's literal.
literal :: proc(c: ^Compiler, value: Value, t: ^Type, node: ^ast.Node) -> Operand {
	op := constant(t, value)
	#partial switch t.kind {
	case .Basic:
		#partial switch t.basic {
		case .Bool, .Untyped_Bool:
			b, ok := value.(bool)
			if !ok do break
			op.text = "true" if b else "false"
			return op
		case .String, .Untyped_String:
			s, ok := value.(string)
			if !ok do break
			text, fine := string_text(s)
			if !fine {
				return fail(
					c,
					node,
					"text in a simulation can't hold this control character" if utf8.valid_string(s) else "text in a simulation is UTF-8, and this isn't",
				)
			}
			op.text = text
			return op
		case .F32, .F64:
			#partial switch _ in value {
			case i128, f64, Exact:
			case:
				return fail(c, node, "this isn't a number")
			}
			x := to_f64(value)
			if t.basic == .F32 {
				x = f64(f32(x))
				if exact, is := value.(Exact); is do x = f64(exact_f32(exact)) // Rounded once
			}
			op.value = x
			op.text = float_text(x, t.basic == .F64)
			return op
		case .Rune, .Untyped_Rune:
			n, ok := whole_of(value)
			if !ok do break
			op.value = n
			if n >= 32 && n < 127 && n != '\'' && n != '\\' {
				op.text = fmt.aprintf("'%c'", rune(n))
			} else {
				op.text = fmt.aprintf("char(%s)", integer_text(n, false))
			}
			return op
		case .I8, .I16, .I32, .I64, .Int, .U8, .U16, .U32, .U64, .Uint:
			#partial switch _ in value {
			case i128, f64, Exact:
			case:
				return fail(c, node, "this isn't a number")
			}
			n, whole := whole_of(value)
			if !whole do return fail(c, node, fmt.aprintf("%v isn't a whole number", to_f64(value)))
			low, high := integer_range(t.basic)
			if n < low || n > high do return fail(c, node, fmt.aprintf("%d doesn't fit %s", n, t.odin))
			op.value = n
			op.text = integer_text(n, in_long(t))
			if t.basic == .U8 do op.text = fmt.aprintf("byte(%s)", op.text)
			if t.purr != "" do op.text = fmt.aprintf("%s(%s)", t.purr, op.text)
			return op
		}
	case .Enum:
		if n, ok := value.(i128); ok {
			op.text = enum_text(c, t, n)
			return op
		}
	case .Bit_Set:
		if n, ok := value.(i128); ok {
			op.text = integer_text(i128(i32(u32(n))) if !wide_set(t) else n, wide_set(t))
			return op
		}
	}
	return fail(c, node, fmt.aprintf("this can't be a %s", t.odin))
}

default_type :: proc(c: ^Compiler, t: ^Type) -> ^Type {
	if t.kind != .Basic do return t
	#partial switch t.basic {
	case .Untyped_Bool:
		return c.basic[.Bool]
	case .Untyped_Int:
		return c.basic[.Int]
	case .Untyped_Float:
		return c.basic[.F64]
	case .Untyped_Rune:
		return c.basic[.Rune]
	case .Untyped_String:
		return c.basic[.String]
	}
	return t
}

// Arithmetic of the small and the unsigned integers is done in Purr's int and long, and brought back to their range
// here.
wrap :: proc(t: ^Type, text: string) -> string {
	if t.kind != .Basic do return text
	#partial switch t.basic {
	case .U8:
		return fmt.aprintf("byte(%s)", text)
	case .I8:
		return fmt.aprintf("((%s << 24) >> 24)", text)
	case .I16:
		return fmt.aprintf("((%s << 16) >> 16)", text)
	case .U16:
		return fmt.aprintf("(%s & 65535)", text)
	case .U32:
		return fmt.aprintf("(%s & 4294967295L)", text)
	}
	return text
}

// Zeros, whatever the type. A role with initial values of its own has them written out as zeros.
// Purr's `default` of a type where nothing else says which: what a procedure gives
zero_made :: proc(c: ^Compiler, t: ^Type) -> string {
	p := purr_type(c, t)
	// Which calls nothing
	if c.f != nil && c.f.constant {
		#partial switch t.kind {
		case .Struct:
			if t.purr == "" do return fmt.aprintf("%s {{ }}", p)
		case .Union:
			return fmt.aprintf("%s {{ }}", p)
		}
		return ""
	}
	return fmt.aprintf(
		"%s()",
		helper(c, fmt.aprintf("zero_%s", identifier(p)), fmt.aprintf("%s NAME() {{ return default; }}", p)),
	)
}

zero_text :: proc(c: ^Compiler, t: ^Type) -> string {
	#partial switch t.kind {
	case .Basic:
		if t.purr != "" do return "default"
		#partial switch t.basic {
		case .Bool:
			return "false"
		case .String:
			return `""`
		case .F32:
			return "0.0"
		case .F64:
			return "0.0d"
		case .Rune:
			return "char(0)"
		case .U8:
			return "byte(0)"
		}
		return "0L" if in_long(t) else "0"
	case .Maybe:
		return "null"
	case .Bit_Set:
		return "0L" if wide_set(t) else "0"
	case .Enum:
		return enum_text(c, t, 0)
	case .Struct:
		if is_record(t) || !starts_set(c, t) do return "default" // No row, which reads as zeros
		b: strings.Builder
		fmt.sbprintf(&b, "%s {{ ", purr_type(c, t))
		n := 0
		for f in t.fields {
			if f.name != "_" {
				fmt.sbprintf(&b, "%s%s = %s", ", " if n > 0 else "", f.purr, zero_text(c, f.type))
				n += 1
			}
		}
		strings.write_string(&b, " }")
		return strings.to_string(b)
	}
	return "default"
}

// --------------------------------------------------------------------------------------------------------- conversions

// In `v: Maybe(f32) = 3 / 2` each number is an f32 before they're divided, and it's 1.5. Whether that's what it is
// without
@(private = "file")
same_in_context :: proc(c: ^Compiler, op: Operand, want: ^Type) -> bool {
	if op.node == nil do return true
	saved := c.f.env.quiet
	c.f.env.quiet = true
	defer c.f.env.quiet = saved
	// `1 / 2 + z`: what's bare in it
	if op.mode != .Constant || !is_untyped(op.type) {
		#partial switch x in ast.unparen_expr(op.node).derived_expr {
		case ^ast.Binary_Expr:
			if is_comparison(x.op.kind) || is_shift(x.op.kind) do return true
			return bare_part_same(c, x.left, want) && bare_part_same(c, x.right, want)
		case ^ast.Unary_Expr:
			return bare_part_same(c, x.expr, want)
		case ^ast.Ternary_If_Expr:
			return bare_part_same(c, x.x, want) && bare_part_same(c, x.y, want)
		}
		return true
	}
	if !is_number(op.type) || !is_sum(op.node) do return true
	there := in_context(c, op.node, want)
	if there.mode != .Constant do return false
	alone := in_variant(c, op, want)
	return alone.mode == .Constant && alone.type == there.type && alone.text == there.text
}

@(private = "file")
bare_part_same :: proc(c: ^Compiler, e: ^ast.Expr, want: ^Type) -> bool {
	if !only_numbers(c, e) do return same_in_context(c, {mode = .Value, type = want, node = e}, want)
	op := lower_expr(c, e, nil)
	return op.mode == .Invalid || op.mode != .Constant || same_in_context(c, op, want)
}

// Whether nothing in it is known only in the match, so that working it out once more does nothing
@(private = "file")
only_numbers :: proc(c: ^Compiler, e: ^ast.Expr) -> bool {
	#partial switch x in ast.unparen_expr(e).derived_expr {
	case ^ast.Basic_Lit:
		return true
	case ^ast.Ident:
		if l := find_local(c, x.name); l != nil do return l.kind == .Constant && l.place.mode == .Constant
		d := decl_of(c, c.f.env.file, x)
		return d != nil && d.kind == .Constant
	case ^ast.Unary_Expr:
		return only_numbers(c, x.expr)
	case ^ast.Binary_Expr:
		return only_numbers(c, x.left) && only_numbers(c, x.right)
	case ^ast.Ternary_When_Expr:
		return only_numbers(c, x.x) && only_numbers(c, x.y)
	}
	return false
}

@(private = "file")
is_sum :: proc(e: ^ast.Expr) -> bool {
	#partial switch x in ast.unparen_expr(e).derived_expr {
	case ^ast.Binary_Expr:
		return true
	case ^ast.Unary_Expr:
		return is_sum(x.expr)
	}
	return false
}

// The literal as the variant that Odin chooses for it
@(private = "file")
in_variant :: proc(c: ^Compiler, op: Operand, want: ^Type) -> Operand {
	v := want.elem
	if want.kind == .Union do v = variant_of(c, op, want)
	for v != nil && v.kind == .Array do v = v.elem
	if v == nil || v.kind != .Basic do return invalid(c)
	return literal(c, by_f64(op), v, op.node)
}

@(private = "file")
in_context :: proc(c: ^Compiler, e: ^ast.Expr, want: ^Type) -> Operand {
	#partial switch x in ast.unparen_expr(e).derived_expr {
	case ^ast.Binary_Expr:
		if is_comparison(x.op.kind) || is_shift(x.op.kind) do break
		left, right := in_context(c, x.left, want), in_context(c, x.right, want)
		if left.mode != .Constant || right.mode != .Constant do return invalid(c)
		// The first says what it is
		if right.type != left.type {
			right = lower_expr(c, x.right, nil)
			if right.mode != .Constant || !is_untyped(right.type) do return invalid(c)
			right = literal(c, by_f64(right), left.type, x.right)
			if right.mode != .Constant do return right
		}
		return binary(c, left, right, x.op.kind, x)
	case ^ast.Unary_Expr:
		inner := in_context(c, x.expr, want)
		if inner.mode != .Constant || x.op.kind == .Add do return inner
		if x.op.kind != .Sub do return invalid(c)
		return binary(c, literal(c, i128(0), inner.type, x), inner, .Sub, x)
	}
	op := lower_expr(c, e, nil)
	if op.mode != .Constant || !is_untyped(op.type) do return invalid(c)
	// `a when X else b` is one of them
	if op.node != nil && op.node != e && is_sum(op.node) do return in_context(c, op.node, want)
	return in_variant(c, op, want)
}

// The variant that Odin chooses for a literal: what it is by itself, its own kind, any other number that can hold it, a
// vector of it
variant_of :: proc(c: ^Compiler, op: Operand, want: ^Type) -> (v: ^Type) {
	best := 0
	for t in want.results {
		if rank := variant_rank(c, op, t); rank > best {
			v, best = t, rank
		}
	}
	return
}

// How well a literal goes into a union's variant, 0 for not at all
@(private = "file")
variant_rank :: proc(c: ^Compiler, op: Operand, v: ^Type) -> int {
	if v.kind == .Array {
		rank := variant_rank(c, op, v.elem)
		return rank - 10 if rank > 10 else min(rank, 1)
	}
	if v.kind != .Basic do return 0
	from := op.type
	if !is_number(from) || !is_number(v) {
		return(
			14 if v == default_type(c, from) else 13 if is_string(v) == is_string(from) && is_bool(v) == is_bool(from) && is_number(v) == is_number(from) else 0 \
		)
	}
	whole := v.basic != .F32 && v.basic != .F64
	if op.mode == .Constant && whole {
		n, is := whole_of(op.value)
		if !is do return 0
		low, high := i128(min(i32)), i128(max(i32))
		if v.basic != .Rune do low, high = integer_range(v.basic)
		if n < low || n > high do return 0
	}
	if v == default_type(c, from) do return 14
	if from.basic == .Untyped_Float do return 12 if whole else 13
	return 13 if whole else 12
}

// `op` where a value of `want` goes, as Odin converts it by itself; `want` nil takes it as it is.
convert :: proc(c: ^Compiler, op: Operand, want: ^Type, node: ^ast.Node) -> Operand {
	op := op
	if !op.itself || want == nil || want == op.type || embeds(op.type, want) == nil do op = its_values(c, op)
	if op.mode == .Invalid || want != nil && is_invalid(want) do return invalid(c)
	#partial switch op.mode {
	case .None:
		return fail(c, node, "this gives no value")
	case .Tuple:
		if op.optional_ok do return convert(c, op.parts[0], want, node)
		return fail(c, node, "this gives several values")
	case .Type:
		return fail(c, node, "this is a type, not a value")
	case .Package, .Builtin, .Group:
		return fail(c, node, "this isn't a value")
	case .Query:
		return fail(
			c,
			node,
			"a query's rows can only be looped over or passed on",
			"write `for row in rows`, or pass them to a procedure's `[]Row` parameter",
		)
	case .Row:
		return fail(
			c,
			node,
			"a query's row can't be copied whole",
			"copy the components or fields of it that you need, or pass it to a procedure's parameter of its type",
		)
	case .Proc:
		if want == nil || want.kind != .Proc {
			return fail(
				c,
				node,
				"a procedure isn't a value in a simulation",
				"it can only be passed to a parameter of a procedure type",
			)
		}
	}
	want := want if want != nil else default_type(c, op.type)
	if op.mode == .Nil {
		#partial switch want.kind {
		case .Maybe:
			return value_of(want, "null")
		case .Pointer:
			return fail(
				c,
				node,
				"a pointer in a simulation always points at something",
				"a Maybe holds a value or none",
			)
		case .Union, .Dynamic, .Map:
			return {mode = .Value, type = want, text = "default", owned = true}
		case .Bit_Set:
			return literal(c, i128(0), want, node)
		}
		return fail(c, node, fmt.aprintf("nil can't be a %s in a simulation", want.odin))
	}
	if op.type == want {
		if op.mode == .Constant && op.text == "" do return literal(c, by_f64(op), want, node)
		return op
	}
	if (want.kind == .Maybe || want.kind == .Union) && !same_in_context(c, op, want) {
		return fail(
			c,
			node,
			fmt.aprintf(
				"Odin works this out as one of %s's types, number by number, and that isn't what it is by itself",
				want.odin,
			),
			"write which one it is: `i32(...)`, or give the result a name with `::`",
		)
	}
	if want.kind == .Maybe {
		inner := convert(c, op, want.elem, node)
		if inner.mode == .Invalid do return inner
		// In a Maybe that would be none
		if inner.text == "default" {
			inner.text = zero_made(c, inner.type)
			if inner.text == "" {
				return fail(
					c,
					node,
					fmt.aprintf("a Maybe can't start with a zero %s in it", inner.type.odin),
					"start it empty, and give it the value in a procedure",
				)
			}
		}
		inner.type = want
		inner.mode = .Value
		return inner
	}
	if want.kind == .Union {
		from := op.type
		if is_untyped(from) {
			if v := variant_of(c, op, want); v != nil do from = v
		}
		for v, i in want.results {
			if v == from {
				inner := convert(c, op, v, node)
				if inner.mode == .Invalid do return inner
				result := value_of(
					want,
					fmt.aprintf("%s {{ tag = %d, v%d = %s }}", purr_type(c, want), i + 1, i + 1, inner.text),
				)
				result.owned = inner.owned
				join(&result, inner)
				return result
			}
		}
	}
	if op.mode == .Constant && is_untyped(op.type) {
		#partial switch want.kind {
		case .Array, .Enum_Array:
			return broadcast(c, op, want, node)
		case .Matrix, .Quaternion:
			return broadcast(c, op, want, node)
		}
		return literal(c, op.value, want, node)
	}
	// One number for all of a vector
	if want.kind == .Array && op.type == want.elem do return broadcast(c, op, want, node)
	// A comparison's bool, a shift's int
	if is_untyped(op.type) {
		op.type = want
		return op
	}
	// `using entity: Entity` makes a Ref an Entity, a Previous(C) a C
	if op.type.kind == .Struct {
		if path := embeds(op.type, want); path != nil {
			result := op
			result.type, result.itself = want, false
			at := op.type
			for f in path {
				if at.purr == "" do result.text = fmt.aprintf("%s.%s", result.text, f.purr)
				at = f.type
			}
			return result
		}
	}
	if want.kind == .Union {
		return fail(
			c,
			node,
			fmt.aprintf("this is a %s, and none of %s's types by itself", op.type.odin, want.odin),
			"write which one it is",
		)
	}
	return fail(
		c,
		node,
		fmt.aprintf("internal: a %s where a %s goes", op.type.odin, want.odin),
		"please report this: Odin accepted it and the translator didn't",
	)
}

broadcast :: proc(c: ^Compiler, op: Operand, want: ^Type, node: ^ast.Node) -> Operand {
	#partial switch want.kind {
	case .Array:
		one := convert(c, op, want.elem, node)
		if one.mode == .Invalid do return one
		if is_vector(want) {
			result := value_of(want, fmt.aprintf("%s(%s)", purr_type(c, want), one.text))
			join(&result, one)
			return result
		}
		if one.mode != .Constant do return fail(c, node, "only a constant can fill a whole array here", "write a loop")
		b: strings.Builder
		strings.write_byte(&b, '[')
		for i in 0 ..< want.count do fmt.sbprintf(&b, "%s%s", ", " if i > 0 else "", one.text)
		strings.write_byte(&b, ']')
		return value_of(want, strings.to_string(b))
	case .Matrix:
		b: strings.Builder
		n := want.count
		fmt.sbprintf(&b, "%s(", purr_type(c, want))
		for column in 0 ..< n {
			fmt.sbprintf(&b, "%s%s(", ", " if column > 0 else "", purr_type(c, array_of(c, n, want.elem)))
			for row in 0 ..< n {
				fmt.sbprintf(
					&b,
					"%s%s",
					", " if row > 0 else "",
					literal(c, op.value if row == column else i128(0), want.elem, node).text,
				)
			}
			strings.write_byte(&b, ')')
		}
		strings.write_byte(&b, ')')
		return value_of(want, strings.to_string(b))
	case .Quaternion:
		return value_of(
			want,
			fmt.aprintf("quaternion(0.0, 0.0, 0.0, %s)", literal(c, op.value, c.basic[.F32], node).text),
		)
	}
	return fail(c, node, fmt.aprintf("this can't fill a %s", want.odin))
}

// The value of a constant that's used as it is: a `$F: f32` comes by way of an f64
by_f64 :: proc(op: Operand) -> Value {
	if x, exact := op.value.(Exact); exact && !is_untyped(op.type) do return exact_f64(x)
	return op.value
}

// `T(x)` and `cast(T)x`
cast_to :: proc(c: ^Compiler, op: Operand, t: ^Type, node: ^ast.Node) -> Operand {
	op := op
	if op.mode == .Invalid || is_invalid(t) do return invalid(c)
	if op.mode == .Tuple do op = convert(c, op, nil, node)
	if op.mode == .Invalid do return op
	from := op.type
	if _, exact := op.value.(Exact); exact && from == t && op.mode == .Constant && !is_untyped(t) {
		return literal(c, op.value, t, node)
	}
	if from == t do return convert(c, op, t, node)
	if op.narrow != "" && t.kind == .Basic && t.purr == "" && (t.basic == .I32 || is_float(t)) {
		result := value_of(t, op.narrow if t.basic == .I32 else fmt.aprintf("%s(%s)", purr_type(c, t), op.narrow))
		join(&result, op)
		return result
	}
	if is_basic(t, .Int) &&
	   t.purr == "" &&
	   from.kind == .Basic &&
	   from.purr == "" &&
	   op.mode != .Constant &&
	   !is_untyped(from) &&
	   is_integer(from) &&
	   !in_long(from) {
		result := narrow(c, op.text if !is_basic(from, .U8) else fmt.aprintf("int(%s)", op.text))
		result.effects, result.reads = op.effects, op.reads
		return result
	}
	if op.mode == .Constant {
		// Constants convert exactly, as the checker did
		#partial switch t.kind {
		case .Basic:
			v := op.value
			if is_integer(t) || is_basic(t, .Rune) {
				if x, ok := v.(f64); ok do v = i128(math.trunc(x)) if abs(x) < 1e37 else x
				if n, whole := whole_of(v); whole {
					v = n
				} else if x, exact := v.(Exact); exact && !is_untyped(from) && abs(exact_f64(x)) < 1e37 {
					v = i128(math.trunc(exact_f64(x)))
				}
				if !is_untyped(from) && is_integer(t) {
					if n, ok := v.(i128); ok do v = wrapped(n, t.basic)
				}
				if b, ok := v.(bool); ok do v = i128(1) if b else i128(0)
			}
			return literal(c, v, t, node)
		case .Enum, .Bit_Set:
			if _, ok := op.value.(i128); ok do return literal(c, op.value, t, node)
		}
	}
	// A comparison, as a number
	if is_basic(from, .Untyped_Bool) && op.mode != .Constant && !is_bool(t) do from = c.basic[.Bool]
	if is_untyped(from) do return convert(c, op, t, node)
	result := value_of(t, "")
	join(&result, op)
	x := op.text
	number := proc(t: ^Type) -> bool {return t.kind == .Basic && (is_number(t) || t.basic == .Bool)}
	switch {
	case number(from) && number(t):
		// A PlayerID is read as an int by its name
		if from.purr != "" {
			x = fmt.aprintf("int(%s)", x)
		}
		result.text = number_cast(c, from, t, x)
	case from.kind == .Enum && number(t):
		result.text = number_cast(c, c.basic[.I32], t, fmt.aprintf("int(%s)", x))
	case number(from) && t.kind == .Enum:
		if from.purr != "" do x = fmt.aprintf("int(%s)", x)
		result.text = enum_cast(c, from, t, x, op.narrow)
	case from.kind == .Enum && t.kind == .Enum:
		result.text = enum_cast(c, c.basic[.I32], t, fmt.aprintf("int(%s)", x), "")
	case from.kind == t.kind &&
	     from.elem == t.elem &&
	     from.count == t.count &&
	     from.map_key == t.map_key &&
	     from.kind != .Struct &&
	     from.kind != .Basic:
		result.text = x // A distinct type of the same thing
		if op.mode == .Place {
			result = op
			result.type = t
		}
	case from.kind == .Basic && t.kind == .Basic && from.basic == t.basic:
		result.text = x
	case t.kind == .Array && from.kind == .Array && is_vector(t) && is_vector(from) && t.count == from.count:
		result.text = vector_cast(c, from, t, x)
	case t.kind == .Array && number(from):
		return convert(c, cast_to(c, op, t.elem, node), t, node)
	case t.kind == .Union || t.kind == .Maybe:
		return convert(c, op, t, node)
	case t.kind == .Struct && from.kind == .Struct:
		if embeds(from, t) != nil do return convert(c, op, t, node)
		return struct_cast(c, op, t, node)
	case:
		return fail(c, node, fmt.aprintf("a simulation can't make a %s of a %s", t.odin, from.odin))
	}
	return result
}

// Another struct with the same fields
@(private = "file")
struct_cast :: proc(c: ^Compiler, op: Operand, t: ^Type, node: ^ast.Node) -> Operand {
	op := op
	from := op.type
	same := len(from.fields) == len(t.fields) && from.purr == "" && t.purr == ""
	if same {
		for f, i in t.fields do same &= f.type == from.fields[i].type && f.name == from.fields[i].name
	}
	if !same {
		return fail(
			c,
			node,
			fmt.aprintf("a simulation can't make a %s of a %s", t.odin, from.odin),
			"write its fields out",
		)
	}
	if !may_copy(c, op, node) do return invalid(c)
	if op.mode == .Value && !settled(op) do op = keep(c, op)
	b: strings.Builder
	fmt.sbprintf(&b, "%s {{ ", purr_type(c, t))
	n := 0
	for f, i in t.fields {
		if f.name != "_" {
			fmt.sbprintf(&b, "%s%s = %s.%s", ", " if n > 0 else "", f.purr, op.text, from.fields[i].purr)
			n += 1
		}
	}
	strings.write_string(&b, " }")
	result := value_of(t, strings.to_string(b))
	join(&result, op)
	result.owned = op.owned
	return result
}

// An enum's value is kept in a Purr int: one beyond that isn't lost without a word
@(private = "file")
enum_cast :: proc(c: ^Compiler, from, t: ^Type, x, narrow_text: string) -> string {
	p := purr_type(c, t)
	if narrow_text != "" && (t.base.basic == .Int || t.base.basic == .I64 || t.base.basic == .I32) {
		return fmt.aprintf("%s(%s)", p, narrow_text)
	}
	low, high := integer_range(t.base.basic)
	from_low, from_high := integer_range(from.basic if !is_basic(from, .Rune) else .I32)
	fits := is_integer(from) || is_basic(from, .Rune)
	if fits && from_low >= max(low, i128(min(i32))) && from_high <= min(high, i128(max(i32))) {
		return fmt.aprintf("%s(%s)", p, number_cast(c, from, c.basic[.I32], x))
	}
	text := number_cast(c, from, t.base, x)
	if in_long(t.base) {
		text = fmt.aprintf(
			"%s(%s)",
			helper(
				c,
				"enum_value",
				"int NAME(long n)\n{\n    Debug.Assert(n == long(int(n)), \"an enum's value in a match fits an i32\");\n    return int(n);\n}",
			),
			text,
		)
	} else {
		text = number_cast(c, t.base, c.basic[.I32], text)
	}
	return fmt.aprintf("%s(%s)", p, text)
}

wrapped :: proc(n: i128, b: Basic) -> i128 {
	#partial switch b {
	case .I8:
		return i128(i8(u8(n & 0xff)))
	case .I16:
		return i128(i16(u16(n & 0xffff)))
	case .I32:
		return i128(i32(u32(n & 0xffffffff)))
	case .I64, .Int:
		return i128(i64(u64(n & 0xffffffffffffffff)))
	case .U8:
		return n & 0xff
	case .U16:
		return n & 0xffff
	case .U32:
		return n & 0xffffffff
	case .U64, .Uint:
		return n & 0xffffffffffffffff
	}
	return n
}

number_cast :: proc(c: ^Compiler, from, to: ^Type, x: string) -> string {
	plain := to
	make_api := ""
	if to.purr != "" {
		make_api = to.purr
		plain = c.basic[to.basic]
	}
	text := x
	switch {
	case is_bool(from) && is_bool(plain):
		text = x
	case is_bool(from):
		text = fmt.aprintf("(%s ? 1 : 0)", x)
		text = number_cast(c, c.basic[.I32], plain, text)
	case is_bool(plain):
		text = fmt.aprintf("(%s != %s)", x, zero_text(c, from))
	case is_float(from) && is_float(plain):
		if from.basic != plain.basic do text = fmt.aprintf("%s(%s)", "double" if plain.basic == .F64 else "float", x)
	case is_float(plain):
		if is_unsigned64(from) {
			text = helper(
				c,
				fmt.aprintf("u64_to_%s", "double" if plain.basic == .F64 else "float"),
				fmt.aprintf(
					"%s NAME(long x)\n{{\n    if (x >= 0L) return %s(x);\n    return %s((((x >> 1) & 9223372036854775807L) | (x & 1L))) * %s;\n}}",
					purr_type(c, plain),
					purr_type(c, plain),
					purr_type(c, plain),
					"2.0d" if plain.basic == .F64 else "2.0",
				),
			)
			text = fmt.aprintf("%s(%s)", text, x)
		} else {
			text = fmt.aprintf("%s(%s)", "double" if plain.basic == .F64 else "float", x)
		}
	case is_float(from):
		#partial switch plain.basic {
		case .I64, .Int:
			text = fmt.aprintf("long(%s)", x)
		case .U64, .Uint:
			text = fmt.aprintf(
				"%s(%s)",
				helper(
					c,
					"float_to_u64",
					"long NAME(double x)\n{\n    return x < 9223372036854775808.0d ? long(x) : (long(x - 9223372036854775808.0d) ^ (-9223372036854775807L - 1L));\n}",
				),
				x,
			)
		case .U32:
			text = fmt.aprintf("(long(%s) & 4294967295L)", x)
		case .I32:
			text = fmt.aprintf("int(%s)", x)
		case .Rune:
			text = fmt.aprintf("char(int(%s))", x)
		case:
			text = wrap(plain, fmt.aprintf("int(%s)", x))
		}
	case is_basic(plain, .Rune):
		text = fmt.aprintf("char(int(%s))", x) if !is_basic(from, .Rune) else x
	case in_long(plain):
		text =
			x if in_long(from) else fmt.aprintf("long(%s)", fmt.aprintf("int(%s)", x) if is_basic(from, .Rune) || is_basic(from, .U8) else x)
		if plain.basic == .U32 && from.basic != .U32 && from.basic != .U8 && from.basic != .U16 {
			text = fmt.aprintf("(%s & 4294967295L)", text)
		}
	case:
		text = fmt.aprintf("int(%s)", x) if in_long(from) || is_basic(from, .Rune) || is_basic(from, .U8) else x
		low, high := integer_range(plain.basic)
		from_low, from_high := integer_range(from.basic if !is_basic(from, .Rune) else .I32)
		if from_low < low || from_high > high {
			text = wrap(plain, text) if plain.basic != .I32 else text
		} else if plain.basic == .U8 {
			text = fmt.aprintf("byte(%s)", text)
		}
	}
	if make_api != "" do text = fmt.aprintf("%s(%s)", make_api, text)
	return text
}

vector_cast :: proc(c: ^Compiler, from, to: ^Type, x: string) -> string {
	return fmt.aprintf("%s(%s)", purr_type(c, to), x)
}
