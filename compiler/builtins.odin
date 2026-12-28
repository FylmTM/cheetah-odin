// Odin's built-in procedures: len, append, make, assert and the like. min, max, abs and clamp are in min_max.odin.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

lower_builtin :: proc(c: ^Compiler, x: ^ast.Call_Expr, name: string, hint: ^Type) -> Operand {
	if bad := given_location(x, name); bad != nil {
		return fail(
			c,
			bad,
			"a simulation's list procedures and checks take no source location: Odin would work this out",
			"leave it out",
		)
	}
	switch name {
	case "len":
		return lower_len(c, x)
	case "cap":
		return fail(c, x, "a match's lists have no capacity to ask for")
	case "make":
		return lower_make(c, x)
	case "append", "append_elem", "append_elems":
		return lower_append(c, x, name)
	case "clear", "resize", "reserve", "ordered_remove", "unordered_remove", "inject_at", "delete_key":
		return lower_list_change(c, x, name)
	case "pop", "pop_front", "pop_safe", "pop_front_safe":
		return lower_pop(c, x, name)
	case "delete":
		op := lower_expr(c, x.args[0], nil)
		if op.mode == .Invalid do return op
		if op.local == nil || op.local.kind != .Variable || op.text != op.local.text {
			return fail(
				c,
				x,
				"only a list of this procedure's own is freed",
				"clear(&list) empties one that the match keeps",
			)
		}
		return no_value(c) // Cheetah frees it
	case "min", "max", "abs", "clamp":
		return lower_min_max(c, x, name, hint)
	case "card":
		op := deref(lower_expr(c, x.args[0], nil))
		if op.mode == .Invalid do return op
		if op.mode == .Type || op.type.kind != .Bit_Set do return fail(c, x, "a bit_set goes here")
		count_bits := helper(
			c,
			"count_bits",
			"int NAME(long bits, int most)\n{\n    mut int n = 0;\n    for (mut int i = 0; i < most; i += 1) if ((bits & (1L << i)) != 0L) n += 1;\n    return n;\n}",
		)
		result := narrow(c, fmt.aprintf("%s(long(%s), %d)", count_bits, op.text, 64 if wide_set(op.type) else 32))
		join(&result, op)
		return result
	case "assert", "ensure", "panic":
		return lower_assert(c, x, name)
	case "swizzle":
		v := deref(lower_expr(c, x.args[0], nil))
		if v.mode == .Invalid do return v
		if !is_vector(v.type) || len(x.args) > 5 {
			return fail(c, x, "only a vector of 2 to 4 numbers can be rearranged")
		}
		axes: strings.Builder
		for a in x.args[1:] {
			k := constant_int(c, c.f.env, a)
			if k == nil do return invalid(c)
			strings.write_rune(&axes, AXES[int(k.?)])
		}
		return member(c, v, strings.to_string(axes), x)
	case "quaternion":
		return lower_quaternion(c, x, hint)
	case "size_of", "align_of", "offset_of", "type_of", "type_info_of", "typeid_of":
		return fail(c, x, fmt.aprintf("a match has no %s: its memory is Cheetah's", name))
	case "new", "new_clone", "free", "free_all":
		return fail(
			c,
			x,
			"a simulation can't allocate by hand",
			"keep a [dynamic] list or a component, and point to it with an index or an Entity",
		)
	case "copy", "copy_slice":
		return fail(c, x, "a simulation has no copy", "write a loop, or sim.clone(list)")
	}
	return fail(c, x, fmt.aprintf("a simulation has no %s", name))
}

@(private = "file")
no_value :: proc(c: ^Compiler) -> Operand {return {mode = .None, type = c.basic[.None]}}

