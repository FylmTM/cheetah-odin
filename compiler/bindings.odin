package compiler

import "core:fmt"
import "core:hash"
import "core:odin/ast"
import "core:path/filepath"
import "core:slice"
import "core:strings"
import "core:unicode/utf8"

// What native code needs to know of the match: what each type and field is called there (names.json), and the commands
// as Odin procedures (the generated `commands` package).

Command :: struct {
	decl:   ^Decl,
	name:   string, // In the match
	params: []Command_Param,
	entity: bool, // It's sent to one
}

Command_Param :: struct {
	name, purr: string,
	type:       ^Type,
	default:    Default,
}

// What a command's value is when whoever sends it doesn't say: `text` without its type, which only the generated
// package can name
Default :: struct {
	given: bool,
	of:    ^Type,
	text:  string,
}

default_of :: proc(c: ^Compiler, env: Env, op: Operand, t: ^Type, node: ^ast.Expr) -> Default {
	#partial switch x in ast.unparen_expr(node).derived_expr {
	case ^ast.Comp_Lit:
		if len(x.elems) > 0 do break
		if x.type == nil || t.kind != .Maybe && t.kind != .Union || op.text == "null" || op.text == "default" {
			return {given = true, text = "{}"}
		}
		// `Maybe(Point) = Point{}` is one that's there
		if t.kind == .Maybe || t.kind == .Union {
			if of := type_of_expr(c, env, x.type); of != nil do return {true, of, "{}"}
		}
	case ^ast.Ident:
		if x.name == "nil" do return {given = true, text = "nil"}
	}
	of := t.elem if t.kind == .Maybe else t
	value := op.value
	// Which of its types it goes in as
	if of.kind == .Union {
		alone := constant_expr(c, env, node, nil)
		if alone.mode == .Constant {
			if is_untyped(alone.type) {
				if v := variant_of(c, alone, of); v != nil do alone = literal(c, by_f64(alone), v, node)
			}
			of, value = alone.type, alone.value
		}
	}
	if of.kind == .Basic && !is_untyped(of) || of.kind == .Enum {
		switch v in value {
		case i128:
			return {true, of, fmt.aprintf("%d", v)}
		case f64:
			if v == 0 && 1 / v < 0 do return {true, of, "-0.0"}
			if v - v == 0 do return {true, of, fmt.aprintf("%.17g", v)}
		case Exact:
		case string:
			return {true, of, quoted(v)}
		case bool:
			return {true, of, "true" if v else "false"}
		}
	}
	error_at(
		c,
		node.pos,
		"a command's default is a number, a bool, a text, an enum's value or {}",
		"a procedure of your own can send the command with others",
	)
	return {}
}

// A text as Odin's source has it: its own bytes, but for what can't stand there
quoted :: proc(text: string) -> string {
	b: strings.Builder
	strings.write_byte(&b, '"')
	for i := 0; i < len(text); {
		r, size := utf8.decode_rune_in_string(text[i:])
		switch {
		case r == utf8.RUNE_ERROR && size == 1, r < ' ', r == 0x7f:
			fmt.sbprintf(&b, "\\x%02x", text[i])
		case r == '"', r == '\\':
			fmt.sbprintf(&b, "\\%c", text[i])
		case r == 0xfeff:
			strings.write_string(&b, "\\ufeff")
		case:
			strings.write_string(&b, text[i:i + size])
		}
		i += size
	}
	strings.write_byte(&b, '"')
	return strings.to_string(b)
}

