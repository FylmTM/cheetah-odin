// Types as Purr declares them, with their fields, attributes and initial values.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

// ------------------------------------------------------------------------------------------------------ initial values

// `@(initial) PLAYER :: Player{hp = 100}`: what a component or a singleton begins with where nothing else is said
initial_of :: proc(c: ^Compiler, t: ^Type) -> ^Decl {
	if t.decl == nil do return nil
	// What a package of Cheetah's begins its own with, of whatever kind
	if t.decl.pkg.api {
		if t.decl.pkg.initial == nil {
			t.decl.pkg.initial = make(map[string]^Decl)
			for _, d in t.decl.pkg.scope {
				if attribute(d, "initial") {
					if lit := initial_literal(d); lit != nil {
						if of := decl_of(c, d.file, lit.type); of != nil do t.decl.pkg.initial[of.name] = d
					}
				}
			}
		}
		return t.decl.pkg.initial[t.decl.name]
	}
	if role_of(t) == "" do return nil
	read_initial_values(c)
	return c.initial[t]
}

// Finds them all, the first time that it's called: when a type needs its own, or at the end if none did
read_initial_values :: proc(c: ^Compiler) {
	if c.initial_read do return
	c.initial_read = true
	for d in declarations(c) {
		if !attribute(d, "initial") do continue
		of := initial_type(c, d)
		if of == nil || role_of(of) == "" {
			error_at(
				c,
				d.ident.pos,
				"initial values are of a component, a singleton, an event, an input, a prefab or a scene",
				"`@(initial) PLAYER :: Player{health = 100}`",
			)
			continue
		}
		if other, twice := c.initial[of]; twice {
			error_at(c, d.ident.pos, fmt.aprintf("%s has its initial values from %s already", of.odin, other.name))
			continue
		}
		c.initial[of] = d
	}
}

// Whether Purr's `default` of it isn't Odin's zeros. One of the game's own that holds such a type says the zeros
// itself, where it's declared.
starts_set :: proc(c: ^Compiler, t: ^Type) -> bool {
	if t.kind != .Struct || t.decl == nil do return false
	if initial_of(c, t) != nil do return true
	if t.decl.pkg.api {
		for f in t.fields {
			if starts_set(c, f.type) do return true
		}
	}
	return false
}

initial_type :: proc(c: ^Compiler, d: ^Decl) -> ^Type {
	if d.node.type != nil do return type_of_expr(c, {file = d.file}, d.node.type)
	if lit := initial_literal(d); lit != nil && lit.type != nil do return type_of_expr(c, {file = d.file}, lit.type)
	return nil
}

initial_literal :: proc(d: ^Decl) -> ^ast.Comp_Lit {
	if d == nil || d.value == nil do return nil
	lit, _ := ast.unparen_expr(d.value).derived_expr.(^ast.Comp_Lit)
	return lit
}

// The value written for one field of a type's initial values
initial_field :: proc(c: ^Compiler, d: ^Decl, t: ^Type, name: string) -> ^ast.Expr {
	lit := initial_literal(d)
	if lit == nil do return nil
	for e, i in lit.elems {
		if fv, named := e.derived_expr.(^ast.Field_Value); named {
			if id, ok := fv.field.derived_expr.(^ast.Ident); ok && id.name == name do return fv.value
		} else if i < len(t.fields) && t.fields[i].name == name {
			return e
		}
	}
	return nil
}

// ------------------------------------------------------------------------------------------------------ types in Purr

