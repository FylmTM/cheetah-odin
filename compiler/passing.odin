// What a call passes: each argument as Purr's own procedure takes it, and what the call gives back.
//
// Odin passes a pointer, a slice and a list by their address, and Purr passes values, places to change and copies that
// are put back afterwards. The two are the same as long as nothing else leads to what's passed, so everything that
// could tell them apart is an error here.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:slice"
import "core:strings"

// One call while its arguments are put together
@(private = "file")
Call :: struct {
	node:    ^ast.Node,
	decl:    ^Decl,
	params:  []Param, // Filled in here with what each stands for in this instance
	given:   [][dynamic]Argument, // By parameter
	env:     Env,
	texts:   [dynamic]string, // The arguments in Purr
	result:  Operand,
	changed: [dynamic]Changed_Argument,
	read:    [dynamic]Read_Argument,
	rows:    [dynamic]Row_Component,
	world:   bool, // It gets the World, by which it can get at any component
	back:    [dynamic][2]string, // Copies, and the elements they're put back into
}

// An argument that the procedure can change
@(private = "file")
Changed_Argument :: struct {
	text:   string,
	type:   ^Type,
	node:   ^ast.Node,
	reads:  bool, // It never does change it
	copied: bool, // A copy of it goes in, and is put back
}

// An argument that goes in as what it is now
@(private = "file")
Read_Argument :: struct {
	text:  string, // The place it's read from
	type:  ^Type,
	slice: ^ast.Node, // Written here when it's a slice, which Odin gives by its address
}

// A component that a row or a query leads to
@(private = "file")
Row_Component :: struct {
	type: ^Type,
	node: ^ast.Node,
}

SHOWN_IN_ODIN :: "Odin shows a change through the one in the other, and here one is of a copy: copy it into a variable, pass that, and put it back"
OLD_IN_PURR :: "Odin's slice shows the change, and here the procedure gets the list as it was: give it a sim.clone of the list"

call_instance :: proc(
	c: ^Compiler,
	x: ^ast.Node,
	d: ^Decl,
	params: []Param,
	given: [][dynamic]Argument,
	bound: map[string]^Type,
) -> Operand {
	call := Call {
		node = x,
		decl = d,
		params = params,
		given = given,
		env = {file = d.file, types = bound},
		result = {mode = .Value, owned = true},
	}
	keep_before_copies(c, given)
	for i in 0 ..< len(params) {
		if !params[i].typeid_ && !pass(c, &call, i) do return invalid(c)
	}
	if !check_ways(c, &call) do return invalid(c)
	inst := instance(c, d, params, bound, x.pos)
	if inst == nil do return invalid(c)
	if call.world do ask_of_world(c, &call, inst)
	if c.f.instance != nil do append(&c.f.instance.calls, inst)
	for q in call.changed {
		if !q.reads {
			wrote(c, q.text)
			append(&c.f.whole, q.text)
		}
	}
	call.result.effects |= inst.effects
	call.result.reads = true
	text := fmt.aprintf("%s(%s)", inst.name, strings.join(call.texts[:], ", "))
	return give_result(c, inst, text, call.result, call.back[:])
}

// An element that's changed goes in as a copy, which is taken once the others are worked out
@(private = "file")
keep_before_copies :: proc(c: ^Compiler, given: [][dynamic]Argument) {
	copied, effects := false, false
	for args in given {
		for a in args {
			copied |= by_copy(a.op) && a.op.type != nil && (a.op.type.kind == .Pointer || a.op.sliced)
			effects |= a.op.effects
		}
	}
	if !copied || !effects do return
	for args in given {
		for &a in args {
			if !settled(a.op) && !(a.op.mode == .Place && a.op.sliced) do a.op = keep(c, a.op)
		}
	}
}

// Adds what goes into the parameter `i`. False after an error
pass :: proc(c: ^Compiler, call: ^Call, i: int) -> bool {
	p := &call.params[i]
	d := call.decl
	p.type = type_of_expr(c, call.env, p.node)
	// From its default alone
	if p.type == nil && p.node == nil && p.default != nil {
		p.type = default_type(c, constant_expr(c, call.env, p.default, nil).type)
	}
	if p.type == nil {
		fail(c, call.node, fmt.aprintf("what %s's %s is of isn't clear here", d.name, p.name))
		return false
	}
	if is_invalid(p.type) do return false
	args := call.given[i]
	if p.variadic do return pass_variadic(c, call, p, args[:])
	op: Operand
	node: ^ast.Expr = p.default
	if len(args) > 0 {
		op, node = args[0].op, args[0].node
	} else if p.default != nil {
		op = constant_expr(c, call.env, p.default, p.type)
		if op.mode == .Invalid do return false
	} else {
		fail(c, call.node, fmt.aprintf("%s needs %s", d.name, p.name))
		return false
	}
	if op.type != nil && api_named(deref(op).type, "World") do call.world = true
	if op.mode == .Query || op.mode == .Row {
		for f in op.row.fields {
			if f.kind == .Component do append(&call.rows, Row_Component{f.component, node})
		}
		if op.mode == .Row && op.row.type == p.type || op.mode == .Query && p.type.kind == .Slice {
			return pass_rows(c, call, p, op, node)
		}
	}
	#partial switch p.type.kind {
	case .Proc:
		return pass_procedure(c, p, op, node)
	case .Slice:
		return pass_slice(c, call, i, op, node)
	case .Pointer:
		return pass_pointer(c, call, i, op, node)
	}
	origin := op.origin
	p.itself = op.itself && op.type == p.type
	if !p.itself do op = convert(c, op, p.type, node) if !p.any_int else cast_to(c, op, p.type, node)
	if op.mode == .Invalid do return false
	if op.type.kind != .Basic && op.type.kind != .Enum && (origin != "" || !settled(op)) {
		append(&call.read, Read_Argument{origin if origin != "" else op.text, op.type, nil})
	}
	append(&call.texts, op.text)
	join(&call.result, op)
	return true
}