names_text :: proc(c: ^Compiler) -> string {
	b: strings.Builder
	strings.write_string(&b, "[\n")
	first := true
	Named :: struct {
		odin, purr: string,
		type:       ^Type,
	}
	entry :: proc(b: ^strings.Builder, first: ^bool, odin, purr: string, fields: []Named, partial := false) {
		fmt.sbprintf(
			b,
			`%s	{{"odin": "%s", "purr": "%s", %s"fields": {{`,
			"" if first^ else ",\n",
			odin,
			purr,
			`"partial": true, ` if partial else "",
		)
		n := 0
		for f in fields {
			if f.odin != f.purr {
				fmt.sbprintf(b, `%s"%s": "%s"`, ", " if n > 0 else "", f.odin, f.purr)
				n += 1
			}
		}
		strings.write_string(b, `}, "types": {`)
		for f, i in fields do fmt.sbprintf(b, `%s"%s": "%s"`, ", " if i > 0 else "", f.odin, signature(f.type))
		strings.write_string(b, "}}")
		first^ = false
	}
	for t in c.declared {
		if t.kind != .Struct || is_record(t) do continue
		fields := make([]Named, len(t.fields))
		for f, i in t.fields do fields[i] = {f.name, f.purr, f.type}
		odin :=
			fmt.aprintf("%s.%s", t.decl.pkg.name, t.decl.name) if t.decl != nil && len(t.args) == 0 && !t.decl.local else ""
		entry(&b, &first, odin, c.inputs[t] if t in c.inputs else t.name, fields)
		if t in c.inputs do entry(&b, &first, "", t.name, fields)
		if name, kept := c.singles[t]; kept do entry(&b, &first, "", name, fields)
	}
	// What the game uses of a package's, and sim's own components, such as sim.Transform
	used: [dynamic]^Type
	for _, t in c.types {
		if t.kind == .Struct && t.decl != nil && t.purr != "" && len(t.args) == 0 {
			if t.decl.pkg.purr != "" || t.decl.pkg == c.sim && attribute(t.decl, "component") do append(&used, t)
		}
	}
	slice.sort_by(used[:], proc(a, b: ^Type) -> bool {return a.key < b.key})
	for t in used {
		fields := make([]Named, len(t.fields))
		for f, i in t.fields do fields[i] = {f.name, f.purr, f.type}
		// `cheetah bind` leaves out what Odin can't say
		entry(&b, &first, fmt.aprintf("%s.%s", t.decl.pkg.name, t.decl.name), t.purr, fields, true)
	}
	for command in c.commands {
		fields := make([]Named, len(command.params))
		for p, i in command.params do fields[i] = {p.name, p.purr, p.type}
		// A type has its package before it, so none is taken for a command
		entry(&b, &first, command.decl.name, command.name, fields)
	}
	strings.write_string(&b, "\n]\n")
	return strings.to_string(b)
}

// What tells a match which names it was built with: an empty type of this name, which Cheetah lists in the schema and
// has nothing else to do with. Two builds can be laid out the same and still be of other Odin types: an i16 is an i32
// there too.
names_mark :: proc(names: string) -> string {
	return fmt.aprintf("%s%016x", NAMES_MARK, hash.fnv64a(transmute([]u8)names))
}

NAMES_MARK :: "OdinNames_"

