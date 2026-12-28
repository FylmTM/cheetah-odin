// Bit sets, which are plain integers in Purr.
package compiler

import "core:fmt"
import "core:odin/ast"

bit_set_type :: proc(c: ^Compiler, env: Env, node: ^ast.Bit_Set_Type) -> ^Type {
	elem := type_of_expr(c, {env.file, env.types, true}, node.elem)
	if elem == nil || elem.kind != .Enum do return type_error(c, env, node, "a bit_set of a simulation is of an enum")
	low, high := enum_range(elem)
	if low < 0 || high > 63 do return type_error(c, env, node, "a bit_set of a simulation holds values from 0 to 63")
	if node.underlying == nil && low + set_size(int(high - low) + 1) > 64 {
		return type_error(
			c,
			env,
			node,
			"a bit_set of a simulation has its bits from 0 to 63",
			"say what it's in: bit_set[E; u64]",
		)
	}
	base: ^Type
	if node.underlying != nil {
		base = need_type(c, env, node.underlying)
		if is_invalid(base) do return base
	}
	return intern(c, {
		kind  = .Bit_Set,
		elem  = elem,
		base  = base,
		low   = 0,
		count = int(high) + 1,
		key   = fmt.aprintf("bit_set[%s;%s]", elem.key, base.key if base != nil else ""),
		odin  = fmt.aprintf(
			"bit_set[%s%s%s]",
			elem.odin,
			"; " if base != nil else "",
			base.odin if base != nil else "",
		),
	})
}

// Whether a bit_set's bits are in a Purr long
wide_set :: proc(t: ^Type) -> bool {
	_, end := set_bits(t)
	return end > 32
}

// The bits it has in Odin, as many as its integer: the values from `low` until `end`. A match keeps each at its value's
// place; Odin puts the first value at bit 0 when the set doesn't say what integer it's in.
set_bits :: proc(t: ^Type) -> (low, end: i128) {
	if t.base != nil {
		#partial switch t.base.basic {
		case .I8, .U8:
			return 0, 8
		case .I16, .U16:
			return 0, 16
		case .I32, .U32:
			return 0, 32
		}
		return 0, 64
	}
	first, last := enum_range(t.elem)
	return first, first + set_size(int(last - first) + 1)
}

@(private = "file")
set_size :: proc(n: int) -> i128 {return 8 if n <= 8 else 16 if n <= 16 else 32 if n <= 32 else 64}

// The bit of one value. One that the set's integer has no bit for, made of a number, is in no set.
set_bit :: proc(t: ^Type, value: i128) -> i128 {
	low, end := set_bits(t)
	return 1 << uint(value) if value >= low && value < end else 0
}

set_bit_text :: proc(c: ^Compiler, t: ^Type, value: string) -> string {
	low, end := set_bits(t)
	p, one, none := "int", "1", "0"
	if wide_set(t) do p, one, none = "long", "1L", "0L"
	return fmt.aprintf(
		"%s(int(%s))",
		helper(
			c,
			fmt.aprintf("bit_%d_%d", low, end),
			fmt.aprintf(
				"%s NAME(int value)\n{{\n    return value >= %d && value < %d ? %s << value : %s;\n}}",
				p,
				low,
				end,
				one,
				none,
			),
		),
		value,
	)
}

set_mask :: proc(t: ^Type) -> (mask: i128) {
	for v in t.elem.values do mask |= 1 << uint(v.value)
	return
}
