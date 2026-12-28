// Which procedure of a group a call means, and the types of a generic one. Odin's own rules, by how far each argument
// is from its parameter.
package compiler

import "core:fmt"
import "core:odin/ast"

// Of a group, the one Odin's checker picked for this call, or the one that fits when it's inside a generic procedure
pick_from_group :: proc(c: ^Compiler, group: ^Decl, x: ^ast.Call_Expr, at: int) -> ^Decl {
	members: [dynamic]^Decl
	group_members(c, group, &members)
	if !c.f.generic {
		if e, ok := entity_at(c, c.f.env.file, at); ok && e.kind == "Procedure" && e.file >= 0 {
			path := normal(c.export.files[e.file])
			for d in members {
				if d.ident.pos.offset == e.offset && same_path(d.file.path, path) do return d
			}
		}
	}
	// Try each: errors and statements of a try don't count
	saved := begin_try(c)
	defer end_try(c, saved)
	ops := make([]Operand, len(x.args))
	names := make([]string, len(x.args))
	for a, i in x.args {
		value := a
		if fv, named := a.derived_expr.(^ast.Field_Value); named {
			value = fv.value
			if id, is := fv.field.derived_expr.(^ast.Ident); is do names[i] = id.name
		}
		// `.Red` and `{1, 2}` have no type of their own
		_, implicit := ast.unparen_expr(value).derived_expr.(^ast.Implicit_Selector_Expr)
		lit, literal := ast.unparen_expr(value).derived_expr.(^ast.Comp_Lit)
		if implicit || literal && lit.type == nil {
			ops[i] = {
				mode = .Invalid,
				node = value,
			}
			continue
		}
		// It goes where a bare number does
		if type := untyped_alone(c, value); type != nil {
			ops[i] = value_of(type, "")
			ops[i].node = value
			continue
		}
		// Of texts or bools
		if choice, is := ast.unparen_expr(value).derived_expr.(^ast.Ternary_If_Expr); is {
			one, two := quiet_type(c, choice.x), quiet_type(c, choice.y)
			if one != nil && one == two && is_untyped(one) {
				ops[i] = value_of(one, "")
				ops[i].node = value
				continue
			}
		}
		ops[i] = lower_expr(c, value, nil)
		if ops[i].mode == .Tuple do ops[i] = convert(c, ops[i], nil, value)
	}
	// `.B` is of an enum for a constant parameter only where all that take so many arguments have the same enum there
	for &op, i in ops {
		if _, implicit := implicit_of(op); implicit {
			same, at_all := true, false
			type: ^Type
			for d in members {
				params := params_of(c, d, nil)
				least := 0
				for p in params {
					if p.default == nil && !p.variadic do least += 1
				}
				if len(ops) < least ||
				   len(ops) > len(params) && !(len(params) > 0 && params[len(params) - 1].variadic) {
					continue
				}
				place := min(i, len(params) - 1)
				if names[i] != "" {
					place = -1
					for p, k in params {
						if p.name == names[i] do place = k

					}
					if place < 0 do continue
				}
				t: ^Type
				if p := params[place]; p.node != nil && (!p.typeid_ || p.number) {
					if generic, _ := generics_of(p.node); !generic {
						t = type_of_expr(c, {d.file, types_around(d, params), true}, p.node)
					}
				}
				if at_all && t != type do same = false
				type, at_all = t, true
			}
			op.owned = same && type != nil // Known
		}
	}
	fitting: [dynamic]Fit
	for d in members {
		if fit, ok := fits(c, d, params_of(c, d, nil), ops, names); ok do append(&fitting, fit)
	}
	if len(fitting) == 1 do return fitting[0].decl
	least: ^Fit
	twice := false
	for &fit in fitting {
		if fit.doubt do return nil
		if least == nil || fit.cost < least.cost {
			least = &fit
			twice = false
		} else if fit.cost == least.cost {
			twice = true
		}
	}
	return least.decl if least != nil && !twice else nil
}

