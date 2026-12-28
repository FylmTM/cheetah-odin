// The whole of a simulation: from its packages, and what Odin's checker says of them, to one Purr source.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:os"
import "core:slice"
import "core:strings"

Result :: struct {
	purr_source:     string, // The whole of the lowered source
	lines:           [dynamic]Pos, // Where each of its lines comes from
	checked:         int, // Variables whose type agreed with Odin's
	systems:         int,
	names:           [dynamic][2]string, // What has another name in Purr than in Odin: that, and the Odin one
	packages:        []string, // The folders of the game's own it's made of
	loads:           []string, // The files that they `#load`
	load_names:      map[string]string, // The same, by the names that Purr's source has for them, beside itself
	roles:           map[string]string, // Of the game's own structs, by "folder|name": "component", "event" ..., or ""
	// The procedures of cheetah:sim, and of others like it, that nothing but a match can run, by "folder|name"
	simulation_only: map[string]bool,
	package_names:   map[string]string, // By their folders
	purr_packages:   string, // The packages of Cheetah's it uses, as purr.packages has them
}

// Reads the simulation in `dir`. What it takes from Odin's checker comes after, from take_export.
make_compiler :: proc(dir: string, collections: map[string]string) -> ^Compiler {
	c := new(Compiler)
	c.collections = collections
	c.trace = os.get_env("CHEETAH_TRACE", context.temp_allocator) != ""
	init_types(c)
	c.root = load_package(c, dir)
	for p in c.ordered {
		if p.api && p.name == "sim" do c.sim = p
	}
	return c
}

// Lowers everything the simulation has: what the attributes mark, and whatever those reach
compile :: proc(c: ^Compiler) -> (result: Result, ok: bool) {
	folders, purr_packages: [dynamic]string
	for p in c.ordered {
		if !p.api do append(&folders, p.dir)
		if p.purr != "" do append(&purr_packages, fmt.aprintf("%s\n", p.purr))
	}
	result.packages = folders[:]
	result.purr_packages = strings.concatenate(purr_packages[:])
	if len(c.errors) > 0 do return // The sources can't even be read
	if c.sim == nil {
		at := c.root.files[0].tree.pkg_token.pos if len(c.root.files) > 0 else Pos{file = c.root.dir}
		error_at(c, at, "the simulation doesn't import cheetah:sim", "`import \"cheetah:sim\"`")
		return
	}
	index_packages(c)
	note_declared(c, &result)
	reserve_names(c)
	program: Program
	for d in declarations(c) do lower_marked(c, d, &program)
	read_initial_values(c)
	for len(c.queue) > 0 do lower_instance(c, pop_front(&c.queue))
	finish_task_asks(c)
	check_world_ways(c)
	if len(c.errors) > 0 {
		slice.stable_sort_by(c.errors[:], proc(a, b: Diagnostic) -> bool {
			if a.pos.file != b.pos.file do return a.pos.file < b.pos.file
			return a.pos.offset < b.pos.offset
		})
		return
	}
	place_prepared(c)
	assemble(c, &result, program)
	for d in declarations(c) {
		if d.purr_name != "" && d.purr_name != d.name do append(&result.names, [2]string{d.purr_name, d.name})
	}
	note_loads(c, &result)
	result.checked = c.checked
	result.systems = program.systems
	return result, true
}

// ----------------------------------------------------------------------------------------------------------- its steps

@(private = "file")
index_packages :: proc(c: ^Compiler) {
	for p, i in c.ordered {
		index_package(c, p)
		if p.api || len(p.files) == 0 do continue
		at := p.files[0].tree.pkg_token.pos
		seen := false
		for f in p.files do seen |= f.seen
		if !seen {
			error_at(
				c,
				at,
				"Odin's checker said nothing of this package",
				"a file that this platform leaves out can't be part of a simulation, which is the same everywhere",
			)
		}
		for other in c.ordered[:i] {
			if !other.api && other.name == p.name {
				error_at(
					c,
					at,
					fmt.aprintf("two packages of the simulation are called %s", p.name),
					fmt.aprintf("the other is %s", other.dir),
				)
			}
		}
	}
}

// What the checks of the native side ask about each package's declarations
@(private = "file")
note_declared :: proc(c: ^Compiler, result: ^Result) {
	for p in c.ordered {
		if !p.api do result.package_names[p.dir] = p.name
		for name, d in p.scope {
			key := fmt.aprintf("%s|%s", p.dir, name)
			if p.api {
				if "simulation" in d.attributes do result.simulation_only[key] = true
				if role := role_of_decl(d); role != "" do result.roles[key] = role // Cheetah's own: sim.Owner
			} else if d.value != nil {
				if _, is_struct := d.value.derived_expr.(^ast.Struct_Type); is_struct {
					result.roles[key] = role_of_decl(d)
				}
			}
		}
	}
}

// The names of what the match has are kept for those: a helper of the same name in another package gives way
@(private = "file")
reserve_names :: proc(c: ^Compiler) {
	for f in c.root.files {
		for d in f.tree.decls {
			if v, ok := d.derived_stmt.(^ast.Value_Decl); ok {
				for n in v.names {
					if id, is := n.derived_expr.(^ast.Ident); is {
						if decl := known_decl(f, id.name); decl != nil && decl.kind != .Constant do global_name(c, decl)
					}
				}
			}
		}
	}
}

