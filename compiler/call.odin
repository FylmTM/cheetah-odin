package compiler

import "core:fmt"
import "core:odin/ast"
import "core:path/filepath"
import "core:strings"

// A procedure as it's called somewhere: with these types for its generic ones, these procedures for the ones it's
// given, and what its slices are of. Each becomes a Purr function of its own.
// sim.count_tasks(entity, task), or cancel_tasks
Task_Ask :: struct {
	task:   ^Decl,
	counts: bool,
	name:   string,
	pos:    Pos,
}

Instance :: struct {
	decl:    ^Decl,
	key:     string,
	name:    string,
	types:   map[string]^Type,
	params:  []Param,
	results: []^Type,
	names:   []string, // Of the results
	result:  ^Type, // nil: none. A tuple's struct for several
	lit:     ^ast.Proc_Lit,
	file:    ^Source_File,
	effects: bool,
	waits:   bool,
	calls:   [dynamic]^Instance,
	reaches: [dynamic]Reach, // The components it gets from the World
}

Reach :: struct {
	type:    ^Type,
	changes: bool,
}

Param :: struct {
	name:     string,
	ident:    ^ast.Ident,
	node:     ^ast.Expr, // Its type as written
	type:     ^Type,
	default:  ^ast.Expr,
	proc_:    ^Decl, // What a parameter of a procedure type stands for in this instance
	row:      ^Row,
	of:       ^Type, // What a slice is a slice of: a list or an array
	changes:  bool, // It writes through it
	typeid_:  bool, // `$T: typeid` or `$N: int`: it's a part of the instance, and the Purr function doesn't take it
	number:   bool, // The second
	variadic: bool,
	no_name:  bool,
	itself:   bool, // The match's singleton is what it was given
	any_int:  bool, // `#any_int`: takes whichever integer
}

proc_literal :: proc(c: ^Compiler, x: ^ast.Proc_Lit) -> ^Decl {
	// A procedure written where it's passed: it's made a declaration of its own
	// Each instance's own: its types and constants differ
	key := fmt.aprintf("%s:%d:%p", x.pos.file, x.pos.offset, c.f.instance)
	if d, ok := c.names[key]; ok do return d
	d := new(Decl)
	d.kind = .Procedure
	d.name = fmt.aprintf("%s_%d", c.f.instance.decl.name if c.f.instance != nil else "proc", x.pos.line)
	d.file = c.f.env.file
	d.pkg = d.file.pkg
	d.value = x
	d.order = c.f.instance.decl.order if c.f.instance != nil else 1 << 30
	d.ident = new(ast.Ident)
	d.ident.pos = x.pos
	d.ident.name = d.name
	d.local = true
	d.parent = c.f.decl
	d.outer = visible_constants(c)
	d.outer_types = c.f.env.types
	c.names[key] = d
	return d
}

proc_lit_of :: proc(d: ^Decl) -> ^ast.Proc_Lit {
	if d.value == nil do return nil
	lit, _ := ast.unparen_expr(d.value).derived_expr.(^ast.Proc_Lit)
	if lit != nil && lit.type.results != nil && len(lit.type.results.list) == 0 do lit.type.results = nil // `-> ()`
	return lit
}

// ----------------------------------------------------------------------------------------------------- which procedure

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
		if s, is := ast.unparen_expr(value).derived_expr.(^ast.Implicit_Selector_Expr); is {
			ops[i] = {
				mode = .Invalid,
				node = value,
				name = s.field.name,
			}
			continue
		}
		if lit, is := ast.unparen_expr(value).derived_expr.(^ast.Comp_Lit); is && lit.type == nil {
			ops[i] = {
				mode = .Invalid,
				node = value,
			}
			continue
		}
		// It goes where a bare number does
		if type := bent_untyped(c, value); type != nil {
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
@(private = "file")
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

@(private = "file")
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
			if op.name == "slice" && whole.kind != .Slice do whole = slice_of(c, whole.elem)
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
	if op.name == "slice" && from.kind != .Slice {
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

// Whether a parameter's type is generic: `$T`, `[$N]T`; and whether it says of what kind, `$T/[]$E`
@(private = "file")
generics_of :: proc(node: ^ast.Expr) -> (generic, special: bool) {
	v := ast.Visitor {
		data = &generic,
		visit = proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
			if node == nil do return nil
			if _, poly := node.derived.(^ast.Poly_Type); poly do (^bool)(v.data)^ = true
			return v
		},
	}
	ast.walk(&v, node)
	if p, is := node.derived_expr.(^ast.Poly_Type); is do special = p.specialization != nil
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

// The parameters as written, with the types that are known already
params_of :: proc(c: ^Compiler, d: ^Decl, bound: map[string]^Type) -> []Param {
	lit := proc_lit_of(d)
	if lit == nil || lit.type.params == nil do return nil
	result: [dynamic]Param
	for f in lit.type.params.list {
		names := f.names
		node := f.type
		variadic := false
		if node != nil {
			if e, is := node.derived_expr.(^ast.Ellipsis); is {
				variadic = true
				node = e.expr
			}
		}
		is_typeid := false
		if node != nil do _, is_typeid = node.derived_expr.(^ast.Typeid_Type)
		if len(names) == 0 do append(&result, Param{node = node, no_name = true, variadic = variadic})
		for n in names {
			p := Param {
				node     = node,
				default  = f.default_value,
				variadic = variadic,
				any_int  = .Any_Int in f.flags,
			}
			#partial switch x in n.derived_expr {
			case ^ast.Ident:
				p.name = x.name
				p.ident = x
			case ^ast.Poly_Type:
				p.name = x.type.name
				p.ident = x.type
				_, procedure := node.derived_expr.(^ast.Proc_Type)
				p.number = !is_typeid && !procedure
				p.typeid_ = is_typeid || p.number
			}
			append(&result, p)
		}
	}
	return result[:]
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
		if turned(c, x.type.name, t, whole, bound) do return true
		if had, ok := bound[x.type.name]; ok {
			return had == whole || had.kind == .Number && whole.kind == .Number && had.value == whole.value
		}
		if x.specialization != nil && !unify(c, file, x.specialization, whole, bound, sliced) do return false
		bound[x.type.name] = whole
		if c.bare != nil && is_untyped(t) do c.bare[x.type.name] = true
		return true
	case ^ast.Ident:
		if turned(c, x.name, t, t, bound) do return true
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
@(private = "file")
turned :: proc(c: ^Compiler, name: string, t, whole: ^Type, bound: ^map[string]^Type) -> bool {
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

// Whether calling it changes something it isn't given: the match
calls_the_match :: proc(c: ^Compiler, d: ^Decl) -> bool {
	key := proc_key(d)
	if known, ok := c.procs_seen[key]; ok do return known
	visited: map[string]bool
	found := reaches_the_match(c, d, &visited)
	if found {
		c.procs_seen[key] = true
	} else {
		// Nothing that it calls does either
		for other in visited do c.procs_seen[other] = false
	}
	return found
}

@(private = "file")
proc_key :: proc(d: ^Decl) -> string {return fmt.aprintf("%s#%s:%d", d.file.path, d.name, d.ident.pos.offset)}

@(private = "file")
reaches_the_match :: proc(c: ^Compiler, d: ^Decl, visited: ^map[string]bool) -> bool {
	key := proc_key(d)
	if known, ok := c.procs_seen[key]; ok do return known
	if visited[key] do return false
	visited[key] = true
	lit := proc_lit_of(d)
	if lit == nil || lit.body == nil do return false
	// Every procedure that's named in it is taken for one that it calls
	Scan :: struct {
		c:              ^Compiler,
		file:           ^Source_File,
		visited:        ^map[string]bool,
		within:         ^ast.Node,
		generic, found: bool,
	}
	scan := Scan {
		c       = c,
		file    = d.file,
		visited = visited,
		within  = lit,
		generic = len(generic_names(params_of(c, d, nil))) > 0,
	}
	reach :: proc(s: ^Scan, d: ^Decl) {
		if d == nil || s.found do return
		if d.pkg.api {
			s.found = changes_something(d)
			return
		}
		#partial switch d.kind {
		case .Procedure:
			s.found = reaches_the_match(s.c, d, s.visited)
		case .Group:
			if g, is := ast.unparen_expr(d.value).derived_expr.(^ast.Proc_Group); is {
				for a in g.args do reach(s, decl_of(s.c, d.file, a))
			}
		case .Constant:
			reach(s, next_name(s.c, d))
		}
	}
	v := ast.Visitor {
		data = &scan,
		visit = proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
			if node == nil do return nil
			s := (^Scan)(v.data)
			if s.found || !s.generic && is_inactive(s.file, node.pos.offset) do return nil
			#partial switch x in node.derived {
			case ^ast.Selector_Expr:
				if d := decl_of(s.c, s.file, x); d != nil {
					reach(s, d)
				} else {
					ast.walk(v, x.expr)
				}
				return nil
			case ^ast.Ident:
				e, known := entity_at(s.c, s.file, x.pos.offset)
				if known && !strings.has_prefix(e.kind, "Proc") do return nil
				d := find_decl(s.c, s.file, x.name)
				for d != nil {
					if other := next_name(s.c, d); other != nil {
						d = other
					} else {
						break
					}
				}
				if d != nil && d.kind == .Group {
					reach(s, d)
					return nil
				}
				// One inside a procedure: this one's is looked at with it
				if known && (d == nil || d.ident == nil || d.ident.pos.offset != e.offset) {
					if e.offset < s.within.pos.offset || e.offset > s.within.end.offset {
						s.found = s.found || e.offset >= 0 && e.file >= 0
					}
					return nil
				}
				reach(s, d)
			}
			return v
		},
	}
	ast.walk(&v, lit.body)
	return scan.found
}

changes_something :: proc(d: ^Decl) -> bool {
	lit := proc_lit_of(d)
	if lit != nil && (lit.type.results == nil || len(lit.type.results.list) == 0) do return true
	return attribute(d, "simulation") && !reads_only(d.name)
}

reads_only :: proc(name: string) -> bool {
	switch name {
	case "exists",
	     "has",
	     "get",
	     "try_get",
	     "parent",
	     "child",
	     "child_count",
	     "first_child",
	     "next_sibling",
	     "local_to_world",
	     "parent_to_world",
	     "went_down",
	     "went_up",
	     "is_running",
	     "is_completed",
	     "is_cancelled",
	     "audience_has",
	     "everyone",
	     "nobody",
	     "only",
	     "scene_is_prepared",
	     "scene_is_prepared_for",
	     "read_json_text",
	     "read_json_bytes",
	     "write_json":
		return true
	}
	return false
}

// --------------------------------------------------------------------------------------------------------------- calls

lower_call :: proc(c: ^Compiler, x: ^ast.Call_Expr, hint: ^Type) -> Operand {
	if x.expr != nil {
		if b, is := x.expr.derived_expr.(^ast.Basic_Directive); is {
			if b.name == "assert" do return {mode = .None, type = c.basic[.None]} // The checker has done it
			if b.name == "load" do return lower_load(c, x)
			return fail(c, x, fmt.aprintf("a simulation has no #%s", b.name))
		}
	}
	callee := lower_expr(c, x.expr, nil)
	name_at := x.expr.pos.offset
	if s, is := ast.unparen_expr(x.expr).derived_expr.(^ast.Selector_Expr); is do name_at = s.field.pos.offset
	d := callee.decl
	#partial switch callee.mode {
	case .Invalid:
		return callee
	case .Type:
		t := type_of_expr(c, c.f.env, x) // A generic type's instance where an expression goes
		if t != nil && (callee.type == nil || is_invalid(callee.type)) do return {mode = .Type, type = t, node = x}
		if len(x.args) != 1 do return fail(c, x, "a conversion takes one value")
		return cast_to(c, lower_expr(c, x.args[0], callee.type), callee.type, x)
	case .Builtin:
		if t := type_of_expr(c, c.f.env, x); t != nil do return {mode = .Type, type = t, node = x} // Maybe(T)
		return lower_builtin(c, x, callee.name, hint)
	case .Group:
		d = pick_from_group(c, callee.decl, x, name_at)
		if d == nil do return not_clear(c, x, callee.decl.name)
	case .Proc:
	case:
		return fail(
			c,
			x,
			"only a procedure can be called",
			"a simulation has no procedure variables: pass the procedure to a parameter",
		)
	}
	if d.pkg.api do return lower_api_call(c, x, d, hint)
	return lower_own_call(c, x, d)
}

Argument :: struct {
	op:     Operand,
	node:   ^ast.Expr,
	spread: bool,
}

