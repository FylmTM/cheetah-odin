// The Odin package that `cheetah bind` makes of a Purr package: its constants, types and functions, and a list of what
// there's no way to say in Odin.
package build

import "../compiler"
import "core:fmt"
import "core:path/filepath"
import "core:slice"
import "core:strings"

// `own`: it's a package by its folder, not one of Cheetah's. `left`: how many functions aren't in it.
@(private)
bound_text :: proc(
	p: ^Purr_Package,
	folder: string,
	own: bool,
	known: map[string]^Purr_Package,
) -> (
	text: string,
	left: int,
) {
	w := Writer {
		p     = p,
		known = known,
	}
	for d in p.decls {
		switch d.kind {
		case "const":
			write_constant(&w, d)
		case "enum":
			write_enum(&w, d)
		case:
			write_struct(&w, d)
		}
	}
	left = write_functions(&w)
	if strings.builder_len(w.no) > 0 {
		fmt.sbprintf(&w.b, "\n// What there is no way to say in Odin yet:\n%s", strings.to_string(w.no))
	}
	return strings.concatenate({head_text(&w, folder, own), strings.to_string(w.b)}), left
}

// After all else, which says what it imports
@(private = "file")
head_text :: proc(w: ^Writer, folder: string, own: bool) -> string {
	said := w.p.name
	if own {
		way, err := filepath.rel(folder, w.p.folder, context.allocator)
		said = slashes(way) if err == nil else w.p.folder
		if !strings.contains(said, "/") do said = fmt.aprintf("./%s", said)
	}
	b: strings.Builder
	fmt.sbprintf(
		&b,
		"// Made by `cheetah bind %s` from the package's own Purr sources: changes here are lost.\npackage %s\n\n",
		said,
		odin_name(w.p.name),
	)
	names := make([dynamic]string)
	for name in w.uses do append(&names, name)
	slice.sort(names[:])
	for name in names do fmt.sbprintf(&b, "import \"%s\"\n", w.uses[name])
	fmt.sbprintf(&b, "\n// Which package a match with this in it is built with\nPURR_PACKAGE :: \"%s\"\n", said)
	return strings.to_string(b)
}

@(private = "file")
write_constant :: proc(w: ^Writer, d: Purr_Decl) {
	value, _, ok := value_text(w, d.fields[0].value, d.fields[0].type)
	type := type_text(w, d.fields[0].type)
	if !ok || type == "" {
		fmt.sbprintf(&w.no, "//	const %s\n", d.name)
		return
	}
	strings.write_string(&w.b, "\n")
	write_note(&w.b, d.note)
	fmt.sbprintf(&w.b, "%s : %s : %s\n", constant_name(d.name), type, value)
}

@(private = "file")
write_enum :: proc(w: ^Writer, d: Purr_Decl) {
	strings.write_string(&w.b, "\n")
	write_note(&w.b, d.note)
	fmt.sbprintf(&w.b, "@(purr=\"%s.%s\")\n%s :: enum i32 {{\n", w.p.space, d.name, w.p.odin[d.name])
	for m in d.fields {
		above := goes_above(m.note)
		if above do write_note(&w.b, m.note, "\t")
		fmt.sbprintf(&w.b, "\t%s", m.name)
		if value, _, ok := value_text(w, m.value, &Purr_Type{name = "int"}); ok && len(m.value) > 0 {
			fmt.sbprintf(&w.b, " = %s", value)
		}
		fmt.sbprintf(&w.b, ",%s%s\n", " " if m.note != "" && !above else "", one_line(m.note) if !above else "")
	}
	strings.write_string(&w.b, "}\n")
}

