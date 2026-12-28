// Expressions: names, fields, indices, slices, pointers. The operators, calls and literals have files of their own.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strconv"
import "core:strings"

// --------------------------------------------------------------------------------------------------------------- names

// What `d` is another name for: `throw :: throw_rock`
next_name :: proc(c: ^Compiler, d: ^Decl) -> ^Decl {
	if d.kind != .Constant || d.value == nil do return nil
	next := decl_of(c, d.file, d.value)
	return next if next != d else nil
}

lower_ident :: proc(c: ^Compiler, x: ^ast.Ident) -> Operand {
	if l := find_local(c, x.name); l != nil {
		if !l.any_offset && !(l.decl != nil && l.decl.kind == .Group) do agree(c, x, l.file, l.offset)
		op := Operand {
			type   = l.type,
			text   = l.text,
			node   = x,
			local  = l,
			reads  = true,
			narrow = l.narrow,
			itself = l.itself,
		}
		if l.raw != "" do l.raw_used = true
		switch l.kind {
		case .Variable:
			op.mode = .Place
			op.reads = !l.steady
		case .Parameter:
			op.mode = .Value
			op.reads = l.live
		case .Pointer:
			if !points_still(c, l, x, c.f.writes[min(l.born, len(c.f.writes)):]) do return invalid(c)
			if len(l.place.lists) > 0 do append(&c.f.uses, Pointer_Use{l, x})
			op = l.place
			op.type = l.type
			op.local = l
			op.node = x
			op.mode = .Place
			op.reads = true
		case .Constant:
			op = l.place
			op.node = x
			op = named_maybe(c, op)
		case .Type:
			op.mode = .Type if !is_invalid(l.type) else .Invalid
		case .Procedure:
			op.mode = .Group if l.decl.kind == .Group else .Proc
			op.decl = l.decl
		case .Query:
			op.mode = .Query
			op.row = l.row
		case .Row:
			op.mode = .Row
			op.row = l.row
			op.split = l.split
		}
		return op
	}
	if t, ok := c.f.env.types[x.name]; ok {
		return {mode = .Type, type = t, node = x} if t.kind != .Number else constant(t.elem, t.value)
	}
	if d := find_decl(c, c.f.env.file, x.name); d != nil {
		if d.kind != .Group do agree(c, x, d.file, d.ident.pos.offset, d) // Of a group, Odin names the one it picked
		return decl_operand(c, d, x)
	}
	switch x.name {
	case "true":
		return constant(c.basic[.Untyped_Bool], true)
	case "false":
		return constant(c.basic[.Untyped_Bool], false)
	case "nil":
		return {mode = .Nil, type = c.basic[.Untyped_Nil], node = x}
	}
	if dir, ok := c.f.env.file.imports[x.name]; ok {
		return {mode = .Package, type = c.basic[.Invalid], text = dir, node = x}
	}
	if t := type_of_expr(c, c.f.env, x); t != nil do return {mode = .Type, type = t, node = x}
	return {mode = .Builtin, type = c.basic[.Invalid], built_in = x.name, node = x}
}

decl_operand :: proc(c: ^Compiler, d: ^Decl, node: ^ast.Expr) -> Operand {
	switch d.kind {
	case .Type:
		return {mode = .Type, type = type_of_decl(c, d), decl = d, node = node}
	case .Procedure:
		return {mode = .Proc, decl = d, type = c.basic[.Invalid], node = node}
	case .Group:
		return {mode = .Group, decl = d, type = c.basic[.Invalid], node = node}
	case .Variable:
		if !attribute(d, "rodata") {
			return fail(
				c,
				node,
				fmt.aprintf(
					"%s is a variable of the program, and a simulation keeps nothing outside the match",
					d.name,
				),
				"keep it in a @(singleton) struct; a table that never changes is a constant, or @(rodata)",
			)
		}
	case .Constant:
		if d.value != nil {
			if d.node.type == nil {
				if t := type_of_decl(c, d); t != nil && !is_invalid(t) {
					return {mode = .Type, type = t, decl = d, node = node}
				}
				if other := decl_of(c, d.file, d.value); other != nil && other != d {
					for next := next_name(c, other); next != nil; next = next_name(c, other) do other = next
					if other.kind == .Procedure || other.kind == .Group do return decl_operand(c, other, node)
				}
				#partial switch _ in ast.unparen_expr(d.value).derived_expr {
				case ^ast.Struct_Type, ^ast.Union_Type:
					return {mode = .Type, type = c.basic[.Invalid], decl = d, node = node}
				}
			}
		}
	}
	return constant_of_decl(c, d, node)
}