// Works the arguments out in the order they're written and puts them in the parameters' places
arguments :: proc(
	c: ^Compiler,
	x: ^ast.Call_Expr,
	d: ^Decl,
	params: []Param,
	bound: ^map[string]^Type,
	first_is_place := false,
) -> (
	result: [][dynamic]Argument,
	ok: bool,
) {
	result = make([][dynamic]Argument, len(params))
	ops := make([]Argument, len(x.args))
	places := make([]int, len(x.args))
	bare: map[string]bool
	for a, i in x.args {
		value := a
		at := i
		if fv, named := a.derived_expr.(^ast.Field_Value); named {
			value = fv.value
			at = -1
			if id, is := fv.field.derived_expr.(^ast.Ident); is {
				for p, k in params {
					if p.name == id.name do at = k
				}
			}
		} else if len(params) > 0 && params[len(params) - 1].variadic && at >= len(params) - 1 {
			at = len(params) - 1
		}
		if at < 0 || at >= len(params) {
			fail(c, a, fmt.aprintf("%s doesn't take this", d.name))
			return result, false
		}
		p := params[at]
		hint := type_of_expr(c, {d.file, bound^, true}, p.node) if p.node != nil && (!p.typeid_ || p.number) else nil
		if p.node == nil && p.default != nil {
			hint = default_type(c, constant_expr(c, {file = d.file}, p.default, nil).type)
		}
		if hint != nil && (is_invalid(hint) || is_basic(hint, .Any) || hint.kind == .Pointer) do hint = nil
		mark := len(c.out.lines)
		spread := x.ellipsis.kind == .Ellipsis && i == len(x.args) - 1
		op: Operand
		if p.number {
			op = constant_expr(c, c.f.env, value, hint)
			if op.mode == .Invalid do return result, false
			n := number_type(c, op, hint)
			if n == nil {
				fail(c, value, fmt.aprintf("%s has to be a constant", p.name))
				return result, false
			}
			bound[p.name] = n
			op = {
				mode = .Type,
				type = n,
				node = value,
			}
		} else if p.typeid_ {
			t := type_of_expr(c, c.f.env, value)
			if t == nil {
				fail(c, value, "a type goes here")
				return result, false
			}
			op = {
				mode = .Type,
				type = t,
				node = value,
			}
			if is_invalid(t) do return result, false
			bound[p.name] = t
		} else {
			op = read_from(c, lower_expr(c, value, hint))
			if op.mode == .Tuple do op = convert(c, op, nil, value)
			if op.mode == .Invalid do return result, false
		}
		if len(c.out.lines) > mark {
			earlier := make([]Operand, i)
			for k in 0 ..< i do earlier[k] = ops[k].op
			keep_before(c, earlier, mark)
			for k in 0 ..< i {
				if ops[k].op.mode != .Type do ops[k].op = earlier[k]
			}
		}
		ops[i] = {op, value, spread}
		places[i] = at
		if !p.typeid_ && p.node != nil {
			if op.mode == .Proc {
				unify_proc(c, d.file, p.node, op.decl, bound)
			} else if op.mode != .Type && op.mode != .Nil && op.mode != .Query && op.mode != .Row {
				type := slice_of(c, op.type.elem) if op.name == "slice" else op.type
				if is_number(type) && !is_untyped(type) {
					if bent := bent_untyped(c, value); bent != nil do type = bent
				}
				c.bare = &bare
				unify(c, d.file, p.node, type, bound, true)
				c.bare = nil
			}
		}
	}
	// `1 if ok else 2` has been worked out by now
	for a, i in ops {
		if p := params[places[i]];
		   p.node != nil && !p.typeid_ && a.op.type != nil && is_number(a.op.type) && bent_untyped(c, a.node) != nil {
			if want := type_of_expr(c, {d.file, bound^, true}, p.node);
			   want != nil && want.kind == .Basic && want != a.op.type && !is_untyped(a.op.type) {
				if generic, _ := generics_of(p.node); generic {
					fail(
						c,
						a.node,
						fmt.aprintf(
							"this is a %s here, and a later argument makes it a %s",
							a.op.type.odin,
							want.odin,
						),
						"write its type: f32(1) if ok else 2",
					)
					return result, false
				}
			}
		}
	}
	// Odin gives a pointer or a slice by its address, so what a later argument changes is seen through an earlier one
	for a, i in ops[:max(len(ops) - 1, 0)] {
		t := a.op.type
		if a.op.origin == "" || t == nil || t.kind == .Basic && !is_string(t) || t.kind == .Enum do continue
		for w in c.f.writes[min(a.op.at, len(c.f.writes)):] {
			moved := false
			for list in a.op.lists do moved |= replaces(w, list)
			if moved || (t.kind != .Pointer || a.spread) && overlap(w, a.op.origin) {
				fail(
					c,
					x.args[i],
					"a later argument changes this, and the call may see it before or after",
					"work that argument out in a statement before",
				)
				return result, false
			}
		}
	}
	// Named out of order: they're worked out as written all the same
	ordered := true
	for at, i in places {
		if i > 0 && at < places[i - 1] do ordered = false
	}
	if !ordered {
		for &o, i in ops {
			if !settled(o.op) &&
			   !(first_is_place && places[i] == 0) &&
			   o.op.type.kind != .Pointer &&
			   !(o.op.mode == .Place && takes_slice(params[places[i]])) {
				o.op = keep(c, o.op)
			}
		}
	}
	for o, i in ops do append(&result[places[i]], o)
	return result, true
}

lower_own_call :: proc(c: ^Compiler, x: ^ast.Call_Expr, d: ^Decl) -> Operand {
	if attribute(d, "system") || attribute(d, "command") || attribute(d, "on") || attribute(d, "prepare") {
		return fail(
			c,
			x,
			fmt.aprintf("%s runs by itself: Cheetah calls it", d.name),
			"put what both need in a procedure of its own",
		)
	}
	if attribute(d, "task") {
		return fail(
			c,
			x,
			fmt.aprintf("%s waits, so it can't be called and gone on from", d.name),
			fmt.aprintf("sim.start(%s, ...) starts it", d.name),
		)
	}
	lit := proc_lit_of(d)
	if lit == nil || lit.body == nil {
		return fail(c, x, fmt.aprintf("%s has no body here", d.name), "a simulation can't call C or the system")
	}
	params := params_of(c, d, nil)
	bound := types_around(d, params)
	given, ok := arguments(c, x, d, params, &bound)
	if !ok do return invalid(c)
	return call_instance(c, x, d, params, given, bound)
}

call_instance :: proc(
	c: ^Compiler,
	x: ^ast.Node,
	d: ^Decl,
	params: []Param,
	given: [][dynamic]Argument,
	bound: map[string]^Type,
) -> Operand {
	bound := bound
	texts := make([dynamic]string)
	back: [dynamic][2]string // Elements changed in a variable of their own, and put back
	Given_Place :: struct {
		text:   string,
		node:   ^ast.Node,
		reads:  bool,
		type:   ^Type,
		copied: bool,
	}
	Way :: struct {
		type: ^Type,
		node: ^ast.Node,
	}
	ways: [dynamic]Way // The components that a row or a query it's given leads to
	world: ^ast.Node
	places: [dynamic]Given_Place
	Read :: struct {
		text:  string,
		at:    int,
		op:    Operand,
		slice: ^ast.Node,
	}
	read: [dynamic]Read
	result := Operand {
		mode  = .Value,
		owned = true,
	}
	env := Env {
		file  = d.file,
		types = bound,
	}
	// An element that's changed goes in as a copy, which is taken once the others are worked out
	{
		copied, effects := false, false
		for args in given {
			for a in args {
				copied |= by_copy(a.op) && a.op.type != nil && (a.op.type.kind == .Pointer || a.op.name == "slice")
				effects |= a.op.effects
			}
		}
		if copied && effects {
			for args in given {
				for &a in args {
					if !settled(a.op) && !(a.op.mode == .Place && a.op.name == "slice") do a.op = keep(c, a.op)
				}
			}
		}
	}
	for &p, i in params {
		if p.typeid_ do continue
		p.type = type_of_expr(c, env, p.node)
		// From its default alone
		if p.type == nil {
			if p.node == nil && p.default != nil do p.type = default_type(c, constant_expr(c, env, p.default, nil).type)
			if p.type == nil {
				fail(c, x, fmt.aprintf("what %s's %s is of isn't clear here", d.name, p.name))
				return invalid(c)
			}
		}
		if is_invalid(p.type) do return invalid(c)
		args := given[i]
		if p.variadic {
			if len(args) == 1 && args[0].spread {
				p.of = args[0].op.type
				if args[0].op.origin != "" || !settled(args[0].op) {
					append(&read, Read {
						args[0].op.origin if args[0].op.origin != "" else args[0].op.text,
						len(texts),
						args[0].op,
						args[0].node,
					})
				}
				append(&texts, args[0].op.text)
			} else {
				list := dynamic_of(c, p.type)
				b: strings.Builder
				strings.write_byte(&b, '[')
				for a, k in args {
					op := convert(c, a.op, p.type, a.node)
					if op.mode == .Invalid do return op
					fmt.sbprintf(&b, "%s%s", ", " if k > 0 else "", op.text)
					join(&result, op)
				}
				strings.write_byte(&b, ']')
				p.of = list
				append(&texts, strings.to_string(b))
			}
			p.type = slice_of(c, p.type)
			continue
		}
		op: Operand
		node: ^ast.Expr = p.default
		if len(args) == 0 {
			if p.default == nil do return fail(c, x, fmt.aprintf("%s needs %s", d.name, p.name))
			op = constant_expr(c, env, p.default, p.type)
			if op.mode == .Invalid do return op
		} else {
			op = args[0].op
			node = args[0].node
		}
		if op.mode == .Query || op.mode == .Row {
			for f in op.row.fields {
				if f.kind == .Component do append(&ways, Way{f.component, node})
			}
		}
		if op.type != nil && api_named(deref(op).type, "World") do world = node
		if op.mode == .Row && op.row.type == p.type {
			p.row = op.row
			if op.local != nil {
				for &used in op.local.asked do used = true
			}
			for f, k in op.row.fields {
				if row_part(c, f) == "" do continue
				text :=
					op.split[k] if op.split != nil else fmt.aprintf("%s.%s", op.text, "entity" if f.kind == .Entity else f.field.purr)
				append(&texts, text)
			}
			result.reads = true
			continue
		}
		#partial switch p.type.kind {
		case .Proc:
			if op.mode != .Proc {
				return fail(
					c,
					node,
					"a procedure by its name goes here",
					"a match can't keep a choice of procedures in a value: a switch chooses one",
				)
			}
			if op.decl.pkg.api do return fail(c, node, "one of the simulation's own procedures goes here")
			p.proc_ = op.decl
			continue
		case .Slice:
			if op.mode == .Query {
				p.row = op.row
				if op.local != nil {
					for &used in op.local.asked do used = true
				}
				if op.row.type != p.type.elem do return fail(c, node, "these are the rows of another query")
				append(&texts, op.text)
				continue
			}
			if op.mode == .Nil {
				op = {
					mode  = .Value,
					type  = dynamic_of(c, p.type.elem),
					text  = "[]",
					owned = true,
					node  = node,
				}
			}
			if op.type.elem != p.type.elem {
				return fail(
					c,
					node,
					fmt.aprintf("internal: a %s where a %s goes", op.type.odin, p.type.odin),
					"please report this",
				)
			}
			p.of = op.type
			p.changes = writes_through(c, d, i, given_procs(params, given))
			if p.changes {
				if op.mode != .Place {
					return fail(c, node, fmt.aprintf("%s changes this, and it isn't a variable", d.name))
				}
				text, fine := changed_place(c, op, node, &back)
				if !fine do return invalid(c)
				for q in places {
					if overlap(q.text, op.text) {
						return fail(
							c,
							node,
							"this and another argument can be the same variable, and the call changes both",
							"pass the list once, and which elements of it",
						)
					}
				}
				append(&places, Given_Place{op.text, node, false, op.type, by_copy(op)})
				result.effects = true
				append(&texts, text)
				continue
			}
			join(&result, op)
			if op.origin != "" || !settled(op) {
				append(&read, Read{op.origin if op.origin != "" else op.text, len(texts), op, node})
			}
			append(&texts, op.text)
			continue
		case .Pointer:
			if op.mode == .Nil do return convert(c, op, p.type, node)
			if op.type.kind != .Pointer {
				return fail(
					c,
					node,
					fmt.aprintf("internal: a %s where a %s goes", op.type.odin, p.type.odin),
					"please report this",
				)
			}
			if op.type.elem != p.type.elem {
				op = convert(c, deref(op), p.type.elem, node)
				if op.mode == .Invalid do return op
			}
			if op.local != nil && op.local.kind == .Pointer && op.local.read_only {
				return fail(c, node, "this can only be read here")
			}
			text, fine := changed_place(c, op, node, &back)
			if !fine do return invalid(c)
			for q in places {
				if overlap(q.text, op.text) {
					return fail(
						c,
						node,
						"this and another argument can be the same variable, and the call changes both",
						"Cheetah has to know which of the two a change is of",
					)
				}
			}
			append(&places, Given_Place{op.text, node, only_reads(c, d, i), deref(op).type, by_copy(op)})
			result.effects = true
			p.itself = op.itself
			append(&texts, text)
			continue
		}
		origin := op.origin
		p.itself = op.itself && op.type == p.type
		if !p.itself do op = convert(c, op, p.type, node) if !p.any_int else cast_to(c, op, p.type, node)
		if op.mode == .Invalid do return op
		if op.type.kind != .Basic && op.type.kind != .Enum && (origin != "" || !settled(op)) {
			append(&read, Read{origin if origin != "" else op.text, len(texts), op, nil})
		}
		append(&texts, op.text)
		join(&result, op)
	}
	for r in read {
		for q in places {
			if overlap(r.text, q.text) {
				return fail(
					c,
					q.node,
					"this call changes a variable that another argument gives it whole",
					"copy it into a variable first: a slice would show the change in Odin, and here it goes in as it was",
				)
			}
		}
	}
	SHOWN :: "Odin shows a change through the one in the other, and here one is of a copy: copy it into a variable, pass that, and put it back"
	for p in places {
		if p.copied {
			root, of := handle_of(c, p.text)
			if of == nil do continue
			for q in places {
				if q.node != p.node {
					other, its := handle_of(c, q.text)
					if its == nil ||
					   other == root ||
					   !related(of, its) ||
					   of == its && !overlap(p.text[len(root):], q.text[len(other):]) {
						continue
					}
					if holds_type(q.type, p.type) || q.copied && holds_type(p.type, q.type) {
						return fail(
							c,
							q.node,
							"this and another argument can be the same variable, by two ways to it",
							SHOWN,
						)
					}
				}
			}
			for w in ways {
				if related(of, w.type) {
					return fail(
						c,
						w.node,
						fmt.aprintf("this leads to a %s too, which another argument can be a part of", w.type.odin),
						SHOWN,
					)
				}
			}
		}
	}
	// Odin's slice is the list itself, and here it's what the list is now
	for r in read {
		if r.slice != nil {
			root, of := handle_of(c, r.text)
			if of == nil do continue
			for q in places {
				if !q.reads {
					other, its := handle_of(c, q.text)
					if its == nil ||
					   other == root ||
					   !related(of, its) ||
					   of == its && !overlap(r.text[len(root):], q.text[len(other):]) {
						continue
					}
					if holds_type(q.type, r.op.type) || q.copied && holds_type(r.op.type, q.type) {
						return fail(
							c,
							r.slice,
							"another argument can lead to this list too, and the call changes that one",
							"Odin's slice shows the change, and here the procedure gets the list as it was: give it a sim.clone of the list",
						)
					}
				}
			}
		}
	}
	inst := instance(c, d, params, bound, x.pos)
	if inst == nil do return invalid(c)
	if world != nil {
		for p in places {
			if p.copied {
				if _, of := handle_of(c, p.text); of != nil {
					append(&c.put_back, Put_Back{inst, of, p.node.pos, d.name, false})
				}
			}
		}
		for r in read {
			if r.slice != nil {
				if _, of := handle_of(c, r.text); of != nil {
					append(&c.put_back, Put_Back{inst, of, r.slice.pos, d.name, true})
				}
			}
		}
	}
	if c.f.instance != nil do append(&c.f.instance.calls, inst)
	for q in places {
		if !q.reads {
			wrote(c, q.text)
			append(&c.f.whole, q.text)
		}
	}
	result.effects |= inst.effects
	result.reads = true
	text := fmt.aprintf("%s(%s)", inst.name, strings.join(texts[:], ", "))
	return give_result(c, inst, text, result, back[:])
}