// Its name in Purr. The first time, its declaration is written.
declared_type :: proc(c: ^Compiler, t: ^Type, itself := false) -> string {
	// Its values, by themselves
	if !itself && own_singleton(t) {
		if name, known := c.singles[t]; known do return name
		if has_grid(t) {
			error_at(
				c,
				c.out.pos,
				fmt.aprintf("%s has a grid, and can't be copied whole", t.odin),
				"`it^ = {...}` puts new values in it, and any other struct of the fields you need can be kept",
			)
		}
		name := unique(c, fmt.aprintf("%s_values", declared_type(c, t, true)))
		c.singles[t] = name
		saved_out, saved_f := c.out, c.f
		defer {
			c.out = saved_out
			c.f = saved_f
		}
		f := Function {
			env = {file = t.from},
		}
		c.f = &f
		c.out = new_chunk(c, t.decl.order, name, t.decl.ident.pos)
		emit(c, "struct %s", name)
		open(c)
		declare_fields(c, t, "values")
		close(c)
		return name
	}
	if t.name != "" do return t.name
	order := t.decl.order if t.decl != nil else 1 << 29
	pos := t.decl.ident.pos if t.decl != nil else (t.node.pos if t.node != nil else Pos{})
	#partial switch t.kind {
	case .Tuple:
		parts := make([]string, len(t.results))
		for r, i in t.results do parts[i] = identifier(short_type(c, r))
		t.name = unique(c, fmt.aprintf("odin_%s", strings.join(parts, "_")))
	case .Union, .Struct, .Enum:
		if t.decl != nil {
			t.name = global_name(c, t.decl)
			if len(t.args) > 0 {
				b: strings.Builder
				strings.write_string(&b, t.name)
				for a in t.args do fmt.sbprintf(&b, "_%s", identifier(short_type(c, a)))
				t.name = unique(c, strings.to_string(b))
			}
			if role_of(t) == "input" {
				c.inputs[t] = t.name
				t.name = unique(c, fmt.aprintf("%s_values", t.name))
			}
		} else {
			c.anonymous += 1
			t.name = unique(
				c,
				fmt.aprintf(
					"odin_%s%d",
					"enum" if t.kind == .Enum else "struct" if t.kind == .Struct else "union",
					c.anonymous,
				),
			)
		}
	}
	append(&c.declared, t)
	saved_out, saved_f := c.out, c.f
	defer {
		c.out = saved_out
		c.f = saved_f
	}
	f := Function {
		env = {file = t.from},
	}
	c.f = &f
	c.out = new_chunk(c, order, t.name, pos)
	#partial switch t.kind {
	case .Tuple:
		emit(c, "struct %s", t.name)
		open(c)
		for r, i in t.results do emit(c, "%s r%d;", purr_type(c, r), i)
		close(c)
	case .Union:
		emit(c, "struct %s", t.name)
		open(c)
		// Views see the values as they are when it changes, and not on their way from another type's
		emit(c, "[Kind] int tag;")
		for r, i in t.results {
			emit(
				c,
				"%s v%d%s;",
				purr_type(c, r),
				i + 1,
				fmt.aprintf(" = %s", zero_text(c, r)) if starts_set(c, r) else "",
			)
		}
		close(c)
	case .Enum:
		emit(c, "enum %s", t.name)
		open(c)
		next: i128
		for v in t.values {
			if v.value == next {
				emit(c, "%s,", v.purr)
			} else {
				emit(c, "%s = %s,", v.purr, integer_text(v.value, false))
			}
			next = v.value + 1
		}
		close(c)
	case .Struct:
		role := role_of(t)
		if is_row_struct(t) {
			error_at(c, pos, "a query's row is only a query's", "a parameter `rows: []Row` of a system asks for them")
			return t.name
		}
		if role == "prefab" {
			emit(c, "prefab %s", t.name)
			open(c)
			declare_contents(c, t, initial_literal(initial_of(c, t)))
			close(c)
			return t.name
		}
		word := "struct" if role == "" || role == "input" else role
		if role == "" && is_record(t) {
			role = "data"
			word = "data"
		}
		prefix := ""
		if role == "component" && attribute(t.decl, "sparse") do prefix = "[Sparse] "
		if role == "event" && attribute(t.decl, "shown") {
			prefix = "[Shown] "
			if f := t.fields;
			   len(f) < 2 ||
			   f[0].name != "self" ||
			   !api_named(f[0].type, "Entity") ||
			   f[1].name != "line" ||
			   f[1].type.odin != "i32" {
				error_at(
					c,
					pos,
					"a shown event starts with `self: sim.Entity, line: i32`",
					"the same two mean the same event, whatever its other fields say after a correction",
				)
				return t.name
			}
		}
		if role == "scene" {
			if v, ok := t.decl.attributes["number"]; ok {
				if n := constant_int(c, {file = t.decl.file}, v); n != nil {
					prefix = fmt.aprintf("[SceneNumber(%d)] ", n.?)
				}
			}
		}
		emit(c, "%s%s %s", prefix, word, t.name)
		open(c)
		declare_fields(c, t, role if role != "input" else "values")
		close(c)
	}
	return t.name
}

