// Calls of the `sim` package's procedures, and of a Purr package's.
//
// Each has its Purr in its `purr` attribute, a template with `{0}` for its first argument and `{T}` for a type, so a new
// one needs nothing here. The few that aren't a call in Purr either are in api_special.odin.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

@(private = "file")
Api_Call :: struct {
	node:   ^ast.Call_Expr,
	decl:   ^Decl,
	params: []Param,
	given:  [][dynamic]Argument, // By parameter
	bound:  map[string]^Type,
	env:    Env,
	texts:  []string, // The arguments in Purr, by parameter; "" for one that Purr isn't given
	result: Operand,
}

lower_api_call :: proc(c: ^Compiler, x: ^ast.Call_Expr, d: ^Decl) -> Operand {
	if d.purr == "" do return fail(c, x, fmt.aprintf("%s.%s has no meaning in a match", d.pkg.name, d.name))
	switch d.purr {
	case "edit":
		return fail(
			c,
			x,
			"sim.edit goes in the head of an `if`",
			"`if enemy, ok := sim.edit(world, id, Enemy); ok { ... }`",
		)
	case "parallel", "indexed", "parallel_places":
		return fail(
			c,
			x,
			fmt.aprintf("sim.%s goes in the head of a loop", d.name),
			fmt.aprintf(
				"`for i in sim.%s(list)`" if d.purr == "parallel_places" else "`for row in sim.%s(rows)`",
				d.name,
			),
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
		return lower_clone(c, x)
	}
	if attribute(d, "waits") && !c.f.waits {
		return fail(
			c,
			x,
			fmt.aprintf("sim.%s waits, and only a @(task) procedure can", d.name),
			"a timer in a component does for most things",
		)
	}
	params := params_of(c, d, nil)
	bound: map[string]^Type
	given, ok := arguments(c, x, d, params, &bound)
	if !ok do return invalid(c)
	only_asks := d.name == "has" || d.name == "had" || d.name == "get_previous" || d.name == "try_get_previous"
	if c.f.instance != nil && !only_asks {
		for _, t in bound {
			if is_component(t) do append(&c.f.instance.reaches, Reach{t, changes_something(d)})
		}
	}
	call := Api_Call {
		node = x,
		decl = d,
		params = params,
		given = given,
		bound = bound,
		env = {file = d.file, types = bound},
		texts = make([]string, len(params)),
		result = {mode = .Value, owned = true, reads = true, effects = changes_something(d)},
	}
	for i in 0 ..< len(params) {
		if !params[i].typeid_ && !api_argument(c, &call, i) do return invalid(c)
	}
	if !check_api_types(c, &call) do return invalid(c)
	template: string
	template, ok = api_template(c, &call)
	if !ok do return invalid(c)
	return api_results(c, &call, template)
}

// Works out what goes in the place of `{i}`. False after an error
@(private = "file")
api_argument :: proc(c: ^Compiler, call: ^Api_Call, i: int) -> bool {
	d, p := call.decl, call.params[i]
	if p.variadic do return api_components(c, call, i)
	op: Operand
	node: ^ast.Expr = p.default
	if len(call.given[i]) > 0 {
		op, node = call.given[i][0].op, call.given[i][0].node
	} else if p.default != nil {
		// #caller_location is the native side's
		if _, place := p.default.derived_expr.(^ast.Basic_Directive); place do return true
		hint := type_of_expr(c, {call.env.file, call.env.types, true}, p.node) if p.node != nil else nil
		op = constant_expr(c, call.env, p.default, hint)
	} else {
		fail(c, call.node, fmt.aprintf("%s needs %s", d.name, p.name))
		return false
	}
	if op.mode == .Invalid do return false
	type := type_of_expr(c, call.env, p.node) if p.node != nil else nil
	if type != nil && is_invalid(type) do return false
	if is_basic(type, .Any) {
		op = made_or_type(c, op, node)
		if op.mode == .Invalid do return false
		if role_of(op.type) != "event" {
			fail(c, node, fmt.aprintf("a %s isn't an event", op.type.odin), "mark its struct @(event)")
			return false
		}
		call.texts[i] = op.text
		join(&call.result, op)
		return true
	}
	if type != nil && type.kind == .Pointer {
		if op.type.kind != .Pointer {
			fail(c, node, "the place to change goes here: &x")
			return false
		}
		if op.type.elem != type.elem {
			wrong_type(c, node, op.type, type)
			return false
		}
		if op.local != nil && op.local.kind == .Parameter {
			fail(c, node, fmt.aprintf("%s can't be changed here", op.local.name))
			return false
		}
		call.result.effects = true
		wrote(c, op.text)
		call.texts[i] = op.text
		return true
	}
	if type != nil && type.kind == .Slice {
		if op.type.kind == .Array || op.type.kind == .Enum_Array do op.text = list_of_array(c, op)
	} else {
		op = convert(c, op, type, node)
		if op.mode == .Invalid do return false
		// It takes a scene by name alone
		if (d.name == "load_scene" || d.name == "switch_scene") &&
		   role_of(op.type) == "scene" &&
		   !strings.has_prefix(op.text, fmt.tprintf("%s {{", purr_type(c, op.type))) {
			op = keep(c, op)
			op.text = struct_from(c, op.type, op.text)
		}
		op.text = known_zero(c, op)
	}
	call.texts[i] = op.text
	join(&call.result, op)
	return true
}

// `..any`: components, each by its value or by its type for one with its initial values
@(private = "file")
api_components :: proc(c: ^Compiler, call: ^Api_Call, i: int) -> bool {
	given := call.given[i][:]
	texts := make([]string, len(given))
	for a, k in given {
		if a.spread {
			fail(c, a.node, "list the components one by one")
			return false
		}
		op := made_or_type(c, a.op, a.node) // The match takes a copy, lists and all: nothing here is shared with it
		if op.mode == .Invalid do return false
		if role_of(op.type) != "component" {
			fail(c, a.node, fmt.aprintf("a %s isn't a component", op.type.odin), "mark its struct @(component)")
			return false
		}
		for prior in given[:k] {
			if prior.op.type == op.type {
				fail(c, a.node, fmt.aprintf("an entity has one %s", op.type.odin))
				return false
			}
		}
		texts[k] = op.text
		join(&call.result, op)
	}
	call.texts[i] = strings.join(texts, ", ")
	return true
}

// What goes where Cheetah takes a component or an event: a value of it, or its type alone
@(private = "file")
made_or_type :: proc(c: ^Compiler, op: Operand, node: ^ast.Node) -> Operand {
	op := op
	if op.mode == .Type {
		op.text = purr_type(c, op.type)
		return op
	}
	op = convert(c, op, nil, node)
	if op.mode != .Invalid do op.text = known_zero(c, op)
	return op
}

// Cheetah's own procedures don't say what a bare `default` is
@(private = "file")
known_zero :: proc(c: ^Compiler, op: Operand) -> string {
	return zero_made(c, op.type) if op.text == "default" else op.text
}

// A list with an array's elements, for a procedure of Cheetah's that takes one
@(private = "file")
list_of_array :: proc(c: ^Compiler, op: Operand) -> string {
	array := keep(c, op)
	list, at := temp_name(c), temp_name(c)
	emit(c, "mut List<%s> %s = [];", purr_type(c, op.type.elem), list)
	emit(c, "for (int %s = 0; %s < %d; %s++) %s.Add(%s[%s]);", at, at, op.type.count, at, list, array.text, at)
	return list
}

// What the types in the place of `$C`, `$S` and `$P` have to be, and what JSON can hold
@(private = "file")
check_api_types :: proc(c: ^Compiler, call: ^Api_Call) -> bool {
	for name, t in call.bound {
		wanted := ""
		switch name {
		case "C":
			if !is_component(t) do wanted = "component"
		case "S":
			if role_of(t) != "scene" do wanted = "scene"
		case "P":
			if role_of(t) != "prefab" do wanted = "prefab"
		}
		if wanted != "" {
			fail(c, call.node, fmt.aprintf("a %s isn't a %s", t.odin, wanted))
			return false
		}
	}
	if call.decl.name == "prefab" {
		call.result.reads, call.result.effects = false, false // It's always the same one
		prefab, component := call.bound["P"], call.bound["C"]
		has := false
		for f in prefab.fields do has |= f.type == component
		if !has {
			fail(
				c,
				call.node,
				fmt.aprintf("a %s has no %s", prefab.odin, component.odin),
				"the component that all of the choices have is one of the prefab's own fields",
			)
			return false
		}
	}
	reads, writes := call.decl.purr == "Json.Read<{T}>({0})", call.decl.purr == "Json.Write({0})"
	if reads || writes {
		if why, note := not_json(call.bound["T"], writes); why != "" {
			fail(c, call.node, why, note)
			return false
		}
	}
	return true
}

// The procedure's Purr with what's the same for each call of it with these types: only the arguments and the results
// are still to go in
@(private = "file")
api_template :: proc(c: ^Compiler, call: ^Api_Call) -> (text: string, ok: bool) {
	d := call.decl
	text = d.purr
	if d.with != "" {
		name, source := d.name, d.with
		for n, t in call.bound {
			source, _ = strings.replace_all(source, fmt.tprintf("{{%s}}", n), purr_type(c, t))
			name = fmt.aprintf("%s_%s", name, identifier(purr_type(c, t)))
		}
		if strings.contains(source, "{fits}") {
			checks: [dynamic]string
			if !cell_checks(c, call.bound["T"], "got[at]", &checks) {
				fail(
					c,
					call.node,
					fmt.aprintf(
						"a grid of %s can't be read back: some bytes would give what it can't hold",
						call.bound["T"].odin,
					),
					"make its numbers i32",
				)
				return
			}
			fits := ""
			if len(checks) > 0 {
				fits = fmt.aprintf("foreach (var at in got) if (%s) return false;", strings.join(checks[:], " || "))
			}
			source, _ = strings.replace(source, "{fits}", fits, 1)
		}
		text, _ = strings.replace(text, "NAME", helper(c, name, source), 1)
	}
	for t, i in call.texts {
		if t == "" {
			text, _ = strings.replace_all(text, fmt.tprintf(", {{%d*}}", i), "")
		} else if !strings.contains(d.purr, fmt.tprintf("{{%d}}", i)) &&
		   !strings.contains(d.purr, fmt.tprintf("{{%d*}}", i)) {
			fail(
				c,
				call.node,
				fmt.aprintf("internal: %s loses its %s", d.name, call.params[i].name),
				"please report this",
			)
			return
		}
	}
	return text, true
}

// The call itself, and what it gives: one value, or several of which all but the last come out of `out` parameters.
// When a template has a place for the last one too, the call gives nothing
@(private = "file")
api_results :: proc(c: ^Compiler, call: ^Api_Call, template: string) -> Operand {
	d, result := call.decl, call.result
	values: map[string]string
	for t, i in call.texts {
		values[fmt.aprintf("%d", i)] = t
		values[fmt.aprintf("%d*", i)] = t // One that's left out together with its comma
	}
	for name, t in call.bound do values[name] = purr_type(c, t)
	types: [dynamic]^Type
	if list := proc_lit_of(d).type.results; list != nil {
		for f in list.list {
			for _ in 0 ..< max(1, len(f.names)) do append(&types, need_type(c, call.env, f.type))
		}
	}
	waits := attribute(d, "waits")
	if len(types) == 0 {
		result.mode, result.type, result.text = .None, c.basic[.None], filled(template, values)
		if waits do all_may_change(c)
		return result
	}
	last := len(types) - 1
	result.type = types[last]
	if is_invalid(result.type) do return invalid(c)
	all_out := strings.contains(d.purr, fmt.tprintf("{{r%d}}", last))
	if last == 0 && !all_out {
		result.text = filled(template, values)
		if !waits do return result
		result = keep(c, result) // What's before it in the statement is worked out before the wait
		all_may_change(c)
		return result
	}
	parts := make([]Operand, len(types))
	for t, i in types {
		name := temp_name(c)
		parts[i] = {
			mode  = .Value,
			type  = t,
			text  = name,
			owned = true,
		}
		if i == last && !all_out do break
		emit(c, "mut %s %s = %s;", purr_type(c, t), name, zero_text(c, t))
		values[fmt.aprintf("r%d", i)] = name
	}
	text := filled(template, values)
	if all_out {
		emit(c, "%s;", text)
		if len(types) == 1 do return parts[0]
		return {mode = .Tuple, type = tuple_of(c, types[:]), parts = parts}
	}
	emit(c, "var %s = %s;", parts[last].text, text)
	parts[last].owned = false
	// What isn't there is zeros in Odin, and its initial values in Purr
	if is_basic(result.type, .Bool) {
		for part in parts[:last] {
			if starts_set(c, part.type) {
				emit(c, "if (!%s) %s = %s;", parts[last].text, part.text, zero_text(c, part.type))
			}
		}
	}
	return {mode = .Tuple, type = tuple_of(c, types[:]), parts = parts, optional_ok = true}
}

// The template with a text in the place of each `{name}`. What's in those texts stays as it is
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

// While a task waits, the match goes on: a pointer into a list of a component may point to nothing afterwards
@(private = "file")
all_may_change :: proc(c: ^Compiler) {
	for scope in c.f.scopes {
		for _, l in scope {
			if l.kind == .Pointer {
				t := l.place.type
				if t != nil && t.kind == .Pointer do t = t.elem
				if outlasts_wait(t) do wrote(c, l.place.text)
			}
		}
	}
}
