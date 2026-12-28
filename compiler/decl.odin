package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

// --------------------------------------------------------------------------------------------------- rows of queries

Row_Field_Kind :: enum {
	Component,
	Previous,
	Entity,
	With,
	Without,
	In,
	Not_In,
	Owned,
	Not_Owned,
}

Row_Field :: struct {
	field:     Field,
	kind:      Row_Field_Kind,
	component: ^Type,
	changes:   bool,
}

Row :: struct {
	type:   ^Type,
	fields: []Row_Field,
	text:   string, // `query (...)` as Purr writes it
}

// A scene is one too: it's on the entity that stands for it
is_component :: proc(t: ^Type) -> bool {
	role := role_of(t)
	return role == "component" || role == "scene"
}

is_row_struct :: proc(t: ^Type) -> bool {
	return t.kind == .Struct && t.decl != nil && !t.decl.pkg.api && attribute(t.decl, "row")
}

// What a field of a row, or a parameter of a system, asks for. ok is false when it's nothing of the match's.
filter_of :: proc(t: ^Type) -> (kind: Row_Field_Kind, component: ^Type, ok: bool) {
	switch {
	case api_named(t, "Owned"):
		return .Owned, nil, true
	case api_named(t, "With"):
		return .With, t.args[0], true
	case api_named(t, "Without"):
		return (.Not_Owned if api_named(t.args[0], "Owned") else .Without), t.args[0], true
	case api_named(t, "In"):
		return .In, t.args[0], true
	case api_named(t, "Not_In"):
		return .Not_In, t.args[0], true
	case api_named(t, "Previous"):
		return .Previous, t.args[0], true
	}
	return
}

filter_text :: proc(c: ^Compiler, kind: Row_Field_Kind, component: ^Type, name: string, pos: Pos) -> string {
	role := role_of(component) if component != nil else ""
	switch kind {
	case .Owned:
		return "with ownership"
	case .Not_Owned:
		return "without ownership"
	case .With:
		if !is_component(component) do error_at(c, pos, fmt.aprintf("a %s isn't a component", component.odin))
		return fmt.aprintf("with %s", purr_type(c, component))
	case .Without:
		if !is_component(component) do error_at(c, pos, fmt.aprintf("a %s isn't a component", component.odin))
		return fmt.aprintf("without %s", purr_type(c, component))
	case .In, .Not_In:
		if role != "scene" do error_at(c, pos, fmt.aprintf("a %s isn't a scene", component.odin))
		return fmt.aprintf("%s scene %s", "with" if kind == .In else "without", purr_type(c, component))
	case .Previous:
		if !is_component(component) do error_at(c, pos, fmt.aprintf("a %s isn't a component", component.odin))
		return fmt.aprintf("previous %s %s", purr_type(c, component), name)
	case .Component, .Entity:
	}
	return ""
}

row_of :: proc(c: ^Compiler, t: ^Type) -> ^Row {
	if known, ok := c.rows[t]; ok do return known
	row := new(Row)
	row.type = t
	c.rows[t] = row
	fields: [dynamic]Row_Field
	parts: [dynamic]string
	seen: map[^Type]bool
	errors, unknown := len(c.errors), false
	for f in t.fields {
		if is_invalid(f.type) {
			unknown = true
			continue
		}
		if filter, component, ok := filter_of(f.type); ok {
			// Cheetah 0.54.0 takes it in a query, and finds nothing for In and everything for Not_In
			if filter == .In || filter == .Not_In {
				error_at(
					c,
					f.pos,
					"a query's rows can't ask for a scene",
					"a system for each entity can: `_: sim.In(Cave)` as its own parameter",
				)
				continue
			}
			if filter == .Previous || filter == .With || filter == .Without {
				if seen[component] {
					error_at(
						c,
						f.pos,
						fmt.aprintf("this row has a %s already", component.odin),
						"a query holds a component once: as it is, as it was, or only asked after",
					)
					continue
				}
				seen[component] = true
			}
			append(&fields, Row_Field{f, filter, component, false})
			append(&parts, filter_text(c, filter, component, f.purr, f.pos))
			continue
		}
		if is_entity(f.type) {
			append(&fields, Row_Field{f, .Entity, nil, false})
			continue
		}
		component := f.type.elem if f.type.kind == .Pointer else f.type
		if !is_component(component) {
			error_at(
				c,
				f.pos,
				fmt.aprintf("a %s isn't a component, and a query's row holds nothing else", component.odin),
				"it can hold components, a sim.Entity, and sim.With, sim.Without, sim.Previous and sim.Owned",
			)
			continue
		}
		if f.type.kind == .Pointer {
			error_at(
				c,
				f.pos,
				"a query's rows can only be read: other systems may be reading them",
				fmt.aprintf(
					"take a `world: ^sim.World`, and `if it, ok := sim.edit(world, row.entity, %s); ok {{ ... }}`",
					component.odin,
				),
			)
			continue
		}
		if seen[component] {
			error_at(c, f.pos, fmt.aprintf("this row has a %s already", component.odin))
			continue
		}
		seen[component] = true
		append(&fields, Row_Field{f, .Component, component, f.type.kind == .Pointer})
		if f.name == "_" {
			append(&parts, fmt.aprintf("with %s", purr_type(c, component)))
		} else {
			append(
				&parts,
				fmt.aprintf("%s%s %s", "mut " if f.type.kind == .Pointer else "", purr_type(c, component), f.purr),
			)
		}
	}
	if len(parts) == 0 && !unknown && len(c.errors) == errors {
		error_at(c, t.decl.ident.pos, "a query asks for at least one component")
	}
	row.fields = fields[:]
	row.text = fmt.aprintf("query (%s)", strings.join(parts[:], ", "))
	return row
}