// A name for something at the top of the Purr file, that no function already has for something of its own
unique :: proc(c: ^Compiler, name: string) -> string {
	name := name
	for c.taken[name] || c.inside[name] do name = fmt.aprintf("%s_", name)
	c.taken[name] = true
	return name
}

FIELD_TAGS :: "it can say position, rotation, snap, result, required, json=name; an input's, or a plain struct's for a command, clamp=-1..1, min=0, max=5; an input's absolute, once"

declare_fields :: proc(c: ^Compiler, t: ^Type, role: string) {
	initial := initial_of(c, t) if role != "" else nil
	if initial != nil && initial_literal(initial) == nil {
		error_at(
			c,
			initial.ident.pos,
			"initial values are written as a literal",
			"`@(initial) PLAYER :: Player{health = 100}`",
		)
	}
	for f in t.fields {
		value := initial_field(c, initial, t, f.name) if initial != nil else nil
		declare_field(c, t, f, role, value, initial.file if initial != nil else nil)
	}
	if initial != nil {
		if lit := initial_literal(initial); lit != nil {
			for e in lit.elems {
				if fv, named := e.derived_expr.(^ast.Field_Value); named {
					if id, ok := fv.field.derived_expr.(^ast.Ident); ok {
						if path, found := find_field(t, id.name); found && len(path) > 1 {
							error_at(
								c,
								fv.pos,
								fmt.aprintf("%s is a field of %s", id.name, path[0].name),
								fmt.aprintf("write %s = {{%s = ...}}", path[0].name, id.name),
							)
						} else if field := with_axis(t, id.name); !found && field != "" {
							error_at(
								c,
								fv.pos,
								fmt.aprintf("%s is a part of %s", id.name, field),
								fmt.aprintf("write %s = {{...}}", field),
							)
						}
					}
				}
			}
		}
	}
}

declare_field :: proc(c: ^Compiler, t: ^Type, f: Field, role: string, given: ^ast.Expr, file: ^Source_File) {
	if f.name == "_" do return
	c.out.pos = f.pos
	if f.type.kind == .Pointer {
		error_at(c, f.pos, "a simulation can't keep a pointer", "keep an Entity or an index")
		return
	}
	if role == "data" {
		if holds_storage(f.type) {
			error_at(
				c,
				f.pos,
				"a record can't hold a [dynamic] list or a map",
				"a struct with slices in it is a constant: []T",
			)
			return
		}
		if f.type.kind == .Union {
			error_at(c, f.pos, "a record can't hold a union", "a bool beside the value says whether it's there")
			return
		}
	} else if f.type.kind == .Slice {
		error_at(c, f.pos, "a simulation can't keep a slice", "keep a [dynamic] list")
		return
	} else if has_slices(f.type) {
		error_at(
			c,
			f.pos,
			fmt.aprintf("a %s has slices in it, and is a constant's alone", f.type.odin),
			"keep which one it is: an index or an enum of its table",
		)
		return
	}
	if f.type.kind == .Proc {
		error_at(c, f.pos, "a simulation can't keep a procedure", "keep an enum, and a switch calls the right one")
		return
	}
	if api_named(f.type, "World") || api_named(f.type, "Devices") {
		error_at(c, f.pos, fmt.aprintf("a %s can't be kept", f.type.odin))
		return
	}
	if inner := role_of(f.type);
	   inner == "singleton" || inner == "scene" || inner == "prefab" || inner == "component" && role == "scene" {
		error_at(
			c,
			f.pos,
			fmt.aprintf("a %s can't be a field", inner),
			"a scene's @(on) procedure for sim.Early_Spawned spawns what is in it" if role == "scene" else "",
		)
		return
	}
	value := ""
	if given != nil {
		op := constant_as(c, constant_expr(c, {file = file}, given, f.type), f.type, given)
		if op.mode == .Invalid do return
		if op.reads || op.effects {
			error_at(c, given.pos, "an initial value is known when the game is built")
			return
		}
		value = fmt.aprintf(" = %s", op.text)
	} else if starts_set(c, f.type) {
		value = fmt.aprintf(" = %s", zero_text(c, f.type))
	}
	emit(c, "%s%s %s%s;", field_attributes(c, f, role), purr_type(c, f.type), f.purr, value)
}