// `..T`: a list of them, or `..list` as it is
@(private = "file")
pass_variadic :: proc(c: ^Compiler, call: ^Call, p: ^Param, args: []Argument) -> bool {
	if len(args) == 1 && args[0].spread {
		p.of = args[0].op.type
		read_slice(call, args[0].op, args[0].node)
	} else {
		texts := make([]string, len(args))
		for a, k in args {
			op := convert(c, a.op, p.type, a.node)
			if op.mode == .Invalid do return false
			texts[k] = op.text
			join(&call.result, op)
		}
		p.of = dynamic_of(c, p.type)
		append(&call.texts, fmt.aprintf("[%s]", strings.join(texts, ", ")))
	}
	p.type = slice_of(c, p.type)
	return true
}

// A query whole, or one of its rows: Purr takes that as its fields
@(private = "file")
pass_rows :: proc(c: ^Compiler, call: ^Call, p: ^Param, op: Operand, node: ^ast.Node) -> bool {
	p.row = op.row
	if op.local != nil {
		for &used in op.local.asked do used = true
	}
	if op.mode == .Query {
		if op.row.type != p.type.elem {
			fail(c, node, "these are the rows of another query")
			return false
		}
		append(&call.texts, op.text)
		return true
	}
	for f, k in op.row.fields {
		if row_part(c, f) == "" do continue
		if op.split != nil {
			append(&call.texts, op.split[k])
		} else {
			append(&call.texts, fmt.aprintf("%s.%s", op.text, "entity" if f.kind == .Entity else f.field.purr))
		}
	}
	call.result.reads = true
	return true
}

// Nothing goes in: the instance is made for the procedure it's given
@(private = "file")
pass_procedure :: proc(c: ^Compiler, p: ^Param, op: Operand, node: ^ast.Node) -> bool {
	if op.mode != .Proc {
		fail(
			c,
			node,
			"a procedure by its name goes here",
			"a match can't keep a choice of procedures in a value: a switch chooses one",
		)
		return false
	}
	if op.decl.pkg.api {
		fail(c, node, "one of the simulation's own procedures goes here")
		return false
	}
	p.proc_ = op.decl
	return true
}

// The list itself when the procedure writes through the slice, else what's in it now
@(private = "file")
pass_slice :: proc(c: ^Compiler, call: ^Call, i: int, op: Operand, node: ^ast.Expr) -> bool {
	op, p := op, &call.params[i]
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
		wrong_type(c, node, op.type, p.type)
		return false
	}
	p.of = op.type
	p.changes = writes_through(c, call.decl, i, given_procs(call.params, call.given))
	if !p.changes {
		join(&call.result, op)
		read_slice(call, op, node)
		return true
	}
	if op.mode != .Place {
		fail(c, node, fmt.aprintf("%s changes this, and it isn't a variable", call.decl.name))
		return false
	}
	return pass_place(
		c,
		call,
		op,
		{text = op.text, type = op.type, node = node, copied = by_copy(op)},
		"pass the list once, and which elements of it",
	)
}

@(private = "file")
read_slice :: proc(call: ^Call, op: Operand, node: ^ast.Node) {
	if op.origin != "" || !settled(op) {
		append(&call.read, Read_Argument{op.origin if op.origin != "" else op.text, op.type, node})
	}
	append(&call.texts, op.text)
}

@(private = "file")
pass_pointer :: proc(c: ^Compiler, call: ^Call, i: int, op: Operand, node: ^ast.Expr) -> bool {
	op, p := op, &call.params[i]
	if op.mode == .Nil {
		convert(c, op, p.type, node) // Says why not
		return false
	}
	if op.type.kind != .Pointer {
		wrong_type(c, node, op.type, p.type)
		return false
	}
	if op.type.elem != p.type.elem {
		op = convert(c, deref(op), p.type.elem, node)
		if op.mode == .Invalid do return false
	}
	if op.local != nil && op.local.kind == .Pointer && op.local.read_only {
		fail(c, node, "this can only be read here")
		return false
	}
	p.itself = op.itself
	return pass_place(c, call, op, {
			text   = op.text,
			type   = deref(op).type,
			node   = node,
			reads  = only_reads(c, call.decl, i),
			copied = by_copy(op),
		}, "Cheetah has to know which of the two a change is of")
}

