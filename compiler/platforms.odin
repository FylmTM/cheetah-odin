// `when` and files for one platform. A simulation is the same on every system, so nothing in it may depend on what it's
// built for.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

BY_THE_BUILD :: "the match is translated once, and native code is built for each system and with other flags: the two would have other rules. @(system, dev), @(on, dev) and @(command, dev) are only in builds for developing"

// The system that a file is of by its name: move_windows.odin, move_linux_amd64.odin
system_in_name :: proc(path: string) -> string {
	name := strings.to_lower(path[strings.last_index_byte(path, '/') + 1:])
	name = strings.trim_suffix(name, ".odin")
	name = strings.trim_suffix(name, "_test")
	parts := strings.split(name, "_")
	if len(parts) < 2 do return "" // The last word alone counts: main_windows_rules.odin is of no system
	switch part := parts[len(parts) - 1]; part {
	case "windows",
	     "linux",
	     "darwin",
	     "freebsd",
	     "openbsd",
	     "netbsd",
	     "wasi",
	     "js",
	     "orca",
	     "essence",
	     "freestanding",
	     "haiku",
	     "amd64",
	     "arm64",
	     "arm32",
	     "i386",
	     "wasm32",
	     "wasm64p32",
	     "riscv64":
		return part
	}
	return ""
}

// What in a `when`'s condition is another in another build, or on another system: a constant of the compiler's, or one
// that comes from it `inside`: it's written in the procedure that's translated now, whose own names come first
by_the_build :: proc(c: ^Compiler, file: ^Source_File, e: ^ast.Expr, inside := true) -> (what: string) {
	Look :: struct {
		c:      ^Compiler,
		file:   ^Source_File,
		seen:   map[^Decl]bool,
		what:   string,
		inside: bool,
	}
	look: Look
	look.c, look.file, look.inside = c, file, inside && c.f != nil
	inspect :: proc(l: ^Look, e: ^ast.Expr) {
		if e == nil do return
		context.user_ptr = l
		ast.inspect(
			e,
			proc(node: ^ast.Node) -> bool {
				l := (^Look)(context.user_ptr)
				if node == nil || l.what != "" do return false
				d: ^Decl
				#partial switch x in node.derived {
				case ^ast.Basic_Directive:
					if x.name == "config" || x.name == "defined" do l.what = fmt.aprintf("#%s", x.name)
				case ^ast.Ident:
					// One that is translated itself
					if l.inside && (find_local(l.c, x.name) != nil || x.name in l.c.f.env.types) do return true
					d = known_decl(l.file, x.name)
					// A field, a parameter or an enum's value of the same name isn't it: Odin knows which it is
					if e, known := entity_at(l.c, l.file, x.pos.offset);
					   known &&
					   d != nil &&
					   d.ident != nil &&
					   (e.kind == "Variable" || e.kind == "Constant" || e.kind == "Field") &&
					   e.file >= 0 &&
					   e.offset != d.ident.pos.offset {
						return true
					}
					if d == nil && strings.has_prefix(x.name, "ODIN_") do l.what = x.name
				case ^ast.Selector_Expr:
					if of, ok := x.expr.derived_expr.(^ast.Ident); ok {
						if dir, imported := l.file.imports[of.name]; imported {
							if p, read := l.c.packages[dir]; read {
								d = p.scope[x.field.name]
							} else if dir != "core:math" {
								// A package of Odin's has its own for each system
								l.what = fmt.aprintf("%s.%s", of.name, x.field.name)
							}
							follow(l, d)
							return false
						}
					}
					inspect(l, x.expr) // And not a field's name, which can be a constant's too
					return false
				case ^ast.Field:
					inspect(l, x.type)
					inspect(l, x.default_value)
					return false
				case ^ast.Bit_Field_Field:
					inspect(l, x.type)
					inspect(l, x.bit_size)
					return false
				case ^ast.Enum_Type:
					inspect(l, x.base_type)
					for f in x.fields {
						if fv, valued := f.derived_expr.(^ast.Field_Value); valued do inspect(l, fv.value)
					}
					return false
				case ^ast.Field_Value:
					inspect(l, x.field) // Which can be an array's index
					inspect(l, x.value)
					return false
				case ^ast.Implicit_Selector_Expr:
					return false
				case ^ast.Proc_Lit:
					// Its body is translated by itself
					if x.type.results != nil {
						for f in x.type.results.list do inspect(l, f.type)
					}
					return false
				}
				follow(l, d)
				return true
			},
		)
	}
	follow :: proc(l: ^Look, d: ^Decl) {
		if d == nil || d.pkg.api || l.seen[d] do return
		l.seen[d] = true
		file, inside := l.file, l.inside
		l.file, l.inside = d.file, false
		for w in d.when_ do inspect(l, w)
		// `size_of(T)` asks for what T has
		if (d.kind == .Constant || d.kind == .Type) && d.value != nil do inspect(l, d.value)
		if d.node != nil && d.kind != .Type do inspect(l, d.node.type) // ...and `len(v)` for the type of v
		if d.kind == .Variable && d.node != nil && d.node.type == nil do inspect(l, d.value)
		if lit := proc_lit_of(d); d.kind == .Procedure && lit != nil do inspect(l, lit)
		l.file, l.inside = file, inside
	}
	inspect(&look, e)
	return look.what
}

// A name of the simulation that's there only in some builds
same_in_all :: proc(c: ^Compiler, d: ^Decl) {
	if d == nil || d.pkg.api || len(d.when_) == 0 do return
	if !d.asked {
		d.asked = true
		for w in d.when_ {
			if d.differs = by_the_build(c, d.file, w, false); d.differs != "" {
				d.differs_at = w.pos
				break
			}
		}
	}
	if d.differs != "" {
		error_at(
			c,
			d.differs_at,
			fmt.aprintf("%s is by %s here, which isn't the same in every build", d.name, d.differs),
			BY_THE_BUILD,
		)
	}
}

// `#+private file` before the package's name
tagged :: proc(file: ^Source_File, what: string) -> bool {
	for t in file.tree.tags {
		words := strings.fields(strings.trim_prefix(t.text, "#"))
		if strings.has_prefix(strings.join(words, " "), what) do return true
	}
	return false
}