@(private = "file")
lower_len :: proc(c: ^Compiler, x: ^ast.Call_Expr) -> Operand {
	mark := len(c.out.lines)
	op := deref(lower_expr(c, x.args[0], nil))
	if op.mode == .Invalid do return op
	if op.mode == .Type && op.type.kind == .Enum {
		return constant(c.basic[.Untyped_Int], i128(len(op.type.values)))
	}
	if op.mode == .Query {
		count := temp_name(c)
		emit(c, "mut int %s = 0;", count)
		emit(c, "foreach (var _r in %s) %s += 1;", op.text, count)
		return narrow(c, count)
	}
	#partial switch op.type.kind {
	case .Array, .Enum_Array:
		resize(&c.out.lines, mark)
		return constant(c.basic[.Untyped_Int], i128(op.type.count))
	case .Dynamic, .Slice, .Map:
		op = typed(c, op)
		result := narrow(c, fmt.aprintf("%s.count", op.text))
		join(&result, op)
		result.reads = true
		return result
	case .Basic:
		if op.mode == .Constant {
			if s, ok := op.value.(string); ok do return constant(c.basic[.Untyped_Int], i128(len(s)))
		}
		if is_string(op.type) {
			return fail(
				c,
				x,
				"Odin's len counts a text's bytes, and a match counts characters",
				"sim.char_count(text)",
			)
		}
	}
	return fail(c, x, fmt.aprintf("a %s has no length", op.type.odin))
}

@(private = "file")
lower_make :: proc(c: ^Compiler, x: ^ast.Call_Expr) -> Operand {
	t := need_type(c, c.f.env, x.args[0])
	if is_invalid(t) do return invalid(c)
	if t.kind != .Dynamic && t.kind != .Map {
		return fail(c, x, fmt.aprintf("a simulation can't make a %s", t.odin), "make a [dynamic] list")
	}
	pending: [dynamic]Pending
	length := -1
	for a, i in x.args[1:] {
		if is_allocator(a) do continue // Cheetah has its own memory
		value := a
		if fv, named := a.derived_expr.(^ast.Field_Value); named {
			value = fv.value
			if id, is := fv.field.derived_expr.(^ast.Ident); is && id.name == "len" do length = len(pending)
		} else if i == 0 && t.kind == .Dynamic {
			length = 0
		}
		append(&pending, Pending{value, c.basic[.Int], false})
	}
	ops := lower_list(c, pending[:])
	for &op, i in ops {
		if op.mode != .Constant || is_untyped(op.type) {
			op = convert(c, op, c.basic[.Int] if is_untyped(op.type) else nil, pending[i].expr)
		}
		if op.mode == .Invalid do return op
	}
	keep_in_order(c, ops)
	// How much room there is first is Cheetah's own to say
	for op, i in ops {
		if i != length do discard(c, op)
	}
	result := Operand {
		mode  = .Value,
		type  = t,
		text  = "[]",
		owned = true,
	}
	if length >= 0 {
		if text := index_text(c, ops[length]); text != "0" {
			result.text = temp_name(c)
			emit(c, "mut %s %s = [];", purr_type(c, t), result.text)
			emit(c, "%s.Resize(%s);", result.text, text)
		}
	}
	return result
}

// ------------------------------------------------------------------------------------------------------ changing a list

// The list or the map itself, from the `&list` that's given
@(private = "file")
list_to_change :: proc(c: ^Compiler, e: ^ast.Expr) -> Operand {
	op := lower_expr(c, e, nil)
	if op.mode == .Invalid do return op
	if op.type.kind != .Pointer do return fail(c, e, "the list to change goes here: &list")
	if op.local != nil && op.local.kind == .Parameter {
		return fail(c, e, fmt.aprintf("%s can't be changed here", op.local.name))
	}
	result := deref(op)
	result.at = len(c.f.writes)
	return result
}

// Says that the list is changed now, once the call's arguments are worked out. False when they've put another in its
// place
@(private = "file")
change_list :: proc(c: ^Compiler, list: Operand, x: ^ast.Call_Expr) -> bool {
	if moved(c, list, x) do return false
	wrote(c, list.text)
	return true
}

// A place in a list or a size of one, as an int of Purr's
@(private = "file")
lower_index :: proc(c: ^Compiler, e: ^ast.Expr) -> (text: string, op: Operand) {
	op = lower_expr(c, e, c.basic[.Int])
	if op.mode != .Constant || is_untyped(op.type) {
		op = convert(c, op, c.basic[.Int] if is_untyped(op.type) else nil, e)
	}
	if op.mode != .Invalid do text = index_text(c, op)
	return
}

