// Literals: numbers, text, and structs, lists and maps in braces.
package compiler

import "core:fmt"
import "core:math"
import "core:odin/ast"
import "core:strconv"
import "core:strings"

lower_literal :: proc(c: ^Compiler, x: ^ast.Basic_Lit) -> Operand {
	text := x.tok.text
	#partial switch x.tok.kind {
	case .Integer:
		n, ok := parse_integer(text)
		if !ok do return fail(c, x, "this number isn't one a simulation can have")
		return constant(c.basic[.Untyped_Int], n)
	case .Float:
		if strings.has_prefix(text, "0h") {
			digits, _ := strings.remove_all(text[2:], "_")
			bits, ok := strconv.parse_u64_of_base(digits, 16)
			if !ok || len(digits) != 8 && len(digits) != 16 {
				return fail(c, x, "this number isn't one a simulation can have")
			}
			value := f64(transmute(f32)u32(bits)) if len(digits) == 8 else transmute(f64)bits
			if math.is_nan(value) && bits != (0x7fc00000 if len(digits) == 8 else 0x7ff8000000000000) {
				return fail(c, x, "a match has one value that isn't a number", "0h7fc00000 is it")
			}
			return constant(c.basic[.Untyped_Float], untyped_float(value))
		}
		if n, whole := whole_power(text); whole {
			if n < 0 {
				return fail(
					c,
					x,
					"Odin has this as a whole number, and it's bigger than those that can be worked with here",
					"with a point it's the same as a float: 1.0e39",
				)
			}
			return constant(c.basic[.Untyped_Int], n)
		}
		v, ok := exact_parse(text)
		if !ok do return fail(c, x, "this number isn't one a simulation can have")
		return constant(c.basic[.Untyped_Float], v)
	case .Rune:
		s, ok := unquote(text)
		if !ok do return fail(c, x, "this isn't a character")
		for r in s do return constant(c.basic[.Untyped_Rune], i128(r))
	case .String:
		s, ok := unquote(text)
		if !ok do return fail(c, x, "this text has an escape there is none of")
		return constant(c.basic[.Untyped_String], strings.clone(s))
	}
	return fail(c, x, "a simulation can't have this literal")
}

parse_integer :: proc(text: string) -> (n: i128, ok: bool) {
	s, base := text, i128(10)
	if len(s) > 2 && s[0] == '0' {
		switch s[1] {
		case 'x', 'X':
			base = 16
		case 'b', 'B':
			base = 2
		case 'o', 'O':
			base = 8
		case 'z', 'Z':
			base = 12
		case 'd', 'D':
			base = 10
		case:
			base = 0
		}
		if base == 0 {
			base = 10
		} else {
			s = s[2:]
		}
	}
	for r in s {
		d: i128
		switch r {
		case '_':
			continue
		case '0' ..= '9':
			d = i128(r - '0')
		case 'a' ..= 'f':
			d = i128(r - 'a') + 10
		case 'A' ..= 'F':
			d = i128(r - 'A') + 10
		case:
			return 0, false
		}
		if d >= base || n > 1 << 100 do return 0, false
		n = n * base + d
	}
	return n, true
}

// `v + V{}`: Purr's `default` takes its type from where it goes, and here it goes nowhere
zeros_literal :: proc(c: ^Compiler, t: ^Type, node: ^ast.Node) -> Operand {
	if !is_vector(t) && t.kind != .Matrix && t.kind != .Quaternion {
		return {mode = .Value, type = t, owned = true, text = zero_text(c, t)}
	}
	return broadcast(c, constant(c.basic[.Untyped_Int], i128(0)), t, node)
}

// The `using` field of a struct that has this part of a vector: `box.x` with `using at: [2]f32`
with_axis :: proc(t: ^Type, name: string) -> string {
	if t.kind != .Struct || len(name) != 1 do return ""
	k := max(strings.index_byte("xyzw", name[0]), strings.index_byte("rgba", name[0]))
	for f in t.fields {
		if f.using_it &&
		   (f.type.kind == .Array && f.type.count <= 4 && k >= 0 && k < f.type.count ||
				   with_axis(f.type, name) != "") {
			return f.name
		}
	}
	return ""
}