// --------------------------------------------------------------------------------------------------------- expressions

// An expression whose type is known from where it goes, converted to it
lower_as :: proc(c: ^Compiler, e: ^ast.Expr, want: ^Type) -> Operand {
	return convert(c, lower_expr(c, e, want), want, e)
}

lower_expr :: proc(c: ^Compiler, e: ^ast.Expr, hint: ^Type) -> Operand {
	op := lower_expr_inner(c, e, hint)
	#partial switch x in e.derived_expr {
	case ^ast.Ternary_When_Expr, ^ast.Paren_Expr:
		// It's the one that was chosen
		if op.node != nil do return op
	}
	op.node = e
	return op
}

@(private = "file")
lower_expr_inner :: proc(c: ^Compiler, e: ^ast.Expr, hint: ^Type) -> Operand {
	#partial switch x in e.derived_expr {
	case ^ast.Paren_Expr:
		return lower_expr(c, x.expr, hint)
	case ^ast.Ident:
		return lower_ident(c, x)
	case ^ast.Poly_Type:
		if t := c.f.env.types[x.type.name]; t != nil && t.kind == .Number do return constant(t.elem, t.value)
	case ^ast.Basic_Lit:
		return lower_literal(c, x)
	case ^ast.Implicit:
		return fail(
			c,
			x,
			fmt.aprintf("a simulation has no %s", x.tok.text),
			"it has no allocators, no logger and no threads: Cheetah keeps its memory",
		)
	case ^ast.Undef:
		return fail(
			c,
			x,
			"a simulation can't leave memory uninitialized",
			"leave out `= ---`: a variable starts as zeros",
		)
	case ^ast.Selector_Expr:
		return lower_selector(c, x)
	case ^ast.Implicit_Selector_Expr:
		of := hint
		if of != nil && of.kind == .Maybe do of = of.elem
		if of != nil && of.kind == .Bit_Set do of = of.elem
		if of == nil || of.kind != .Enum {
			return fail(
				c,
				x,
				fmt.aprintf("which enum .%s is of isn't clear here", x.field.name),
				"write the enum's name before it",
			)
		}
		return enum_member(c, of, x.field)
	case ^ast.Index_Expr:
		return lower_index(c, x)
	case ^ast.Matrix_Index_Expr:
		mark, temps := len(c.out.lines), c.f.temps
		m := deref(lower_expr(c, x.expr, nil))
		if op_error(m) do return m
		m = typed(c, m)
		if is_invalid(m.type) do return invalid(c)
		if m.type.kind != .Matrix do return fail(c, x, "only a matrix is indexed by a row and a column")
		at := [3]Operand {
			0 = m,
		}
		at[0].at = len(c.f.writes)
		start := len(c.out.lines)
		for index, i in ([2]^ast.Expr{x.row_index, x.column_index}) {
			before := len(c.out.lines)
			k := lower_expr(c, index, nil)
			if k.mode == .Tuple do k = convert(c, k, nil, index)
			if k.mode == .Invalid do return k
			if k.effects || c.f.pin > 0 && !settled(k) do k = keep_index(c, k, index)
			at[i + 1] = k
			// What comes before is what it was then: the matrix too, when it's a copy
			if len(c.out.lines) > before do keep_before(c, at[0 if m.mode == .Value else 1:i + 1], before)
		}
		// Which matrix it is as well
		if m.loose && len(c.out.lines) > start && c.f.pin == 0 {
			resize(&c.out.lines, mark)
			c.f.temps = temps
			c.f.pin += 1
			defer c.f.pin -= 1
			return lower_expr_inner(c, e, hint)
		}
		m = at[0]
		row, column := at[1], at[2]
		if m.mode == .Place && moved(c, m, x) do return invalid(c)
		return index_into(c, index_into(c, m, column, x), row, x)
	case ^ast.Slice_Expr:
		return lower_slice(c, x)
	case ^ast.Deref_Expr:
		p := lower_expr(c, x.expr, nil)
		if op_error(p) do return p
		if p.type.kind != .Pointer do return fail(c, x, "only a pointer can be followed")
		p.type = p.type.elem
		return p
	case ^ast.Unary_Expr:
		return lower_unary(c, x, hint)
	case ^ast.Binary_Expr:
		return lower_binary(c, x, hint)
	case ^ast.Ternary_If_Expr:
		return lower_choice(c, x, x.cond, x.x, x.y, hint)
	case ^ast.Ternary_When_Expr:
		if what := by_the_build(c, c.f.env.file, x.cond); what != "" {
			return fail(c, x.cond, fmt.aprintf("%s isn't the same in every build", what), BY_THE_BUILD)
		}
		cond := constant_expr(c, c.f.env, x.cond, nil)
		b, ok := cond.value.(bool)
		if !ok do return fail(c, x.cond, "a `when` condition is known when the game is built")
		return lower_expr(c, x.x if b else x.y, hint)
	case ^ast.Or_Else_Expr:
		return lower_or_else(c, x, hint)
	case ^ast.Or_Return_Expr:
		return lower_or_return(c, x.expr, x, .Return, "")
	case ^ast.Or_Branch_Expr:
		label := ""
		if x.label != nil {
			if id, ok := x.label.derived_expr.(^ast.Ident); ok do label = id.name
		}
		return lower_or_return(c, x.expr, x, .Break if x.token.kind == .Or_Break else .Continue, label)
	case ^ast.Type_Assertion:
		both := lower_multi(c, x)
		if op_error(both) do return both
		result := both.parts[0]
		join(&result, both)
		return result
	case ^ast.Type_Cast:
		t := need_type(c, c.f.env, x.type)
		if x.tok.kind == .Transmute do return lower_transmute(c, x, t)
		return cast_to(c, lower_expr(c, x.expr, t), t, x)
	case ^ast.Auto_Cast:
		return fail(c, x, "a simulation has no auto_cast", "write the type: i32(x)")
	case ^ast.Call_Expr:
		return lower_call(c, x, hint)
	case ^ast.Selector_Call_Expr:
		return fail(c, x, "a simulation has no `->` calls")
	case ^ast.Comp_Lit:
		return lower_compound(c, x, hint)
	case ^ast.Proc_Lit:
		return {mode = .Proc, type = c.basic[.Invalid], decl = proc_literal(c, x), node = x}
	case ^ast.Tag_Expr:
		if !harmless(x.name) do return fail(c, x, fmt.aprintf("a simulation has no #%s", x.name))
		return lower_expr(c, x.expr, hint)
	case ^ast.Basic_Directive:
		return fail(c, x, fmt.aprintf("a simulation has no #%s", x.name))
	}
	if t := type_of_expr(c, c.f.env, e); t != nil do return {mode = .Type, type = t, node = e}
	return fail(c, e, "a simulation can't have this expression")
}