// A component, a singleton, an event or a plain struct, and a constant with what it begins with
@(private = "file")
write_struct :: proc(w: ^Writer, d: Purr_Decl) {
	name := w.p.odin[d.name]
	strings.write_string(&w.b, "\n")
	write_note(&w.b, d.note)
	fmt.sbprintf(
		&w.b,
		"@(purr=\"%s.%s\"%s%s)\n%s :: struct {{\n",
		w.p.space,
		d.name,
		fmt.tprintf(", %s", d.kind) if d.kind != "struct" else "",
		", sparse" if strings.contains(d.attributes, "[Sparse]") else "",
		name,
	)
	begins := make([dynamic]string)
	for f in d.fields {
		if strings.contains(f.attributes, "[Native]") do continue // The package's own, that nobody else reads
		type := type_text(w, f.type)
		if type == "" {
			fmt.sbprintf(&w.no, "//	%s.%s, a %s\n", d.name, f.name, f.type.name)
			continue
		}
		if d.kind == "data" do type = as_slice(type) // A constant's
		field := odin_name(f.name)
		tag := fmt.aprintf(" `purr:\"%s\"`", f.name) if compiler.camel(field) != f.name else ""
		above := goes_above(f.note)
		if above do write_note(&w.b, f.note, "\t")
		fmt.sbprintf(
			&w.b,
			"\t%s: %s%s,%s\n",
			field,
			type,
			tag,
			fmt.tprintf(" %s", f.note) if f.note != "" && !above else "",
		)
		value, zero, ok := value_text(w, f.value, f.type)
		// What's in it begins as it does by itself
		if len(f.value) == 0 && !f.type.maybe && f.type.count == "" {
			if own := begins_as(w, f.type.name); own != "" do value, zero = own, false
		}
		if !ok {
			fmt.sbprintf(&w.no, "//	what %s.%s begins with\n", d.name, f.name)
		} else if !zero {
			append(&begins, fmt.aprintf("%s = %s", field, value))
		}
	}
	strings.write_string(&w.b, "}\n")
	if len(begins) == 0 do return
	fmt.sbprintf(
		&w.b,
		"// What a %s begins with. A literal without it is zero where it says nothing.\n@(initial) %s :: %s{{%s}}\n",
		name,
		initial_name(name),
		name,
		strings.join(begins[:], ", "),
	)
}

// ---------------------------------------------------------------------------------------------------------- functions

// Those of one name are one procedure group in Odin
@(private = "file")
write_functions :: proc(w: ^Writer) -> (left: int) {
	find_views(w.p)
	groups: map[string][dynamic]string // Odin's name -> the procedures of it
	order := make([dynamic]string)
	for f in w.p.functions {
		if f.view {
			left += 1
			fmt.sbprintf(&w.no, "//	%s, which only a view can call\n", f.name)
			continue
		}
		text, why := function_text(w, f)
		if why != "" {
			left += 1
			fmt.sbprintf(&w.no, "//	%s%s, for %s\n", fmt.tprintf("%s.", f.of) if f.of != "" else "", f.name, why)
			continue
		}
		name := odin_name(f.name)
		if name not_in groups {
			groups[name] = make([dynamic]string)
			append(&order, name)
		}
		append(&groups[name], text)
	}
	if len(order) > 0 do w.uses["sim"] = "cheetah:sim"
	for name in order {
		list := groups[name]
		strings.write_string(&w.b, "\n")
		if len(list) > 1 {
			fmt.sbprintf(&w.b, "%s :: proc{{", name)
			for _, i in list do fmt.sbprintf(&w.b, "%s%s_%d", ", " if i > 0 else "", name, i + 1)
			strings.write_string(&w.b, "}\n")
		}
		for one, i in list {
			own_name := name if len(list) == 1 else fmt.tprintf("%s_%d", name, i + 1)
			whole, _ := strings.replace(one, "\nNAME :: ", fmt.tprintf("\n%s :: ", own_name), 1)
			strings.write_string(&w.b, whole)
		}
	}
	return left
}

