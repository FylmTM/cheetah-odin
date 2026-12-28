// The procedures of `sim` that aren't a call in Purr, or aren't one with the same arguments; and #load.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:path/filepath"
import "core:slice"
import "core:strings"

lower_clone :: proc(c: ^Compiler, x: ^ast.Call_Expr) -> Operand {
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
	// Purr copies what's put somewhere. Within an array's or a list's literal, say, it would go on being the same one
	return op if c.f.copied == x else keep(c, op, true)
}

// `list.Sort(a, b) { return less(a, b); }`
lower_sort :: proc(c: ^Compiler, x: ^ast.Call_Expr) -> Operand {
	list := lower_expr(c, x.args[0], nil)
	if list.mode == .Invalid do return list
	less := lower_expr(c, x.args[1], nil)
	if less.mode != .Proc do return fail(c, x.args[1], "a procedure by its name goes here")
	params := params_of(c, less.decl, nil)
	bound: map[string]^Type
	for &p in params do p.type = type_of_expr(c, {file = less.decl.file}, p.node)
	inst := instance(c, less.decl, params, bound, x.pos)
	if inst == nil do return invalid(c)
	if inst.effects do return fail(c, x.args[1], "what orders a list can't change anything")
	a, b := temp_name(c), temp_name(c)
	wrote(c, list.text)
	emit(c, "%s.Sort(%s, %s) {{ return %s(%s, %s); }}", list.text, a, b, inst.name, a, b)
	return {mode = .None, type = c.basic[.None]}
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

// `#load("level.bin")`: the file's bytes, or its text with `string` after it. The match has it with it wherever it
// runs. Purr's source reads a copy beside itself, which `write_source` makes: a path to the file can have signs in it that
// Purr takes for others, and Cheetah 0.54.0 finds none that's shorter than the folder it starts from.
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
		emit(c, "asset %s %s = \"%s\";", purr_type(c, type), name, name)
		c.out = saved
	}
	return {mode = .Value, type = type, text = name, reads = true}
}

// sim.start(patrol, a, b): in Purr the task is called like any other procedure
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

// ---------------------------------------------------------------------------------------------- the tasks of an entity

// sim.count_tasks(entity, task) or cancel_tasks. They go through every Purr function that the task became
Task_Ask :: struct {
	task:   ^Decl,
	counts: bool,
	name:   string,
	pos:    Pos,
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
	for ask in c.task_asks do known |= ask.name == name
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
		slice.sort(names[:])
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
