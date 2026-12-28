// Local variables and constants, and assignments to anything that can be written to.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:odin/tokenizer"
import "core:strings"

// ----------------------------------------------------------------------------------------------------------- variables

lower_local_decl :: proc(c: ^Compiler, x: ^ast.Value_Decl) {
	if x.is_using {
		fail(c, x, "a simulation has no `using` statement", "name the struct where its fields are used")
		return
	}
	if !x.is_mutable {
		lower_local_constants(c, x)
		return
	}
	for a in x.attributes {
		fail(c, a, "a simulation keeps nothing between two calls but its components and singletons")
		hide(c, x.names)
		return
	}
	want: ^Type
	if x.type != nil {
		want = need_type(c, c.f.env, x.type)
		if is_invalid(want) {
			hide(c, x.names)
			return
		}
	}
	errors := len(c.errors)
	defer if len(c.errors) > errors && len(c.f.scopes) > 0 {
		// Those that weren't declared
		for n in x.names {
			if id, ok := n.derived_expr.(^ast.Ident); ok && id.name not_in c.f.scopes[len(c.f.scopes) - 1] {
				hide(c, {n})
			}
		}
	}
	if len(x.values) == 0 {
		for n in x.names {
			if want.kind == .Pointer {
				fail(c, x, "a pointer in a simulation always points at something")
				return
			}
			if want.kind == .Slice {
				fail(c, x, "a simulation keeps no slices", "keep a [dynamic] list")
				return
			}
			new_variable(c, n, value_of(want, zero_text(c, want)))
		}
		return
	}
	if len(x.values) == 1 && len(x.names) > 1 {
		op := lower_multi(c, x.values[0])
		if op.mode == .Invalid {
			hide(c, x.names)
			return
		}
		if op.mode != .Tuple || len(op.parts) != len(x.names) {
			fail(c, x, fmt.aprintf("this gives %d values", len(op.parts) if op.mode == .Tuple else 1))
			return
		}
		values := make([]Operand, len(op.parts))
		copy(values, op.parts)
		// What a later one reads can't have been changed by an earlier one: they're all new variables
		for part, i in values {
			value := part
			if part.type.kind != .Pointer {
				value = convert(c, part, want, x)
				if value.mode == .Invalid do return
				if !may_copy(c, value, x) do return
			}
			new_variable(c, x.names[i], value)
		}
		return
	}
	pending := make([]Pending, len(x.values))
	for v, i in x.values do pending[i] = {v, want, true}
	c.f.pin += 1
	ops := lower_list(c, pending)
	c.f.pin -= 1
	for op, i in ops {
		value := op
		if op.mode == .Invalid {
			hide(c, x.names[i:i + 1])
			continue
		}
		if op.type != nil && op.type.kind != .Pointer || op.mode == .Nil {
			value = convert(c, op, want, x.values[i])
			if value.mode == .Invalid {
				hide(c, x.names[i:i + 1])
				continue
			}
			if !may_copy(c, value, x.values[i]) {
				hide(c, x.names[i:i + 1])
				continue
			}
		}
		if op.mode != .Nil && op.type != nil && op.type.kind == .Pointer && want != nil && want != op.type {
			if want.kind != .Pointer {
				fail(
					c,
					x.values[i],
					fmt.aprintf("internal: a %s where a %s goes", op.type.odin, want.odin),
					"please report this",
				)
				continue
			}
			value = convert(c, deref(op), want.elem, x.values[i]) // `using at: [2]f32` makes a ^Box a ^[2]f32
			if value.mode == .Invalid {
				hide(c, x.names[i:i + 1])
				continue
			}
			value.type = want
		}
		// `a, b := b, a`: all are read before any is declared, and none can name another
		new_variable(c, x.names[i], value)
	}
}

// After an error: what names it later says nothing more
@(private = "file")
hide :: proc(c: ^Compiler, names: []^ast.Expr) {
	for n in names {
		if id, ok := n.derived_expr.(^ast.Ident); ok && id.name != "_" {
			declare(
				c,
				{name = id.name, kind = .Type, type = c.basic[.Invalid], offset = id.pos.offset, file = c.f.env.file},
			)
		}
	}
}