lower_compound :: proc(c: ^Compiler, x: ^ast.Comp_Lit, hint: ^Type) -> Operand {
	t := hint
	if x.type != nil do t = need_type(c, c.f.env, x.type)
	if t != nil && t.kind == .Maybe && x.type == nil {
		if len(x.elems) == 0 do return value_of(t, "null") // `v = {}` is none, and `v = T{}` one that's there
		t = t.elem
	}
	if t == nil do return fail(c, x, "what this is of isn't clear here", "write the type before it")
	if is_invalid(t) do return invalid(c)
	#partial switch t.kind {
	case .Struct:
		return struct_literal(c, x, t)
	case .Array, .Enum_Array:
		return array_literal(c, x, t)
	case .Dynamic, .Slice:
		pending := make([]Pending, len(x.elems))
		for e, i in x.elems {
			if _, named := e.derived_expr.(^ast.Field_Value); named {
				return fail(c, e, "a list's elements are written in order")
			}
			pending[i] = {e, t.elem, false}
		}
		ops := lower_list(c, pending)
		elements := make([]string, len(ops))
		result := Operand {
			mode  = .Value,
			type  = t,
			owned = true,
		}
		for op, i in ops {
			one := convert(c, op, t.elem, x.elems[i])
			if one.mode == .Invalid do return one
			if !may_copy(c, one, x.elems[i]) do return invalid(c)
			elements[i] = one.text
			join(&result, one)
		}
		result.text = fmt.aprintf("[%s]", strings.join(elements, ", "))
		if c.f.constant do c.elements[result.text] = elements
		return result
	case .Map:
		result := Operand {
			mode  = .Value,
			type  = t,
			owned = true,
		}
		pending: [dynamic]Pending
		for e in x.elems {
			fv, named := e.derived_expr.(^ast.Field_Value)
			if !named do return fail(c, e, "a map's elements are written key = value")
			append(&pending, Pending{fv.field, t.map_key, false}, Pending{fv.value, t.elem, false})
		}
		ops := lower_list(c, pending[:])
		b: strings.Builder
		strings.write_byte(&b, '[')
		for i := 0; i < len(ops); i += 2 {
			if ops[i].mode == .Place && ops[i].key == "" do ops[i].key = ops[i].text
			if key_changes(c, ops[i], x.elems[i / 2]) do return invalid(c)
			key, value :=
				convert(c, ops[i], t.map_key, pending[i].expr), convert(c, ops[i + 1], t.elem, pending[i + 1].expr)
			if op_error(key, value) do return invalid(c)
			if !may_copy(c, value, pending[i + 1].expr) do return invalid(c)
			fmt.sbprintf(&b, "%s%s: %s", ", " if i > 0 else "", key.text, value.text)
			join(&result, key, value)
		}
		strings.write_byte(&b, ']')
		result.text = strings.to_string(b)
		return result
	case .Bit_Set:
		mask: i128
		result := value_of(t, "")
		b: strings.Builder
		pending := make([]Pending, len(x.elems))
		for e, i in x.elems do pending[i] = {e, t.elem, false}
		for op, i in lower_list(c, pending) {
			one := convert(c, op, t.elem, x.elems[i])
			if one.mode == .Invalid do return one
			if one.mode == .Constant {
				mask |= set_bit(t, one.value.(i128))
				continue
			}
			fmt.sbprintf(&b, " | %s", set_bit_text(c, t, one.text))
			join(&result, one)
		}
		whole := literal(c, mask, t, x)
		if len(strings.to_string(b)) == 0 do return whole
		result.text = fmt.aprintf("(%s%s)", whole.text, strings.to_string(b))
		return result
	case .Matrix:
		n := t.count
		if len(x.elems) == 0 do return zeros_literal(c, t, x)
		if len(x.elems) != n * n do return fail(c, x, fmt.aprintf("this matrix has %d numbers", n * n))
		pending := make([]Pending, n * n)
		for e, i in x.elems do pending[i] = {e, t.elem, false}
		ops := lower_list(c, pending)
		result := value_of(t, "")
		for &op, i in ops {
			op = convert(c, op, t.elem, x.elems[i])
			if op.mode == .Invalid do return op
			if op.effects {
				return fail(
					c,
					x.elems[i],
					"work this out before the literal",
					"a literal is written by rows and kept by columns",
				)
			}
			join(&result, op)
		}
		b: strings.Builder
		fmt.sbprintf(&b, "%s(", purr_type(c, t))
		for column in 0 ..< n {
			fmt.sbprintf(&b, "%s%s%d(", ", " if column > 0 else "", purr_type(c, t.elem), n)
			for row in 0 ..< n do fmt.sbprintf(&b, "%s%s", ", " if row > 0 else "", ops[row * n + column].text)
			strings.write_byte(&b, ')')
		}
		strings.write_byte(&b, ')')
		result.text = strings.to_string(b)
		return result
	case .Union, .Maybe:
		if len(x.elems) == 0 do return value_of(t, zero_text(c, t))
	case .Basic, .Enum:
		if len(x.elems) == 0 do return value_of(t, zero_text(c, t))
	case .Quaternion:
		if len(x.elems) == 0 do return zeros_literal(c, t, x)
	}
	return fail(c, x, fmt.aprintf("a simulation can't write a %s this way", t.odin))
}