// Why none was picked: an argument that isn't right itself says it better
not_clear :: proc(c: ^Compiler, x: ^ast.Call_Expr, name: string) -> Operand {
	for a in x.args {
		value := a
		if fv, named := a.derived_expr.(^ast.Field_Value); named do value = fv.value
		#partial switch v in ast.unparen_expr(value).derived_expr {
		case ^ast.Implicit_Selector_Expr:
			continue
		case ^ast.Comp_Lit:
			if v.type == nil do continue
		}
		if op := lower_expr(c, value, nil); op.mode == .Invalid do return op
	}
	return fail(
		c,
		x,
		fmt.aprintf("which %s this calls isn't clear", name),
		"give an argument its type: i32(1), or call the procedure itself",
	)
}

// How a procedure of a group fits a call. What it costs is as Odin's checker counts it, found by asking it which one it
// picks in 11000 calls: each argument its distance from the parameter's type, squared (and once more, and 1, when it
// goes to a variadic parameter), 1 for a parameter that's left out, much for a variadic one that gets nothing (`..$T`
// then doesn't fit), and once for the procedure 2 if it's generic, 1 if by a specialization, `$T/[]$E`, and -2 if it
// takes a constant, `$N: int`.
Fit :: struct {
	decl:                              ^Decl,
	cost:                              int,
	generic, special, constant, doubt: bool,
}

@(private = "file")
charge :: proc(fit: ^Fit, distance: int, variadic: bool) {
	fit.cost += distance * distance + (distance + 1 if variadic else 0)
}