// What's found of the program as a whole while its declarations are gone through
@(private = "file")
Program :: struct {
	settings: ^Decl,
	scenes:   int,
	systems:  int,
}

// Lowers a declaration that an attribute marks. The others are lowered once something uses them
@(private = "file")
lower_marked :: proc(c: ^Compiler, d: ^Decl, program: ^Program) {
	role, ok := marked_role(c, d)
	if !ok || role == nil do return
	same_in_all(c, d)
	if !check_marks(c, d, role) do return
	switch role.word {
	case "component", "prefab", "event":
		purr_type(c, d.type)
	case "singleton":
		declared_type(c, d.type, true)
	case "scene":
		program.scenes += 1
		purr_type(c, d.type)
	case "row":
		row_of(c, d.type)
	case "input":
		declare_input(c, d.type)
	case "system":
		program.systems += 1
		lower_role(c, d, "system")
	case "on":
		lower_role(c, d, "handler")
	case "command", "prepare":
		lower_role(c, d, role.word)
	case "sample", "sanitize", "extrapolate":
		params := params_of(c, d, nil) // The rest is looked at with the input itself, and there may be none
		of := need_type(c, {file = d.file}, params[0].node) if len(params) > 0 && params[0].node != nil else nil
		if of == nil || !is_invalid(of) && (of.kind != .Pointer || role_of(of.elem) != "input") {
			error_at(
				c,
				d.ident.pos,
				fmt.aprintf("a @(%s) procedure takes the input to change: `controls: ^Controls`", role.word),
			)
		}
	case "settings":
		if program.settings != nil {
			error_at(c, d.ident.pos, fmt.aprintf("the settings are in %s already", program.settings.name))
			return
		}
		program.settings = d
		declare_settings(c, d)
	case "task", "initial": // A task is lowered where it's started, and initial values with their type
	}
}

// Everything the simulation's packages declare, in the order of the sources
declarations :: proc(c: ^Compiler) -> []^Decl {
	if c.decls == nil {
		decls: [dynamic]^Decl
		for p in c.ordered {
			if !p.api {
				for _, d in p.scope do append(&decls, d)
				append(&decls, ..p.private[:])
			}
		}
		slice.sort_by(decls[:], proc(a, b: ^Decl) -> bool {return a.order < b.order})
		c.decls = decls[:]
	}
	return c.decls
}

// ----------------------------------------------------------------------------------------------------- the Purr source

// Puts all that was lowered together, in the order of the sources, and the helpers after it
@(private = "file")
assemble :: proc(c: ^Compiler, result: ^Result, program: Program) {
	slice.stable_sort_by(c.chunks[:], proc(a, b: ^Chunk) -> bool {
		if a.order != b.order do return a.order < b.order
		return a.sub < b.sub
	})
	b: strings.Builder
	line :: proc(b: ^strings.Builder, result: ^Result, text: string, pos: Pos, indent := 0) {
		for _ in 0 ..< indent do strings.write_string(b, "    ")
		strings.write_string(b, text)
		strings.write_byte(b, '\n')
		append(&result.lines, pos)
	}
	top := Pos {
		file   = c.root.files[0].path,
		line   = 1,
		column = 1,
	}
	line(&b, result, "// Made by `cheetah` from the Odin sources. Changes here are lost.", top)
	if program.settings == nil do line(&b, result, fmt.aprintf("settings {{ title = \"%s\"; }}", c.root.name), top)
	if program.scenes == 0 do line(&b, result, "scene Main { }", top)
	for chunk in c.chunks {
		line(&b, result, "", chunk.pos)
		for l in chunk.lines do line(&b, result, l.text, l.pos if l.pos.file != "" else chunk.pos, l.indent)
	}
	names: [dynamic]string
	for n in c.helpers do append(&names, n)
	slice.sort(names[:])
	for n in names {
		line(&b, result, "", top)
		for l in strings.split_lines(c.helpers[n]) do line(&b, result, l, top)
	}
	result.purr_source = strings.to_string(b)
}

@(private = "file")
note_loads :: proc(c: ^Compiler, result: ^Result) {
	loads: [dynamic]string
	for key, name in c.loaded {
		path := key[strings.index_byte(key, ' ') + 1:] // After the type it's loaded as
		result.load_names[name] = path
		if !slice.contains(loads[:], path) do append(&loads, path)
	}
	slice.sort(loads[:])
	result.loads = loads[:]
}

// Writes the source and its map. What's there already stays when it's the same, so nothing is built again for nothing.
write_result :: proc(result: Result, path: string) -> bool {
	b: strings.Builder
	for p, i in result.lines do fmt.sbprintf(&b, "%d\t%s\t%d\t%d\n", i + 1, p.file, p.line, p.column)
	for n in result.names do fmt.sbprintf(&b, "name\t%s\t%s\n", n[0], n[1]) // Cheetah says the second for the first
	return write_if_new(path, result.purr_source) && write_if_new(fmt.tprintf("%s.map", path), strings.to_string(b))
}

write_if_new :: proc(path, text: string) -> bool {
	if old, err := os.read_entire_file(path, context.temp_allocator); err == nil && string(old) == text do return true
	return os.write_entire_file(path, transmute([]byte)text) == nil
}