struct_literal :: proc(c: ^Compiler, x: ^ast.Comp_Lit, t: ^Type) -> Operand {
	if is_row_struct(t) do return fail(c, x, "a query's row can't be made", "only a query has rows")
	filled := c.f.filled == x // Before what's in it is looked at
	if len(x.elems) == 0 do return empty_struct(c, t, filled)
	if api_named(t, "Entity") || api_named(t, "Random") {
		return fail(c, x, fmt.aprintf("a %s can't be made of its parts", t.odin))
	}
	fields := make([]Field, len(x.elems))
	pending := make([]Pending, len(x.elems))
	for e, i in x.elems {
		if at, ok := literal_field(c, t, e, i); ok {
			value := e
			if fv, named := e.derived_expr.(^ast.Field_Value); named do value = fv.value
			fields[i], pending[i] = at, {value, at.type, true}
		} else {
			return invalid(c)
		}
	}
	ops := lower_list(c, pending)
	plain := is_entity(t) || api_named(t, "Color") || api_named(t, "Rect") // Nothing in it has an owner
	result := Operand {
		mode  = .Value,
		type  = t,
		owned = true,
	}
	for &op, i in ops {
		op = convert(c, op, fields[i].type, pending[i].expr)
		if op.mode == .Invalid do return op
		if !plain && !may_copy(c, op, pending[i].expr) do return invalid(c)
	}
	if plain && !is_entity(t) do keep_in_order(c, ops)
	for op in ops do join(&result, op)
	switch {
	case is_entity(t):
		// A Ref of the entity in it
		result.text = fmt.aprintf("%s(%s)", purr_type(c, t), ops[0].text) if ops[0].text != "default" else "default"
	case plain:
		// Made by position
		places := make([]string, len(t.fields))
		for f, k in t.fields {
			places[k] = "0.0"
			for op, i in ops {
				if fields[i].name == f.name do places[k] = op.text
			}
		}
		result.text = fmt.aprintf("%s(%s)", purr_type(c, t), strings.join(places, ", "))
	case filled:
		result.parts = ops
		for &part, i in ops do part.field = fields[i].purr
		result.by_fields = true
	case is_record(t):
		if !c.f.constant {
			return fail(
				c,
				x,
				fmt.aprintf("a %s has slices in it, and only a constant can be one", t.odin),
				"write it as a constant of the package, or in a @(rodata) table",
			)
		}
		result.text = row_made(c, t, fields, ops, x.pos)
		result.owned, result.reads = false, false
	case:
		result.text = fmt.aprintf("%s {{ %s }}", purr_type(c, t), fields_text(c, t, fields, ops))
	}
	return result
}

@(private = "file")
empty_struct :: proc(c: ^Compiler, t: ^Type, filled: bool) -> Operand {
	result := Operand {
		mode  = .Value,
		type  = t,
		owned = true,
	}
	switch {
	case filled:
		result.by_fields = true
	case is_record(t):
		// No row, which reads as zeros
		result.text = "default"
		result.owned = false
	case:
		result.text = zero_text(c, t)
		if result.text == "default" && t.purr == "" do result.text = fmt.aprintf("%s {{ }}", purr_type(c, t))
	}
	return result
}

