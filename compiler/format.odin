// sim.format: Odin's format with its verbs as Purr's `$"{value}"`.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

lower_format :: proc(c: ^Compiler, x: ^ast.Call_Expr) -> Operand {
	form := constant_expr(c, c.f.env, x.args[0], nil)
	text, ok := form.value.(string)
	if form.mode == .Invalid do return form
	if !ok do return fail(c, x.args[0], "the format has to be written here")
	if _, fine := string_text(text); !fine {
		return fail(c, x.args[0], "text in a simulation is UTF-8 without control characters")
	}
	pending := make([]Pending, len(x.args) - 1)
	for a, i in x.args[1:] do pending[i] = {a, nil, false}
	ops := lower_list(c, pending)
	for op in ops {
		if op.mode == .Invalid do return op
	}
	result := value_of(c.basic[.String], "")
	b: strings.Builder
	strings.write_string(&b, "$\"")
	next := 0
	for i := 0; i < len(text); i += 1 {
		ch := text[i]
		if ch != '%' {
			switch ch {
			case '{':
				strings.write_string(&b, "{{")
			case '}':
				strings.write_string(&b, "}}")
			case '"':
				strings.write_string(&b, `\"`)
			case '\\':
				strings.write_string(&b, `\\`)
			case '\n':
				strings.write_string(&b, `\n`)
			case '\t':
				strings.write_string(&b, `\t`)
			case '\r':
				strings.write_string(&b, `\r`)
			case:
				strings.write_byte(&b, ch)
			}
			continue
		}
		i += 1
		if i < len(text) && text[i] == '%' {
			strings.write_byte(&b, '%')
			continue
		}
		zero, width, precision := false, 0, -1
		for i < len(text) && text[i] == '0' {
			zero = true
			i += 1
		}
		for i < len(text) && text[i] >= '0' && text[i] <= '9' {
			width = width * 10 + int(text[i] - '0')
			i += 1
		}
		if i < len(text) && text[i] == '.' {
			i += 1
			precision = 0
			for i < len(text) && text[i] >= '0' && text[i] <= '9' {
				precision = precision * 10 + int(text[i] - '0')
				i += 1
			}
		}
		if i >= len(text) || next >= len(ops) do return fail(c, x.args[0], "the format asks for more than it's given")
		op := convert(c, ops[next], nil, x.args[next + 1])
		if op.mode == .Invalid do return op
		next += 1
		join(&result, op)
		verb := text[i]
		style := ""
		number := is_integer(op.type)
		if width > 0 && (!zero || !number) {
			return fail(c, x.args[0], "a match pads whole numbers with zeros alone, like %03d")
		}
		value := op.text if op.narrow == "" else op.narrow
		if is_unsigned64(op.type) do return fail(c, x.args[next], "a match writes no u64", "convert it to i64")
		switch verb {
		case 'v', 'w':
			if op.type.kind != .Basic && op.type.kind != .Enum {
				return fail(
					c,
					x.args[next],
					fmt.aprintf("a match can't write a whole %s", op.type.odin),
					"write its fields",
				)
			}
			if precision >= 0 && is_float(op.type) do style = fmt.aprintf(":F%d", precision)
		case 'd', 'i':
			if !number do return fail(c, x.args[next], "%d takes a whole number")
		case 's':
			if !is_string(op.type) && op.type.kind != .Enum do return fail(c, x.args[next], "%s takes text")
		case 'f':
			if !is_float(op.type) do return fail(c, x.args[next], "%f takes an f32 or an f64")
			style = fmt.aprintf(":F%d", precision if precision >= 0 else 3)
		case 'x', 'X':
			if !number do return fail(c, x.args[next], "%x takes a whole number")
			style = fmt.aprintf(":%c%d", verb, width) if zero else fmt.aprintf(":%c", verb)
			width = 0
			value = op.text // An int's own digits, all sixteen of them
		case 'r', 'c':
			if !is_basic(op.type, .Rune) do return fail(c, x.args[next], "%c takes a character")
		case 't':
			if !is_bool(op.type) do return fail(c, x.args[next], "%t takes a bool")
		case:
			return fail(
				c,
				x.args[0],
				fmt.aprintf("a match has no %%%c", verb),
				"it has %v %d %s %f %.2f %x %c %t and widths with zeros, like %03d",
			)
		}
		if width > 0 do style = fmt.aprintf(":D%d", width)
		if is_basic(op.type, .U8) do value = fmt.aprintf("int(%s)", value)
		if op.type.kind == .Enum do value = fmt.aprintf("%s(%s)", enum_name(c, op.type), value)
		fmt.sbprintf(&b, "{{%s%s}}", value, style)
	}
	if next < len(ops) do return fail(c, x.args[next + 1], "the format doesn't write this")
	strings.write_byte(&b, '"')
	result.text = strings.to_string(b)
	return result
}

// A procedure in Purr that says an enum's value as Odin has its name
enum_name :: proc(c: ^Compiler, t: ^Type) -> string {
	p := purr_type(c, t)
	b: strings.Builder
	fmt.sbprintf(&b, "string NAME(%s value)\n{{\n    int v = int(value);\n", p)
	for v in t.values do fmt.sbprintf(&b, "    if (v == %s) return \"%s\";\n", integer_text(v.value, false), v.name)
	strings.write_string(&b, "    return $\"%!(BAD ENUM VALUE={v})\";\n}")
	return helper(c, fmt.aprintf("name_%s", identifier(p)), strings.to_string(b))
}