new_variable :: proc(c: ^Compiler, n: ^ast.Expr, value: Operand) {
	ident, ok := n.derived_expr.(^ast.Ident)
	if !ok {
		fail(c, n, "a name goes here")
		return
	}
	if ident.name == "_" {
		discard(c, value)
		return
	}
	errors := len(c.errors)
	defer if len(c.errors) > errors do hide(c, {n})
	type := value.type
	offset := ident.pos.offset
	if type.kind == .Pointer {
		if c.f.assigned.whole[offset] {
			fail(
				c,
				n,
				"a pointer in a simulation names one place for good",
				"declare another pointer, or keep an index",
			)
			return
		}
		cross_check(c, ident, type)
		l := declare(
			c,
			{name = ident.name, kind = .Pointer, type = type, place = value, offset = offset, file = c.f.env.file},
		)
		l.born = min(l.born, value.at) // `p, n := &a[0], f(&a)`: it was made before the rest
		return
	}
	if api_named(type, "World") || api_named(type, "Devices") {
		fail(c, n, fmt.aprintf("there is one %s, and it can't be copied", type.odin), "pass the parameter itself on")
		return
	}
	if type.kind == .Slice || value.sliced {
		fail(c, n, "a simulation keeps no slices", "`p := &list` names the list itself")
		return
	}
	cross_check(c, ident, type)
	name := fresh_name(c, ident.name)
	if name == "world" do name = fresh_name(c, "world_") // `world.Edit` is the parameter's
	if is_device(type) && value.text == "default" {
		fail(c, n, fmt.aprintf("a %s comes from the player's devices", type.odin), "`keys := devices.keyboard`")
		return
	}
	emit(c, "%s %s = %s;", declares(c, type, c.f.assigned.any[offset]), name, value.text)
	declare(c, {
		name   = ident.name,
		kind   = .Variable,
		type   = type,
		text   = name,
		offset = offset,
		file   = c.f.env.file,
		steady = !c.f.assigned.any[offset],
	})
}

