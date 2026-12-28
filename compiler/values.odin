// The value of an expression, as the lowering procedures pass it on: a constant, a place, or Purr's text for it.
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
	built_in:    string, // Which of Odin's built-in procedures it is
	field:       string, // Among the parts of one given `by_fields`: the field it's for
	by_fields:   bool, // A struct whose `parts` go into a singleton's fields one by one
	sliced:      bool, // `list[:]`: its type stays the list's, and a procedure that takes a `[]T` is made for that
	row:         ^Row,
	split:       []string, // A row that a procedure was given: each field of it is a parameter of its own
	lane:        Lane, // Set when it's a number that Purr can't assign to by itself
	column:      Lane, // Of a matrix's column: what makes a number of it a lane, as long as `text` is `column_text`
	column_text: string,
	narrow:      string, // An int's text that's in a Purr int, when it always fits one
	itself:      bool, // The match's singleton, not a value like it: Purr has no values of its type
	refers:      ^Type, // The Ref whose Entity a place is
	optional_ok: bool, // A tuple that can be used as its first alone
}

// A number of a vector or a matrix where that's only known while the match runs, or in a matrix that Purr replaces
// whole. To change it, a new vector or matrix is made and put in the old one's place
Lane :: struct {
	type:   ^Type, // The vector's or the matrix's; nil when this is no lane
	whole:  string, // The vector or the matrix itself
	column: string, // The matrix's column
	index:  string, // The number in the vector or in that column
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

// Zeros, whatever the type. A role with initial values of its own has them written out as zeros.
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