// A `#tag` that changes nothing of what's worked out
harmless :: proc(tag: string) -> bool {
	switch tag {
	case "force_inline",
	     "force_no_inline",
	     "bounds_check",
	     "no_bounds_check",
	     "type_assert",
	     "no_type_assert",
	     "column_major",
	     "type":
		return true
	}
	return false
}

deref :: proc(op: Operand) -> Operand {
	op := op
	if op.type != nil && op.type.kind == .Pointer do op.type = op.type.elem
	return op
}

// `1e3`, with no point and no minus, is a whole number: 1e3/7 is 142
whole_power :: proc(text: string) -> (n: i128, ok: bool) {
	at := strings.index_any(text, "eE")
	if at < 0 || strings.contains(text, ".") do return
	power := strconv.parse_int(strings.trim_prefix(text[at + 1:], "+"), 10) or_return
	if power < 0 || strings.has_prefix(text[at + 1:], "-") do return
	n = parse_integer(text[:at]) or_return
	for _ in 0 ..< power {
		if n > max(i128) / 10 do return -1, true
		n *= 10
	}
	return n, true
}

enum_member :: proc(c: ^Compiler, t: ^Type, name: ^ast.Ident) -> Operand {
	for v in t.values {
		if v.name == name.name do return literal(c, v.value, t, name)
	}
	return fail(c, name, fmt.aprintf("%s has no %s", t.odin, name.name))
}