// A part of `type` was given to `by` as a copy, along with the World, which can lead to the same one
Put_Back :: struct {
	by:    ^Instance,
	type:  ^Type,
	pos:   Pos,
	name:  string,
	slice: bool,
}

check_put_back :: proc(c: ^Compiler) {
	for p in c.put_back {
		all: [dynamic]^Instance
		append(&all, p.by)
		search: for i := 0; i < len(all); i += 1 {
			for t in all[i].reaches {
				if related(p.type, t.type) && (t.changes || !p.slice) {
					error_at(
						c,
						p.pos,
						fmt.aprintf(
							"%s gets a %s from the World, and this can be a part of the same one",
							p.name,
							t.type.odin,
						),
						"Odin's slice shows a change to it, and here the procedure gets the list as it was: give it a sim.clone of the list" if p.slice else "Odin shows a change through the one in the other, and here this is a copy: copy it into a variable, pass that, and put it back",
					)
					break search
				}
			}
			for next in all[i].calls {
				seen := false
				for one in all {
					if one == next do seen = true
				}
				if !seen do append(&all, next)
			}
		}
	}
}

// What a place is in when others can lead there too: a component, a singleton, or what a pointer that this was given
// points to. `type` is nil for a variable of its own
@(private = "file")
handle_of :: proc(c: ^Compiler, text: string) -> (root: string, type: ^Type) {
	first, _ := next_part(text)
	#reverse for s in c.f.scopes {
		for _, l in s {
			if l.kind == .Pointer && l.place.text == first do return first, deref(l.place).type
		}
	}
	return "", nil
}

// Whether two pointers can point into one thing
@(private = "file")
related :: proc(a, b: ^Type) -> bool {return holds_type(a, b) || holds_type(b, a)}

@(private = "file")
holds_type :: proc(t, inner: ^Type) -> bool {
	search :: proc(t, inner: ^Type, seen: ^[dynamic]^Type) -> bool {
		if t == nil do return false
		if t == inner do return true
		for one in seen {
			if one == t do return false
		}
		append(seen, t)
		#partial switch t.kind {
		case .Struct:
			for f in t.fields {
				if search(f.type, inner, seen) do return true
			}
		case .Union:
			for v in t.results {
				if search(v, inner, seen) do return true
			}
		case .Array, .Enum_Array, .Dynamic, .Map, .Maybe, .Slice:
			return search(t.elem, inner, seen)
		}
		return false
	}
	seen: [dynamic]^Type
	defer delete(seen)
	return search(t, inner, &seen)
}

give_result :: proc(c: ^Compiler, inst: ^Instance, text: string, result: Operand, back: [][2]string) -> Operand {
	result := result
	result.text = text
	if inst.result == nil {
		if len(back) == 0 {
			result.mode = .None
			result.type = c.basic[.None]
			return result
		}
		emit(c, "%s;", text)
		for b in back do emit(c, "%s = %s;", b[1], b[0])
		return {mode = .None, type = c.basic[.None]}
	}
	result.type = inst.result
	if len(back) > 0 || inst.result.kind == .Tuple {
		name := temp_name(c)
		emit(c, "var %s = %s;", name, text)
		for b in back do emit(c, "%s = %s;", b[1], b[0])
		result.text = name
		result.effects = false
		result.reads = false
	}
	if _, wrapped := given_type(c, inst.result); wrapped do result.text = fmt.aprintf("%s.r0", result.text)
	if inst.result.kind != .Tuple do return result
	parts := make([]Operand, len(inst.results))
	for t, i in inst.results {
		parts[i] = {
			mode  = .Value,
			type  = t,
			text  = fmt.aprintf("%s.r%d", result.text, i),
			owned = true,
		}
	}
	return {
		mode        = .Tuple,
		type        = inst.result,
		parts       = parts,
		optional_ok = len(parts) == 2 && .Optional_Ok in inst.lit.tags,
	}
}

// The first part of a place's text: `name`, `.name` or `[...]`
next_part :: proc(s: string) -> (part, rest: string) {
	depth := 0
	quoted, escaped := false, false
	for r, i in s {
		if quoted {
			if escaped {
				escaped = false
			} else if r == '\\' {
				escaped = true
			} else if r == '"' {
				quoted = false

			}
			continue
		}
		switch r {
		case '"':
			quoted = true
		case '(':
			depth += 1
		case ')':
			depth -= 1
		case '[':
			if depth == 0 && i > 0 do return s[:i], s[i:]
			depth += 1
		case ']':
			depth -= 1
			if depth == 0 && s[0] == '[' do return s[:i + 1], s[i + 1:]
		case '.':
			if depth == 0 && i > 0 do return s[:i], s[i:]
		}
	}
	return s, ""
}

// Whether `place` can be an element of the map or list `of`, and which: the text of its key
element_of :: proc(place, of: string) -> (key: string, ok: bool) {
	count :: proc(s: string) -> (n: int) {
		for rest := s; rest != ""; n += 1 do _, rest = next_part(rest)
		return
	}
	n := count(of)
	rest, part := place, ""
	for _ in 0 ..< n do _, rest = next_part(rest)
	if rest == "" || rest[0] != '[' || !overlap(place[:len(place) - len(rest)], of) do return
	part, rest = next_part(rest)
	if rest != "" do return
	return part[1:len(part) - 1], true
}

// Whether two places can be the same one, or one a part of the other: `a.b[i]` and `a.b[j]` can, whatever i and j are
// now
overlap :: proc(a, b: string) -> bool {
	a, b := a, b
	next :: next_part
	number :: proc(s: string) -> bool {
		for r in s[1:len(s) - 1] {
			if r < '0' || r > '9' do return false

		}
		return true
	}
	axes :: proc(s: string) -> bool {
		for r in s[1:] {
			if r < 'w' || r > 'z' do return false

		}
		return true
	}
	for a != "" && b != "" {
		x, y: string
		x, a = next(a)
		y, b = next(b)
		if x == y do continue
		if x[0] == '[' && y[0] == '[' {
			if number(x) && number(y) do return false
			continue
		}
		// Parts of a vector, or fields of these names
		if x[0] == '.' && y[0] == '.' && axes(x) && axes(y) {
			for r in x[1:] {
				if strings.contains_rune(y[1:], r) do return true
			}
			return false
		}
		return false
	}
	return true
}

// Purr can't pass a list's element to be changed, nor a field that's a T?
@(private = "file")
by_copy :: proc(op: Operand) -> bool {
	return op.indexed || op.type != nil && deref(op).type.kind == .Maybe && strings.contains_rune(op.text, '.')
}

// What to pass so that `op` is changed: then a copy is, and put back.
changed_place :: proc(
	c: ^Compiler,
	op: Operand,
	node: ^ast.Node,
	back: ^[dynamic][2]string,
) -> (
	text: string,
	ok: bool,
) {
	if op.local != nil && op.local.kind == .Parameter {
		fail(c, node, fmt.aprintf("%s can't be changed here", op.local.name))
		return "", false
	}
	if op.name != "" && op.name != "slice" {
		fail(c, node, "a vector's number at a place known only later can't be passed to change")
		return "", false
	}
	if !by_copy(op) do return op.text, true
	name := temp_name(c)
	t := deref(op).type
	emit(c, "mut %s %s = %s;", local_type(c, t), name, op.text)
	append(back, [2]string{name, op.text})
	return name, true
}

takes_slice :: proc(p: Param) -> bool {
	if p.node == nil do return false
	array, is := p.node.derived_expr.(^ast.Array_Type)
	return is && array.len == nil
}

// The types a procedure sees from the one it's in, but for those it has names of its own for
types_around :: proc(d: ^Decl, params: []Param) -> map[string]^Type {
	result: map[string]^Type
	own := generic_names(params)
	for name, t in d.outer_types {
		if !own[name] do result[name] = t
	}
	return result
}

// What its own parameters make generic: `$T`, `$N: int`, `[$N]T`
generic_names :: proc(params: []Param) -> map[string]bool {
	result: map[string]bool
	v := ast.Visitor {
		data = &result,
		visit = proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
			if node == nil do return nil
			if p, is := node.derived.(^ast.Poly_Type); is do (^map[string]bool)(v.data)[p.type.name] = true
			return v
		},
	}
	for p in params {
		if p.typeid_ do result[p.name] = true
		if p.node != nil do ast.walk(&v, p.node)
	}
	return result
}

// The procedures that go in a procedure's parameters, by the parameters' names
Given_Procs :: map[string]^Decl

@(private = "file")
given_procs :: proc(params: []Param, given: [][dynamic]Argument) -> Given_Procs {
	result: Given_Procs
	for p, i in params {
		if len(given[i]) == 1 && given[i][0].op.mode == .Proc do result[p.name] = given[i][0].op.decl
	}
	return result
}

// Whether a procedure writes through a slice it's given: itself, or a procedure that it passes it on to
writes_through :: proc(c: ^Compiler, d: ^Decl, param: int, procs: Given_Procs) -> bool {
	visited: map[string]bool
	return writes_on(c, d, param, procs, &visited)
}