// What a field of a row is in Purr when it's passed on, or "" when there's nothing to pass
row_part :: proc(c: ^Compiler, f: Row_Field) -> string {
	if f.field.name == "_" do return ""
	#partial switch f.kind {
	case .Entity:
		return "Entity"
	case .Component, .Previous:
		return purr_type(c, f.component)
	}
	return ""
}

row_member :: proc(c: ^Compiler, of: Operand, x: ^ast.Selector_Expr) -> Operand {
	name := x.field.name
	for f, i in of.row.fields {
		if f.field.name == name {
			result := Operand {
				mode  = .Value,
				type  = f.field.type,
				text  = fmt.aprintf("%s.%s", of.text, f.field.purr),
				reads = true,
				node  = x,
			}
			if of.local != nil && of.local.asked != nil do of.local.asked[i] = true
			#partial switch f.kind {
			case .Entity:
				result.text = fmt.aprintf("%s.entity", of.text)
				result.reads = false
			case .Component:
				if f.changes do result.mode = .Place
			case .Previous:
			case:
				return fail(c, x, "this only says which entities the query has")
			}
			if of.split != nil do result.text = of.split[i]
			return result
		}
	}
	return fail(c, x, fmt.aprintf("%s has no field %s", of.row.type.odin, name))
}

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
	if !c.initial_read {
		c.initial_read = true
		for d in declarations(c) {
			if attribute(d, "initial") {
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
					error_at(
						c,
						d.ident.pos,
						fmt.aprintf("%s has its initial values from %s already", of.odin, other.name),
					)
					continue
				}
				c.initial[of] = d
			}
		}
	}
	return c.initial[t]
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

// ------------------------------------------------------------------------------------------------- procedures in Purr

// What a procedure changes: where every variable is declared that something assigns to, or takes a pointer of
mutated_in :: proc(c: ^Compiler, d: ^Decl) -> map[int]bool {return changed_in(c, d, true)}
// ...by itself, without what it calls
written_in :: proc(c: ^Compiler, d: ^Decl) -> map[int]bool {return changed_in(c, d, false)}

@(private = "file")
changed_in :: proc(c: ^Compiler, d: ^Decl, calls: bool) -> map[int]bool {
	key := fmt.aprintf("%s:%d:%v", d.file.path, d.ident.pos.offset, calls)
	if known, ok := c.mutated[key]; ok do return known
	Walk :: struct {
		c:     ^Compiler,
		d:     ^Decl,
		calls: bool,
		set:   map[int]bool,
	}
	w := Walk {
		c     = c,
		d     = d,
		calls = calls,
	}
	root :: proc(w: ^Walk, e: ^ast.Expr) {
		e := e
		// The variable itself, which a pointer mustn't be
		if id, whole := ast.unparen_expr(e).derived_expr.(^ast.Ident); whole {
			if i, ok := w.d.file.uses[id.pos.offset]; ok && i < len(w.c.export.entities) {
				w.c.reassigned[w.c.export.entities[i].offset] = w.d.file
			}
		}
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
			case ^ast.Matrix_Index_Expr:
				e = x.expr
				continue
			case ^ast.Deref_Expr:
				e = x.expr
				continue
			case ^ast.Type_Assertion:
				e = x.expr
				continue
			case ^ast.Ident:
				if i, ok := w.d.file.uses[x.pos.offset]; ok && i < len(w.c.export.entities) {
					w.set[w.c.export.entities[i].offset] = true
				} else if at, found := declared_name(w.d, x.name, x.pos.offset); found {
					w.set[at] = true
				}
			}
			return
		}
	}
	v := ast.Visitor {
		data = &w,
		visit = proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
			if node == nil do return nil
			w := (^Walk)(v.data)
			#partial switch x in node.derived {
			case ^ast.Assign_Stmt:
				if x.op.kind != .In {
					for l in x.lhs do root(w, l)
				}
			case ^ast.Unary_Expr:
				if x.op.kind == .And do root(w, x.expr)
			case ^ast.Range_Stmt:
				for val in x.vals {
					if u, ref := val.derived_expr.(^ast.Unary_Expr); ref {
						root(w, x.expr)
						if id, ok := u.expr.derived_expr.(^ast.Ident); ok do w.set[id.pos.offset] = true
					}
				}
			case ^ast.Type_Switch_Stmt:
				if tag, ok := x.tag.derived_stmt.(^ast.Assign_Stmt); ok && len(tag.lhs) == 1 && len(tag.rhs) == 1 {
					if _, ref := tag.lhs[0].derived_expr.(^ast.Unary_Expr); ref do root(w, tag.rhs[0])
				}
			case ^ast.Call_Expr:
				// A list passed to something that writes through its slice
				if !w.calls do break
				callee := proc_named(w.c, w.d, x.expr, nil)
				if callee != nil && callee.pkg.api do break
				for a in x.args {
					value := a
					if fv, named := a.derived_expr.(^ast.Field_Value); named do value = fv.value
					_, slice := ast.unparen_expr(value).derived_expr.(^ast.Slice_Expr)
					// One it's given, which can be any
					if callee == nil {
						if slice do root(w, value)
						continue
					}
					visited: map[string]bool
					if (slice || root_name(value) != nil) && call_writes(w.c, w.d, x, a, nil, &visited) {
						root(w, value)
					}
				}
			}
			return v
		},
	}
	if lit := proc_lit_of(d); lit != nil && lit.body != nil do ast.walk(&v, lit.body)
	c.mutated[key] = w.set
	return w.set
}

group_members :: proc(c: ^Compiler, group: ^Decl, into: ^[dynamic]^Decl) {
	list, ok := ast.unparen_expr(group.value).derived_expr.(^ast.Proc_Group)
	if !ok do return
	for a in list.args {
		if d := member_of(c, group, a); d != nil {
			if d.kind == .Group {
				group_members(c, d, into)
			} else {
				append(into, d)
			}
		}
	}
}

