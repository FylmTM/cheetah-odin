package compiler

import "core:fmt"
import "core:odin/ast"
import "core:os"
import "core:slice"
import "core:strings"

Result :: struct {
	purr_source:   string, // The whole of the lowered source
	lines:         [dynamic]Pos, // Where each of its lines comes from
	checked:       int,
	systems:       int,
	names:         [dynamic][2]string, // What has another name in Purr than in Odin: that, and the Odin one
	packages:      []string, // The folders of the game's own it's made of
	loads:         []string, // The files that they `#load`
	roles:         map[string]string, // Of the game's own structs, by "folder|name": "component", "event" ..., or ""
	// The procedures of cheetah:sim, and of others like it, that nothing but a match can run, by "folder|name"
	only_there:    map[string]bool,
	package_names: map[string]string, // By their folders
	purr_packages: string, // The packages of Cheetah's it uses, as purr.packages has them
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
	folders: [dynamic]string
	for p in c.ordered {
		if !p.api do append(&folders, p.dir)
	}
	result.packages = folders[:]
	listed: strings.Builder
	for p in c.ordered {
		if p.purr != "" do fmt.sbprintf(&listed, "%s\n", p.purr)
	}
	result.purr_packages = strings.to_string(listed)
	if len(c.errors) > 0 do return
	if c.sim == nil {
		at := c.root.files[0].tree.pkg_token.pos if len(c.root.files) > 0 else Pos{file = c.root.dir}
		error_at(c, at, "the simulation doesn't import cheetah:sim", "`import \"cheetah:sim\"`")
		return
	}
	for p in c.ordered {
		index_package(c, p)
		seen := p.api
		for f in p.files do seen |= f.seen
		if !seen && len(p.files) > 0 {
			error_at(
				c,
				p.files[0].tree.pkg_token.pos,
				"Odin's checker said nothing of this package",
				"a file that this platform leaves out can't be part of a simulation, which is the same everywhere",
			)
		}
	}
	// Cheetah's own components: sim.Owner
	for p in c.ordered {
		if p.api {
			for name, d in p.scope {
				if "simulation" in d.attributes do result.only_there[fmt.aprintf("%s|%s", p.dir, name)] = true
			}
			for name, d in p.scope {
				if role := role_of_decl(d); role != "" do result.roles[fmt.aprintf("%s|%s", p.dir, name)] = role
			}
		} else {
			result.package_names[p.dir] = p.name
			for name, d in p.scope {
				if d.value != nil {
					if _, is_struct := d.value.derived_expr.(^ast.Struct_Type); is_struct {
						result.roles[fmt.aprintf("%s|%s", p.dir, name)] = role_of_decl(d)
					}
				}
			}
		}
	}
	reserve_names(c)
	for p, i in c.ordered {
		if !p.api && len(p.files) > 0 {
			for other in c.ordered[:i] {
				if !other.api && other.name == p.name {
					error_at(
						c,
						p.files[0].tree.pkg_token.pos,
						fmt.aprintf("two packages of the simulation are called %s", p.name),
						fmt.aprintf("the other is %s", other.dir),
					)
				}
			}
		}
	}

	decls := declarations(c)
	ROLES :: []string {
		"component",
		"singleton",
		"event",
		"input",
		"scene",
		"prefab",
		"row",
		"system",
		"on",
		"command",
		"task",
		"settings",
		"initial",
		"sample",
		"sanitize",
		"extrapolate",
		"prepare",
	}
	settings: ^Decl
	scenes := 0
	for d in decls {
		roles: [dynamic]string
		for r in ROLES {
			if attribute(d, r) do append(&roles, r)
		}
		if len(roles) > 1 {
			error_at(c, d.ident.pos, fmt.aprintf("%s can't be both a %s and a %s", d.name, roles[0], roles[1]))
			continue
		}
		if len(roles) == 0 {
			for a in d.attributes {
				switch a {
				case "sparse",
				     "shown",
				     "each",
				     "field",
				     "after",
				     "before",
				     "stage",
				     "fixed",
				     "channel",
				     "unordered",
				     "secret",
				     "number",
				     "dev":
					error_at(
						c,
						d.ident.pos,
						fmt.aprintf("@(%s) says nothing by itself", a),
						"it goes beside @(system), @(on), @(command), @(component), @(event) or @(scene)",
					)
				}
			}
			continue
		}
		same_in_all(c, d)
		role := roles[0]
		type_role :=
			role == "component" ||
			role == "singleton" ||
			role == "event" ||
			role == "input" ||
			role == "scene" ||
			role == "prefab" ||
			role == "row"
		if type_role {
			t := type_of_decl(c, d)
			if t == nil || t.kind != .Struct {
				error_at(c, d.ident.pos, fmt.aprintf("@(%s) goes on a struct", role))
				continue
			}
		} else if role != "settings" && role != "initial" && d.kind != .Procedure {
			error_at(c, d.ident.pos, fmt.aprintf("@(%s) goes on a procedure", role))
			continue
		}
		only :: proc(c: ^Compiler, d: ^Decl, role: string, allowed: ..string) {
			for a in d.attributes {
				if a != role && a != "private" && a != "require" && !slice.contains(allowed, a) {
					error_at(c, d.ident.pos, fmt.aprintf("@(%s) says nothing on a %s", a, role))
				}
			}
			for a, value in d.attributes {
				switch a {
				case "after", "before", "stage", "field", "channel", "number", "private":
					if value == nil && a != "private" {
						error_at(c, d.ident.pos, fmt.aprintf("@(%s) needs a value", a), fmt.aprintf("`%s=...`", a))
					}
				case:
					if value != nil {
						error_at(c, value.pos, fmt.aprintf("@(%s) takes no value: it's there or it isn't", a))
					}
				}
			}
		}
		switch role {
		case "component":
			only(c, d, role, "sparse")
			purr_type(c, d.type)
		case "singleton":
			only(c, d, role)
			declared_type(c, d.type, true)
		case "prefab":
			only(c, d, role)
			purr_type(c, d.type)
		case "event":
			only(c, d, role, "shown")
			purr_type(c, d.type)
		case "scene":
			only(c, d, role, "number")
			scenes += 1
			purr_type(c, d.type)
		case "row":
			only(c, d, role)
			row_of(c, d.type)
		case "input":
			only(c, d, role)
			declare_input(c, d.type)
		case "system":
			only(c, d, role, "after", "before", "stage", "fixed", "dev")
			lower_role(c, d, "system")
			result.systems += 1
		case "on":
			only(c, d, role, "after", "before", "stage", "each", "field", "dev")
			lower_role(c, d, "handler")
		case "command":
			only(c, d, role, "channel", "unordered", "secret", "dev")
			lower_role(c, d, "command")
		case "task":
			only(c, d, role)
		case "prepare":
			only(c, d, role)
			lower_role(c, d, "prepare")
		case "sample", "sanitize", "extrapolate":
			only(c, d, role)
			params := params_of(c, d, nil) // The rest is looked at with the input itself, and there may be none
			of := need_type(c, {file = d.file}, params[0].node) if len(params) > 0 && params[0].node != nil else nil
			if of == nil || !is_invalid(of) && (of.kind != .Pointer || role_of(of.elem) != "input") {
				error_at(
					c,
					d.ident.pos,
					fmt.aprintf("a @(%s) procedure takes the input to change: `controls: ^Controls`", role),
				)
			}
		case "initial":
			only(c, d, role)
		case "settings":
			only(c, d, role)
			if settings != nil {
				error_at(c, d.ident.pos, fmt.aprintf("the settings are in %s already", settings.name))
				continue
			}
			settings = d
			declare_settings(c, d)
		}
	}
	c.initial_read = c.initial_read || true
	for len(c.queue) > 0 {
		inst := pop_front(&c.queue)
		lower_instance(c, inst)
	}
	finish_task_asks(c)
	check_put_back(c)
	if len(c.errors) > 0 {
		slice.stable_sort_by(c.errors[:], proc(a, b: Diagnostic) -> bool {
			if a.pos.file != b.pos.file do return a.pos.file < b.pos.file
			return a.pos.offset < b.pos.offset
		})
		return
	}

	place_prepared(c)
	slice.stable_sort_by(c.chunks[:], proc(a, b: ^Chunk) -> bool {
		if a.order != b.order do return a.order < b.order
		return a.sub < b.sub
	})
	b: strings.Builder
	line :: proc(b: ^strings.Builder, result: ^Result, text: string, pos: Pos) {
		strings.write_string(b, text)
		strings.write_byte(b, '\n')
		append(&result.lines, pos)
	}
	top := Pos {
		file   = c.root.files[0].path,
		line   = 1,
		column = 1,
	}
	line(&b, &result, "// Made by `cheetah` from the Odin sources. Changes here are lost.", top)
	if settings == nil do line(&b, &result, fmt.aprintf("settings {{ title = \"%s\"; }}", c.root.name), top)
	if scenes == 0 do line(&b, &result, "scene Main { }", top)
	for chunk in c.chunks {
		line(&b, &result, "", chunk.pos)
		for l in chunk.lines {
			indented: strings.Builder
			for _ in 0 ..< l.indent do strings.write_string(&indented, "    ")
			strings.write_string(&indented, l.text)
			line(&b, &result, strings.to_string(indented), l.pos if l.pos.file != "" else chunk.pos)
		}
	}
	names: [dynamic]string
	for n in c.helpers do append(&names, n)
	slice.sort(names[:])
	for n in names {
		line(&b, &result, "", top)
		for l in strings.split_lines(c.helpers[n]) do line(&b, &result, l, top)
	}
	result.purr_source = strings.to_string(b)
	for d in declarations(c) {
		if d.purr_name != "" && d.purr_name != d.name do append(&result.names, [2]string{d.purr_name, d.name})
	}
	result.checked = c.checked
	loads: [dynamic]string
	for key in c.loaded {
		if path := key[strings.index_byte(key, ' ') + 1:]; !slice.contains(loads[:], path) do append(&loads, path)
	}
	slice.sort(loads[:])
	result.loads = loads[:]
	return result, true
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