lower_selector :: proc(c: ^Compiler, x: ^ast.Selector_Expr) -> Operand {
	if id, is := x.expr.derived_expr.(^ast.Ident); is {
		if l := find_local(c, id.name); l != nil && l.raw != "" {
			agree(c, id, l.file, l.offset)
			return member(c, {mode = .Value, type = l.type, text = l.raw, local = l}, x.field.name, x)
		}
	}
	of := lower_expr(c, x.expr, nil)
	name := x.field.name
	#partial switch of.mode {
	case .Invalid:
		return of
	case .Package:
		if p, read := c.packages[of.text]; read {
			d, has := p.scope[name]
			if !has do return fail(c, x, fmt.aprintf("%s has no %s", p.name, name))
			same_in_all(c, d)
			if d.kind != .Group do agree(c, x.field, d.file, d.ident.pos.offset, d)
			return decl_operand(c, d, x)
		}
		// core: and vendor: aren't the simulation's. Their constants are numbers all the same
		if e, ok := entity_at(c, c.f.env.file, x.field.pos.offset); ok && e.kind == "Constant" {
			if e.type >= 0 {
				switch c.export.types[e.type] {
				case "untyped integer":
					if n, fine := parse_integer(e.value); fine do return constant(c.basic[.Untyped_Int], n)
				case "untyped float", "f64", "f32":
					b :=
						Basic.Untyped_Float if c.export.types[e.type] == "untyped float" else .F64 if c.export.types[e.type] == "f64" else .F32
					if v, fine := exact_parse(e.value); fine {
						return constant(c.basic[b], v) if b == .Untyped_Float else literal(c, v, c.basic[b], x)
					}
				}
			}
		}
		return fail(
			c,
			x,
			fmt.aprintf(
				"%s.%s can't run in a match",
				x.expr.derived_expr.(^ast.Ident).name if is_ident(x.expr) else of.text,
				name,
			),
			hint_for(of.text, name),
		)
	case .Type:
		if of.type != nil && of.type.kind == .Enum do return enum_member(c, of.type, x.field)
		return fail(c, x, fmt.aprintf("%s has no %s", of.type.odin, name))
	case .Row:
		return row_member(c, of, x)
	case .Nil, .None, .Proc, .Group, .Builtin, .Query:
		return fail(c, x, "this has no fields")
	case .Tuple:
		of = convert(c, of, nil, x.expr)
	}
	of = typed(c, deref(of))
	return part_of(c, of, member(c, of, name, x))
}

is_ident :: proc(e: ^ast.Expr) -> bool {
	_, ok := e.derived_expr.(^ast.Ident)
	return ok
}

hint_for :: proc(pkg, name: string) -> string {
	if strings.has_prefix(pkg, "core:math/rand") {
		return "draw from a sim.Random that the match keeps: sim.next_float(&match.random)"
	}
	if strings.has_prefix(pkg, "core:math") {
		return fmt.aprintf(
			"its result can differ between machines: sim.%s gives every one the same bits",
			"length" if name == "vector_length" || name == "length" else name,
		)
	}
	if strings.has_prefix(pkg, "core:time") {
		return "take a `time: sim.Time` parameter: time.dt, time.t and time.tick are the match's own"
	}
	if strings.has_prefix(pkg, "core:fmt") do return "sim.format makes text, and sim.print writes a line"
	if strings.has_prefix(pkg, "core:strings") {
		return "the sim package has what text needs: contains, index_of, substring, format"
	}
	if strings.has_prefix(pkg, "core:slice") do return "sim.sort sorts a list; a loop does the rest"
	return "only the simulation's own code and the sim package run in one"
}