fits :: proc(
	c: ^Compiler,
	d: ^Decl,
	params: []Param,
	ops: []Operand,
	names: []string,
	known: map[string]^Type = nil,
) -> (
	fit: Fit,
	ok: bool,
) {
	fit.decl = d
	last := len(params) - 1
	if len(ops) > len(params) && !(last >= 0 && params[last].variadic) do return
	given := make([]bool, len(params))
	bound := types_around(d, params)
	for name, type in known do bound[name] = type
	fit.generic = len(known) != 0
	bare: map[string]bool
	defer c.bare = nil
	arguments: for op, i in ops {
		at := min(i, last)
		if names[i] != "" {
			at = -1
			for p, k in params {
				if p.name == names[i] do at = k

			}
			if at < 0 do return
		}
		p := params[at]
		given[at] = true
		op := op
		s, implicit := implicit_of(op)
		// `.B` for a constant `$x: E`
		if implicit && p.number {
			if !op.owned do return
			want := type_of_expr(c, {d.file, bound, true}, p.node)
			if want == nil || want.kind != .Enum do return
			op = constant_expr(c, c.f.env, op.node, want)
		} else if implicit && !p.typeid_ && p.node != nil {
			if generic, _ := generics_of(p.node); generic do return
			want := type_of_expr(c, {d.file, bound, true}, p.node)
			if want == nil || is_invalid(want) {
				fit.doubt = true
				continue
			}
			if want.kind == .Enum {
				named := false
				for v in want.values do named |= v.name == s
				if !named do return
				charge(&fit, 0, p.variadic)
				continue
			}
			if want.kind == .Maybe || want.kind == .Union {
				fit.doubt = true
				continue
			}
			return
		}
		if p.number {
			fit.constant = true
			want := type_of_expr(c, {d.file, bound, true}, p.node)
			if op.mode != .Constant do return
			if want != nil && !is_invalid(want) {
				if !is_untyped(op.type) && op.type != want do return
				charge(&fit, distance_to(c, op, want) or_return, false)
			} else {
				charge(&fit, 1 if is_untyped(op.type) else 0, false)
			}
			n := number_type(c, op, want)
			if n == nil do return
			bound[p.name] = n
			continue
		}
		if p.typeid_ {
			if op.mode != .Type do return
			fit.generic = true
			bound[p.name] = op.type
			continue
		}
		// To a `typeid` that isn't `$T: typeid`
		if op.mode == .Type {
			if p.node == nil do return
			if _, is := p.node.derived_expr.(^ast.Typeid_Type); !is do return
			fit.cost += 15
			continue
		}
		// `{1, 2}`: of each type it can be, at no cost
		if op.mode == .Invalid && op.node != nil && p.node != nil {
			if lit, is := ast.unparen_expr(op.node).derived_expr.(^ast.Comp_Lit); is && lit.type == nil {
				want := type_of_expr(c, {d.file, bound, true}, p.node)
				fit.doubt = true
				if want == nil || want.kind != .Array && want.kind != .Slice do continue
				for e in lit.elems {
					if _, named := e.derived_expr.(^ast.Field_Value); named do continue arguments
				}
				if want.kind == .Array && len(lit.elems) != 0 && len(lit.elems) != want.count do return
				for e in lit.elems {
					if part := lower_as(c, e, want.elem); part.mode == .Invalid do continue arguments
				}
				fit.doubt = false
				charge(&fit, 0, p.variadic)
				continue
			}
		}
		// A literal whose type the parameter says, and what else isn't known here
		if op.mode == .Invalid || op.mode == .Row || op.mode == .Query || p.any_int || p.node == nil {
			fit.doubt = true
			continue
		}
		if op.mode == .Proc {
			takes, is := p.node.derived_expr.(^ast.Proc_Type)
			if is && takes.params != nil && len(params_of(c, op.decl, nil)) != field_count(takes.params) do return
			fit.doubt = true
			continue
		}
		c.bare = &bare if p.variadic else nil // Of a group's, only the arguments of one `..$T` settle its type together
		// Once more, when it says what the bare numbers before it are
		if p.variadic && len(bare) != 0 && op.type != nil && !is_untyped(op.type) {
			names_before := make([dynamic]string)
			for name in bare do append(&names_before, name)
			unify(c, d.file, p.node, op.type, &bound)
			settled := make(map[string]^Type)
			for name, type in known do settled[name] = type
			turned := false
			for name in names_before {
				if !bare[name] {
					settled[name] = bound[name]
					turned = true
				}
			}
			if turned do return fits(c, d, params, ops, names, settled)
		}
		want := type_of_expr(c, {d.file, bound, true}, p.node)
		if want == nil || is_invalid(want) {
			generic, special := generics_of(p.node)
			// Of a type a simulation hasn't
			if !generic {
				fit.doubt = true
				continue
			}
			whole := op.type
			// `a[:]` keeps the type of a
			if op.sliced && whole.kind != .Slice do whole = slice_of(c, whole.elem)
			// An array or a list goes where a slice does only as `a[:]`
			if !unify(c, d.file, p.node, whole, &bound) do return
			if special {
				fit.special = true
			} else {
				fit.generic = true
			}
			charge(&fit, 0 if !is_untyped(op.type) else 1 if op.mode == .Constant else 2, p.variadic)
			continue
		}
		distance, near := distance_to(c, op, want)
		if !near do return
		if distance < 0 {
			fit.doubt = true
			continue
		}
		charge(&fit, distance, p.variadic)
	}
	for p, k in params {
		if !given[k] {
			if p.default == nil && !p.variadic do return
			// Nothing says what `..$T` is of
			if p.variadic {
				if t := type_of_expr(c, {d.file, bound, true}, p.node); t == nil {
					if generic, _ := generics_of(p.node); generic do return
				}
			}
			fit.cost += 1000 if p.variadic else 1
		}
	}
	fit.cost += -2 if fit.constant else 1 if fit.special else 2 if fit.generic else 0
	if lit := proc_lit_of(d); lit != nil {
		for clause in lit.where_clauses {
			op := constant_expr(c, {d.file, bound, c.f.env.quiet}, clause, nil)
			holds, known := op.value.(bool)
			if known && !holds do return
			fit.doubt |= !known
		}
	}
	return fit, true
}