// Of a group in a procedure, one that's there too
@(private = "file")
member_of :: proc(c: ^Compiler, group: ^Decl, a: ^ast.Expr) -> ^Decl {
	if id, is := ast.unparen_expr(a).derived_expr.(^ast.Ident); is {
		#reverse for l in group.outer {
			if l.name == id.name && l.kind == .Procedure do return l.decl
		}
	}
	return proc_named(c, group.parent, a, nil) if group.parent != nil else decl_of(c, group.file, a)
}

// Where the procedure declares a name, last before `offset`: for what Odin's export doesn't say
@(private = "file")
declared_name :: proc(d: ^Decl, name: string, offset: int) -> (int, bool) {
	Look :: struct {
		name:       string,
		before, at: int,
	}
	look := Look{name, offset, -1}
	v := ast.Visitor {
		data = &look,
		visit = proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
			if node == nil do return nil
			look := (^Look)(v.data)
			note :: proc(look: ^Look, e: ^ast.Expr) {
				id, ok := e.derived_expr.(^ast.Ident)
				if ok && id.name == look.name && id.pos.offset < look.before && id.pos.offset > look.at {
					look.at = id.pos.offset
				}
			}
			#partial switch x in node.derived {
			case ^ast.Value_Decl:
				for n in x.names do note(look, n)
			case ^ast.Field:
				for n in x.names do note(look, n)
			case ^ast.Range_Stmt:
				for n in x.vals do note(look, n)
			}
			return v
		},
	}
	ast.walk(&v, d.value)
	return look.at, look.at >= 0
}

@(private = "file")
begin_function :: proc(c: ^Compiler, f: ^Function, d: ^Decl, types: map[string]^Type) {
	f.env = {
		file  = d.file,
		types = types,
	}
	f.decl = d
	f.generic = len(types) > 0 || len(d.outer_types) > 0
	f.mutated = mutated_in(c, d)
	c.f = f
	push_scope(c)
	own := generic_names(params_of(c, d, nil))
	for l in d.outer {
		if !own[l.name] do declare(c, l^)
	}
	if d.outer_types != nil && len(d.outer_types) > 0 {
		all: map[string]^Type
		for k, v in d.outer_types do all[k] = v
		for k, v in types do all[k] = v
		f.env.types = all
	}
	push_scope(c)
}

@(private = "file")
function_body :: proc(c: ^Compiler, lit: ^ast.Proc_Lit) {
	open(c)
	b := lit.body.derived_stmt.(^ast.Block_Stmt)
	c.out.pos = lit.body.pos
	for r, i in c.f.instance.results if c.f.instance != nil else nil {
		n := c.f.instance.names[i]
		if n == "" do continue
		name := fresh_name(c, n)
		emit(c, "mut %s %s = %s;", purr_type(c, r), name, zero_text(c, r))
		append(&c.f.named, declare(c, {
				name   = n,
				kind   = .Variable,
				type   = r,
				text   = name,
				offset = result_offset(lit, n),
				file   = c.f.env.file,
			}))
	}
	if len(c.f.named) > 0 && len(c.f.named) < len(c.f.results) {
		fail(c, lit, "name all of the results or none")
		return
	}
	lower_scope(c, b.stmts)
	// Odin knows that this is never reached
	if len(c.f.results) > 0 && (len(b.stmts) == 0 || !returns(b.stmts[len(b.stmts) - 1])) do emit(c, "return default;")
	close(c)
	fill_places(c)
	result_offset :: proc(lit: ^ast.Proc_Lit, name: string) -> int {
		for f in lit.type.results.list {
			for n in f.names {
				if id, ok := n.derived_expr.(^ast.Ident); ok && id.name == name do return id.pos.offset
			}
		}
		return -1
	}
	returns :: proc(s: ^ast.Stmt) -> bool {
		_, ok := s.derived_stmt.(^ast.Return_Stmt)
		return ok
	}
}

lower_instance :: proc(c: ^Compiler, inst: ^Instance) {
	d := inst.decl
	c.out = new_chunk(c, d.order, inst.name, d.ident.pos)
	f := new_clone(Function{instance = inst, results = inst.results, waits = inst.waits, effects = inst.effects})
	begin_function(c, f, d, inst.types)
	parts: [dynamic]string
	for p in inst.params {
		if p.typeid_ do continue
		local := Local {
			name   = p.name,
			offset = p.ident.pos.offset if p.ident != nil else -1,
			file   = d.file,
			type   = p.type,
		}
		if p.proc_ != nil {
			local.kind, local.decl, local.type = .Procedure, p.proc_, c.basic[.Invalid]
			declare(c, local)
			continue
		}
		name := fresh_name(c, p.name if p.name != "" && p.name != "_" else "unused")
		if p.row != nil && p.type.kind == .Struct {
			local.kind, local.row, local.text = .Row, p.row, name
			local.split = make([]string, len(p.row.fields))
			for f, i in p.row.fields {
				type := row_part(c, f)
				if type == "" do continue
				local.split[i] = fresh_name(c, fmt.aprintf("%s_%s", name, f.field.purr))
				append(&parts, fmt.aprintf("%s %s", type, local.split[i]))
			}
			declare(c, local)
			continue
		}
		if p.row != nil {
			local.kind, local.row, local.text = .Query, p.row, name
			append(&parts, fmt.aprintf("%s %s", p.row.text, name))
			declare(c, local)
			continue
		}
		mutable := p.type.kind == .Pointer || p.changes
		type := p.of if p.type.kind == .Slice else p.type
		append(&parts, fmt.aprintf("%s%s %s", "mut " if mutable else "", param_type(c, type, p.itself), name))
		local.itself = p.itself
		local.type = type
		if mutable {
			local.kind = .Pointer
			local.place = {
				mode   = .Place,
				type   = type,
				text   = name,
				reads  = true,
				itself = p.itself,
			}
		} else {
			local.kind = .Parameter
			local.text = name
			local.live = inst.waits && lasts(p.type) // Another one after a wait
		}
		if p.name != "" && p.name != "_" do declare(c, local)
	}
	if inst.waits {
		if inst.result != nil {
			fail(c, inst.lit, "a task gives no result", "keep it in a component")
			return
		}
		for p in inst.params {
			if p.type != nil &&
			   (p.type.kind == .Pointer && !lasts(p.type.elem) || p.type.kind == .Slice && p.row == nil) {
				fail(
					c,
					p.ident if p.ident != nil else inst.lit,
					"what a task is given has to last while it waits",
					"a component, a singleton, the World and a query of rows do",
				)
			}
		}
	}
	c.out.pos = d.ident.pos
	gives := "void"
	if inst.result != nil {
		t, _ := given_type(c, inst.result)
		gives = purr_type(c, t)
	}
	emit(c, "%s%s %s(%s)", "async " if inst.waits else "", gives, inst.name, strings.join(parts[:], ", "))
	function_body(c, inst.lit)
	c.f = nil
}