// Which field a literal's part is for: the one it names, or the one at its place
@(private = "file")
literal_field :: proc(c: ^Compiler, t: ^Type, e: ^ast.Expr, place: int) -> (field: Field, ok: bool) {
	fv, named := e.derived_expr.(^ast.Field_Value)
	if !named {
		if place >= len(t.fields) {
			fail(c, e, fmt.aprintf("%s has %d fields", t.odin, len(t.fields)))
			return
		}
		if t.fields[place].name == "_" {
			fail(c, e, "this is the value of a field without a name", "write the others by their names")
			return
		}
		return t.fields[place], true
	}
	ident, is := fv.field.derived_expr.(^ast.Ident)
	if !is {
		fail(c, fv.field, "a field's name goes here")
		return
	}
	path, found := find_field(t, ident.name)
	if !found {
		if of := with_axis(t, ident.name); of != "" {
			fail(c, fv.field, fmt.aprintf("%s is a part of %s", ident.name, of), fmt.aprintf("write %s = {{...}}", of))
			return
		}
		fail(c, fv.field, fmt.aprintf("%s has no field %s", t.odin, ident.name))
		return
	}
	if len(path) > 1 {
		fail(
			c,
			fv.field,
			fmt.aprintf("%s is a field of %s", ident.name, path[0].name),
			fmt.aprintf("write %s = {{%s = ...}}", path[0].name, ident.name),
		)
		return
	}
	return path[0], true
}

// `a = 1, b = 2`: Odin's zeros for the others, where the type has initial values
@(private = "file")
fields_text :: proc(c: ^Compiler, t: ^Type, fields: []Field, ops: []Operand) -> string {
	parts := make([dynamic]string)
	sets := starts_set(c, t)
	set: map[string]bool
	for op, i in ops {
		set[fields[i].name] = true
		// It's none without that, and Cheetah takes no `null` within an initial value
		if op.text == "null" && !sets do continue
		append(&parts, fmt.aprintf("%s = %s", fields[i].purr, op.text))
	}
	if sets {
		for f in t.fields {
			if !set[f.name] && f.name != "_" do append(&parts, fmt.aprintf("%s = %s", f.purr, zero_text(c, f.type)))
		}
	}
	return strings.join(parts[:], ", ")
}

// A constant with slices is a row of Purr's own: its name
@(private = "file")
row_made :: proc(c: ^Compiler, t: ^Type, fields: []Field, ops: []Operand, pos: Pos) -> string {
	c.rows_made += 1
	row := fmt.aprintf("odin_row%d", c.rows_made)
	type := purr_type(c, t)
	saved := c.out
	c.out = new_chunk(c, 1 << 29, fmt.aprintf("row%08d", c.rows_made), pos)
	emit(c, "data %s %s {{ %s }}", type, row, fields_text(c, t, fields, ops))
	c.out = saved
	name := fmt.aprintf("%s.%s", type, row)
	given: map[string]Operand
	for op, i in ops do given[fields[i].purr] = op
	c.given[name] = given
	return name
}