@(private = "file")
lower_local_constants :: proc(c: ^Compiler, x: ^ast.Value_Decl) {
	for v in x.values {
		if what := by_the_build(c, c.f.env.file, v); what != "" {
			fail(c, v, fmt.aprintf("%s isn't the same in every build", what), BY_THE_BUILD)
			return
		}
	}
	for n, i in x.names {
		ident, ok := n.derived_expr.(^ast.Ident)
		if !ok || i >= len(x.values) {
			fail(c, n, "a name goes here")
			return
		}
		value := x.values[i]
		local := Local {
			name   = ident.name,
			offset = ident.pos.offset,
			file   = c.f.env.file,
		}
		kind := kind_of_decl(c, c.f.env.file, x, value)
		#partial switch kind {
		case .Procedure, .Type, .Group:
			d := new(Decl)
			d.name, d.kind, d.pkg, d.file, d.node, d.ident, d.value =
				ident.name, kind, c.f.env.file.pkg, c.f.env.file, x, ident, value
			d.order = c.f.instance.decl.order if c.f.instance != nil else 1 << 30
			d.local = true
			d.parent = c.f.decl
			if c.f.instance != nil && c.f.generic do d.within = c.f.instance.key
			if kind == .Type {
				d.outer_types = c.f.env.types
				t := type_of_decl(c, d)
				if t == nil do t = need_type(c, c.f.env, value)
				if is_invalid(t) {
					hide(c, {n})
					know_type(c, ident.name, t)
					continue
				}
				local.kind, local.type = .Type, t
				know_type(c, ident.name, t)
			} else {
				local.kind, local.decl, local.type = .Procedure, d, c.basic[.Invalid]
				// It sees the constants, the types and the procedures around it
				d.outer = visible_constants(c)
				d.outer_types = c.f.env.types
			}
		case:
			want: ^Type
			if x.type != nil do want = need_type(c, c.f.env, x.type)
			mark := len(c.out.lines)
			outer := c.f.constant
			c.f.constant = true
			op := lower_expr(c, value, want)
			c.f.constant = outer
			if op.mode == .Type {
				local.kind, local.type = .Type, op.type
				know_type(c, ident.name, op.type)
				break
			}
			// Odin means the procedure itself
			if op.mode == .Proc {
				local.kind, local.decl, local.type, local.any_offset = .Procedure, op.decl, c.basic[.Invalid], true
				break
			}
			if want != nil && !(op.mode == .Constant && op.type == want) do op = convert(c, op, want, value)
			if op.mode == .Invalid do return
			if len(c.out.lines) > mark || op.effects || op.reads && !is_loaded(op) {
				fail(c, value, "a constant is known when the game is built")
				return
			}
			if op.mode == .Value &&
			   op.text != "default" &&
			   op.type.kind != .Maybe &&
			   !is_record(op.type) &&
			   !is_loaded(op) {
				if holds_storage(op.type) {
					fail(
						c,
						value,
						"a constant of a simulation can't hold a list or a map",
						"a slice can be in one: []T{...}",
					)
					return
				}
				// A constant of the match, so that a procedure written in this one has it too
				name := unique(
					c,
					safe_name(fmt.aprintf("%s_%s", c.f.instance.name if c.f.instance != nil else "local", ident.name)),
				)
				order := c.f.instance.decl.order if c.f.instance != nil else 1 << 30
				if op.type.kind == .Slice {
					local.kind, local.type = .Constant, op.type
					local.place = kept_slice(c, op, name, order, ident.pos)
					break
				}
				saved := c.out
				c.out = new_chunk(c, order, "", ident.pos)
				emit(c, "const %s %s = %s;", purr_type(c, op.type), name, op.text)
				c.out = saved
				op.text = name
			}
			local.kind, local.place, local.type = .Constant, op, op.type
			// For the types written after it
			if op.mode == .Constant do know_type(c, ident.name, number_type(c, op, nil))
		}
		declare(c, local)
	}
}

visible_constants :: proc(c: ^Compiler) -> []^Local {
	result: [dynamic]^Local
	for s in c.f.scopes {
		for _, l in s {
			if l.kind == .Type || l.kind == .Procedure || l.kind == .Constant do append(&result, l)
		}
	}
	return result[:]
}

// ----------------------------------------------------------------------------------------------------------- assigning

@(private = "file")
assign :: proc(c: ^Compiler, place, value: Operand, node: ^ast.Node) {
	value := value
	if place.refers != nil && value.text != "default" {
		value.text = fmt.aprintf("%s(%s)", purr_type(c, place.refers), value.text)
	}
	wrote(c, place.text if place.lane.type == nil else place.lane.whole)
	append(&c.f.whole, place.text)
	if value.by_fields {
		given := make(map[string]string)
		grids := 0
		for part in value.parts {
			part := part
			if is_grid(part.type) {
				grids += 1
				if part.effects || grids > 1 && strings.contains(part.text, place.text) {
					fail(
						c,
						node,
						"this grid can't be put in together with the rest",
						"set it by itself, after or before",
					)
					return
				}
			} else if !settled(part) {
				field := part.field
				part = keep(c, part)
				part.field = field
			}
			given[part.field] = part.text
		}
		// What makes a grid can still read the fields
		for grid in ([]bool{true, false}) {
			for f in place.type.fields {
				if f.name != "_" && is_grid(f.type) == grid {
					emit(c, "%s.%s = %s;", place.text, f.purr, given[f.purr] or_else zero_text(c, f.type))
				}
			}
		}
		return
	}
	// Purr can only set its fields
	if place.itself && place.type.kind == .Struct {
		if value.text != "default" do value = keep(c, value)
		for f in place.type.fields {
			if f.name != "_" {
				emit(
					c,
					"%s.%s = %s;",
					place.text,
					f.purr,
					zero_text(c, f.type) if value.text == "default" else fmt.tprintf("%s.%s", value.text, f.purr),
				)
			}
		}
		return
	}
	if place.lane.type != nil {
		assign_lane(c, place.lane, value.text)
		return
	}
	emit(c, "%s = %s;", place.text, value.text)
}

