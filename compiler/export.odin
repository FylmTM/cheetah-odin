// What Odin's checker says of the names in the source (-export-semantics), and the comparison of its types with the
// ones found here.
package compiler

import "core:encoding/json"
import "core:fmt"
import "core:odin/ast"
import "core:os"
import "core:slice"
import "core:strings"

Export_Entity :: struct {
	name:   string,
	kind:   string,
	pkg:    string,
	file:   int,
	offset: int,
	type:   int,
	size:   int,
	align:  int,
	value:  string,
	fields: []struct {
		name:   string,
		offset: int,
	},
}

Export_File :: struct {
	file:        int,
	uses:        []int,
	definitions: []int,
	inactive:    []int,
}

Export :: struct {
	version:  int,
	files:    []string,
	types:    []string,
	entities: []Export_Entity,
	exported: []Export_File,
}

// Adds what Odin says of some files to what it said of others. `why` is "" when that went well
add_export :: proc(into: ^Export, path: string) -> (why: string) {
	data, err := os.read_entire_file(path, context.allocator)
	if err != nil do return fmt.aprintf("%s: %v", path, err)
	from: Export
	if e := json.unmarshal(data, &from); e != nil {
		return fmt.aprintf("%s: %v", path, e)
	}
	if len(into.exported) == 0 {
		into^ = from
		return ""
	}
	files := make([dynamic]string)
	append(&files, ..into.files)
	known := make(map[string]int)
	for f, i in files do known[f] = i
	now := make([]int, len(from.files))
	for f, i in from.files {
		if f not_in known {
			known[f] = len(files)
			append(&files, f)
		}
		now[i] = known[f]
	}
	types, entities := len(into.types), len(into.entities)
	for &e in from.entities {
		if e.file >= 0 && e.file < len(now) do e.file = now[e.file]
		if e.type >= 0 do e.type += types
	}
	for &x in from.exported {
		x.file = now[x.file]
		for i := 1; i < len(x.uses); i += 2 {
			if x.uses[i] >= 0 do x.uses[i] += entities
		}
		for i := 1; i < len(x.definitions); i += 2 {
			if x.definitions[i] >= 0 do x.definitions[i] += entities
		}
	}
	into.files = files[:]
	into.types = slice.concatenate([][]string{into.types, from.types})
	into.entities = slice.concatenate([][]Export_Entity{into.entities, from.entities})
	into.exported = slice.concatenate([][]Export_File{into.exported, from.exported})
	return ""
}

take_export :: proc(c: ^Compiler, export: Export) {
	c.export = export
	for x in c.export.exported {
		file, ok := c.sources[path_key(c.export.files[x.file])]
		if !ok do continue
		file.seen = true
		for i := 0; i + 1 < len(x.uses); i += 2 {
			// A generic type is named by its instance first and then itself
			if x.uses[i] in file.uses do continue
			file.uses[x.uses[i]] = x.uses[i + 1]
		}
		for i := 0; i + 1 < len(x.definitions); i += 2 do file.defs[x.definitions[i]] = x.definitions[i + 1]
		for i := 0; i + 1 < len(x.inactive); i += 2 do append(&file.inactive, [2]int{x.inactive[i], x.inactive[i + 1]})
	}
}

is_inactive :: proc(file: ^Source_File, offset: int) -> bool {
	for r in file.inactive {
		if offset >= r[0] && offset < r[1] do return true
	}
	return false
}

entity_at :: proc(c: ^Compiler, file: ^Source_File, offset: int) -> (^Export_Entity, bool) {
	i, ok := file.uses[offset]
	if !ok do i, ok = file.defs[offset]
	if !ok || i >= len(c.export.entities) do return nil, false
	return &c.export.entities[i], true
}

// Odin's checker and this translator have to mean the same thing by a name
agree :: proc(c: ^Compiler, ident: ^ast.Ident, file: ^Source_File, offset: int, decl: ^Decl = nil) {
	if len(c.chosen) > 0 && c.chosen[fmt.tprintf("%s:%d", file.path, offset)] do return
	e, ok := entity_at(c, c.f.env.file, ident.pos.offset)
	if !ok || e.file < 0 || e.kind == "Import" || c.f.env.quiet do return
	if e.offset != offset || !same_path(normal(c.export.files[e.file]), file.path) {
		// Odin names what an alias is of
		if decl != nil {
			for d := next_name(c, decl); d != nil; d = next_name(c, d) {
				if d.kind == .Group ||
				   e.offset == d.ident.pos.offset && same_path(normal(c.export.files[e.file]), d.file.path) {
					return
				}
			}
		}
		line := 1 + strings.count(file.tree.src[:min(offset, len(file.tree.src))], "\n")
		error_at(
			c,
			ident.pos,
			fmt.aprintf(
				"internal: %s is taken for the one at %s(%d), and Odin means another",
				ident.name,
				file.path,
				line,
			),
			"please report this",
		)
	}
}

// The type found for a variable has to be the one Odin found
cross_check :: proc(c: ^Compiler, ident: ^ast.Ident, t: ^Type) {
	if c.f.generic || c.f.env.quiet do return
	i, has := c.f.env.file.defs[ident.pos.offset]
	if !has || i >= len(c.export.entities) do return
	e := c.export.entities[i]
	if e.type < 0 || e.type >= len(c.export.types) do return
	theirs := c.export.types[e.type]
	if same_type_text(theirs, t.odin) {
		c.checked += 1
		return
	}
	error_at(
		c,
		ident.pos,
		fmt.aprintf("internal: %s is taken for a %s, and Odin has it as a %s", ident.name, t.odin, theirs),
		"please report this",
	)
}

same_type_text :: proc(a, b: string) -> bool {
	if a == b do return true
	strip :: proc(s: string) -> string {
		b: strings.Builder
		for r in s {
			if r != ' ' do strings.write_rune(&b, r)
		}
		return strings.to_string(b)
	}
	return strip(a) == strip(b)
}

know_type :: proc(c: ^Compiler, name: string, t: ^Type) {
	types: map[string]^Type
	for k, v in c.f.env.types do types[k] = v
	types[name] = t
	c.f.env.types = types
}