// Marks the functions that only a view can call: those that read what a match can't, and what calls them
@(private = "file")
find_views :: proc(p: ^Purr_Package) {
	is_view :: proc(p: ^Purr_Package, name: string) -> bool {
		for f in p.functions {
			if f.view && f.name == name do return true
		}
		return p.local[name]
	}
	for more := true; more; {
		more = false
		for &f in p.functions {
			if f.view do continue
			for used in f.uses {
				if !is_view(p, used) do continue
				f.view, more = true, true
				break
			}
		}
	}
}

// Its declaration, called NAME for now. `why`: what of it there's no way to say
@(private = "file")
function_text :: proc(w: ^Writer, f: Purr_Function) -> (text, why: string) {
	call, params, results: strings.Builder
	given, returned := 0, 0 // Parameters, and `out` ones, which are results in Odin
	if f.of != "" {
		type := w.p.odin[f.of]
		fmt.sbprintf(&params, "%s: %s%s", odin_name(f.of), "^" if f.mut else "", type)
		if type == "" do why = f.of
		fmt.sbprintf(&call, "{{0}}.%s(", f.name)
		given = 1
	} else {
		fmt.sbprintf(&call, "%s.%s(", w.p.space, f.name)
	}
	for v, i in f.params {
		type := type_text(w, v.type)
		if type == "" do why = v.type.name
		// One that's only read
		if v.type.name == "List" && !v.type.maybe && !v.out && !v.mut do type = as_slice(type)
		if i > 0 do strings.write_string(&call, ", ")
		if v.out {
			fmt.sbprintf(&call, "out {{r%d}}", returned)
			fmt.sbprintf(&results, "%s%s: %s", ", " if returned > 0 else "", odin_name(v.name), type)
			returned += 1
			continue
		}
		fmt.sbprintf(&call, "{{%d}}", given)
		name := odin_name(v.name)
		if f.of != "" && name == odin_name(f.of) do name = fmt.aprintf("%s_", name)
		fmt.sbprintf(&params, "%s%s: %s%s", ", " if given > 0 else "", name, "^" if v.mut else "", type)
		if len(v.value) > 0 {
			value, _, ok := value_text(w, v.value, v.type)
			if !ok do why = "a default value"
			fmt.sbprintf(&params, " = %s", value)
		}
		given += 1
	}
	strings.write_byte(&call, ')')
	gives := ""
	if f.result.name == "void" {
		if returned > 0 do gives = fmt.aprintf(" -> (%s)", strings.to_string(results))
	} else {
		type := type_text(w, f.result)
		if type == "" do why = f.result.name
		if returned == 0 {
			gives = fmt.aprintf(" -> %s", type)
		} else {
			name := "ok" if type == "bool" else "result"
			gives = fmt.aprintf(" -> (%s, %s: %s)", strings.to_string(results), name, type)
		}
	}
	b: strings.Builder
	write_note(&b, f.note)
	fmt.sbprintf(
		&b,
		"@(purr=\"%s\", simulation)\nNAME :: proc(%s)%s {{ sim.only_in_a_match() }}\n",
		strings.to_string(call),
		strings.to_string(params),
		gives,
	)
	return strings.to_string(b), why
}

@(private = "file")
as_slice :: proc(type: string) -> string {
	DYNAMIC :: "[dynamic]"
	return fmt.aprintf("[]%s", type[len(DYNAMIC):]) if strings.has_prefix(type, DYNAMIC) else type
}

// ----------------------------------------------------------------------------------------------------------- comments

@(private = "file")
write_note :: proc(b: ^strings.Builder, note: string, indent := "") {
	rest := note
	for l in strings.split_lines_iterator(&rest) {
		if l != "" do fmt.sbprintf(b, "%s%s\n", indent, l)
	}
}

// Whether a comment has no room behind what it's about
@(private = "file")
goes_above :: proc(note: string) -> bool {return len(note) > 60 || strings.contains(strings.trim_space(note), "\n")}

@(private = "file")
one_line :: proc(note: string) -> string {
	text := strings.trim_space(note)
	if !strings.contains(text, "\n") do return text
	joined, _ := strings.replace_all(text, "\n//", "")
	return joined
}