// ------------------------------------------------------------------------------------- systems, handlers and commands

// What's there as it is now each time a task goes on
lasts :: proc(t: ^Type) -> bool {
	role := role_of(t)
	return role == "component" || role == "singleton" || api_named(t, "World")
}

// Whether a parameter's type is written as this name of the sim package: an alias has no type of its own to know it by
@(private = "file")
written_as :: proc(c: ^Compiler, file: ^Source_File, node: ^ast.Expr, name: string) -> bool {
	d := decl_of(c, file, node) if node != nil else nil
	return d != nil && d.pkg == c.sim && d.name == name
}

lower_role :: proc(c: ^Compiler, d: ^Decl, role: string) {
	lit := proc_lit_of(d)
	what := "@(prepare) procedure" if role == "prepare" else role
	if lit == nil || lit.body == nil {
		error_at(c, d.ident.pos, fmt.aprintf("a %s is a procedure", what))
		return
	}
	if lit.type.results != nil && len(lit.type.results.list) > 0 {
		error_at(c, lit.pos, fmt.aprintf("a %s gives nothing back", what))
		return
	}
	c.out = new_chunk(c, d.order, "", d.ident.pos)
	scene: ^Type // What a @(prepare) procedure is for, and what it calls it
	scene_name := ""
	f := new_clone(Function{system = d.name})
	begin_function(c, f, d, nil)
	env := c.f.env
	params := params_of(c, d, nil)
	parts, data: [dynamic]string
	Asked :: struct {
		part: int,
		row:  ^Row,
		used: []bool,
		name: string,
	}
	queries: [dynamic]Asked
	sent: [dynamic]Command_Param
	knows_sender := false
	event_text := ""
	components := 0
	seen: map[^Type]bool

	for p, i in params {
		at := p.ident.pos if p.ident != nil else p.node.pos
		if p.typeid_ || p.variadic {
			error_at(c, at, fmt.aprintf("a %s can't take this", what))
			continue
		}
		blank := p.name == "" || p.name == "_"
		local := Local {
			name   = p.name,
			offset = p.ident.pos.offset if p.ident != nil else -1,
			file   = d.file,
			live   = true,
		}
		// One that was refused still has its name: what's said of its uses would only repeat it
		defer if !blank && find_local(c, p.name) == nil {
			declare(
				c,
				Local{name = p.name, offset = local.offset, file = d.file, kind = .Type, type = c.basic[.Invalid]},
			)
		}
		sent_with := false
		defer if p.default != nil && !sent_with {
			error_at(
				c,
				p.default.pos,
				"nothing calls this without a value here",
				"a value that a command is sent with can have a default" if role == "command" else "",
			)
		}
		if written_as(c, d.file, p.node, "Self") {
			local.kind, local.type, local.text = .Parameter, type_of_expr(c, env, p.node), "this"
			local.live = false
			if !blank do declare(c, local)
			continue
		}
		if role == "command" && written_as(c, d.file, p.node, "Sender") {
			name := fresh_name(c, "sender" if blank else p.name)
			append(&parts, fmt.aprintf("PlayerID %s", name))
			knows_sender = true
			local.kind, local.type, local.text, local.live = .Parameter, type_of_expr(c, env, p.node), name, false
			if !blank do declare(c, local)
			continue
		}
		if p.node == nil && role != "command" do continue // `n := 3`
		t :=
			need_type(c, env, p.node) if p.node != nil else default_type(c, constant_expr(c, env, p.default, nil).type)
		// It's said why
		if t == nil || is_invalid(t) {
			sent_with = true
			continue
		}
		of := t.elem if t.kind == .Pointer else t
		kind := role_of(of)
		if role == "prepare" && i == 0 {
			if kind != "scene" {
				error_at(c, at, "the first parameter of a @(prepare) procedure is the scene", PREPARES)
				return
			}
			if t.kind == .Pointer {
				error_at(
					c,
					at,
					"what the scene was loaded with is there already: take it without the ^",
					"sim.edit(world, self, it) changes it",
				)
				return
			}
			if other, twice := c.prepared[of]; twice {
				error_at(c, at, fmt.aprintf("%s has its @(prepare) procedure already: %s", of.odin, other.decl.name))
				return
			}
			scene = of
			purr_type(c, of)
			for field in of.fields do f.names[field.purr] = true // There they're its own names
			if !blank {
				scene_name = fresh_name(c, p.name)
				local.kind, local.type, local.text, local.live = .Parameter, of, scene_name, false
				declare(c, local)
			}
			continue
		}
		if kind == "scene" do kind = "component"
		if role == "handler" && i == 0 {
			if kind != "event" {
				error_at(
					c,
					at,
					"the first parameter of an @(on) procedure is the event",
					"`@(on) heal :: proc(hit: Hit, player: ^Player)`",
				)
				continue
			}
			name := "" if blank else fresh_name(c, p.name)
			event_text = purr_type(c, of)
			if api_named(of, "Changed") {
				event_text = changed_text(c, d, of)
			} else if attribute(d, "field") {
				error_at(c, d.ident.pos, "`field` goes with sim.Changed", "`change: sim.Changed(Player, i32)`")
			}
			if t.kind == .Pointer {
				error_at(c, at, "an event never changes: take it without the ^")
				continue
			}
			if name != "" {
				event_text = fmt.aprintf("%s %s", event_text, name)
				local.kind, local.type, local.text, local.live = .Parameter, of, name, false
				declare(c, local)
			}
			continue
		}
		if filter, component, ok := filter_of(t); ok {
			name := "" if blank else fresh_name(c, p.name)
			if filter != .Previous && !blank {
				error_at(c, at, "this only says which entities it runs for: call it _")
				continue
			}
			if filter == .Owned && role != "command" {
				error_at(c, at, "only a command knows who sent it")
				continue
			}
			append(&parts, filter_text(c, filter, component, name, at))
			components += 1
			knows_sender |= filter == .Owned || filter == .Not_Owned
			if filter == .Previous && !blank {
				local.kind, local.type, local.text = .Parameter, t, name
				declare(c, local)
			}
			continue
		}
		if t.kind == .Slice {
			if !is_row_struct(t.elem) {
				if role == "command" {
					error_at(c, at, "a command carries lists, not slices", "[dynamic]T")
					continue
				}
				error_at(c, at, fmt.aprintf("a %s isn't a query's row", t.elem.odin), "mark its struct @(row)")
				continue
			}
			name := fresh_name(c, "unused" if blank else p.name)
			row := row_of(c, t.elem)
			append(&parts, fmt.aprintf("%s %s", row.text, name))
			local.kind, local.type, local.row, local.text = .Query, t, row, name
			local.asked = make([]bool, len(row.fields))
			append(&queries, Asked{len(parts) - 1, row, local.asked, name})
			if !blank do declare(c, local)
			continue
		}
		machine :=
			kind == "component" ||
			kind == "singleton" ||
			kind == "input" ||
			api_named(of, "World") ||
			api_named(of, "Time") ||
			api_named(of, "Time_Scale") ||
			api_named(of, "View_Time")
		if !machine {
			if role != "command" {
				error_at(
					c,
					at,
					fmt.aprintf("a %s can't ask for %s", what, t.odin),
					"it can ask for components, singletons, an input, sim.Time, sim.World, sim.Self, which is the entity it runs for, and queries `rows: []Row`",
				)
				continue
			}
			if t.kind == .Pointer {
				error_at(c, at, "a command carries values, not pointers")
				continue
			}
			default: Default
			if p.default != nil {
				sent_with = true
				// Worked out where it's sent
				op := constant_as(c, constant_expr(c, env, p.default, t), t, p.default, false)
				if op.mode != .Invalid do default = default_of(c, env, op, t, p.default)
			}
			base := "unused" if blank else p.name
			// One that has the name for itself keeps it
			for named := blank; named; {
				named = false
				for other in params {
					if other.name == base {
						base = fmt.aprintf("%s_", base)
						named = true
					}
				}
			}
			name := fresh_name(c, base)
			append(&data, fmt.aprintf("%s %s", purr_type(c, t), name))
			append(&sent, Command_Param{p.name if !blank else name, name, t, default})
			local.kind, local.type, local.text, local.live = .Parameter, t, name, false
			if !blank do declare(c, local)
			continue
		}
		if seen[of] {
			error_at(c, at, fmt.aprintf("it asks for %s already", of.odin))
			continue
		}
		seen[of] = true
		if t.kind == .Pointer && (kind == "input" || api_named(of, "Time") || api_named(of, "View_Time")) {
			error_at(c, at, fmt.aprintf("a %s can only read this: take it without the ^", what))
			continue
		}
		p_text := param_type(c, of, true) if kind != "input" else input_name(c, of)
		local.itself = own_singleton(of)
		if kind == "component" do components += 1
		if blank {
			if kind == "component" {
				append(&parts, fmt.aprintf("with %s", p_text))
			} else {
				error_at(c, at, "what isn't used isn't asked for")
			}
			continue
		}
		name := fresh_name(c, p.name)
		append(&parts, fmt.aprintf("%s%s %s", "mut " if t.kind == .Pointer else "", p_text, name))
		if t.kind == .Pointer {
			local.kind, local.type = .Pointer, t
			local.place = {
				mode   = .Place,
				type   = t,
				text   = name,
				reads  = true,
				itself = local.itself,
			}
		} else {
			local.kind, local.type, local.text = .Parameter, t, name
			// A whole one is a struct of its values; its fields are read where they are
			if kind == "input" {
				local.raw = name
				local.text = fresh_name(c, fmt.aprintf("%s_values", name))
				local.live = false
			}
		}
		declare(c, local)
	}
	c.out.pos = d.ident.pos
	dev := "dev " if attribute(d, "dev") else ""
	switch role {
	case "system":
		role_order(c, d)
		emit(c, "%ssystem %s(%s)", dev, global_name(c, d), strings.join(parts[:], ", "))
	case "handler":
		if event_text == "" {
			error_at(c, d.ident.pos, "an @(on) procedure's first parameter is the event it's for")
			return
		}
		if attribute(d, "each") do emit(c, "[Each]")
		if attribute(d, "after") || attribute(d, "before") || attribute(d, "stage") do role_order(c, d)
		emit(c, "%sevent(%s) %s(%s)", dev, event_text, global_name(c, d), strings.join(parts[:], ", "))
	case "prepare":
		if scene == nil {
			error_at(c, d.ident.pos, "the first parameter of a @(prepare) procedure is the scene", PREPARES)
			return
		}
		emit(c, "prepare(%s)", strings.join(parts[:], ", "))
	case "command":
		if v, ok := d.attributes["channel"]; ok {
			op := constant_expr(c, env, v, nil)
			if op.mode != .Invalid {
				if op.type.kind != .Enum {
					error_at(
						c,
						v.pos,
						"a channel is a value of an enum",
						"`Channels :: enum {Game, Chat}` and `channel=Channels.Chat`",
					)
				} else {
					emit(c, "[Channel(%s)]", enum_text(c, op.type, op.value.(i128)))
				}
			}
		}
		if attribute(d, "unordered") && attribute(d, "channel") {
			error_at(
				c,
				d.ident.pos,
				fmt.aprintf("%s is unordered, so no channel puts it in an order", d.name),
				"leave one of the two out",
			)
		}
		if attribute(d, "unordered") do emit(c, "[Unordered]")
		if attribute(d, "secret") do emit(c, "[Secret]")
		if !knows_sender {
			error_at(
				c,
				d.ident.pos,
				fmt.aprintf("%s doesn't ask who sent it, and anyone in the match can", d.name),
				"take a `sender: sim.Sender` and check what they may do, or `_: sim.Owned` for the sender's own entities alone. `_: sim.Sender` says that anyone may",
			)
		}
		append(&c.commands, Command{d, global_name(c, d), sent[:], components > 0})
		emit(
			c,
			"%scommand(%s) %s(%s)",
			dev,
			strings.join(data[:], ", "),
			global_name(c, d),
			strings.join(parts[:], ", "),
		)
	}
	// A whole input, if it turns out to be needed
	head := len(c.out.lines)
	asked_for := strings.join(parts[:], ", ")
	function_body(c, lit)
	// Rows can hold more than this one uses. It asks only that the entities have the rest, so other systems needn't
	// wait for it
	for q in queries {
		fields: [dynamic]string
		for f, i in q.row.fields {
			#partial switch f.kind {
			case .Entity:
			case .Component:
				append(
					&fields,
					fmt.aprintf("%s %s", purr_type(c, f.component), f.field.purr) if q.used[i] else fmt.aprintf("with %s", purr_type(c, f.component)),
				)
			case:
				append(&fields, filter_text(c, f.kind, f.component, f.field.purr, f.field.pos))
			}
		}
		parts[q.part] = fmt.aprintf("query (%s) %s", strings.join(fields[:], ", "), q.name)
	}
	if len(queries) > 0 && head > 0 {
		c.out.lines[head - 1].text, _ = strings.replace(
			c.out.lines[head - 1].text,
			asked_for,
			strings.join(parts[:], ", "),
			1,
		)
	}
	for s in c.f.scopes {
		for _, l in s {
			if l.raw != "" && l.raw_used {
				b: strings.Builder
				n := 0
				for field in l.type.fields {
					if field.name != "_" {
						fmt.sbprintf(&b, "%s%s = %s.%s", ", " if n > 0 else "", field.purr, l.raw, field.purr)
						n += 1
					}
				}
				inject_at(&c.out.lines, head + 1, Line {
					fmt.aprintf("var %s = %s {{ %s }};", l.text, purr_type(c, l.type), strings.to_string(b)),
					d.ident.pos,
					1,
				})
			}
		}
	}
	// Cheetah has an i8 as an int, and whoever sends it may be anyone
	if role == "command" {
		for p in sent {
			checks: [dynamic]string
			range_checks(p.type, p.purr, 0, &checks)
			#reverse for check in checks {
				inject_at(&c.out.lines, head + 1, Line{fmt.aprintf("%s return;", check), d.ident.pos, 1})
			}
		}
	}
	if scene_name != "" {
		b: strings.Builder
		n := 0
		for field in scene.fields {
			if field.name != "_" {
				fmt.sbprintf(&b, "%s%s = %s", ", " if n > 0 else "", field.purr, field.purr)
				n += 1
			}
		}
		inject_at(&c.out.lines, head + 1, Line {
			fmt.aprintf("var %s = %s {{ %s }};", scene_name, purr_type(c, scene), strings.to_string(b)),
			d.ident.pos,
			1,
		})
	}
	if role == "prepare" {
		c.prepared[scene] = {d, c.out.lines}
		c.out.lines = nil // It goes inside the scene's declaration
	}
	c.f = nil
}