// How far an argument is from a type, 0 the same. Less than 0: it may go there, and what Odin counts then isn't known
@(private = "file")
distance_to :: proc(c: ^Compiler, op: Operand, want: ^Type) -> (distance: int, ok: bool) {
	if is_basic(want, .Any) do return 10, true
	if op.mode == .Nil {
		#partial switch want.kind {
		case .Maybe, .Union, .Dynamic, .Map, .Slice, .Pointer, .Enum, .Bit_Set, .Proc:
			return 1, true
		}
		return
	}
	from := op.type
	// `a[:]` keeps the type of a
	if op.sliced && from.kind != .Slice {
		if want.kind == .Slice && want.elem == from.elem do return 0, true
		return
	}
	if from == want do return 0, true
	if want.kind == .Maybe || want.kind == .Union {
		variants := want.results
		one := [1]^Type{want.elem}
		if want.kind == .Maybe do variants = one[:]
		for v in variants {
			if v == from do return 1, true
		}
		if !is_untyped(from) do return
		found := false
		for v in variants {
			if inner, fine := distance_to(c, op, v); fine {
				distance = -1 if found || inner < 0 else inner + 2
				found = true
			}
		}
		return distance, found
	}
	if path := embeds(from, want); path != nil do return 4 + len(path), true // The nearest `using` of several
	// Of one number, for each of its elements
	if want.kind == .Array || want.kind == .Matrix {
		inner := distance_to(c, op, want.elem) or_return
		return inner + (6 if want.kind == .Array else 7) if inner >= 0 else -1, true
	}
	if is_untyped(from) {
		if want.kind == .Quaternion do return 3 if is_number(from) else 0, is_number(from)
		if want.kind != .Basic || is_string(from) != is_string(want) || is_bool(from) != is_bool(want) do return
		if op.mode == .Value do return 2, is_float(from) == is_float(want) // `1 if ok else 2`, `a == b`
		// It has to be one of the type's numbers
		if op.mode == .Constant && (is_integer(want) || is_basic(want, .Rune)) {
			n := whole_of(op.value) or_return
			low, high := integer_range(want.basic if is_integer(want) else .I32)
			if n < low || n > high do return
		}
		if want.basic == default_type(c, from).basic do return 1, true // A `distinct int` as well
		return 3 if is_number(from) && is_basic(from, .Untyped_Float) != is_float(want) else 2, true
	}
	#partial switch want.kind {
	case .Pointer:
		if from.kind != .Pointer do return
		if from.elem == want.elem do return 0, true
		if path := embeds(from.elem, want.elem); path != nil do return 4 + len(path), true
	case .Struct:
		if is_entity(want) && is_entity(from) do return 5, true // A Ref is an Entity by `using`
	}
	return
}

// The name in `.B`, whose type the parameter says
@(private = "file")
implicit_of :: proc(op: Operand) -> (string, bool) {
	if op.mode != .Invalid || op.node == nil do return "", false
	s, is := ast.unparen_expr(op.node).derived_expr.(^ast.Implicit_Selector_Expr)
	return s.field.name if is else "", is
}

@(private = "file")
field_count :: proc(list: ^ast.Field_List) -> (n: int) {
	for f in list.list do n += max(len(f.names), 1)
	return
}