field_attributes :: proc(c: ^Compiler, f: Field, role: string) -> string {
	tag, has := tag_value(f.tag, "purr")
	if role == "values" do return ""
	b: strings.Builder
	// As Odin has it
	if role == "" && f.purr != f.name && !strings.contains(tag, "json=") do fmt.sbprintf(&b, "[Json(\"%s\")] ", f.name)
	if !has do return strings.to_string(b)
	for part in strings.split(tag, ",") {
		word := strings.trim_space(part)
		key, value := word, ""
		if at := strings.index_byte(word, '='); at >= 0 {
			key = word[:at]
			value = word[at + 1:]
		}
		input := role == "input"
		// A plain struct can be in an input or a command, and there what comes in is put into the range
		ranged := input || role == ""
		// A number as Purr has it for the field's own type
		number :: proc(c: ^Compiler, f: Field, written: string) -> string {
			text := strings.trim_space(written)
			v, whole := parse_integer(strings.trim_prefix(text, "-"))
			if len(strings.trim_left(text, "-_")) == 0 {
				error_at(c, f.pos, "a number is missing in this tag", FIELD_TAGS)
				return "0"
			}
			t := f.type
			for t.kind == .Array || t.kind == .Dynamic || t.kind == .Enum_Array do t = t.elem
			if !whole || is_float(t) {
				x, ok := bound(text)
				if !ok {
					error_at(c, f.pos, fmt.aprintf("%s isn't a number", text))
					return "0"
				}
				return float_text(exact_f64(x), true) if is_basic(t, .F64) else float_text(f64(exact_f32(x)), false)
			}
			return integer_text(-v if text[0] == '-' else v, false)
		}
		if key == "clamp" || key == "min" || key == "max" {
			t := f.type
			for t.kind == .Array || t.kind == .Dynamic || t.kind == .Enum_Array || t.kind == .Maybe do t = t.elem
			if is_unsigned64(t) {
				error_at(
					c,
					f.pos,
					fmt.aprintf(
						"Cheetah holds a %s as a signed number, and would take the biggest ones for the smallest",
						t.odin,
					),
					"check it where it's used, or make it an i64 or a u32",
				)
				continue
			}
		}
		ok := true
		switch key {
		case "position":
			strings.write_string(&b, "[Position] ")
			ok = value == "" && !input
		case "rotation":
			strings.write_string(&b, "[Rotation] ")
			ok = value == "" && !input
		case "snap":
			strings.write_string(&b, "[Snap] ")
			ok = value == "" && !input
		case "result":
			strings.write_string(&b, "[MatchResult] ")
			ok = value == "" && role == "singleton"
		case "required":
			strings.write_string(&b, "[SceneRequired] ")
			ok = value == "" && (is_entity(f.type) || f.type.kind == .Maybe && is_entity(f.type.elem))
		case "json":
			fmt.sbprintf(&b, "[Json(\"%s\")] ", value)
			ok = value != ""
		case "clamp":
			at := strings.index(value, "..")
			ok = ranged && at > 0
			if ok && above(value[:at], value[at + 2:]) {
				error_at(c, f.pos, fmt.aprintf("nothing is between %s and %s", value[:at], value[at + 2:]))
			}
			if ok do fmt.sbprintf(&b, "[Clamp(%s, %s)] ", number(c, f, value[:at]), number(c, f, value[at + 2:]))
		case "min":
			fmt.sbprintf(&b, "[Min(%s)] ", number(c, f, value))
			ok = ranged
		case "max":
			fmt.sbprintf(&b, "[Max(%s)] ", number(c, f, value))
			ok = ranged
		case "absolute":
			strings.write_string(&b, "[Absolute] ")
			ok = value == "" && input
		case "once":
			strings.write_string(&b, "[DontExtrapolate] ")
			ok = value == "" && input
		case:
			ok = false
		}
		if value == "" && len(word) > len(key) && key != "min" && key != "max" do ok = false // `once=`
		if !ok do error_at(c, f.pos, fmt.aprintf("`%s` says nothing to the match about this field", word), FIELD_TAGS)
	}
	return strings.to_string(b)
}