Prepared :: struct {
	decl:  ^Decl,
	lines: [dynamic]Line,
}

PREPARES :: "`@(prepare) make_cave :: proc(cave: Cave, places: ^Places)`"

// What prepares a scene is written inside its declaration
place_prepared :: proc(c: ^Compiler) {
	for scene, p in c.prepared {
		for chunk in c.chunks {
			if chunk.sub == scene.name && chunk.order == scene.decl.order {
				for l in p.lines {
					l := l
					l.indent += 1
					inject_at(&chunk.lines, len(chunk.lines) - 1, l)
				}
			}
		}
	}
}

// A parameter's type. `itself`: it's the match's own singleton, where it is one
param_type :: proc(c: ^Compiler, t: ^Type, itself: bool) -> string {
	of := t.elem if t.kind == .Pointer else t
	return declared_type(c, of, true) if itself && own_singleton(of) else purr_type(c, t)
}

input_name :: proc(c: ^Compiler, t: ^Type) -> string {
	declared_type(c, t)
	return c.inputs[t]
}

@(private = "file")
changed_text :: proc(c: ^Compiler, d: ^Decl, t: ^Type) -> string {
	name := string_literal(d.attributes["field"])
	if name == "" {
		error_at(c, d.ident.pos, "which field's change this is for isn't said", "`@(on, field=\"health\")`")
		return "Changed"
	}
	path, ok := find_field(t.args[0], name)
	if !ok || len(path) != 1 {
		error_at(c, d.ident.pos, fmt.aprintf("%s has no field %s", t.args[0].odin, name))
		return "Changed"
	}
	if path[0].type != t.args[1] {
		error_at(
			c,
			d.ident.pos,
			fmt.aprintf("%s.%s is a %s, not a %s", t.args[0].odin, name, path[0].type.odin, t.args[1].odin),
		)
	}
	return fmt.aprintf("Changed<%s.%s>", param_type(c, t.args[0], true), path[0].purr)
}