@(private = "file")
writes_on :: proc(c: ^Compiler, d: ^Decl, param: int, procs: Given_Procs, visited: ^map[string]bool) -> bool {
	params := params_of(c, d, nil)
	lit := proc_lit_of(d)
	if param >= len(params) ||
	   !takes_slice(params[param]) ||
	   params[param].ident == nil ||
	   lit == nil ||
	   lit.body == nil {
		return false
	}
	key: strings.Builder
	fmt.sbprintf(&key, "%s:%d:%d", d.file.path, d.ident.pos.offset, param)
	for p in params {
		if other := procs[p.name]; other != nil do fmt.sbprintf(&key, "|%s:%d", other.file.path, other.ident.pos.offset)
	}
	if visited[strings.to_string(key)] do return false
	visited[strings.to_string(key)] = true
	if written_in(c, d)[params[param].ident.pos.offset] do return true

	Look :: struct {
		c:       ^Compiler,
		d:       ^Decl,
		name:    string,
		procs:   Given_Procs,
		visited: ^map[string]bool,
		found:   bool,
	}
	look := Look{c, d, params[param].name, procs, visited, false}
	v := ast.Visitor {
		data = &look,
		visit = proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
			look := (^Look)(v.data)
			if node == nil || look.found do return nil
			call, is := node.derived.(^ast.Call_Expr)
			if !is do return v
			for a in call.args {
				value := a
				if fv, named := a.derived_expr.(^ast.Field_Value); named do value = fv.value
				if root := root_name(value);
				   root != nil &&
				   root.name == look.name &&
				   call_writes(look.c, look.d, call, a, look.procs, look.visited) {
					look.found = true
					return nil
				}
			}
			return v
		},
	}
	ast.walk(&v, lit.body)
	return look.found
}

// Whether a procedure is seen to do nothing with a pointer it's given but read its fields or `p^`: it isn't changed,
// nor passed on
@(private = "file")
only_reads :: proc(c: ^Compiler, d: ^Decl, param: int) -> bool {
	params := params_of(c, d, nil)
	lit := proc_lit_of(d)
	if param >= len(params) ||
	   params[param].ident == nil ||
	   lit == nil ||
	   lit.body == nil ||
	   written_in(c, d)[params[param].ident.pos.offset] {
		return false
	}
	Look :: struct {
		name:        string,
		uses, reads: int,
	}
	look := Look {
		name = params[param].name,
	}
	v := ast.Visitor {
		data = &look,
		visit = proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
			look := (^Look)(v.data)
			if node == nil do return nil
			named :: proc(look: ^Look, e: ^ast.Expr) -> int {
				id, is := ast.unparen_expr(e).derived_expr.(^ast.Ident)
				return 1 if is && id.name == look.name else 0
			}
			#partial switch x in node.derived {
			case ^ast.Ident:
				if x.name == look.name do look.uses += 1
			case ^ast.Selector_Expr:
				look.reads += named(look, x.expr)
			case ^ast.Deref_Expr:
				look.reads += named(look, x.expr)
			case ^ast.Index_Expr:
				look.reads += named(look, x.expr)
			case ^ast.Slice_Expr:
				// Something may be written through it
				if root := root_name(x.expr); root != nil && root.name == look.name do look.uses += 1
			}
			return v
		},
	}
	ast.walk(&v, lit.body)
	return look.uses == look.reads
}

// Whether this call writes through what it gets for its argument `arg`
call_writes :: proc(
	c: ^Compiler,
	d: ^Decl,
	call: ^ast.Call_Expr,
	arg: ^ast.Expr,
	procs: Given_Procs,
	visited: ^map[string]bool,
) -> bool {
	members: [dynamic]^Decl
	callee := proc_named(c, d, call.expr, procs)
	if callee == nil || callee.pkg.api do return false
	if callee.kind == .Group {
		group_members(c, callee, &members)
	} else {
		append(&members, callee)
	}
	for m in members {
		params := params_of(c, m, nil)
		place_of :: proc(params: []Param, a: ^ast.Expr, i: int) -> int {
			fv, named := a.derived_expr.(^ast.Field_Value)
			if !named do return min(i, len(params) - 1)
			if id, ok := fv.field.derived_expr.(^ast.Ident); ok {
				for p, k in params {
					if p.name == id.name do return k
				}
			}
			return -1
		}
		inner: Given_Procs
		at := -1
		for a, i in call.args {
			k := place_of(params, a, i)
			if a == arg do at = k
			value := a
			if fv, named := a.derived_expr.(^ast.Field_Value); named do value = fv.value
			if k >= 0 && params[k].node != nil {
				if _, takes := params[k].node.derived_expr.(^ast.Proc_Type); takes {
					if f := proc_named(c, d, value, procs); f != nil do inner[params[k].name] = f
				}
			}
		}
		if at >= 0 && writes_on(c, m, at, inner, visited) do return true
	}
	return false
}

// The variable an expression is a part of
root_name :: proc(e: ^ast.Expr) -> ^ast.Ident {
	e := e
	for {
		#partial switch x in e.derived_expr {
		case ^ast.Paren_Expr:
			e = x.expr
			continue
		case ^ast.Selector_Expr:
			e = x.expr
			continue
		case ^ast.Index_Expr:
			e = x.expr
			continue
		case ^ast.Slice_Expr:
			e = x.expr
			continue
		case ^ast.Deref_Expr:
			e = x.expr
			continue
		case ^ast.Ident:
			return x
		}
		return nil
	}
}

// The procedure an expression in `d` names: one written there, one that `d` was given, one of a procedure around it, or
// one of the package's
proc_named :: proc(c: ^Compiler, d: ^Decl, e: ^ast.Expr, procs: Given_Procs) -> ^Decl {
	made :: proc(c: ^Compiler, d: ^Decl, name: string, lit: ^ast.Expr, pos: Pos) -> ^Decl {
		key := fmt.aprintf("look:%s:%d", d.file.path, pos.offset)
		if known, ok := c.names[key]; ok do return known
		other := new(Decl)
		other.kind, other.name, other.file, other.pkg, other.value, other.local, other.parent =
			.Procedure, name, d.file, d.pkg, lit, true, d
		if _, group := lit.derived_expr.(^ast.Proc_Group); group do other.kind = .Group
		other.ident = new(ast.Ident)
		other.ident.pos, other.ident.name = pos, name
		c.names[key] = other
		return other
	}
	value := ast.unparen_expr(e)
	if lit, is := value.derived_expr.(^ast.Proc_Lit); is do return made(c, d, "", value, lit.pos)
	id, is := value.derived_expr.(^ast.Ident)
	if !is {
		other := decl_of(c, d.file, value)
		return other if other != nil && (other.kind == .Procedure || other.kind == .Group) else nil
	}
	for around := d; around != nil; around = around.parent {
		if around.value != nil {
			if name, what := declared_around(around.value, id.name, e.pos.offset); name != nil {
				// A parameter or a variable: whatever it's given
				if what == nil do return procs[id.name] if around == d else nil
				#partial switch _ in what.derived_expr {
				case ^ast.Proc_Lit, ^ast.Proc_Group:
					return made(c, around, id.name, what, name.pos)
				}
				if named, another := what.derived_expr.(^ast.Ident); another && named.name == id.name do return nil
				return proc_named(c, around, what, procs if around == d else nil)
			}
		}
	}
	other := decl_of(c, d.file, e)
	return other if other != nil && (other.kind == .Procedure || other.kind == .Group) else nil
}

// What `name` is declared as in the innermost block around a place in a procedure, with nil for a parameter or a
// variable
@(private = "file")
declared_around :: proc(root: ^ast.Expr, name: string, at: int) -> (ident: ^ast.Ident, value: ^ast.Expr) {
	Look :: struct {
		name:  string,
		at:    int,
		ident: ^ast.Ident,
		value: ^ast.Expr,
		depth: int,
	}
	In_Block :: struct {
		look:  ^Look,
		depth: int,
	}
	look := Look {
		name = name,
		at   = at,
	}
	visit :: proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
		if node == nil do return nil
		here := (^In_Block)(v.data)
		look := here.look
		note :: proc(look: ^Look, depth: int, e: ^ast.Expr, value: ^ast.Expr) {
			e := e
			if poly, is := e.derived_expr.(^ast.Poly_Type); is do e = poly.type
			if depth < look.depth do return
			if other, named := e.derived_expr.(^ast.Ident); named && other.name == look.name {
				look.ident, look.value, look.depth = other, value, depth
			}
		}
		#partial switch x in node.derived {
		case ^ast.Proc_Type:
			return nil
		case ^ast.Block_Stmt,
		     ^ast.Case_Clause,
		     ^ast.Proc_Lit,
		     ^ast.If_Stmt,
		     ^ast.For_Stmt,
		     ^ast.Range_Stmt,
		     ^ast.Switch_Stmt,
		     ^ast.Type_Switch_Stmt:
			if look.at < node.pos.offset || look.at >= node.end.offset do return nil
			inner := new(In_Block)
			inner^ = {look, here.depth + 1}
			if lit, is := node.derived.(^ast.Proc_Lit); is {
				if lit.type.params != nil {
					for f in lit.type.params.list {
						for n in f.names do note(look, inner.depth, n, nil)
					}
				}
				if lit.type.results != nil {
					for f in lit.type.results.list {
						for n in f.names do note(look, inner.depth, n, nil)
					}
				}
			}
			if loop, is := node.derived.(^ast.Range_Stmt); is {
				for n in loop.vals {
					if n != nil do note(look, inner.depth, n, nil)
				}
			}
			deeper := new(ast.Visitor)
			deeper^ = {visit, inner}
			return deeper
		case ^ast.Value_Decl:
			// A constant is seen in the whole block, a variable from there on
			if !x.is_mutable {
				for n, i in x.names {
					if i < len(x.values) do note(look, here.depth, n, ast.unparen_expr(x.values[i]))
				}
			} else {
				for n in x.names {
					if n.pos.offset < look.at do note(look, here.depth, n, nil)
				}
			}
		}
		return v
	}
	v := ast.Visitor{visit, &In_Block{&look, 0}}
	ast.walk(&v, root)
	return look.ident, look.value
}

@(private = "file")
write_rough :: proc(b: ^strings.Builder, t: ^Type, floats: ^bool) {
	value: Value
	if t.kind == .Number do value = t.value
	#partial switch v in value {
	case f64:
		fmt.sbprintf(b, "|%x", transmute(u64)v)
		floats^ = true
	case Exact:
		fmt.sbprintf(b, "|%x", transmute(u64)exact_f64(v))
		floats^ = true
	case:
		fmt.sbprintf(b, "|%s", t.key)
	}
}