member :: proc(c: ^Compiler, of: Operand, name: string, node: ^ast.Node) -> Operand {
	of := of
	// Purr takes `P.T { }.x` for two statements
	if of.mode == .Value && strings.has_suffix(of.text, "}") do of.text = fmt.aprintf("(%s)", of.text)
	result := of
	result.decl, result.itself = nil, false
	#partial switch of.type.kind {
	case .Array:
		at := make([]int, len(name))
		for r, i in name {
			k := strings.index_rune("xyzw", r)
			if k < 0 do k = strings.index_rune("rgba", r)
			if k < 0 || k >= of.type.count || len(name) > 4 {
				return fail(c, node, fmt.aprintf("%s has no %s", of.type.odin, name))
			}
			at[i] = k
		}
		if !is_vector(of.type) {
			if len(at) > 1 do return fail(c, node, "only a vector of 2 to 4 numbers has several of its parts at once")
			result.type = of.type.elem
			result.text = fmt.aprintf("%s[%d]", of.text, at[0])
			result.indexed = true
			return result
		}
		b: strings.Builder
		for k in at do strings.write_rune(&b, AXES[k])
		if of.mode == .Constant do return fail(c, node, "internal: a constant vector")
		result.text = fmt.aprintf("%s.%s", of.text, strings.to_string(b))
		result.type = of.type.elem if len(at) == 1 else array_of(c, len(at), of.type.elem)
		if len(at) > 1 do result.indexed = true // Several parts can be assigned, not passed to change
		return result
	case .Quaternion:
		if len(name) != 1 || strings.index_byte("xyzw", name[0]) < 0 {
			return fail(c, node, fmt.aprintf("a quaternion has x, y, z and w, no %s", name))
		}
		result.type = c.basic[.F32]
		result.text = fmt.aprintf("%s.value.%s", of.text, name)
		return result
	case .Struct:
		if t := purr_type(c, of.type) if is_record(of.type) else "";
		   strings.contains_rune(t, '.') && strings.has_prefix(of.text, fmt.tprintf("%s.", t)) {
			// Purr takes `Animator.Clip.row.rate` for something in a namespace
			result.text = fmt.aprintf(
				"%s(%s)",
				helper(
					c,
					fmt.aprintf("row_of_%s", identifier(t)),
					fmt.aprintf("%s NAME(%s row)\n{{\n    return row;\n}}", t, t),
				),
				of.text,
			)
		}
		path, ok := find_field(of.type, name)
		// Within another row that's the value itself: Cheetah 0.54 reads there only what's of a field declared earlier
		if given, known := c.given[of.text]; known && ok && c.f.constant && is_record(of.type) {
			value, set := given[path[0].purr]
			if !set {
				value = {
					mode = .Value,
					type = path[0].type,
					text = zero_text(c, path[0].type),
				}
			}
			for f in path[1:] do value = part_of(c, value, member(c, value, f.name, node))
			return value
		}
		if field := with_axis(of.type, name); !ok && field != "" {
			inner := member(c, of, field, node)
			return member(c, inner, name, node) if inner.mode != .Invalid else inner
		}
		if !ok do return fail(c, node, fmt.aprintf("%s has no field %s", of.type.odin, name))
		at := of.type
		for f in path {
			// A Ref is its Entity, a Previous its component
			if at.purr != "" && f.using_it {
				result.refers = at if is_entity(at) else nil
				at = f.type
				continue
			}
			if f.type.kind == .Pointer {
				return fail(c, node, "a simulation can't keep pointers in a struct", "keep an Entity or an index")
			}
			if is_entity(at) {
				return fail(
					c,
					node,
					"what an Entity is made of isn't for a simulation to read",
					"compare entities with ==",
				)
			}
			if api_named(at, "Random") do return fail(c, node, "a generator's state is its own")
			result.text = fmt.aprintf("%s.%s", result.text, f.purr)
			at = f.type
		}
		result.type = path[len(path) - 1].type
		// Read by itself it's any entity, with the component or without
		if result.refers != nil && c.f.target != node {
			result.text = fmt.aprintf(
				"%s(%s)",
				helper(c, "any_entity", "Entity NAME(Entity e)\n{\n    return e;\n}"),
				result.text,
			)
			result.reads |= of.mode == .Place
			result.mode, result.refers, result.local = .Value, nil, nil
		}
		if is_record(of.type) {
			result.mode = .Value
			result.owned = false
		}
		return result
	}
	return fail(c, node, fmt.aprintf("a %s has no field %s", of.type.odin, name))
}

// The number a list or an array is read at, as a Purr int
index_text :: proc(c: ^Compiler, op: Operand) -> string {
	if op.mode == .Constant do return integer_text(op.value.(i128) or_else 0, false)
	if op.type.kind == .Enum do return fmt.aprintf("int(%s)", op.text)
	if op.narrow != "" do return op.narrow
	// Beyond an int it's no index, whatever its lower half says
	if in_long(op.type) {
		return fmt.aprintf(
			"%s(%s)",
			helper(c, "index", "int NAME(long i)\n{\n    return i >= 0L && i <= 2147483647L ? int(i) : -1;\n}"),
			op.text,
		)
	}
	if is_basic(op.type, .U8) || is_basic(op.type, .Rune) do return number_cast(c, op.type, c.basic[.I32], op.text)
	return op.text
}