@(private = "file")
pass_place :: proc(c: ^Compiler, call: ^Call, op: Operand, argument: Changed_Argument, note: string) -> bool {
	text := changed_place(c, op, argument.node, &call.back) or_return
	for q in call.changed {
		if overlap(q.text, op.text) {
			fail(
				c,
				argument.node,
				"this and another argument can be the same variable, and the call changes both",
				note,
			)
			return false
		}
	}
	append(&call.changed, argument)
	append(&call.texts, text)
	call.result.effects = true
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
	if op.lane.type != nil {
		fail(c, node, "a vector's number at a place known only later can't be passed to change")
		return "", false
	}
	if !by_copy(op) do return op.text, true
	name := temp_name(c)
	emit(c, "mut %s %s = %s;", local_type(c, deref(op).type), name, op.text)
	append(back, [2]string{name, op.text})
	return name, true
}

wrong_type :: proc(c: ^Compiler, node: ^ast.Node, given, wanted: ^Type) {
	fail(c, node, fmt.aprintf("internal: a %s where a %s goes", given.odin, wanted.odin), "please report this")
}

// ------------------------------------------------------------------------------------------- two ways to one variable

// Whether no argument that's changed could show in another one. False after an error
@(private = "file")
check_ways :: proc(c: ^Compiler, call: ^Call) -> bool {
	for r in call.read {
		for q in call.changed {
			if overlap(r.text, q.text) {
				fail(
					c,
					q.node,
					"this call changes a variable that another argument gives it whole",
					"copy it into a variable first: a slice would show the change in Odin, and here it goes in as it was",
				)
				return false
			}
		}
	}
	for p in call.changed {
		if !p.copied do continue
		_, of := handle_of(c, p.text)
		if of == nil do continue
		for q in call.changed {
			if q.node != p.node && leads_to(c, q, p.text, p.type) {
				fail(c, q.node, "this and another argument can be the same variable, by two ways to it", SHOWN_IN_ODIN)
				return false
			}
		}
		for w in call.rows {
			if related(of, w.type) {
				fail(
					c,
					w.node,
					fmt.aprintf("this leads to a %s too, which another argument can be a part of", w.type.odin),
					SHOWN_IN_ODIN,
				)
				return false
			}
		}
	}
	for r in call.read {
		if r.slice == nil do continue
		for q in call.changed {
			if !q.reads && leads_to(c, q, r.text, r.type) {
				fail(
					c,
					r.slice,
					"another argument can lead to this list too, and the call changes that one",
					OLD_IN_PURR,
				)
				return false
			}
		}
	}
	return true
}

// Whether `changed` can be what's at `place` or a part of it, or the other way round, though it's by another pointer
@(private = "file")
leads_to :: proc(c: ^Compiler, changed: Changed_Argument, place: string, type: ^Type) -> bool {
	root, of := handle_of(c, place)
	other, its := handle_of(c, changed.text)
	if of == nil || its == nil || other == root || !related(of, its) do return false
	if of == its && !overlap(place[len(root):], changed.text[len(other):]) do return false
	return holds_type(changed.type, type) || changed.copied && holds_type(type, changed.type)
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
		if slice.contains(seen[:], t) do return false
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
	return search(t, inner, &seen)
}

// A part of a `type` was given to `by` as it is now, along with the World, by which it can get the same one. Whether it
// does is known when every procedure is lowered
World_Way :: struct {
	by:    ^Instance,
	type:  ^Type,
	pos:   Pos,
	name:  string,
	slice: bool, // It only reads this, or else it's a copy that's put back
}

@(private = "file")
ask_of_world :: proc(c: ^Compiler, call: ^Call, inst: ^Instance) {
	for p in call.changed {
		if p.copied {
			if _, of := handle_of(c, p.text); of != nil {
				append(&c.world_ways, World_Way{inst, of, p.node.pos, call.decl.name, false})
			}
		}
	}
	for r in call.read {
		if r.slice != nil {
			if _, of := handle_of(c, r.text); of != nil {
				append(&c.world_ways, World_Way{inst, of, r.slice.pos, call.decl.name, true})
			}
		}
	}
}

check_world_ways :: proc(c: ^Compiler) {
	for way in c.world_ways {
		// It and all it calls
		all: [dynamic]^Instance
		append(&all, way.by)
		search: for i := 0; i < len(all); i += 1 {
			for t in all[i].reaches {
				if related(way.type, t.type) && (t.changes || !way.slice) {
					error_at(
						c,
						way.pos,
						fmt.aprintf(
							"%s gets a %s from the World, and this can be a part of the same one",
							way.name,
							t.type.odin,
						),
						OLD_IN_PURR if way.slice else SHOWN_IN_ODIN,
					)
					break search
				}
			}
			for next in all[i].calls {
				if !slice.contains(all[:], next) do append(&all, next)
			}
		}
	}
}

// ------------------------------------------------------------------------------------------------------ what it gives

@(private = "file")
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