instance :: proc(c: ^Compiler, d: ^Decl, params: []Param, bound: map[string]^Type, at: Pos) -> ^Instance {
	key, sub, rough: strings.Builder
	floats := false
	fmt.sbprintf(&key, "%s#%s:%d", d.file.path, d.name, d.ident.pos.offset)
	// One for each of the procedure's it's in: that one's types are its own too
	if d.local do fmt.sbprintf(&key, "|%p", d)
	for p, i in params {
		if p.typeid_ {
			fmt.sbprintf(&key, "|%s", bound[p.name].key)
			write_rough(&rough, bound[p.name], &floats)
			fmt.sbprintf(&sub, "_%s", identifier(short_type(c, bound[p.name])))
			continue
		}
		if p.itself do fmt.sbprintf(&key, "|itself%d", i)
		if p.proc_ != nil {
			fmt.sbprintf(&key, "|%p", p.proc_)
			fmt.sbprintf(&rough, "|%p", p.proc_)
			fmt.sbprintf(&sub, "_%s", p.proc_.name)
		}
		if p.of != nil && !(p.type.kind == .Slice && p.of.kind != .Array && p.of.kind != .Enum_Array) {
			fmt.sbprintf(&key, "|%s", p.of.key)
			fmt.sbprintf(&rough, "|%s", p.of.key)
			fmt.sbprintf(&sub, "_%s", identifier(short_type(c, p.of)))
		}
	}
	names: [dynamic]string
	for n in bound do append(&names, n)
	sort_strings(names[:])
	for n in names {
		typeid_param := false
		for p in params {
			if p.typeid_ && p.name == n do typeid_param = true
		}
		if typeid_param || d.outer_types[n] == bound[n] do continue // What it's in is a part of the key already
		fmt.sbprintf(&key, "|%s=%s", n, bound[n].key)
		fmt.sbprintf(&rough, "|%s", n)
		write_rough(&rough, bound[n], &floats)
		fmt.sbprintf(&sub, "_%s", identifier(short_type(c, bound[n])))
	}
	// Odin takes two floats for the same constant when they're the same as f64s: it calls the one it made first for
	// both
	if floats && !c.f.env.quiet {
		fmt.sbprintf(&rough, "|%s:%d|%p", d.file.path, d.ident.pos.offset, d if d.local else nil)
		rough := strings.to_string(rough)
		if other, ok := c.rough[rough]; ok && other.key != strings.to_string(key) {
			error_at(
				c,
				at,
				fmt.aprintf(
					"Odin doesn't tell this constant from the one %s is called with at %s:%d, though what comes of the two isn't always the same",
					d.name,
					filepath.base(other.pos.file),
					other.pos.line,
				),
				"write it the same way in both places (3 and 3.0 are two), or make it a parameter without the $",
			)
			return nil
		} else if !ok {
			c.rough[rough] = {strings.clone(strings.to_string(key)), at}
		}
	}
	if found, ok := c.instances[strings.to_string(key)]; ok do return found
	inst := new(Instance)
	inst.decl = d
	inst.key = strings.to_string(key)
	inst.lit = proc_lit_of(d)
	inst.file = d.file
	inst.types = bound
	inst.params = params
	inst.waits = attribute(d, "task")
	env := Env {
		file  = d.file,
		types = bound,
	}
	if inst.lit.type.results != nil {
		types: [dynamic]^Type
		result_names: [dynamic]string
		for f in inst.lit.type.results.list {
			t := need_type(c, env, f.type)
			if is_invalid(t) do return nil
			if t.kind == .Pointer {
				error_at(c, f.pos, "a simulation's procedure can't return a pointer", "return an index or an Entity")
				return nil
			}
			if t.kind == .Slice {
				error_at(c, f.pos, "a simulation's procedure can't return a slice", "return a [dynamic] list")
				return nil
			}
			if len(f.names) == 0 {
				append(&types, t)
				append(&result_names, "")
			}
			for n in f.names {
				append(&types, t)
				id, _ := n.derived_expr.(^ast.Ident)
				append(&result_names, id.name if id != nil && id.name != "_" else "")
			}
		}
		if len(f_names(inst)) == 0 && len(types) == 1 do result_names[0] = ""
		inst.results = types[:]
		inst.names = result_names[:]
		inst.result = types[0] if len(types) == 1 else tuple_of(c, types[:])
	}
	for p in params {
		if p.type != nil && p.type.kind == .Pointer || p.changes || p.proc_ != nil && calls_the_match(c, p.proc_) {
			inst.effects = true
		}
	}
	inst.effects |= calls_the_match(c, d)
	name := global_name(c, d)
	if s := strings.to_string(sub); s != "" {
		name = unique(c, fmt.aprintf("%s%s", name, s))
	}
	inst.name = name
	c.instances[inst.key] = inst
	append(&c.queue, inst)
	return inst
}

@(private = "file")
f_names :: proc(inst: ^Instance) -> []^ast.Expr {return inst.lit.type.results.list[0].names}

short_type :: proc(c: ^Compiler, t: ^Type) -> string {
	if t.decl != nil && len(t.args) == 0 do return t.decl.name
	return purr_type(c, t)
}

sort_strings :: proc(list: []string) {
	for i in 1 ..< len(list) {
		for k := i; k > 0 && list[k] < list[k - 1]; k -= 1 do list[k], list[k - 1] = list[k - 1], list[k]
	}
}

// ----------------------------------------------------------------------------------------------------- the sim package

lower_api_call :: proc(c: ^Compiler, x: ^ast.Call_Expr, d: ^Decl, hint: ^Type) -> Operand {
	if d.purr == "" do return fail(c, x, fmt.aprintf("%s.%s has no meaning in a match", d.pkg.name, d.name))
	switch d.purr {
	case "edit":
		return fail(
			c,
			x,
			"sim.edit goes in the head of an `if`",
			"`if enemy, ok := sim.edit(world, id, Enemy); ok { ... }`",
		)
	case "parallel", "indexed":
		return fail(
			c,
			x,
			fmt.aprintf("sim.%s goes in the head of a loop", d.name),
			fmt.aprintf("`for row in sim.%s(rows)`", d.name),
		)
	case "parallel_places":
		return fail(
			c,
			x,
			fmt.aprintf("sim.%s goes in the head of a loop", d.name),
			fmt.aprintf("`for i in sim.%s(list)`", d.name),
		)
	case "format":
		return lower_format(c, x)
	case "sort":
		return lower_sort(c, x)
	case "start":
		return lower_start(c, x)
	case "tasks_of":
		return lower_tasks_of(c, x, d)
	case "clone":
		op := deref(lower_expr(c, x.args[0], nil))
		if op.mode == .Invalid do return op
		if is_grid(op.type) {
			result := value_of(op.type, fmt.aprintf("%s.Copy()", op.text))
			join(&result, op)
			result.owned, result.reads = true, true
			return result
		}
		if op.type.elem != nil && holds_storage(op.type.elem) {
			return fail(
				c,
				x,
				fmt.aprintf("what's in this %s has lists of its own, and Odin's copy would share them", op.type.odin),
				"copy each element, with a sim.clone of its list",
			)
		}
		op.mode = .Value
		op.owned = true
		// Purr copies what's put somewhere. Within an array's or a list's literal, say, it would go on being the same
		// one
		return op if c.f.copied == x else keep(c, op, true)
	}
	if attribute(d, "waits") && !c.f.waits {
		return fail(
			c,
			x,
			fmt.aprintf("sim.%s waits, and only a @(task) procedure can", d.name),
			"a timer in a component does for most things",
		)
	}
	bound: map[string]^Type
	params := params_of(c, d, nil)
	given, ok := arguments(c, x, d, params, &bound)
	if !ok do return invalid(c)
	only_asks := d.name == "has" || d.name == "had" || d.name == "get_previous" || d.name == "try_get_previous"
	if c.f.instance != nil && !only_asks {
		for _, t in bound {
			if is_component(t) do append(&c.f.instance.reaches, Reach{t, changes_something(d)})
		}
	}

	result := Operand {
		mode    = .Value,
		owned   = true,
		reads   = true,
		effects = changes_something(d),
	}
	env := Env {
		file  = d.file,
		types = bound,
	}
	texts := make([]string, len(params))
	for &p, i in params {
		if p.typeid_ do continue
		if p.variadic {
			b: strings.Builder
			for a, k in given[i] {
				op := a.op
				if a.spread do return fail(c, a.node, "list the components one by one")
				type := op.type
				if op.mode != .Type {
					op = convert(c, op, nil, a.node)
					if op.mode == .Invalid do return op
					type = op.type // The match takes a copy, lists and all: nothing here is shared with it
					known_zero(c, &op)
				} else {
					op.text = purr_type(c, type)
				}
				if role_of(type) != "component" {
					return fail(
						c,
						a.node,
						fmt.aprintf("a %s isn't a component", type.odin),
						"mark its struct @(component)",
					)
				}
				for prior in given[i][:k] {
					if prior.op.type == type do return fail(c, a.node, fmt.aprintf("an entity has one %s", type.odin))
				}
				fmt.sbprintf(&b, "%s%s", ", " if k > 0 else "", op.text)
				join(&result, op)
			}
			texts[i] = strings.to_string(b)
			continue
		}
		op: Operand
		node: ^ast.Expr = p.default
		if len(given[i]) == 0 {
			if p.default == nil do return fail(c, x, fmt.aprintf("%s needs %s", d.name, p.name))
			// #caller_location is the native side's
			if _, place := p.default.derived_expr.(^ast.Basic_Directive); place do continue
			op = constant_expr(
				c,
				env,
				p.default,
				type_of_expr(c, {env.file, env.types, true}, p.node) if p.node != nil else nil,
			)
		} else {
			op = given[i][0].op
			node = given[i][0].node
		}
		if op.mode == .Invalid do return op
		type := type_of_expr(c, env, p.node) if p.node != nil else nil
		if type != nil && is_invalid(type) do return invalid(c)
		if is_basic(type, .Any) {
			if op.mode == .Type {
				texts[i] = purr_type(c, op.type)
			} else {
				op = convert(c, op, nil, node)
				if op.mode == .Invalid do return op
				known_zero(c, &op)
				texts[i] = op.text
			}
			if role_of(op.type) != "event" {
				return fail(c, node, fmt.aprintf("a %s isn't an event", op.type.odin), "mark its struct @(event)")
			}
			join(&result, op)
			continue
		}
		if type != nil && type.kind == .Pointer {
			if op.type.kind != .Pointer do return fail(c, node, "the place to change goes here: &x")
			if op.type.elem != type.elem {
				return fail(
					c,
					node,
					fmt.aprintf("internal: a %s where a %s goes", op.type.odin, type.odin),
					"please report this",
				)
			}
			if op.local != nil && op.local.kind == .Parameter {
				return fail(c, node, fmt.aprintf("%s can't be changed here", op.local.name))
			}
			result.effects = true
			wrote(c, op.text)
			texts[i] = op.text
			continue
		}
		if type != nil && type.kind == .Slice {
			// It takes a list
			if op.type.kind == .Array || op.type.kind == .Enum_Array {
				op = keep(c, op)
				list, at := temp_name(c), temp_name(c)
				emit(c, "mut List<%s> %s = [];", purr_type(c, type.elem), list)
				emit(
					c,
					"for (int %s = 0; %s < %d; %s++) %s.Add(%s[%s]);",
					at,
					at,
					op.type.count,
					at,
					list,
					op.text,
					at,
				)
				op.text = list
			}
			texts[i] = op.text
			join(&result, op)
			continue
		}
		op = convert(c, op, type, node)
		if op.mode == .Invalid do return op
		// It takes a scene by name alone
		if (d.name == "load_scene" || d.name == "switch_scene") &&
		   role_of(op.type) == "scene" &&
		   !strings.has_prefix(op.text, fmt.tprintf("%s {{", purr_type(c, op.type))) {
			op = keep(c, op)
			b: strings.Builder
			fmt.sbprintf(&b, "%s {{ ", purr_type(c, op.type))
			for f, k in op.type.fields {
				fmt.sbprintf(&b, "%s%s = %s.%s", ", " if k > 0 else "", f.purr, op.text, f.purr)
			}
			strings.write_string(&b, " }")
			op.text = strings.to_string(b)
		}
		known_zero(c, &op)
		texts[i] = op.text
		join(&result, op)
	}
	// Components by type have to be components
	for name, t in bound {
		if (name == "C" && !is_component(t)) ||
		   (name == "S" && role_of(t) != "scene") ||
		   (name == "P" && role_of(t) != "prefab") {
			return fail(
				c,
				x,
				fmt.aprintf(
					"a %s isn't a %s",
					t.odin,
					"component" if name == "C" else "prefab" if name == "P" else "scene",
				),
			)
		}
	}
	// Always the same one
	if d.name == "prefab" {
		result.reads, result.effects = false, false
		has := false
		for f in bound["P"].fields do has |= f.type == bound["C"]
		if !has {
			return fail(
				c,
				x,
				fmt.aprintf("a %s has no %s", bound["P"].odin, bound["C"].odin),
				"the component that all of the choices have is one of the prefab's own fields",
			)
		}
	}
	if d.purr == "Json.Read<{T}>({0})" || d.purr == "Json.Write({0})" {
		seen: map[^Type]bool
		if why, hint := not_json(bound["T"], d.purr == "Json.Write({0})", true, &seen); why != "" {
			return fail(c, x, why, hint)
		}
	}
	lit := proc_lit_of(d)
	results: [dynamic]^Type
	if lit.type.results != nil {
		for f in lit.type.results.list {
			for _ in 0 ..< max(1, len(f.names)) do append(&results, need_type(c, env, f.type))
		}
	}

	values: map[string]string
	text := d.purr
	if d.with != "" {
		name := d.name
		source := d.with
		for n, t in bound {
			source, _ = strings.replace_all(source, fmt.tprintf("{{%s}}", n), purr_type(c, t))
			name = fmt.aprintf("%s_%s", name, identifier(purr_type(c, t)))
		}
		if strings.contains(source, "{fits}") {
			checks: [dynamic]string
			if !cell_checks(c, bound["T"], "got[at]", &checks) {
				return fail(
					c,
					x,
					fmt.aprintf(
						"a grid of %s can't be read back: some bytes would give what it can't hold",
						bound["T"].odin,
					),
					"make its numbers i32",
				)
			}
			source, _ = strings.replace(
				source,
				"{fits}",
				fmt.aprintf("foreach (var at in got) if (%s) return false;", strings.join(checks[:], " || ")) if len(checks) > 0 else "",
				1,
			)
		}
		text, _ = strings.replace(text, "NAME", helper(c, name, source), 1)
	}
	for t, i in texts {
		if t != "" &&
		   !strings.contains(d.purr, fmt.tprintf("{{%d}}", i)) &&
		   !strings.contains(d.purr, fmt.tprintf("{{%d*}}", i)) {
			return fail(c, x, fmt.aprintf("internal: %s loses its %s", d.name, params[i].name), "please report this")
		}
		values[fmt.aprintf("%d", i)] = t
		if t == "" do text, _ = strings.replace_all(text, fmt.tprintf(", {{%d*}}", i), "")
		values[fmt.aprintf("%d*", i)] = t
	}
	for name, t in bound do values[name] = purr_type(c, t)
	if len(results) <= 1 do text = filled(text, values)
	if len(results) == 0 {
		result.mode, result.type, result.text = .None, c.basic[.None], text
		if attribute(d, "waits") do all_may_change(c)
		return result
	}
	result.type = results[len(results) - 1]
	if is_invalid(result.type) do return invalid(c)
	if len(results) == 1 && !strings.contains(d.purr, "{r0}") {
		result.text = text
		if !attribute(d, "waits") do return result
		result = keep(c, result) // What's before it in the statement is worked out before the wait
		all_may_change(c)
		return result
	}
	// The others come out of `out` parameters
	parts := make([]Operand, len(results))
	for t, i in results[:len(results) - 1] {
		name := temp_name(c)
		emit(c, "mut %s %s = %s;", purr_type(c, t), name, zero_text(c, t))
		values[fmt.aprintf("r%d", i)] = name
		parts[i] = {
			mode  = .Value,
			type  = t,
			text  = name,
			owned = true,
		}
	}
	// All of them do, and the call gives nothing
	if strings.contains(d.purr, fmt.tprintf("{{r%d}}", len(results) - 1)) {
		t, name := results[len(results) - 1], temp_name(c)
		emit(c, "mut %s %s = %s;", purr_type(c, t), name, zero_text(c, t))
		values[fmt.aprintf("r%d", len(results) - 1)] = name
		emit(c, "%s;", filled(text, values))
		parts[len(parts) - 1] = {
			mode  = .Value,
			type  = t,
			text  = name,
			owned = true,
		}
		if len(results) > 1 do return {mode = .Tuple, type = tuple_of(c, results[:]), parts = parts}
		result = parts[0]
		return result
	}
	last := temp_name(c)
	emit(c, "var %s = %s;", last, filled(text, values))
	// What isn't there is zeros in Odin, and its initial values in Purr
	if is_basic(result.type, .Bool) {
		for t, i in results[:len(results) - 1] {
			if starts_set(c, t) do emit(c, "if (!%s) %s = %s;", last, parts[i].text, zero_text(c, t))
		}
	}
	parts[len(parts) - 1] = {
		mode = .Value,
		type = result.type,
		text = last,
	}
	return {mode = .Tuple, type = tuple_of(c, results[:]), parts = parts, optional_ok = true}
}