// What a program compares its own type with, so that one of other sources is never read as if it were the match's. The
// same text as cheetah/match's `signature` makes of a type it runs with. What's in a struct isn't in it: it has its own
// entry.
signature :: proc(t: ^Type) -> string {
	list :: proc(types: []^Type, between: string) -> string {
		parts := make([]string, len(types))
		for p, i in types do parts[i] = signature(p)
		return strings.join(parts, between)
	}
	name := fmt.aprintf("%s.%s", t.decl.pkg.name, t.decl.name) if t.decl != nil else ""
	#partial switch t.kind {
	case .Struct, .Enum, .Union, .Maybe:
	case:
		// A distinct one
		if name == "" do break
		base := t^
		base.decl = nil
		return fmt.aprintf("%s:%s", name, signature(&base))
	}
	switch t.kind {
	case .Enum:
		parts := make([]string, len(t.values))
		for v, i in t.values do parts[i] = fmt.aprintf("%s=%d", v.name, v.value)
		return fmt.aprintf("%s:%s{{%s}}", name, signature(t.base), strings.join(parts, ","))
	case .Union:
		return fmt.aprintf("%s{{%s}}", name, list(t.results, "|"))
	case .Maybe:
		return fmt.aprintf("Maybe(%s)", signature(t.elem))
	case .Bit_Set:
		low, _ := set_bits(t)
		return fmt.aprintf("bit_set[%s;%d%s]", signature(t.elem), t.count, fmt.aprintf(";%d", low) if low != 0 else "")
	case .Array:
		return fmt.aprintf("[%d]%s", t.count, signature(t.elem))
	case .Enum_Array:
		return fmt.aprintf("[%s]%s", signature(t.map_key), signature(t.elem))
	case .Dynamic:
		return fmt.aprintf("[dynamic]%s", signature(t.elem))
	case .Slice:
		return fmt.aprintf("[]%s", signature(t.elem))
	case .Map:
		return fmt.aprintf("map[%s]%s", signature(t.map_key), signature(t.elem))
	case .Matrix:
		return fmt.aprintf("matrix[%d,%d]%s", t.count, t.columns, signature(t.elem))
	case .Quaternion:
		return "quaternion128"
	case .Struct:
		if name == "" do return "struct"
		if !strings.contains_rune(t.odin, '(') do return name
		fields := make([]^Type, len(t.fields))
		for f, i in t.fields do fields[i] = f.type
		return fmt.aprintf("%s.%s{{%s}}", t.decl.pkg.name, t.odin, list(fields, ","))
	case .Basic:
		return BASIC_NAMES[t.basic]
	case .Pointer, .Proc, .Tuple, .Number:
	}
	return "?"
}