lower_index :: proc(c: ^Compiler, x: ^ast.Index_Expr) -> Operand {
	hint: ^Type
	mark, temps := len(c.out.lines), c.f.temps
	of := deref(lower_expr(c, x.expr, nil))
	if of.mode == .Tuple do of = convert(c, of, nil, x.expr)
	if of.mode == .Invalid do return of
	of.at = len(c.f.writes)
	if of.mode == .Query do return fail(c, x, "a query's rows have no order to index by", "loop over them")
	if of.mode == .Type do return fail(c, x, "this isn't a type a simulation has")
	of = typed(c, of)
	if of.type.kind == .Map || of.type.kind == .Enum_Array do hint = of.type.map_key
	middle := len(c.out.lines)
	i := lower_expr(c, x.index, hint)
	if i.mode == .Invalid do return i
	// `a[i][next(&i)]`: the first index is what it was before
	if of.loose && (i.effects || len(c.out.lines) > middle) {
		resize(&c.out.lines, mark)
		c.f.temps = temps
		c.f.pin += 1
		of = deref(lower_expr(c, x.expr, nil))
		c.f.pin -= 1
		of.at = len(c.f.writes)
		middle = len(c.out.lines)
		i = lower_expr(c, x.index, hint)
		if op_error(of, i) do return invalid(c)
	}
	// Odin has the list by then, and reads or writes in that one even if the index puts another where it was
	if of.mode == .Place {
		base := of
		if of.type.kind == .Dynamic || of.type.kind == .Slice do base.lists = with_one_more(of.lists, of.text)
		if moved(c, base, x) do return invalid(c)
	}
	key := i.text if of.type.kind == .Map && i.mode == .Place && !settled(i) else ""
	if i.effects || c.f.pin > 0 && !settled(i) do i = keep_index(c, i, x.index)
	if len(c.out.lines) > middle && of.mode == .Value {
		before := [1]Operand{of}
		keep_before(c, before[:], middle)
		of = before[0]
	}
	result := part_of(c, of, index_into(c, of, i, x))
	if elements, known := c.elements[of.text]; known && c.f.constant && i.mode == .Constant && result.mode == .Value {
		n := i.value.(i128) - (of.type.low if of.type.kind == .Enum_Array else 0)
		if n >= 0 && n < i128(len(elements)) do result.text = elements[n]
	}
	if key != "" do result.key = key
	return result
}

// An index in a variable of its own, still an int of Purr's when it was one
@(private = "file")
keep_index :: proc(c: ^Compiler, i: Operand, node: ^ast.Node) -> Operand {
	i := i
	narrow_text := i.narrow
	if narrow_text != "" {
		i.text = narrow_text
		i.type = c.basic[.I32]
	}
	if i.mode == .Tuple do i = convert(c, i, nil, node)
	i = keep(c, i)
	if narrow_text != "" {
		i.narrow = i.text
		i.text = fmt.aprintf("long(%s)", i.text)
		i.type = c.basic[.Int]
	}
	return i
}