// Puts a new vector or matrix in the place of the one that the number is in
@(private = "file")
assign_lane :: proc(c: ^Compiler, lane: Lane, value: string) {
	size := lane.type.count
	whole, number := purr_type(c, lane.type), purr_type(c, lane.type.elem)
	b: strings.Builder
	at := lane.index
	if lane.type.kind == .Matrix {
		at = fmt.aprintf("%s, %s", lane.column, lane.index)
		fmt.sbprintf(&b, "%s NAME(%s m, int c, int r, %s x)\n{{\n    mut %s to = m;\n", whole, whole, number, whole)
		for column in 0 ..< size {
			for row in 0 ..< size {
				fmt.sbprintf(&b, "    if (c == %d && r == %d) to.c%d.%c = x;\n", column, row, column, AXES[row])
			}
		}
		strings.write_string(&b, "    return to;\n}")
	} else {
		fmt.sbprintf(&b, "%s NAME(%s v, int i, %s x)\n{{\n    mut %s r = v;\n", whole, whole, number, whole)
		for i in 0 ..< size do fmt.sbprintf(&b, "    if (i == %d) r.%c = x;\n", i, AXES[i])
		strings.write_string(&b, "    return r;\n}")
	}
	with := helper(c, fmt.aprintf("with_%s", whole), strings.to_string(b))
	emit(c, "%s = %s(%s, %s, %s);", lane.whole, with, lane.whole, at, value)
}

@(private = "file")
lower_place :: proc(c: ^Compiler, e: ^ast.Expr) -> Operand {
	outer := c.f.target
	c.f.target = ast.unparen_expr(e)
	op := deref(lower_expr(c, e, nil))
	c.f.target = outer
	if op.mode == .Invalid do return op
	if op.mode != .Place {
		return fail(
			c,
			e,
			"this can't be changed here",
			"a parameter and a copy never change: take a pointer to change the caller's",
		)
	}
	if op.local != nil && op.local.read_only do return fail(c, e, "this can only be read here")
	op.at = len(c.f.writes)
	return op
}

is_blank :: proc(e: ^ast.Expr) -> bool {
	id, ok := e.derived_expr.(^ast.Ident)
	return ok && id.name == "_"
}

// Purr's fixed arrays keep a list as it's given, where all else takes a copy of it
@(private = "file")
shares :: proc(place: Operand) -> bool {
	return place.type != nil && holds_storage(place.type) && strings.has_suffix(place.text, "]")
}