// Each field of a prefab is a component it has, and a prefab in a field is an entity under it
@(private = "file")
declare_contents :: proc(c: ^Compiler, t: ^Type, values: ^ast.Comp_Lit) {
	file := source_of(c, values.pos) if values != nil else t.from
	for f, i in t.fields {
		c.out.pos = f.pos
		value: ^ast.Expr
		if values != nil {
			for e, k in values.elems {
				if fv, named := e.derived_expr.(^ast.Field_Value); named {
					if id, ok := fv.field.derived_expr.(^ast.Ident); ok && id.name == f.name do value = fv.value
				} else if k == i {
					value = e
				}
			}
		}
		switch role_of(f.type) {
		case "component":
			links: strings.Builder // `purr:"target=bow"`: a field of it holds that entity of the prefab
			if tag, has := tag_value(f.tag, "purr"); has {
				for part in strings.split(tag, ",") {
					at := strings.index_byte(part, '=')
					name := strings.trim_space(part[:max(at, 0)])
					path, found := find_field(f.type, name)
					under := strings.trim_space(part[at + 1:])
					known := false
					for other in t.fields {
						if other.name == under && role_of(other.type) == "prefab" {
							known = true
							under = other.purr
						}
					}
					if !found || len(path) != 1 || !known {
						error_at(
							c,
							f.pos,
							fmt.aprintf("`%s` says nothing about this component", part),
							"`purr:\"target=bow\"`: its Entity field, and the prefab's field that is the entity",
						)
						continue
					}
					fmt.sbprintf(
						&links,
						"%s%s = %s",
						", " if strings.builder_len(links) > 0 else "",
						path[0].purr,
						under,
					)
				}
			}
			if value == nil {
				if strings.builder_len(links) > 0 {
					emit(c, "%s {{ %s }};", purr_type(c, f.type), strings.to_string(links))
				} else {
					emit(c, "%s;", purr_type(c, f.type))
				}
				continue
			}
			if strings.builder_len(links) > 0 {
				error_at(
					c,
					value.pos,
					"this component's values are given twice",
					"leave out either the field's tag or its initial value",
				)
				continue
			}
			op := constant_as(c, constant_expr(c, {file = file}, value, f.type), f.type, value)
			if op.mode == .Invalid do continue
			if op.text == "default" do op.text = fmt.aprintf("%s {{ }}", purr_type(c, f.type))
			if !strings.has_prefix(op.text, purr_type(c, f.type)) {
				error_at(c, value.pos, "a component of a prefab is written as a literal")
				continue
			}
			emit(c, "%s;", op.text)
		case "prefab":
			inner: ^ast.Comp_Lit
			if value != nil {
				inner, _ = ast.unparen_expr(value).derived_expr.(^ast.Comp_Lit)
				if inner == nil {
					error_at(c, value.pos, "what's in a prefab is written as a literal")
					continue
				}
			}
			emit(c, "entity %s", f.purr)
			open(c)
			declare_contents(c, f.type, inner if inner != nil else initial_literal(initial_of(c, f.type)))
			close(c)
		case:
			error_at(c, f.pos, "a prefab holds components and prefabs")
		}
	}
}

// A number in a tag, as exact as it's written there
bound :: proc(text: string) -> (v: Exact, ok: bool) {
	s := strings.trim_space(text)
	digits := strings.trim_prefix(s, "-")
	if digits == "" do return
	if n, whole := parse_integer(digits); whole {
		return exact_parse(fmt.tprintf("%s%d", "-" if len(s) > len(digits) else "", n))
	}
	for r in digits {
		if (r < '0' || r > '9') && r != '.' && r != '_' do return
	}
	return exact_parse(s)
}

// Whether the one bound is above the other. What isn't a number is found when it's written
above :: proc(low, high: string) -> bool {
	a := bound(low) or_return
	b := bound(high) or_return
	return exact_compare(a, b) > 0
}