@(private = "file")
role_order :: proc(c: ^Compiler, d: ^Decl) {
	if attribute(d, "fixed") do emit(c, "[FixedStep]")
	if v, ok := d.attributes["stage"]; ok {
		op := constant_expr(c, {file = d.file}, v, nil)
		if op.mode != .Invalid {
			if op.type.kind != .Enum {
				error_at(
					c,
					v.pos,
					"a stage is a value of an enum",
					"`Stage :: enum {Early, Late}` and `stage=Stage.Late`",
				)
			} else {
				emit(c, "[Stage(%s)]", op.text)
			}
		}
	}
	for word in ([]string{"after", "before"}) {
		v, ok := d.attributes[word]
		if !ok do continue
		if v == nil {
			error_at(c, d.ident.pos, fmt.aprintf("%s which system?", word))
			continue
		}
		names: [dynamic]^ast.Expr
		if lit, many := v.derived_expr.(^ast.Comp_Lit); many {
			append(&names, ..lit.elems)
		} else {
			append(&names, v)
		}
		for n in names {
			other := decl_of(c, d.file, n)
			if text := string_literal(n); text != "" do other = find_decl(c, d.file, text)
			// A stage: one of a package's, or of the game's own
			if other == nil || other.kind != .Procedure {
				if text := string_literal(n); text == "" {
					if op := constant_expr(c, {file = d.file}, n, nil); op.mode == .Constant && op.type.kind == .Enum {
						emit(c, "[%s(%s)]", "After" if word == "after" else "Before", op.text)
						continue
					} else if op.mode == .Invalid {
						continue
					}
				}
			}
			if other == nil || !attribute(other, "system") && !attribute(other, "on") {
				error_at(c, n.pos, fmt.aprintf("%s isn't a system", source_text(c, n)))
				continue
			}
			if other == d {
				error_at(c, n.pos, "a system can't run after itself")
				continue
			}
			emit(c, "[%s(%s)]", "After" if word == "after" else "Before", global_name(c, other))
		}
	}
}