// Cheetah's own procedures don't say what a bare `default` is
@(private = "file")
known_zero :: proc(c: ^Compiler, op: ^Operand) {
	if op.text == "default" do op.text = zero_made(c, op.type)
}

// What's wrong with a cell that was read from bytes: Purr has an int where Odin has something narrower. False when
// nothing can say it
@(private = "file")
cell_checks :: proc(c: ^Compiler, t: ^Type, text: string, checks: ^[dynamic]string) -> bool {
	#partial switch t.kind {
	case .Basic, .Enum:
		b := t.basic if t.kind == .Basic else t.base.basic
		#partial switch b {
		case .I8:
			append(checks, fmt.aprintf("int(%s) < -128 || int(%s) > 127", text, text))
		case .I16:
			append(checks, fmt.aprintf("int(%s) < -32768 || int(%s) > 32767", text, text))
		case .U16:
			append(checks, fmt.aprintf("int(%s) < 0 || int(%s) > 65535", text, text))
		case .U8:
			if t.kind == .Enum do append(checks, fmt.aprintf("int(%s) < 0 || int(%s) > 255", text, text))
		case .U32, .Uint, .U64:
			if t.kind == .Enum {
				append(checks, fmt.aprintf("int(%s) < 0", text))
			} else {
				return b != .U32
			}
		}
	case .Struct:
		if t.decl != nil && t.decl.pkg.api do return true
		for f in t.fields {
			if f.name != "_" do cell_checks(c, f.type, fmt.aprintf("%s.%s", text, f.purr), checks) or_return
		}
	case .Array, .Enum_Array, .Matrix, .Maybe, .Bit_Set, .Union:
		inner: [dynamic]string
		e := t.elem
		if t.kind == .Bit_Set || t.kind == .Union do return false
		if !cell_checks(c, e, "", &inner) || len(inner) > 0 do return false
	}
	return true
}

// Why a type can't be read from JSON, or written as it. What Purr has no type for as Odin has it could come back as
// something that Odin's can't be.
@(private = "file")
not_json :: proc(t: ^Type, write, outermost: bool, seen: ^map[^Type]bool) -> (why, hint: string) {
	if seen[t] do return
	seen[t] = true
	#partial switch t.kind {
	case .Struct:
		if role := role_of(t); role != "" {
			return fmt.aprintf("JSON holds plain structs, and %s is a %s", t.odin, role),
				"copy what it needs into a struct"
		}
		if is_entity(t) || api_named(t, "Player_Id") {
			return fmt.aprintf("JSON can't hold a %s", t.odin), "it means something in this match alone"
		}
		if t.decl != nil && t.decl.pkg.api && !api_named(t, "Set") && !api_named(t, "Color") && !api_named(t, "Rect") {
			return fmt.aprintf("JSON can't hold a %s", t.odin), ""
		}
		for a in t.args {
			if why, hint = not_json(a, write, false, seen); why != "" do return
		}
		if t.decl != nil && t.decl.pkg.api do return
		for f in t.fields {
			if why, hint = not_json(f.type, write, false, seen); why != "" do return
		}
		return
	case .Dynamic, .Array, .Enum_Array, .Maybe:
		if outermost && t.kind != .Dynamic do break
		return not_json(t.elem, write, false, seen)
	case .Map:
		if why, hint = not_json(t.map_key, write, false, seen); why != "" do return
		return not_json(t.elem, write, false, seen)
	case .Enum:
		if outermost do break
		for v in t.values {
			if v.purr != v.name {
				return fmt.aprintf("JSON would call %s.%s %s, a word of Cheetah's own", t.odin, v.name, v.purr),
					"give it another name"
			}
		}
		return
	case .Basic:
		if outermost do break
		#partial switch t.basic {
		case .U64, .Uint:
			return "JSON can't hold a u64", "an i64 holds up to half as much"
		case .I8, .I16, .U16, .U32:
			if !write {
				return fmt.aprintf("JSON could have a number here that a %s can't hold", t.odin),
					"read it as an i32 or an i64, and convert it when you've looked"
			}
		}
		return
	case .Quaternion:
		if !outermost do return
	case .Union:
		return fmt.aprintf("JSON can't hold %s, a union", t.odin), "a struct of Maybes, or an enum beside the values"
	case .Bit_Set:
		return fmt.aprintf("JSON can't hold %s, a bit_set", t.odin), "a list of the enum's values"
	}
	if outermost {
		return fmt.aprintf(
				"JSON is read into a struct, a [dynamic] list, a sim.Set or a map, and written from one: not a %s",
				t.odin,
			),
			"a struct with the value in it"
	}
	return fmt.aprintf("JSON can't hold a %s", t.odin), ""
}

// The template with a text in the place of each `{name}`. What's in those texts stays as it is.
// While a task waits, the match goes on: a pointer into a list of a component may point to nothing afterwards
@(private = "file")
all_may_change :: proc(c: ^Compiler) {
	for scope in c.f.scopes {
		for _, l in scope {
			if l.kind == .Pointer {
				t := l.place.type
				if t != nil && t.kind == .Pointer do t = t.elem
				if lasts(t) do wrote(c, l.place.text)
			}
		}
	}
}

@(private = "file")
filled :: proc(template: string, values: map[string]string) -> string {
	b: strings.Builder
	rest := template
	for {
		open := strings.index_byte(rest, '{')
		if open < 0 do break
		strings.write_string(&b, rest[:open])
		rest = rest[open:]
		if end := strings.index_byte(rest, '}'); end > 0 {
			if text, is := values[rest[1:end]]; is {
				strings.write_string(&b, text)
				rest = rest[end + 1:]
				continue
			}
		}
		strings.write_byte(&b, '{')
		rest = rest[1:]
	}
	strings.write_string(&b, rest)
	return strings.to_string(b)
}

// `#load("level.bin")`: the file's bytes, or its text with `string` after it. The match has it with it wherever it
// runs.
lower_load :: proc(c: ^Compiler, x: ^ast.Call_Expr) -> Operand {
	path := string_literal(x.args[0]) if len(x.args) > 0 else ""
	if path == "" do return fail(c, x, "#load names a file here", "`#load(\"level.bin\")`")
	type := slice_of(c, c.basic[.U8])
	if len(x.args) > 1 {
		type = need_type(c, c.f.env, x.args[1])
		if is_invalid(type) do return invalid(c)
		if !is_string(type) && !(type.kind == .Slice && is_basic(type.elem, .U8)) {
			return fail(
				c,
				x.args[1],
				fmt.aprintf("a simulation can't load a file as %s", type.odin),
				"as []u8, or as string",
			)
		}
	}
	if !filepath.is_abs(path) do path = normal(fmt.tprintf("%s/%s", filepath.dir(c.f.env.file.path), path))
	key := fmt.aprintf("%s %s", type.odin, path)
	name, known := c.loaded[key]
	if !known {
		name = fmt.aprintf("odin_file%d", len(c.loaded) + 1)
		c.loaded[key] = name
		saved := c.out
		c.out = new_chunk(c, 1 << 29, fmt.aprintf("file%08d", len(c.loaded)), x.pos)
		emit(c, "asset %s %s = \"%s\";", purr_type(c, type), name, relative(c.lowered_to, path))
		c.out = saved
	}
	return {mode = .Value, type = type, text = name, reads = true}
}

// From one folder to a file, with '/'
relative :: proc(from, to: string) -> string {
	if from == "" do return to
	text, err := filepath.rel(from, to, context.allocator)
	return normal(text) if err == nil else to
}

// What a loop over sim.parallel_places(list, by, offset) goes through, as Purr writes it, and its places' type
lower_places :: proc(c: ^Compiler, x: ^ast.Call_Expr, group: ^Decl) -> Operand {
	d := group
	if group.kind == .Group {
		name_at := x.expr.pos.offset
		if s, is := ast.unparen_expr(x.expr).derived_expr.(^ast.Selector_Expr); is do name_at = s.field.pos.offset
		d = pick_from_group(c, group, x, name_at)
		if d == nil do return not_clear(c, x, group.name)
	}
	bound: map[string]^Type
	given, ok := arguments(c, x, d, params_of(c, d, nil), &bound, true)
	if !ok do return invalid(c)
	list := given[0][0].op
	list.node = given[0][0].node
	if list.mode == .Place || list.reads do wrote(c, list.text) // By the body, which Purr holds to its own places
	result := Operand {
		mode = .Value,
		type = slice_of(c, c.basic[.I32]),
		text = list.text,
	}
	if d.name != "parallel_list" {
		result.type = slice_of(c, array_of(c, 2 if d.name == "parallel_grid2" else 3, c.basic[.I32]))
	}
	if len(given[1]) > 0 {
		if given[1][0].op.mode != .Constant {
			return fail(
				c,
				given[1][0].node,
				"how many places a block has is known when the game is built",
				"write a number or a constant",
			)
		}
		by := constant_int(c, c.f.env, given[1][0].node)
		if by == nil do return invalid(c)
		if by.? < 1 || by.? > 1 << 20 do return fail(c, given[1][0].node, "a block has at least one place")
		result.text = fmt.aprintf("%s by %d", result.text, by.?)
	}
	if len(given[2]) > 0 {
		offset := convert(c, given[2][0].op, c.basic[.I32], given[2][0].node)
		if offset.mode == .Invalid do return offset
		if len(given[1]) == 0 do result.text = fmt.aprintf("%s by 1", result.text)
		result.text = fmt.aprintf("%s offset %s", result.text, offset.text)
	}
	return result
}

lower_sort :: proc(c: ^Compiler, x: ^ast.Call_Expr) -> Operand {
	list := lower_expr(c, x.args[0], nil)
	if list.mode == .Invalid do return list
	less := lower_expr(c, x.args[1], nil)
	if less.mode != .Proc do return fail(c, x.args[1], "a procedure by its name goes here")
	t := deref(list).type.elem
	params := params_of(c, less.decl, nil)
	bound: map[string]^Type
	for &p in params do p.type = type_of_expr(c, {file = less.decl.file}, p.node)
	inst := instance(c, less.decl, params, bound, x.pos)
	if inst == nil do return invalid(c)
	if inst.effects do return fail(c, x.args[1], "what orders a list can't change anything")
	_ = t
	a, b := temp_name(c), temp_name(c)
	wrote(c, list.text)
	emit(c, "%s.Sort(%s, %s) {{ return %s(%s, %s); }}", list.text, a, b, inst.name, a, b)
	return {mode = .None, type = c.basic[.None]}
}

