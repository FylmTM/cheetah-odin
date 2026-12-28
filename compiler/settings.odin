// The game's `@(settings)` as Purr's `settings { ... }`.
package compiler

import "core:fmt"
import "core:odin/ast"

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