lower_assign :: proc(c: ^Compiler, x: ^ast.Assign_Stmt) {
	if x.op.kind != .Eq {
		lower_op_assign(c, x)
		return
	}
	if len(x.rhs) == 1 && len(x.lhs) > 1 {
		places := make([]Operand, len(x.lhs))
		c.f.pin += 1
		for l, i in x.lhs {
			if !is_blank(l) {
				places[i] = lower_place(c, l)
				if places[i].mode == .Invalid {
					c.f.pin -= 1
					return
				}
			}
		}
		c.f.pin -= 1
		op := lower_multi(c, x.rhs[0])
		if op.mode == .Invalid do return
		for place in places {
			if key_changes(c, place, x) do return
		}
		if op.mode != .Tuple || len(op.parts) != len(x.lhs) {
			fail(c, x, fmt.aprintf("this gives %d values", len(op.parts) if op.mode == .Tuple else 1))
			return
		}
		values := make([]Operand, len(op.parts))
		for part, i in op.parts {
			if !is_blank(x.lhs[i]) {
				values[i] = convert(c, part, places[i].type, x)
				if values[i].mode == .Invalid || !may_copy(c, values[i], x) do return
				if !settled(values[i]) do values[i] = keep(c, values[i])
			}
		}
		assign_all(c, x, places, values)
		return
	}
	if len(x.lhs) == 1 {
		if is_blank(x.lhs[0]) {
			op := lower_expr(c, x.rhs[0], nil)
			if op.mode == .Tuple || op.mode == .Invalid do return
			discard(c, op)
			return
		}
		mark, temps := len(c.out.lines), c.f.temps
		place := lower_place(c, x.lhs[0])
		if place.mode == .Invalid do return
		middle := len(c.out.lines)
		if !shares(place) do c.f.copied = ast.unparen_expr(x.rhs[0])
		if lit, is := ast.unparen_expr(x.rhs[0]).derived_expr.(^ast.Comp_Lit);
		   is && place.itself && place.type.kind == .Struct && has_grid(place.type) {
			c.f.filled = lit
		}
		value := lower_as(c, x.rhs[0], place.type)
		c.f.filled = nil
		if value.mode == .Invalid do return
		if key_changes(c, place, x) do return
		if (len(c.out.lines) > middle || value.effects) && place.loose {
			// The place was worked out before those statements
			resize(&c.out.lines, mark)
			c.f.temps = temps
			c.f.pin += 1
			place = lower_place(c, x.lhs[0])
			c.f.pin -= 1
			if !shares(place) do c.f.copied = ast.unparen_expr(x.rhs[0])
			value = lower_as(c, x.rhs[0], place.type)
			if op_error(place, value) do return
		}
		// sim.clone of itself is another list: a pointer into the first is of no use then
		if value.text == place.text && value.mode == .Value && value.owned {
			value = keep(c, value, true)
		} else if value.text == place.text && len(place.lists) == 0 {
			// An element of a map is put there by it
			return
		}
		if value.effects && place.lane.type != nil do value = keep(c, value) // The vector is read after it
		if !may_copy(c, value, x.rhs[0]) do return
		assign(c, place, value, x)
		return
	}
	// a, b = b, a
	places, values := make([]Operand, len(x.lhs)), make([]Operand, len(x.lhs))
	c.f.pin += 1
	for l, i in x.lhs {
		if !is_blank(l) {
			places[i] = lower_place(c, l)
			if places[i].mode == .Invalid {
				c.f.pin -= 1
				return
			}
		}
	}
	c.f.pin -= 1
	pending := make([]Pending, len(x.rhs))
	for r, i in x.rhs do pending[i] = {r, places[i].type, !shares(places[i])}
	ops := lower_list(c, pending)
	for op, i in ops {
		for place in places {
			if key_changes(c, place, x) do return
		}
		values[i] = convert(c, op, places[i].type, x.rhs[i])
		if values[i].mode == .Invalid || !may_copy(c, values[i], x.rhs[i]) do return
	}
	for &v in values {
		if !settled(v) do v = keep(c, v)
	}
	assign_all(c, x, places, values)
}

@(private = "file")
assign_all :: proc(c: ^Compiler, x: ^ast.Assign_Stmt, places, values: []Operand) {
	for v, i in values {
		if !is_blank(x.lhs[i]) {
			if moved(c, places[i], x) do return
			assign(c, places[i], v, x)
		}
	}
}