@(private = "file")
lower_list_change :: proc(c: ^Compiler, x: ^ast.Call_Expr, name: string) -> Operand {
	list := list_to_change(c, x.args[0])
	if list.mode == .Invalid do return list
	switch name {
	case "clear":
		if !change_list(c, list, x) do return invalid(c)
		emit(c, "%s.Clear();", list.text)
	case "reserve":
		if !change_list(c, list, x) do return invalid(c)
		for a in x.args[1:] {
			if is_allocator(a) do continue
			_, op := lower_index(c, a)
			if op.mode == .Invalid do return op
			discard(c, op)
		}
	case "resize":
		text, op := lower_index(c, x.args[1])
		if op.mode == .Invalid || !change_list(c, list, x) do return invalid(c)
		emit(c, "%s.Resize(%s);", list.text, text)
	case "ordered_remove":
		text, op := lower_index(c, x.args[1])
		if op.mode == .Invalid || !change_list(c, list, x) do return invalid(c)
		emit(c, "%s.RemoveAt(%s);", list.text, text)
	case "unordered_remove":
		text, op := lower_index(c, x.args[1])
		if op.mode == .Invalid || !change_list(c, list, x) do return invalid(c)
		i, last := temp_name(c), temp_name(c)
		emit(c, "var %s = %s;", i, text)
		emit(c, "var %s = %s.count - 1;", last, list.text)
		emit(c, "if (%s != %s) %s[%s] = %s[%s];", i, last, list.text, i, list.text, last)
		emit(c, "%s.RemoveAt(%s);", list.text, last)
	case "inject_at":
		if len(x.args) != 3 do return fail(c, x, "put one in at a time")
		text, op := lower_index(c, x.args[1])
		if op.mode == .Invalid do return op
		mark := len(c.out.lines)
		value := lower_as(c, x.args[2], list.type.elem)
		if value.mode == .Invalid do return value
		if len(c.out.lines) > mark && !settled(op) do return fail(c, x.args[2], "work this out in a statement before")
		if !may_copy(c, value, x.args[2]) || !change_list(c, list, x) do return invalid(c)
		emit(c, "%s.Insert(%s, %s);", list.text, text, value.text)
	case "delete_key":
		if list.type.kind != .Map do return fail(c, x.args[0], "a map goes here")
		key := lower_as(c, x.args[1], list.type.map_key)
		if key.mode == .Invalid || !change_list(c, list, x) do return invalid(c)
		emit(c, "%s.Remove(%s);", list.text, key.text)
	}
	return no_value(c)
}

@(private = "file")
lower_append :: proc(c: ^Compiler, x: ^ast.Call_Expr, name: string) -> Operand {
	list := list_to_change(c, x.args[0])
	if list.mode == .Invalid do return list
	if list.type.kind != .Dynamic do return fail(c, x.args[0], "only a [dynamic] list grows")
	if x.ellipsis.kind == .Ellipsis do return append_list(c, x, list)
	elem, given := list.type.elem, x.args[1:]
	if len(given) == 2 && name != "append_elems" && is_location(given[1], elem) {
		return fail(
			c,
			given[1],
			TAKEN_AS_LOCATION,
			fmt.aprintf("write its type, `%s{{}}`, or append one at a time", elem.odin),
		)
	}
	pending := make([]Pending, len(given))
	for a, i in given do pending[i] = {a, elem, true}
	ops := lower_list(c, pending)
	for &op, i in ops {
		op = convert(c, op, elem, given[i])
		if op.mode == .Invalid || !may_copy(c, op, given[i]) do return invalid(c)
	}
	// All of them are worked out before the first goes in
	if len(ops) > 1 {
		for &op in ops {
			if !settled(op) do op = keep(c, op)
		}
	}
	if !change_list(c, list, x) do return invalid(c)
	for op in ops do emit(c, "%s.Add(%s);", list.text, op.text)
	return no_value(c)
}

// `append(&list, ..others)`
@(private = "file")
append_list :: proc(c: ^Compiler, x: ^ast.Call_Expr, list: Operand) -> Operand {
	node := x.args[len(x.args) - 1]
	c.f.pin += 1
	from := deref(lower_expr(c, node, nil))
	c.f.pin -= 1
	if from.mode == .Tuple do from = convert(c, from, nil, node)
	if from.mode == .Invalid do return from
	if len(x.args) != 2 do return fail(c, x, "append one list at a time")
	one := from
	one.type = from.type.elem
	if !may_copy(c, one, node) || !change_list(c, list, x) do return invalid(c)
	if from.mode != .Place && !settled(from) || strings.has_prefix(from.text, "[") || from.text == "default" {
		from = keep(c, from)
	}
	// The count is taken first: a list can be appended to itself
	count, i := temp_name(c), temp_name(c)
	if from.type.kind == .Array {
		emit(c, "var %s = %d;", count, from.type.count)
	} else {
		emit(c, "var %s = %s.count;", count, from.text)
	}
	added := element_text(c, from, i)
	emit(c, "for (mut int %s = 0; %s < %s; %s += 1) %s.Add(%s);", i, i, count, i, list.text, added)
	return no_value(c)
}