// An input's declaration, with what the game says of how it's sampled, cleaned and guessed
declare_input :: proc(c: ^Compiler, t: ^Type) {
	name := input_name(c, t)
	data := purr_type(c, t)
	c.out = new_chunk(c, t.decl.order, name, t.decl.ident.pos)
	f := Function {
		env = {file = t.decl.file},
	}
	c.f = &f
	emit(c, "input %s", name)
	open(c)
	declare_fields(c, t, "input")
	into, back: strings.Builder
	n := 0
	for field in t.fields {
		if field.name != "_" {
			fmt.sbprintf(&into, "%s%s = %s", ", " if n > 0 else "", field.purr, field.purr)
			fmt.sbprintf(&back, "%s = odin_all.%s; ", field.purr, field.purr)
			n += 1
		}
	}
	for word in ([]string{"sample", "sanitize", "extrapolate"}) {
		found: ^Decl
		for d in declarations(c) {
			if d.kind == .Procedure && attribute(d, word) {
				params := params_of(c, d, nil)
				if len(params) == 0 {
					error_at(
						c,
						d.ident.pos,
						fmt.aprintf("a @(%s) procedure takes the input to change: `controls: ^Controls`", word),
					)
					continue
				}
				if params[0].node == nil do continue // It has been said
				if params[0].variadic || len(params) > 1 && (params[1].variadic || params[1].node == nil) {
					error_at(
						c,
						d.ident.pos,
						fmt.aprintf("a @(%s) procedure's parameters are single ones, with their types", word),
						"`proc(controls: ^Controls, devices: sim.Devices)`" if word == "sample" else "`proc(controls: ^Controls)`",
					)
					continue
				}
				of := need_type(c, {file = d.file}, params[0].node)
				if of.kind != .Pointer || role_of(of.elem) != "input" {
					error_at(
						c,
						d.ident.pos,
						fmt.aprintf("a @(%s) procedure takes the input to change: `controls: ^Controls`", word),
					)
					continue
				}
				if of.elem != t do continue
				if found != nil {
					error_at(c, d.ident.pos, fmt.aprintf("%s has its @(%s) already: %s", t.odin, word, found.name))
					continue
				}
				found = d
				if lit := proc_lit_of(d); lit.type.results != nil && len(lit.type.results.list) > 0 {
					error_at(
						c,
						d.ident.pos,
						fmt.aprintf("a @(%s) procedure gives nothing back", word),
						"it changes the input that it's given: `controls: ^Controls`",
					)
					continue
				}
				params[0].type = of
				extra, extra_text := "", ""
				if word == "sample" {
					if len(params) != 2 {
						error_at(
							c,
							d.ident.pos,
							"a @(sample) procedure takes the input and the devices",
							"`proc(controls: ^Controls, devices: sim.Devices)`",
						)
						continue
					}
					params[1].type = need_type(c, {file = d.file}, params[1].node)
					if !api_named(params[1].type, "Devices") {
						error_at(
							c,
							d.ident.pos,
							"a @(sample) procedure takes the input and the devices",
							"`proc(controls: ^Controls, devices: sim.Devices)`",
						)
						continue
					}
					extra, extra_text = "Devices odin_devices", ", odin_devices"
				} else if len(params) != 1 {
					error_at(c, d.ident.pos, fmt.aprintf("a @(%s) procedure takes the input alone", word))
					continue
				}
				inst := instance(c, d, params, nil, d.ident.pos)
				if inst == nil do continue
				if calls_the_match(c, d) {
					error_at(c, d.ident.pos, fmt.aprintf("a @(%s) procedure can't read or change the match", word))
				}
				c.out.pos = d.ident.pos
				emit(
					c,
					"%s(%s)",
					"Sample" if word == "sample" else "Sanitize" if word == "sanitize" else "Extrapolate",
					extra,
				)
				open(c)
				emit(c, "mut var odin_all = %s {{ %s }};", data, strings.to_string(into))
				emit(c, "%s(odin_all%s);", inst.name, extra_text)
				emit(c, "%s", strings.trim_space(strings.to_string(back)))
				close(c)
			}
		}
	}
	close(c)
	c.f = nil
}