index_into :: proc(c: ^Compiler, of, i: Operand, x: ^ast.Node) -> Operand {
	i := i
	result := of
	result.indexed = true
	result.decl = nil
	result.sliced = false
	result.effects |= i.effects
	result.reads |= i.reads
	result.loose |= !settled(i)
	result.type = of.type.elem
	if of.type.kind == .Map || of.type.kind == .Dynamic do result.lists = with_one_more(of.lists, of.text)
	#partial switch of.type.kind {
	case .Map:
		i = convert(c, i, of.type.map_key, x)
		result.text = fmt.aprintf("%s[%s]", of.text, i.text)
		return result
	case .Enum_Array:
		i = convert(c, i, of.type.map_key, x)
		if i.mode == .Invalid do return i
		if i.mode == .Constant {
			result.text = fmt.aprintf("%s[%d]", of.text, i.value.(i128) - of.type.low)
		} else if of.type.low == 0 {
			result.text = fmt.aprintf("%s[int(%s)]", of.text, i.text)
		} else {
			result.text = fmt.aprintf("%s[int(%s) - %s]", of.text, i.text, integer_text(of.type.low, false))
		}
		return result
	case .Array, .Dynamic, .Slice:
		if i.mode != .Constant || is_untyped(i.type) {
			i = convert(c, i, c.basic[.Int] if is_untyped(i.type) else nil, x)
		}
		if i.mode == .Invalid do return i
		if i.type.kind == .Enum || !is_integer(i.type) do return fail(c, x, "a list is indexed by a whole number")
		if i.mode == .Constant {
			n := i.value.(i128)
			if n < 0 || of.type.kind == .Array && n >= i128(of.type.count) {
				return fail(c, x, fmt.aprintf("there is no element %d", n))
			}
		}
		if is_vector(of.type) {
			in_column := of.column.type != nil && of.column_text == of.text
			if in_column {
				result.mode, result.lane = .Place, of.column
				result.lane.index = index_text(c, i)
			}
			if i.mode == .Constant {
				result.text = fmt.aprintf("%s.%c", of.text, AXES[int(i.value.(i128))])
				result.indexed = of.indexed
				return result
			}
			t, n := purr_type(c, of.type), of.type.count
			e := purr_type(c, of.type.elem)
			name := helper(
				c,
				fmt.aprintf("at_%s", t),
				fmt.aprintf(
					"%s NAME(%s v, int i)\n{{\n    if (i == 0) return v.x;\n    if (i == 1) return v.y;%s%s\n    return %s;\n}}",
					e,
					t,
					"\n    if (i == 2) return v.z;" if n > 2 else "",
					"\n    if (i == 3) return v.w;" if n > 3 else "",
					zero_text(c, of.type.elem),
				),
			)
			if !in_column do result.lane = {
				type  = of.type,
				whole = of.text,
				index = index_text(c, i),
			}
			result.text = fmt.aprintf("%s(%s, %s)", name, of.text, index_text(c, i))
			return result
		}
		result.text = fmt.aprintf("%s[%s]", of.text, index_text(c, i))
		return result
	case .Matrix:
		if i.mode != .Constant || is_untyped(i.type) {
			i = convert(c, i, c.basic[.Int] if is_untyped(i.type) else nil, x)
		}
		if i.mode == .Invalid do return i
		if i.type.kind == .Enum || !is_integer(i.type) do return fail(c, x, "a matrix is indexed by whole numbers")
		result.type = array_of(c, of.type.count, of.type.elem)
		result.indexed = of.indexed
		if i.mode == .Constant {
			n := i.value.(i128)
			if n < 0 || n >= i128(of.type.count) do return fail(c, x, fmt.aprintf("there is no column %d", n))
			result.text = fmt.aprintf("%s.c%d", of.text, n)
			// An element of a list is replaced whole
			if of.mode == .Place && of.indexed {
				result.mode = .Value
				result.column = {
					type   = of.type,
					whole  = of.text,
					column = fmt.aprint(n),
				}
				result.column_text = result.text
			}
			return result
		}
		t, v := purr_type(c, of.type), purr_type(c, result.type)
		b: strings.Builder
		fmt.sbprintf(&b, "%s NAME(%s m, int i)\n{{\n", v, t)
		for k in 0 ..< of.type.count do fmt.sbprintf(&b, "    if (i == %d) return m.c%d;\n", k, k)
		fmt.sbprintf(&b, "    return %s;\n}}", zero_text(c, result.type))
		result.mode = .Value // It's a copy, that can't be written to
		result.text = fmt.aprintf(
			"%s(%s, %s)",
			helper(c, fmt.aprintf("column_of_%s", t), strings.to_string(b)),
			of.text,
			index_text(c, i),
		)
		if of.mode == .Place {
			result.column = {
				type   = of.type,
				whole  = of.text,
				column = index_text(c, i),
			}
			result.column_text = result.text
		}
		return result
	case .Basic:
		if is_string(of.type) {
			return fail(
				c,
				x,
				"Odin indexes a text by bytes and a match by characters",
				"sim.char_at(text, index) gives a character",
			)
		}
	}
	if is_invalid(of.type) do return invalid(c) // Its type was wrong, which was said there
	return fail(c, x, fmt.aprintf("a %s can't be indexed", of.type.odin))
}

lower_slice :: proc(c: ^Compiler, x: ^ast.Slice_Expr) -> Operand {
	c.f.pin += 1
	of := deref(lower_expr(c, x.expr, nil))
	c.f.pin -= 1
	if of.mode == .Tuple do of = convert(c, of, nil, x.expr)
	if of.mode == .Invalid || of.mode == .Query do return of
	if x.low != nil || x.high != nil {
		return fail(c, x, "a simulation passes a list whole", "pass the list and the two ends")
	}
	#partial switch of.type.kind {
	case .Dynamic, .Array, .Slice, .Enum_Array:
		result := of
		result.sliced = true
		return result
	}
	return fail(c, x, fmt.aprintf("a %s can't be sliced in a simulation", of.type.odin))
}