@(private = "file")
lower_pop :: proc(c: ^Compiler, x: ^ast.Call_Expr, name: string) -> Operand {
	list := list_to_change(c, x.args[0])
	if list.mode == .Invalid || !change_list(c, list, x) do return invalid(c)
	value := temp_name(c)
	at := "0" if strings.contains(name, "front") else fmt.aprintf("%s.count - 1", list.text)
	one := Operand {
		mode  = .Value,
		type  = list.type.elem,
		text  = value,
		owned = true,
	}
	if !strings.has_suffix(name, "safe") {
		emit(c, "%s %s = %s[%s];", declares(c, one.type), value, list.text, at)
		emit(c, "%s.RemoveAt(%s);", list.text, at)
		return one
	}
	ok := temp_name(c)
	emit(c, "var %s = %s.count > 0;", ok, list.text)
	emit(c, "%s %s = %s[%s];", declares(c, one.type), value, list.text, at) // Zeros where there's none
	emit(c, "if (%s) %s.RemoveAt(%s);", ok, list.text, at)
	parts := make([]Operand, 2)
	parts[0], parts[1] = one, {
			mode = .Value,
			type = c.basic[.Bool],
			text = ok,
		}
	return {
		mode        = .Tuple,
		type        = tuple_of(c, []^Type{one.type, c.basic[.Bool]}),
		parts       = parts,
		optional_ok = true,
	}
}

// ---------------------------------------------------------------------------------------------------------- the others

@(private = "file")
lower_assert :: proc(c: ^Compiler, x: ^ast.Call_Expr, name: string) -> Operand {
	cond, rest := "false", x.args
	if name != "panic" {
		op := lower_as(c, x.args[0], c.basic[.Bool])
		if op.mode == .Invalid do return op
		cond, rest = op.text, x.args[1:]
	}
	message := `""`
	if len(rest) > 0 {
		op := lower_as(c, rest[0], c.basic[.String])
		if op.mode == .Invalid do return op
		message = op.text
	}
	emit(c, "Debug.Assert(%s, %s);", cond, message)
	return no_value(c)
}

// `quaternion(x = ..., y = ..., z = ..., w = ...)`, or with real, imag, jmag and kmag
@(private = "file")
lower_quaternion :: proc(c: ^Compiler, x: ^ast.Call_Expr, hint: ^Type) -> Operand {
	result := value_of(type_of_expr(c, c.f.env, ident_named("quaternion128", x)), "")
	known := hint != nil && hint.kind == .Quaternion
	if known do result.type = hint
	pending := make([]Pending, len(x.args))
	for a, i in x.args {
		fv, named := a.derived_expr.(^ast.Field_Value)
		if !named do return fail(c, a, "write quaternion(x = ..., y = ..., z = ..., w = ...)")
		pending[i] = {fv.value, c.basic[.F32], false}
	}
	// As big as its parts say, and with constants alone the biggest
	if !known {
		small := false
		for p in pending {
			saved := begin_try(c)
			part := deref(lower_expr(c, p.expr, nil))
			end_try(c, saved)
			// A constant's type doesn't count, not even f32(1)
			if part.mode != .Value && part.mode != .Place do continue
			small |= is_basic(part.type, .F32)
			if is_basic(part.type, .F64) {
				return fail(c, p.expr, "a match has quaternions of f32 alone", "convert the parts to f32")
			}
		}
		if !small {
			return fail(
				c,
				x,
				"this is a quaternion256 in Odin, and a match has quaternions of f32 alone",
				"give it a type: `q: quaternion128 = quaternion(...)`",
			)
		}
	}
	ops := lower_list(c, pending)
	for &op, i in ops {
		op = convert(c, op, c.basic[.F32], pending[i].expr)
		if op.mode == .Invalid do return op
	}
	keep_in_order(c, ops)
	parts := [4]string{"0.0", "0.0", "0.0", "0.0"}
	for a, i in x.args {
		k := -1
		if id, is := a.derived_expr.(^ast.Field_Value).field.derived_expr.(^ast.Ident); is {
			switch id.name {
			case "x", "imag":
				k = 0
			case "y", "jmag":
				k = 1
			case "z", "kmag":
				k = 2
			case "w", "real":
				k = 3
			}
		}
		if k < 0 do return fail(c, a, "a quaternion has x, y, z and w")
		parts[k] = ops[i].text
		join(&result, ops[i])
	}
	result.text = fmt.aprintf("quaternion(%s)", strings.join(parts[:], ", "))
	return result
}