// Finds what `$T` stands for in `node`, given what was passed there
// `sliced`: t is what `a[:]` is a slice of
unify :: proc(
	c: ^Compiler,
	file: ^Source_File,
	node: ^ast.Expr,
	t: ^Type,
	bound: ^map[string]^Type,
	sliced := false,
) -> bool {
	if node == nil || t == nil do return false
	#partial switch x in node.derived_expr {
	case ^ast.Poly_Type:
		whole := default_type(c, t)
		if bind_anew(c, x.type.name, t, whole, bound) do return true
		if had, ok := bound[x.type.name]; ok {
			return had == whole || had.kind == .Number && whole.kind == .Number && had.value == whole.value
		}
		if x.specialization != nil && !unify(c, file, x.specialization, whole, bound, sliced) do return false
		bound[x.type.name] = whole
		if c.bare != nil && is_untyped(t) do c.bare[x.type.name] = true
		return true
	case ^ast.Ident:
		if bind_anew(c, x.name, t, t, bound) do return true
		if had, ok := bound[x.name]; ok {
			return had == t || is_untyped(t) || had.kind == .Number && t.kind == .Number && had.value == t.value
		}
	case ^ast.Pointer_Type:
		return t.kind == .Pointer && unify(c, file, x.elem, t.elem, bound)
	case ^ast.Dynamic_Array_Type:
		return t.kind == .Dynamic && unify(c, file, x.elem, t.elem, bound)
	case ^ast.Array_Type:
		if x.len == nil {
			return(
				(t.kind == .Slice || sliced && (t.kind == .Dynamic || t.kind == .Array)) &&
				unify(c, file, x.elem, t.elem, bound) \
			)
		}
		if t.kind == .Enum_Array {
			return unify(c, file, x.len, t.map_key, bound) && unify(c, file, x.elem, t.elem, bound)
		}
		if t.kind != .Array do return false
		if poly, is := x.len.derived_expr.(^ast.Poly_Type); is {
			// Its N has no type of its own yet, and goes where any whole number does
			if !unify(c, file, poly, number_type(c, constant(c.basic[.Untyped_Int], i128(t.count)), nil), bound) {
				return false
			}
			return unify(c, file, x.elem, t.elem, bound)
		}
		n := constant_int(c, {file, bound^, true}, x.len)
		return n != nil && int(n.?) == t.count && unify(c, file, x.elem, t.elem, bound)
	case ^ast.Map_Type:
		return t.kind == .Map && unify(c, file, x.key, t.map_key, bound) && unify(c, file, x.value, t.elem, bound)
	case ^ast.Call_Expr:
		if name, is := x.expr.derived_expr.(^ast.Ident); is && name.name == "Maybe" && t.kind == .Maybe {
			return unify(c, file, x.args[0], t.elem, bound)
		}
		d := decl_of(c, file, x.expr)
		if d == nil || t.decl != d || len(t.args) != len(x.args) do return false
		for a, i in x.args {
			if !unify(c, file, a, t.args[i], bound) do return false
		}
		return true
	case ^ast.Proc_Type:
		return true // Which procedure it is says the rest (bind_proc)
	case ^ast.Matrix_Type:
		if t.kind != .Matrix || !unify(c, file, x.elem, t.elem, bound) do return false
		rows, columns :=
			number_type(c, constant(c.basic[.Untyped_Int], i128(t.count)), nil),
			number_type(c, constant(c.basic[.Untyped_Int], i128(t.columns)), nil)
		return unify(c, file, x.row_count, rows, bound) && unify(c, file, x.column_count, columns, bound)
	}
	// `Grid($T, 4)`, or an N that's known already
	if t.kind == .Number {
		n := number_type(c, constant_expr(c, {file, bound^, true}, node, t.elem), nil)
		return n != nil && n.value == t.value
	}
	want := type_of_expr(c, {file, bound^, true}, node)
	return want != nil && (want == t || is_untyped(t))
}

// A bare number says what `$T` is only until an argument with a type does: `f(1, x)` is of x's type for `a, b: $T`
bind_anew :: proc(c: ^Compiler, name: string, t, whole: ^Type, bound: ^map[string]^Type) -> bool {
	if c.bare == nil || is_untyped(t) || !c.bare[name] do return false
	delete_key(c.bare, name)
	bound[name] = whole
	return true
}

// `$T` of a parameter like `less: proc(a, b: $T) -> bool`, from the procedure that's passed
unify_proc :: proc(c: ^Compiler, file: ^Source_File, node: ^ast.Expr, d: ^Decl, bound: ^map[string]^Type) {
	want, is := node.derived_expr.(^ast.Proc_Type)
	lit := proc_lit_of(d)
	if !is || lit == nil do return
	given := params_of(c, d, nil)
	i := 0
	if want.params != nil {
		for f in want.params.list {
			for _ in 0 ..< max(1, len(f.names)) {
				if i >= len(given) do return
				if t := type_of_expr(c, {d.file, nil, true}, given[i].node); t != nil {
					unify(c, file, f.type, t, bound)
				}
				i += 1
			}
		}
	}
	if want.results != nil && lit.type.results != nil {
		for f, k in want.results.list {
			if k < len(lit.type.results.list) {
				if t := type_of_expr(c, {d.file, nil, true}, lit.type.results.list[k].type); t != nil {
					unify(c, file, f.type, t, bound)
				}
			}
		}
	}
}