declare_settings :: proc(c: ^Compiler, d: ^Decl) {
	lit := initial_literal(d)
	c.out = new_chunk(c, d.order, "", d.ident.pos)
	if lit == nil {
		error_at(
			c,
			d.ident.pos,
			"the settings are written as a literal",
			"`@(settings) SETTINGS :: sim.Settings{title = \"My game\"}`",
		)
		return
	}
	t :=
		type_of_expr(c, {file = d.file}, lit.type) if lit.type != nil else type_of_expr(c, {file = d.file}, d.node.type)
	if !api_named(t, "Settings") {
		error_at(c, d.ident.pos, "@(settings) goes on a sim.Settings")
		return
	}
	emit(c, "settings")
	open(c)
	for e in lit.elems {
		fv, named := e.derived_expr.(^ast.Field_Value)
		if !named {
			error_at(c, e.pos, "name the setting")
			continue
		}
		id, _ := fv.field.derived_expr.(^ast.Ident)
		path, ok := find_field(t, id.name)
		if !ok do continue
		c.out.pos = e.pos
		op := constant_as(c, constant_expr(c, {file = d.file}, fv.value, path[0].type), path[0].type, fv.value)
		if op.mode == .Invalid do continue
		text := op.text
		// Cheetah's own default, whatever that is
		switch v in op.value {
		case i128:
			if v == 0 do continue
		case bool:
			if !v do continue
		case string:
			if v == "" do continue
		case f64:
			if v == 0 do continue
		case Exact:
			if exact_f64(v) == 0 do continue
		}
		if path[0].type.kind == .Enum {
			mode := op.value.(i128)
			if mode != 1 && mode != 2 {
				error_at(
					c,
					fv.value.pos,
					fmt.aprintf("there's no %s %v", path[0].type.odin, op.value.(i128)),
					".Rollback, .Delay or .Owned",
				)
				continue
			}
			text = "Prediction.Delay" if mode == 1 else "Prediction.Owned"
		}
		emit(c, "%s = %s;", camel(id.name), text)
	}
	close(c)
}

// What says of a command's value that it's none that Odin's type can have
@(private = "file")
range_checks :: proc(t: ^Type, text: string, depth: int, checks: ^[dynamic]string) {
	#partial switch t.kind {
	case .Basic, .Enum:
		low, high := 0, 0
		#partial switch t.basic if t.kind == .Basic else t.base.basic if t.base != nil else .I32 {
		case .I8:
			low, high = -128, 127
		case .I16:
			low, high = -32768, 32767
		case .U16:
			high = 65535
		case .U8:
			high = 255
			if t.kind == .Basic do return
		case .U32:
			if t.kind == .Basic {
				append(checks, fmt.aprintf("if (%s < 0L || %s > 4294967295L)", text, text))
				return
			}
			return
		case:
			return
		}
		of := fmt.aprintf("int(%s)", text) if t.kind == .Enum else text
		append(checks, fmt.aprintf("if (%s < %d || %s > %d)", of, low, of, high))
	case .Maybe:
		inner: [dynamic]string
		range_checks(t.elem, fmt.aprintf("%s!", text), depth, &inner)
		for check in inner do append(checks, fmt.aprintf("if (%s != null) %s", text, check))
	case .Union:
		append(checks, fmt.aprintf("if (%s.tag < 0 || %s.tag > %d)", text, text, len(t.results)))
		for v, n in t.results {
			inner: [dynamic]string
			range_checks(v, fmt.aprintf("%s.v%d", text, n + 1), depth, &inner)
			for check in inner do append(checks, fmt.aprintf("if (%s.tag == %d) %s", text, n + 1, check))
		}
	case .Struct:
		// Cheetah takes no map or set in a command
		if t.decl == nil || !t.decl.pkg.api {
			for f in t.fields {
				if f.name != "_" do range_checks(f.type, fmt.aprintf("%s.%s", text, f.purr), depth, checks)
			}
		}
	case .Array, .Enum_Array, .Dynamic:
		i := fmt.aprintf("odin_i%d", depth)
		inner: [dynamic]string
		if is_vector(t) {
			for k in 0 ..< t.count do range_checks(t.elem, fmt.aprintf("%s.%c", text, AXES[k]), depth, checks)
			return
		}
		range_checks(t.elem, fmt.aprintf("%s[%s]", text, i), depth + 1, &inner)
		count := fmt.aprintf("%d", t.count) if t.kind != .Dynamic else fmt.aprintf("%s.count", text)
		for check in inner {
			append(checks, fmt.aprintf("for (mut int %s = 0; %s < %s; %s += 1) %s", i, i, count, i, check))
		}
	}
}
