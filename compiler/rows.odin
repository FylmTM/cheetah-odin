// Queries: a `[]Row` parameter of a system, each of whose rows is an entity with these components.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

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