// ------------------------------------------------------------------------------- arguments that a match has no use for

// The argument that's for `loc`, which every one of these has at its end
@(private = "file")
given_location :: proc(x: ^ast.Call_Expr, name: string) -> ^ast.Expr {
	most: int
	switch name {
	case "clear", "pop", "pop_front", "pop_safe", "pop_front_safe", "delete", "panic":
		most = 1
	case "append_elem", "resize", "reserve", "ordered_remove", "unordered_remove", "delete_key", "assert", "ensure":
		most = 2
	case "make":
		most = 3
	case "append", "append_elems", "inject_at":
		most = max(int)
	case:
		return nil
	}
	n := 0
	for a in x.args {
		if fv, named := a.derived_expr.(^ast.Field_Value); named {
			if id, is := fv.field.derived_expr.(^ast.Ident); is && id.name == "loc" do return a
		}
		if is_allocator(a) do continue
		n += 1
		if n > most do return a
	}
	return nil
}

TAKEN_AS_LOCATION :: "Odin takes this for the source location, the last parameter of append, and not for a value"

// A literal without a type after a single value: Odin prefers the procedure for one value, whose last parameter this
// fits
@(private = "file")
is_location :: proc(e: ^ast.Expr, elem: ^Type) -> bool {
	#partial switch x in ast.unparen_expr(e).derived_expr {
	case ^ast.Ternary_If_Expr:
		return is_location(x.x, elem) && is_location(x.y, elem)
	case ^ast.Ternary_When_Expr:
		// Which one Odin takes is the build's to say
		return is_location(x.x, elem) || is_location(x.y, elem)
	}
	lit, ok := ast.unparen_expr(e).derived_expr.(^ast.Comp_Lit)
	if !ok || lit.type != nil do return false
	if len(lit.elems) == 0 do return true
	if elem.kind != .Struct do return false
	if _, named := lit.elems[0].derived_expr.(^ast.Field_Value); named {
		for one in lit.elems {
			fv := one.derived_expr.(^ast.Field_Value) or_return
			id := fv.field.derived_expr.(^ast.Ident) or_return
			if id.name != "file_path" && id.name != "line" && id.name != "column" && id.name != "procedure" {
				return false
			}
			if path, found := find_field(elem, id.name);
			   found && is_string(path[len(path) - 1].type) != (id.name == "file_path" || id.name == "procedure") {
				return false
			}
		}
		return true
	}
	f := elem.fields
	return(
		len(lit.elems) == 4 &&
		len(f) == 4 &&
		is_string(f[0].type) &&
		is_number(f[1].type) &&
		is_number(f[2].type) &&
		is_string(f[3].type) \
	)
}

// `context.allocator`, or an argument of that name
@(private = "file")
is_allocator :: proc(a: ^ast.Expr) -> bool {
	#partial switch x in ast.unparen_expr(a).derived_expr {
	case ^ast.Field_Value:
		if id, is := x.field.derived_expr.(^ast.Ident); is do return id.name == "allocator"
	case ^ast.Selector_Expr:
		_, implicit := ast.unparen_expr(x.expr).derived_expr.(^ast.Implicit)
		return implicit
	}
	return false
}

ident_named :: proc(name: string, at: ^ast.Node) -> ^ast.Expr {
	id := ast.new(ast.Ident, at.pos, at.end)
	id.name = name
	return id
}

// A whole number that's in an i32 already, though Odin has it as an int
narrow :: proc(c: ^Compiler, text: string) -> Operand {
	return {mode = .Value, type = c.basic[.Int], text = fmt.aprintf("long(%s)", text), narrow = text, reads = true}
}

element_text :: proc(c: ^Compiler, of: Operand, i: string) -> string {
	if is_vector(of.type) do return index_into(c, of, {mode = .Value, type = c.basic[.I32], text = i}, of.node).text
	return fmt.aprintf("%s[%s]", of.text, i)
}