lower_tasks_of :: proc(c: ^Compiler, x: ^ast.Call_Expr, d: ^Decl) -> Operand {
	entity, task: ^ast.Expr
	for a, i in x.args {
		value, name := a, "entity" if i == 0 else "task"
		if fv, named := a.derived_expr.(^ast.Field_Value); named {
			value = fv.value
			if id, is := fv.field.derived_expr.(^ast.Ident); is do name = id.name
		}
		if name == "entity" {
			entity = value
		} else {
			task = value
		}
	}
	op := convert(c, lower_expr(c, entity, nil), type_of_decl(c, c.sim.scope["Entity"]), entity)
	if op.mode == .Invalid do return op
	callee := lower_expr(c, task, nil)
	if callee.mode == .Invalid do return callee
	if callee.mode != .Proc || !attribute(callee.decl, "task") {
		return fail(c, task, "a procedure marked @(task) goes here")
	}
	counts := d.name == "count_tasks_of"
	name := fmt.aprintf("odin_%s_%s", "count" if counts else "cancel", global_name(c, callee.decl))
	known := false
	for q in c.task_asks do known |= q.name == name
	if !known do append(&c.task_asks, Task_Ask{callee.decl, counts, name, x.pos})
	op.text = fmt.aprintf("%s(%s)", name, op.text)
	op.mode = .Value
	op.reads, op.owned = true, true
	op.effects = !counts
	op.type = c.basic[.I32]
	if !counts do op.mode, op.type = .None, c.basic[.None]
	return op
}

// Only when everything is translated is it known what became of each task: one for each kind of rows and types it's
// started with
finish_task_asks :: proc(c: ^Compiler) {
	for q in c.task_asks {
		names: [dynamic]string
		for _, inst in c.instances {
			if inst.decl == q.task do append(&names, inst.name)
		}
		if len(names) == 0 {
			error_at(c, q.pos, fmt.aprintf("nothing starts %s, so there's none of its tasks", q.task.name))
			continue
		}
		sort_strings(names[:])
		b: strings.Builder
		fmt.sbprintf(&b, "%s %s(Entity entity)\n{{\n", "int" if q.counts else "void", q.name)
		if q.counts {
			for n, i in names do fmt.sbprintf(&b, "%sTask.Count(entity, %s)", "    return " if i == 0 else " + ", n)
		} else {
			for n, i in names do fmt.sbprintf(&b, "%s    Task.CancelAll(entity, %s)", ";\n" if i > 0 else "", n)
		}
		strings.write_string(&b, ";\n}")
		c.helpers[q.name] = strings.to_string(b)
	}
}

