// Products of matrices, vectors and quaternions.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

multiply :: proc(c: ^Compiler, a, b: Operand, node: ^ast.Node) -> Operand {
	a, b := a, b
	number :: proc(o: Operand) -> bool {return o.type.kind == .Basic}
	if number(a) || number(b) {
		// It's written the other way round
		if number(a) {
			both := [2]Operand{a, b}
			keep_in_order(c, both[:])
			a, b = both[0], both[1]
		}
		m := b if number(a) else a
		n := a if number(a) else b
		if m.type.kind == .Matrix && n.mode == .Constant && !is_untyped(n.type) {
			return fail(
				c,
				node,
				"Odin gives a matrix with only this number in it here, and none of the other one",
				"write the number itself, 2*m, or put it in a variable",
			)
		}
		if m.type.kind == .Matrix && n.type == m.type.elem {
			result := matrix_scale(c, m, n.text if n.text != "" else text_of(c, n), node)
			join(&result, n)
			return result
		}
		// A number that has no type becomes a matrix with it on the diagonal
		if m.type.kind == .Matrix {
			n = convert(c, n, m.type, node)
			if op_error(n) do return n
			return multiply(c, n, m, node) if number(a) else multiply(c, m, n, node)
		}
		n = convert(c, n, c.basic[.F32], node)
		if op_error(n) do return n
		result := value_of(
			m.type,
			fmt.aprintf(
				"%s(%s, %s)",
				helper(
					c,
					"scale_quaternion",
					"quaternion NAME(quaternion q, float n)\n{\n    return quaternion(q.value.x * n, q.value.y * n, q.value.z * n, q.value.w * n);\n}",
				),
				m.text,
				n.text,
			),
		)
		join(&result, a, b)
		return result
	}
	type := a.type
	if a.type.kind == .Matrix && b.type.kind == .Array {
		type = b.type
	} else if a.type.kind == .Array { 	// A row times each column
		m, v, n := purr_type(c, b.type), purr_type(c, a.type), a.type.count
		text: strings.Builder
		fmt.sbprintf(&text, "%s NAME(%s v, %s m)\n{{\n    return %s(", v, v, m, v)
		// Odin adds four in pairs
		zero := " + 0.0" if starts_at_zero(a.type) else ""
		for column in 0 ..< n {
			strings.write_string(&text, ", " if column > 0 else "")
			if n == 4 do strings.write_byte(&text, '(')
			for row in 0 ..< n {
				fmt.sbprintf(
					&text,
					"%sv.%c * m.c%d.%c",
					"" if row == 0 else ") + (" if n == 4 && row == 2 else " + ",
					AXES[row],
					column,
					AXES[row],
				)
			}
			if n == 4 do strings.write_byte(&text, ')')
			strings.write_string(&text, zero)
		}
		strings.write_string(&text, ");\n}")
		result := value_of(
			a.type,
			fmt.aprintf(
				"%s(%s, %s)",
				helper(c, fmt.aprintf("row_times_%s", m), strings.to_string(text)),
				a.text,
				b.text,
			),
		)
		join(&result, a, b)
		return result
	}
	name := "Math.Mul"
	// Cheetah adds the same products up in another order, which rounds otherwise
	if a.type.kind == .Quaternion {
		name = helper(
			c,
			"mul_quaternion",
			"quaternion NAME(quaternion q, quaternion r)\n{\n    float4 a = q.value;\n    float4 b = r.value;\n    return quaternion(((b.w * a.x + b.x * a.w) - b.y * a.z) + b.z * a.y, ((b.w * a.y + b.x * a.z) + b.y * a.w) - b.z * a.x, ((b.w * a.z - b.x * a.y) + b.y * a.x) + b.z * a.w, ((b.w * a.w - b.x * a.x) - b.y * a.y) - b.z * a.z);\n}",
		)
	}
	// Cheetah's sums are the same but for that
	if a.type.kind == .Matrix && starts_at_zero(a.type) {
		m, r := purr_type(c, a.type), purr_type(c, type)
		text: strings.Builder
		fmt.sbprintf(
			&text,
			"%s NAME(%s a, %s b)\n{{\n    var r = Math.Mul(a, b);\n    return %s(",
			r,
			m,
			purr_type(c, b.type),
			r,
		)
		column := purr_type(c, array_of(c, a.type.count, a.type.elem))
		zero := fmt.aprintf("%s(%s)", column, strings.repeat("0.0, ", a.type.count - 1))
		zero = fmt.aprintf("%s0.0)", zero[:len(zero) - 1])
		if type.kind == .Array {
			fmt.sbprintf(&text, "r + %s", zero)
		} else {
			for i in 0 ..< type.count do fmt.sbprintf(&text, "%sr.c%d + %s", ", " if i > 0 else "", i, zero)
		}
		strings.write_string(&text, ");\n}")
		name = helper(c, fmt.aprintf("%s_times_%s", m, purr_type(c, b.type)), strings.to_string(text))
	}
	result := value_of(type, fmt.aprintf("%s(%s, %s)", name, a.text, b.text))
	join(&result, a, b)
	return result
}

// Whether Odin adds the products to a zero, so that none comes to -0. It doesn't where it has the processor add whole
// columns
@(private = "file")
starts_at_zero :: proc(t: ^Type) -> bool {return t.count == 3 || t.count == 2 && is_basic(t.elem, .F32)}

matrix_scale :: proc(c: ^Compiler, m: Operand, by: string, node: ^ast.Node) -> Operand {
	p, n := purr_type(c, m.type), m.type.count
	b: strings.Builder
	e := purr_type(c, m.type.elem)
	fmt.sbprintf(&b, "%s NAME(%s m, %s n)\n{{\n    return %s(", p, p, e, p)
	for i in 0 ..< n do fmt.sbprintf(&b, "%sm.c%d * n", ", " if i > 0 else "", i)
	strings.write_string(&b, ");\n}")
	result := value_of(
		m.type,
		fmt.aprintf("%s(%s, %s)", helper(c, fmt.aprintf("scale_%s", p), strings.to_string(b)), m.text, by),
	)
	join(&result, m)
	return result
}

// -m: Odin takes it from 0, so that a 0 in it stays one, and doesn't become -0
matrix_from_zero :: proc(c: ^Compiler, m: Operand) -> Operand {
	p, n := purr_type(c, m.type), m.type.count
	column := fmt.aprintf("%s%d", purr_type(c, m.type.elem), n)
	b: strings.Builder
	fmt.sbprintf(&b, "%s NAME(%s m)\n{{\n    return %s(", p, p, p)
	for i in 0 ..< n do fmt.sbprintf(&b, "%s%s(0.0) - m.c%d", ", " if i > 0 else "", column, i)
	strings.write_string(&b, ");\n}")
	result := value_of(
		m.type,
		fmt.aprintf("%s(%s)", helper(c, fmt.aprintf("minus_%s", p), strings.to_string(b)), m.text),
	)
	join(&result, m)
	return result
}