// `folder` is where the package goes: its imports are written from there
write_commands :: proc(c: ^Compiler, folder: string) -> bool {
	Uses :: struct {
		names:   map[^Package]string,
		order:   [dynamic]^Package,
		taken:   map[string]bool,
		private: ^Type,
	}
	uses: Uses
	uses.taken["m"], uses.taken["to"] = true, true
	// What a value or a command is called, a package here can't be
	for command in c.commands {
		uses.taken[command.decl.name] = true
		for p in command.params do uses.taken[p.name] = true
	}
	free :: proc(u: ^Uses, name: string) -> string {
		n := name
		for i := 2; (n in u.taken); i += 1 do n = fmt.aprintf("%s_%d", name, i)
		u.taken[n] = true
		return n
	}
	match, whole := free(&uses, "match"), free(&uses, "Values")
	name_of :: proc(u: ^Uses, p: ^Package) -> string {
		if n, ok := u.names[p]; ok do return n
		n := free(u, p.name)
		u.names[p] = n
		append(&u.order, p)
		return n
	}
	text_of :: proc(u: ^Uses, t: ^Type) -> string {
		args :: proc(u: ^Uses, t: ^Type) -> string {
			if len(t.args) == 0 do return ""
			parts := make([]string, len(t.args))
			for a, i in t.args do parts[i] = text_of(u, a)
			return fmt.aprintf("(%s)", strings.join(parts, ", "))
		}
		if t.kind == .Number {
			return t.odin if t.elem.kind != .Enum else fmt.aprintf("%s(%s)", text_of(u, t.elem), t.odin)
		}
		if t.decl != nil && t.decl.private do u.private = t
		if t.decl != nil do return fmt.aprintf("%s.%s%s", name_of(u, t.decl.pkg), t.decl.name, args(u, t))
		#partial switch t.kind {
		case .Array:
			return fmt.aprintf("[%d]%s", t.count, text_of(u, t.elem))
		case .Enum_Array:
			return fmt.aprintf(
				"%s[%s]%s",
				"#sparse " if strings.has_prefix(t.key, "#sparse") else "",
				text_of(u, t.map_key),
				text_of(u, t.elem),
			)
		case .Dynamic:
			return fmt.aprintf("[dynamic]%s", text_of(u, t.elem))
		case .Map:
			return fmt.aprintf("map[%s]%s", text_of(u, t.map_key), text_of(u, t.elem))
		case .Maybe:
			return fmt.aprintf("Maybe(%s)", text_of(u, t.elem))
		case .Bit_Set:
			return fmt.aprintf(
				"bit_set[%s%s]",
				text_of(u, t.elem),
				fmt.aprintf("; %s", text_of(u, t.base)) if t.base != nil else "",
			)
		case .Matrix:
			return fmt.aprintf("matrix[%d, %d]%s", t.count, t.count, text_of(u, t.elem))
		case .Quaternion:
			return "quaternion128"
		}
		return t.odin
	}
	body: strings.Builder
	for command in c.commands {
		params, fields, values: strings.Builder
		for p, i in command.params {
			type := text_of(&uses, p.type)
			if uses.private != nil {
				error_at(
					c,
					command.decl.ident.pos,
					fmt.aprintf("%s is private, and whoever sends this command has to name it", uses.private.odin),
				)
				uses.private = nil
			}
			fmt.sbprintf(&params, ", %s: %s", p.name, type)
			if d := p.default; d.given {
				fmt.sbprintf(
					&params,
					" = %s",
					d.text if d.of == nil else fmt.tprintf("%s{{}}", text_of(&uses, d.of)) if d.text == "{}" else fmt.tprintf("%s(%s)", text_of(&uses, d.of), d.text),
				)
			}
			fmt.sbprintf(&fields, "%s%s: %s", ", " if i > 0 else "", p.name, type)
			fmt.sbprintf(&values, "%s%s", ", " if i > 0 else "", p.name)
			if p.type.kind == .Struct && p.type.decl == nil {
				error_at(
					c,
					command.decl.ident.pos,
					fmt.aprintf("name the type of %s: whoever sends it has to write it", p.name),
				)
			}
			if p.name == "m" || p.name == "to" {
				error_at(
					c,
					command.decl.ident.pos,
					fmt.aprintf(
						"a command's value can't be called %s: whoever sends it says the match and the entity by these",
						p.name,
					),
				)
			}
		}
		entity := fmt.aprintf(", to: %s.Entity", name_of(&uses, c.sim)) if command.entity else ""
		// Outside, where a parameter called i32 isn't the type
		own := free(&uses, fmt.aprintf("%s_%s", whole, command.decl.name))
		fmt.sbprintf(
			&body,
			"\n@(private=\"file\") %s :: struct {{ %s }}\n// %s:%d\n%s :: proc(m: ^%s.Match%s%s) -> bool {{\n",
			own,
			strings.to_string(fields),
			filepath.base(command.decl.ident.pos.file),
			command.decl.ident.pos.line,
			command.decl.name,
			match,
			entity,
			strings.to_string(params),
		)
		if attribute(command.decl, "dev") {
			fmt.sbprintf(
				&body,
				"\tif !%s.has_command(m, \"%s\") do return false // A release hasn't got it\n",
				match,
				command.decl.name,
			)
		}
		fmt.sbprintf(
			&body,
			"\treturn %s.send_command(m, \"%s\", %s{{%s}}%s)\n}}\n",
			match,
			command.decl.name,
			own,
			strings.to_string(values),
			", to" if command.entity else "",
		)
	}
	if len(c.errors) > 0 do return false
	b: strings.Builder
	strings.write_string(
		&b,
		"// Made by `cheetah` from the simulation's @(command) procedures: changes here are lost.\n// Each sends the command to the match, and says whether it was sent.\npackage commands\n",
	)
	if len(c.commands) > 0 {
		fmt.sbprintf(&b, "\nimport %s\"cheetah:match\"\n", "" if match == "match" else fmt.tprintf("%s ", match))
	}
	for p in uses.order {
		if p.api {
			fmt.sbprintf(&b, "import %s \"cheetah:%s\"\n", uses.names[p], filepath.base(p.dir))
			continue
		}
		path, _ := filepath.rel(folder, p.dir, context.allocator)
		path, _ = strings.replace_all(path, "\\", "/")
		fmt.sbprintf(&b, "import %s \"%s\"\n", uses.names[p], path)
	}
	strings.write_string(&b, strings.to_string(body))
	return write_if_new(fmt.tprintf("%s/commands.odin", folder), strings.to_string(b))
}