@(private = "file")
lower_op_assign :: proc(c: ^Compiler, x: ^ast.Assign_Stmt) {
	kind: tokenizer.Token_Kind
	#partial switch x.op.kind {
	case .Add_Eq:
		kind = .Add
	case .Sub_Eq:
		kind = .Sub
	case .Mul_Eq:
		kind = .Mul
	case .Quo_Eq:
		kind = .Quo
	case .Mod_Eq:
		kind = .Mod
	case .Mod_Mod_Eq:
		kind = .Mod_Mod
	case .And_Eq:
		kind = .And
	case .Or_Eq:
		kind = .Or
	case .Xor_Eq:
		kind = .Xor
	case .And_Not_Eq:
		kind = .And_Not
	case .Shl_Eq:
		kind = .Shl
	case .Shr_Eq:
		kind = .Shr
	case .Cmp_And_Eq, .Cmp_Or_Eq:
		before := len(c.out.lines)
		place := lower_place(c, x.lhs[0])
		if place.mode == .Invalid do return
		if place.effects || len(c.out.lines) > before {
			fail(
				c,
				x.lhs[0],
				"Odin works this place out twice, to read it and to write it",
				"work the index out in a statement before",
			)
			return
		}
		mark := len(c.out.lines)
		value := lower_as(c, x.rhs[0], place.type)
		if value.mode == .Invalid do return
		if place.loose && (value.effects || len(c.out.lines) > mark) {
			fail(c, x, "what's on the right could change which place this is", "work it out in a statement before")
			return
		}
		inner := cut(c, mark)
		// It's put there whatever it comes to, and a map has it from then on
		if len(place.lists) > 0 {
			whole := temp_name(c)
			emit(c, "mut bool %s = %s;", whole, place.text)
			emit(c, "if (%s%s)", "" if x.op.kind == .Cmp_And_Eq else "!", whole)
			open(c)
			paste(c, inner, 1)
			emit(c, "%s = %s;", whole, value.text)
			close(c)
			value.text = whole
			assign(c, place, value, x)
			return
		}
		emit(c, "if (%s%s)", "" if x.op.kind == .Cmp_And_Eq else "!", place.text)
		open(c)
		paste(c, inner, 1)
		assign(c, place, value, x)
		close(c)
		return
	case:
		fail(c, x, fmt.aprintf("a simulation has no %s", x.op.text))
		return
	}
	mark, temps := len(c.out.lines), c.f.temps
	place := lower_place(c, x.lhs[0])
	if place.mode == .Invalid do return
	middle := len(c.out.lines)
	hint := place.type
	shifts := kind == .Shl || kind == .Shr
	if shifts && refuse_loose_count(c, x.rhs[0]) do return
	if place.type.kind == .Matrix || place.type.kind == .Quaternion do hint = nil
	value := lower_expr(c, x.rhs[0], hint if !shifts else nil)
	if value.mode == .Tuple do value = convert(c, value, nil, x.rhs[0])
	if value.mode == .Invalid do return
	if key_changes(c, place, x) do return
	if (len(c.out.lines) > middle || value.effects) && place.loose {
		resize(&c.out.lines, mark)
		c.f.temps = temps
		c.f.pin += 1
		place = lower_place(c, x.lhs[0])
		c.f.pin -= 1
		value = lower_expr(c, x.rhs[0], hint if !shifts else nil)
		if value.mode == .Tuple do value = convert(c, value, nil, x.rhs[0])
		if op_error(place, value) do return
	}
	// What it changes is changed before the sum is made
	if value.effects do value = keep(c, convert(c, value, nil, x.rhs[0]))
	current := place
	current.mode = .Value
	result := binary(c, current, value, kind, x)
	if result.mode == .Invalid do return
	// `x += y` where that's what it comes to
	prefix := fmt.aprintf("(%s %s ", place.text, operator_text(kind))
	plain := kind == .Add || kind == .Sub || kind == .Mul || kind == .Quo
	if place.lane.type == nil &&
	   plain &&
	   strings.has_prefix(result.text, prefix) &&
	   (place.type.kind == .Basic || is_vector(place.type)) {
		rest := result.text[len(prefix):len(result.text) - 1]
		if balanced(rest) {
			wrote(c, place.text)
			append(&c.f.whole, place.text)
			emit(c, "%s %s= %s;", place.text, operator_text(kind), rest)
			return
		}
	}
	result = convert(c, result, place.type, x)
	if result.mode == .Invalid do return
	assign(c, place, result, x)
}

balanced :: proc(s: string) -> bool {
	depth := 0
	for r in s {
		if r == '(' do depth += 1
		if r == ')' {
			depth -= 1
			if depth < 0 do return false
		}
	}
	return depth == 0
}