array_literal :: proc(c: ^Compiler, x: ^ast.Comp_Lit, t: ^Type) -> Operand {
	t := t
	if t.count < 0 {
		// [?]T: as many as its elements reach
		n := 0
		at := 0
		for e in x.elems {
			if fv, named := e.derived_expr.(^ast.Field_Value); named {
				if r, is := fv.field.derived_expr.(^ast.Binary_Expr); is {
					high := constant_int(c, c.f.env, r.right)
					if high == nil do return invalid(c)
					at = int(high.?) + (0 if r.op.kind == .Range_Half else 1)
				} else {
					i := constant_int(c, c.f.env, fv.field)
					if i == nil do return invalid(c)
					at = int(i.?) + 1
				}
			} else {
				at += 1
			}
			n = max(n, at)
		}
		if n == 0 do return fail(c, x, "an array has at least one element")
		t = array_of(c, n, t.elem)
	}
	result := Operand {
		mode  = .Value,
		type  = t,
		owned = true,
	}
	if len(x.elems) == 0 do return zeros_literal(c, t, x)
	slots := make([]string, t.count)
	pending: [dynamic]Pending
	spans: [dynamic][2]int
	at := 0
	for e in x.elems {
		if fv, named := e.derived_expr.(^ast.Field_Value); named {
			first, last: i128
			if r, is := fv.field.derived_expr.(^ast.Binary_Expr);
			   is && (r.op.kind == .Range_Half || r.op.kind == .Range_Full || r.op.kind == .Ellipsis) {
				low, high := index_constant(c, t, r.left), index_constant(c, t, r.right)
				if low == nil || high == nil do return invalid(c)
				first, last = low.?, high.? - (1 if r.op.kind == .Range_Half else 0)
			} else {
				i := index_constant(c, t, fv.field)
				if i == nil do return invalid(c)
				first, last = i.?, i.?
			}
			if first < 0 || last >= i128(t.count) do return fail(c, fv.field, "this is outside the array")
			append(&pending, Pending{fv.value, t.elem, false})
			append(&spans, [2]int{int(first), int(last)})
		} else {
			if at >= t.count do return fail(c, e, fmt.aprintf("this array has %d elements", t.count))
			append(&pending, Pending{e, t.elem, false})
			append(&spans, [2]int{at, at})
			at += 1
		}
	}
	ops := lower_list(c, pending[:])
	in_order := true
	for &op, i in ops {
		op = convert(c, op, t.elem, pending[i].expr)
		if op.mode == .Invalid do return op
		if !may_copy(c, op, pending[i].expr) do return invalid(c)
		if spans[i][0] < spans[i][1] && holds_storage(t.elem) && !is_empty_literal(pending[i].expr) {
			return fail(c, pending[i].expr, "these elements would share one list's memory", "write each of them out")
		}
		in_order &= spans[i][0] == spans[i][1] && (i == 0 || spans[i][0] > spans[i - 1][0])
	}
	if !in_order do keep_in_order(c, ops)
	for one, i in ops {
		for k in spans[i][0] ..= spans[i][1] do slots[k] = one.text
		join(&result, one)
	}
	for &s in slots {
		if s == "" do s = zero_text(c, t.elem)
	}
	if is_vector(t) {
		result.text = fmt.aprintf("%s(%s)", purr_type(c, t), strings.join(slots, ", "))
	} else {
		result.text = fmt.aprintf("[%s]", strings.join(slots, ", "))
		if c.f.constant do c.elements[result.text] = slots
	}
	return result
}

@(private = "file")
is_empty_literal :: proc(e: ^ast.Expr) -> bool {
	lit, is := ast.unparen_expr(e).derived_expr.(^ast.Comp_Lit)
	return is && len(lit.elems) == 0
}

index_constant :: proc(c: ^Compiler, t: ^Type, e: ^ast.Expr) -> Maybe(i128) {
	if t.kind == .Enum_Array {
		op := constant_expr(c, c.f.env, e, t.map_key)
		if n, ok := op.value.(i128); ok do return n - t.low
		return nil
	}
	return constant_int(c, c.f.env, e)
}

// In Odin a list or a map that's copied shares its memory with the first. A match has nothing to share, so such a copy
// has no meaning there that is the same: it has to be written out.
may_copy :: proc(c: ^Compiler, op: Operand, node: ^ast.Node) -> bool {
	if op.owned || op.mode == .Constant || op.mode == .Nil || op.text == "default" || !holds_storage(op.type) {
		return true
	}
	what :=
		"list" if op.type.kind == .Dynamic else "map" if op.type.kind == .Map else fmt.aprintf("%s, which holds a list or a map,", op.type.odin)
	how := "sim.clone(x) makes one of its own; a pointer, `p := &x`, names the same one"
	if op.type.kind != .Dynamic && op.type.kind != .Map {
		how = "write its fields out, with sim.clone(x.list) for each list and map; a pointer, `p := &x`, names the same one"
	}
	fail(c, node, fmt.aprintf("this %s would share its memory with the one it's copied from", what), how)
	return false
}