lower_start :: proc(c: ^Compiler, x: ^ast.Call_Expr) -> Operand {
	task: ^ast.Expr
	rest: [dynamic]^ast.Expr
	for a, i in x.args {
		value, name := a, ""
		if fv, named := a.derived_expr.(^ast.Field_Value); named {
			value = fv.value
			if id, is := fv.field.derived_expr.(^ast.Ident); is do name = id.name
		}
		if name == "task" || name == "" && i == 0 {
			task = value
			continue
		}
		append(&rest, a)
	}
	if task == nil do return fail(c, x, "a procedure marked @(task) goes here")
	callee := lower_expr(c, task, nil)
	if callee.mode == .Invalid do return callee
	if callee.mode != .Proc || !attribute(callee.decl, "task") {
		return fail(c, task, "a procedure marked @(task) goes here")
	}
	params := params_of(c, callee.decl, nil)
	// sim.start calls the task's parameters a, b, c...
	for &a in rest {
		if fv, named := a.derived_expr.(^ast.Field_Value); named {
			id, _ := fv.field.derived_expr.(^ast.Ident)
			at := int(id.name[0] - 'a') if id != nil && len(id.name) == 1 else -1
			if at < 0 || at >= len(params) do return fail(c, a, "the task doesn't take this")
			if params[at].name == "" || params[at].name == "_" {
				return fail(c, a, "the task's parameter needs a name for this", "give them in order")
			}
			again := new_clone(fv^)
			again.derived, again.derived_expr = again, again
			again.field = ident_named(params[at].name, fv.field)
			a = again
		}
	}
	inner := x^
	inner.args = rest[:]
	bound: map[string]^Type
	given, ok := arguments(c, &inner, callee.decl, params, &bound)
	if !ok do return invalid(c)
	op := call_instance(c, x, callee.decl, params, given, bound)
	if op.mode == .Invalid do return op
	op.mode = .Value
	op.type = type_of_decl(c, c.sim.scope["Task"])
	op.effects = true
	return op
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

// ------------------------------------------------------------------------------------------ Odin's built-in procedures

lower_builtin :: proc(c: ^Compiler, x: ^ast.Call_Expr, name: string, hint: ^Type) -> Operand {
	none := Operand {
		mode = .None,
		type = c.basic[.None],
	}
	// `&list`, and the list itself
	place :: proc(c: ^Compiler, e: ^ast.Expr) -> Operand {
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
	integer :: proc(c: ^Compiler, e: ^ast.Expr) -> (string, Operand) {
		op := lower_expr(c, e, c.basic[.Int])
		if op.mode != .Constant || is_untyped(op.type) {
			op = convert(c, op, c.basic[.Int] if is_untyped(op.type) else nil, e)
		}
		if op.mode == .Invalid do return "", op
		return index_text(c, op), op
	}
	n := len(x.args)
	if bad := given_location(x, name); bad != nil {
		return fail(
			c,
			bad,
			"a simulation's list procedures and checks take no source location: Odin would work this out",
			"leave it out",
		)
	}
	switch name {
	case "len", "cap":
		if name == "cap" do return fail(c, x, "a match's lists have no capacity to ask for")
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
	case "append", "append_elem", "append_elems":
		list := place(c, x.args[0])
		if list.mode == .Invalid do return list
		if list.type.kind != .Dynamic do return fail(c, x.args[0], "only a [dynamic] list grows")
		if x.ellipsis.kind == .Ellipsis {
			c.f.pin += 1
			from := deref(lower_expr(c, x.args[n - 1], nil))
			c.f.pin -= 1
			if from.mode == .Tuple do from = convert(c, from, nil, x.args[n - 1])
			if from.mode == .Invalid do return from
			if n != 2 do return fail(c, x, "append one list at a time")
			one := from
			one.type = from.type.elem
			if !may_copy(c, one, x.args[n - 1]) do return invalid(c)
			if moved(c, list, x) do return invalid(c)
			wrote(c, list.text)
			if from.mode != .Place && !settled(from) || strings.has_prefix(from.text, "[") || from.text == "default" {
				from = keep(c, from)
			}
			count, i := temp_name(c), temp_name(c)
			emit(
				c,
				"var %s = %s;",
				count,
				fmt.aprintf("%s.count", from.text) if from.type.kind != .Array else fmt.aprintf("%d", from.type.count),
			)
			emit(
				c,
				"for (mut int %s = 0; %s < %s; %s += 1) %s.Add(%s);",
				i,
				i,
				count,
				i,
				list.text,
				element_text(c, from, i),
			)
			return none
		}
		if n == 3 && name != "append_elems" && is_location(x.args[2], list.type.elem) {
			return fail(
				c,
				x.args[2],
				TAKEN_AS_LOCATION,
				fmt.aprintf("write its type, `%s{{}}`, or append one at a time", list.type.elem.odin),
			)
		}
		pending := make([]Pending, n - 1)
		for a, i in x.args[1:] do pending[i] = {a, list.type.elem, true}
		ops := lower_list(c, pending)
		for &op, i in ops {
			op = convert(c, op, list.type.elem, x.args[i + 1])
			if op.mode == .Invalid do return op
			if !may_copy(c, op, x.args[i + 1]) do return invalid(c)
		}
		// All of them are worked out before the first goes in
		if n > 2 {
			for &op in ops {
				if !settled(op) do op = keep(c, op)
			}
		}
		if moved(c, list, x) do return invalid(c)
		wrote(c, list.text)
		for op in ops do emit(c, "%s.Add(%s);", list.text, op.text)
		return none
	case "clear":
		list := place(c, x.args[0])
		if list.mode == .Invalid do return list
		if moved(c, list, x) do return invalid(c)
		wrote(c, list.text)
		emit(c, "%s.Clear();", list.text)
		return none
	case "resize":
		list := place(c, x.args[0])
		if list.mode == .Invalid do return list
		text, op := integer(c, x.args[1])
		if op.mode == .Invalid do return op
		if moved(c, list, x) do return invalid(c)
		wrote(c, list.text)
		emit(c, "%s.Resize(%s);", list.text, text)
		return none
	case "reserve":
		list := place(c, x.args[0])
		if list.mode == .Invalid do return list
		if moved(c, list, x) do return invalid(c)
		wrote(c, list.text)
		for a in x.args[1:] {
			if !is_allocator(a) {
				_, op := integer(c, a)
				if op.mode == .Invalid do return op
				discard(c, op)
			}
		}
		return none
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
		return none // Cheetah frees it
	case "make":
		t := need_type(c, c.f.env, x.args[0])
		if is_invalid(t) do return invalid(c)
		result := Operand {
			mode  = .Value,
			type  = t,
			text  = "[]",
			owned = true,
		}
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
		once(c, ops)
		// How much room there is first is Cheetah's own to say
		for op, i in ops {
			if i != length do discard(c, op)
		}
		if length >= 0 {
			if text := index_text(c, ops[length]); text != "0" {
				made := temp_name(c)
				emit(c, "mut %s %s = [];", purr_type(c, t), made)
				emit(c, "%s.Resize(%s);", made, text)
				result.text = made
			}
		}
		return result
	case "ordered_remove", "unordered_remove":
		list := place(c, x.args[0])
		if list.mode == .Invalid do return list
		text, op := integer(c, x.args[1])
		if op.mode == .Invalid do return op
		if moved(c, list, x) do return invalid(c)
		wrote(c, list.text)
		if name == "ordered_remove" {
			emit(c, "%s.RemoveAt(%s);", list.text, text)
			return none
		}
		i, last := temp_name(c), temp_name(c)
		emit(c, "var %s = %s;", i, text)
		emit(c, "var %s = %s.count - 1;", last, list.text)
		emit(c, "if (%s != %s) %s[%s] = %s[%s];", i, last, list.text, i, list.text, last)
		emit(c, "%s.RemoveAt(%s);", list.text, last)
		return none
	case "inject_at":
		list := place(c, x.args[0])
		if list.mode == .Invalid do return list
		if n != 3 do return fail(c, x, "put one in at a time")
		text, op := integer(c, x.args[1])
		if op.mode == .Invalid do return op
		mark := len(c.out.lines)
		value := lower_as(c, x.args[2], list.type.elem)
		if value.mode == .Invalid do return value
		if len(c.out.lines) > mark && !settled(op) do return fail(c, x.args[2], "work this out in a statement before")
		if !may_copy(c, value, x.args[2]) do return invalid(c)
		if moved(c, list, x) do return invalid(c)
		wrote(c, list.text)
		emit(c, "%s.Insert(%s, %s);", list.text, text, value.text)
		return none
	case "pop", "pop_front", "pop_safe", "pop_front_safe":
		list := place(c, x.args[0])
		if list.mode == .Invalid do return list
		front, safe := strings.contains(name, "front"), strings.has_suffix(name, "safe")
		if moved(c, list, x) do return invalid(c)
		wrote(c, list.text)
		value := temp_name(c)
		at := "0" if front else fmt.aprintf("%s.count - 1", list.text)
		ok := ""
		if safe {
			ok = temp_name(c)
			emit(c, "var %s = %s.count > 0;", ok, list.text)
		}
		emit(c, "%s %s = %s[%s];", declares(c, list.type.elem), value, list.text, at)
		emit(c, "%s%s.RemoveAt(%s);", fmt.aprintf("if (%s) ", ok) if safe else "", list.text, at)
		one := Operand {
			mode  = .Value,
			type  = list.type.elem,
			text  = value,
			owned = true,
		}
		if !safe do return one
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
	case "delete_key":
		m := place(c, x.args[0])
		if m.mode == .Invalid do return m
		if m.type.kind != .Map do return fail(c, x.args[0], "a map goes here")
		key := lower_as(c, x.args[1], m.type.map_key)
		if key.mode == .Invalid do return key
		if moved(c, m, x) do return invalid(c)
		wrote(c, m.text)
		emit(c, "%s.Remove(%s);", m.text, key.text)
		return none
	case "min", "max", "abs", "clamp":
		return lower_min_max(c, x, name, hint)
	case "card":
		op := deref(lower_expr(c, x.args[0], nil))
		if op.mode == .Invalid do return op
		if op.mode == .Type || op.type.kind != .Bit_Set do return fail(c, x, "a bit_set goes here")
		h := helper(
			c,
			"count_bits",
			"int NAME(long bits, int most)\n{\n    mut int n = 0;\n    for (mut int i = 0; i < most; i += 1) if ((bits & (1L << i)) != 0L) n += 1;\n    return n;\n}",
		)
		result := narrow(c, fmt.aprintf("%s(long(%s), %d)", h, op.text, 64 if wide_set(op.type) else 32))
		join(&result, op)
		return result
	case "assert", "ensure", "panic":
		cond := Operand {
			mode  = .Constant,
			type  = c.basic[.Untyped_Bool],
			value = false,
			text  = "false",
		}
		at := 0
		if name != "panic" {
			cond = lower_as(c, x.args[0], c.basic[.Bool])
			at = 1
		}
		if cond.mode == .Invalid do return cond
		message := `""`
		if n > at {
			m := lower_as(c, x.args[at], c.basic[.String])
			if m.mode == .Invalid do return m
			message = m.text
		}
		emit(c, "Debug.Assert(%s, %s);", cond.text, message)
		return none
	case "swizzle":
		v := deref(lower_expr(c, x.args[0], nil))
		if v.mode == .Invalid do return v
		if !is_vector(v.type) || n > 5 do return fail(c, x, "only a vector of 2 to 4 numbers can be rearranged")
		b: strings.Builder
		for a in x.args[1:] {
			k := constant_int(c, c.f.env, a)
			if k == nil do return invalid(c)
			strings.write_rune(&b, AXES[int(k.?)])
		}
		return member(c, v, strings.to_string(b), x)
	case "quaternion":
		parts := [4]string{"0.0", "0.0", "0.0", "0.0"}
		result := value_of(type_of_expr(c, c.f.env, ident_named("quaternion128", x)), "")
		if hint != nil && hint.kind == .Quaternion do result.type = hint
		pending := make([]Pending, n)
		for a, i in x.args {
			fv, named := a.derived_expr.(^ast.Field_Value)
			if !named do return fail(c, a, "write quaternion(x = ..., y = ..., z = ..., w = ...)")
			pending[i] = {fv.value, c.basic[.F32], false}
		}
		// As big as its parts say, and with constants alone the biggest
		if hint == nil || hint.kind != .Quaternion {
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
		once(c, ops)
		for a, i in x.args {
			fv := a.derived_expr.(^ast.Field_Value)
			id, _ := fv.field.derived_expr.(^ast.Ident)
			k := strings.index("xyzw", id.name if id != nil && len(id.name) == 1 else "?")
			if id != nil && id.name == "real" do k = 3
			if id != nil && id.name == "imag" do k = 0
			if id != nil && id.name == "jmag" do k = 1
			if id != nil && id.name == "kmag" do k = 2
			if k < 0 do return fail(c, a, "a quaternion has x, y, z and w")
			parts[k] = ops[i].text
			join(&result, ops[i])
		}
		result.text = fmt.aprintf("quaternion(%s)", strings.join(parts[:], ", "))
		return result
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

lower_min_max :: proc(c: ^Compiler, x: ^ast.Call_Expr, name: string, hint: ^Type) -> Operand {
	own := bent(c, ..x.args) if len(x.args) > 1 || name == "abs" else nil
	if own != nil && hint != nil && hint != own {
		for a in x.args {
			if bends_by_shift(c, a) {
				return fail(
					c,
					a,
					"what type Odin shifts this in isn't clear",
					"give the number in it a type: int(1) << n",
				)
			}
		}
	}
	op := lower_least(c, x, name, own if own != nil else hint)
	if own == nil ||
	   hint == nil ||
	   op.mode != .Value ||
	   hint == op.type ||
	   hint.kind != .Basic ||
	   op.type.kind != .Basic ||
	   !is_number(hint) {
		return op
	}
	// Bare numbers are worked with as the ints or f64s they'd be alone, and what comes of it goes to the type it's for
	op.text, op.type, op.narrow = number_cast(c, op.type, hint, op.text), hint, ""
	return op
}

@(private = "file")
lower_least :: proc(c: ^Compiler, x: ^ast.Call_Expr, name: string, hint: ^Type) -> Operand {
	n := len(x.args)
	if n == 1 && name != "abs" {
		t := type_of_expr(c, c.f.env, x.args[0])
		if t != nil && !is_invalid(t) {
			if t.kind == .Enum {
				low, high := enum_range(t)
				return literal(c, low if name == "min" else high, t, x)
			}
			if is_basic(t, .F32) do return literal(c, f64(max(f32)) if name == "max" else f64(min(f32)), t, x)
			if is_basic(t, .F64) do return literal(c, max(f64) if name == "max" else min(f64), t, x)
			if is_integer(t) {
				low, high := integer_range(t.basic)
				return literal(c, low if name == "min" else high, t, x)
			}
		}
		return fail(c, x, fmt.aprintf("%s takes two numbers or more here", name))
	}
	hint := hint
	// It takes the type of the others
	for a in x.args {
		if bends(c, a) || is_implicit(a) {
			for other in x.args {
				if t := quiet_type(c, other); !bends(c, other) && !is_implicit(other) && t != nil && !is_untyped(t) {
					hint = t
				}
			}
			break
		}
	}
	pending := make([]Pending, n)
	for a, i in x.args do pending[i] = {a, hint, false}
	ops := lower_list(c, pending)
	type: ^Type
	constants, special := true, false
	for &op, i in ops {
		if op.mode == .Tuple do op = convert(c, op, nil, x.args[i])
		special |= op.mode == .Constant && is_special(op.value)
		if op.mode == .Invalid do return op
		constants &= op.mode == .Constant
		if !is_untyped(op.type) do type = op.type
	}
	if type == nil {
		type = ops[0].type
		for op in ops do type = wider_untyped(c, type, op.type)
	}
	if constants && is_string(type) && (name == "min" || name == "max") {
		best, _ := ops[0].value.(string)
		for op in ops {
			s, is := op.value.(string)
			if !is do return fail(c, x, "this isn't a text")
			if s < best if name == "min" else s > best do best = s
		}
		return constant(type, best) if is_untyped(type) else literal(c, best, type, x)
	}
	if constants && special {
		return fail(
			c,
			x,
			fmt.aprintf("this can't be worked out when the game is built: Odin's %s has rules of its own here", name),
			"put one of them in a variable first",
		)
	}
	if constants {
		whole := type.kind == .Basic && is_integer(type) || is_basic(type, .Untyped_Rune) || type.kind == .Enum
		if whole {
			v := make([]i128, n)
			for op, i in ops {
				k, ok := whole_of(op.value)
				if !ok do return fail(c, x.args[i], "this isn't a whole number")
				v[i] = k
			}
			r := v[0]
			switch name {
			case "min":
				for k in v do r = min(r, k)
			case "max":
				for k in v do r = max(r, k)
			case "abs":
				r = abs(r)
			case "clamp":
				r = v[1] if v[0] < v[1] else min(v[0], v[2])
			}
			return constant(type, r) if is_untyped(type) else literal(c, r, type, x)
		}
		// The one of them that it is, as it is: a `$F: f32` stays the fraction that was given
		v := make([]Value, n)
		for op, i in ops do v[i] = op.value if is_untyped(type) else rounded(op.value, type, op.type)
		best := v[0]
		// Two exact ones are compared exactly, and others as f64s; of those that are the same then it's the last one
		less :: proc(a, b: Value) -> bool {
			_, one := a.(Exact)
			_, two := b.(Exact)
			return(
				exact_compare(exact_of(a), exact_of(b)) < 0 if one && two else exact_f64(exact_of(a)) < exact_f64(exact_of(b)) \
			)
		}
		switch name {
		case "min":
			for o in v[1:] {
				if !less(best, o) do best = o
			}
		case "max":
			for o in v[1:] {
				if !less(o, best) do best = o
			}
		case "abs":
			if less(best, i128(0)) do best, _ = exact_op(exact_of(i128(0)), exact_of(best), .Sub)
			if !is_untyped(type) do return literal(c, best, type, x) // Rounded here, once
		case "clamp":
			// Odin has it so, whichever end is the greater, and otherwise where they aren't constants
			if less(best, v[1]) {
				best = v[1]
			} else if less(v[2], best) {
				best = v[2]
			}
		}
		return constant(type, exact_of(best) if is_untyped(type) else best)
	}
	// By their numbers
	if type.kind == .Enum && name != "abs" {
		result := value_of(type, "")
		texts := make([]string, n)
		for &op, i in ops {
			op = convert(c, op, type, x.args[i])
			if op.mode == .Invalid do return op
			join(&result, op)
		}
		if result.effects && own_order(name, ops) {
			return fail(c, x, "Odin works these out in an order of its own", "work them out in statements before")
		}
		once(c, ops)
		for op, i in ops {
			texts[i] = fmt.aprintf("int(%s)", op.text)
			join(&result, op)
		}
		text := texts[0]
		if name == "clamp" {
			text = fmt.aprintf("Math.Min(Math.Max(%s, %s), %s)", texts[0], texts[1], texts[2])
		} else {
			for t in texts[1:] do text = fmt.aprintf("%s(%s, %s)", least(c, c.basic[.I32], name), text, t)
		}
		result.text = fmt.aprintf("%s(%s)", purr_type(c, type), text)
		return result
	}
	if type.kind != .Basic || !is_number(type) {
		return fail(
			c,
			x,
			fmt.aprintf("%s takes numbers", name),
			"sim.min, sim.max, sim.abs and sim.clamp take vectors too",
		)
	}
	if is_unsigned64(type) do return fail(c, x, fmt.aprintf("a simulation has no %s of u64", name))
	result := value_of(type, "")
	for &op, i in ops {
		op = convert(c, op, type, x.args[i])
		if op.mode == .Invalid do return op
		join(&result, op)
	}
	if result.effects && own_order(name, ops) {
		return fail(c, x, "Odin works these out in an order of its own", "work them out in statements before")
	}
	small := is_basic(type, .U8) || is_basic(type, .Rune)
	// A list's length and the like stay in an int
	all_narrow := type.basic == .Int && name != "abs"
	texts := make([]string, n)
	for op, i in ops {
		texts[i] = op.text
		all_narrow &= op.narrow != "" || op.mode == .Constant && fits_i32(op)
	}
	if all_narrow {
		for op, i in ops do texts[i] = op.narrow if op.narrow != "" else integer_text(op.value.(i128), false)
	}
	text: string
	switch name {
	case "abs":
		text = fmt.aprintf("Math.Abs(%s)", texts[0])
	case "clamp":
		// As Odin has it, whichever end is the greater
		text = fmt.aprintf(
			"%s(%s(%s, %s), %s)",
			least(c, type, "min"),
			least(c, type, "max"),
			texts[0],
			texts[1],
			texts[2],
		)
	case:
		f := least(c, type, name)
		text = texts[0]
		for t in texts[1:] do text = fmt.aprintf("%s(%s, %s)", f, text, t)
	}
	if small {
		text = number_cast(c, c.basic[.I32], type, text)
	} else if name == "abs" {
		text = wrap(type, text)
	}
	if all_narrow {
		op := narrow(c, text)
		op.effects, op.reads = result.effects, result.reads
		return op
	}
	result.text = text
	return result
}

// Two of a min or max, and the three of a clamp, are worked out in whatever order the C++ compiler that Odin was built
// with has for arguments: backwards on Windows. Three and more of a min go one after another
@(private = "file")
own_order :: proc(name: string, ops: []Operand) -> bool {
	if name != "clamp" && len(ops) != 2 do return false
	changing := 0
	for op in ops {
		if !settled(op) do changing += 1
	}
	return changing > 1
}

// Odin's min and max: of two that are equal, 0 and -0, the first; and what isn't a number loses to what is
@(private = "file")
least :: proc(c: ^Compiler, type: ^Type, name: string) -> string {
	if !is_float(type) do return "Math.Min" if name == "min" else "Math.Max"
	p := purr_type(c, type)
	return helper(
		c,
		fmt.aprintf("%s_%s", name, p),
		fmt.aprintf(
			"%s NAME(%s a, %s b)\n{{\n    return a %s b || a != a ? b : a;\n}}",
			p,
			p,
			p,
			">" if name == "min" else "<",
		),
	)
}

fits_i32 :: proc(op: Operand) -> bool {
	n, ok := op.value.(i128)
	return ok && n >= i128(min(i32)) && n <= i128(max(i32))
}
