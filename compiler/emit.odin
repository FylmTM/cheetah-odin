#+feature dynamic-literals
// The lines of Purr, each with the place in Odin that it comes from, and the names that things get there.
package compiler

import "core:fmt"
import "core:strings"
import "core:unicode"

AXES := [4]rune{'x', 'y', 'z', 'w'}

Line :: struct {
	text:   string,
	pos:    Pos,
	indent: int,
}

// One declaration of the Purr file. They're put in the order of their Odin sources, whatever order they were reached
// in.
Chunk :: struct {
	order:  int, // Of the declaration
	sub:    string, // An instance's types
	lines:  [dynamic]Line,
	indent: int,
	pos:    Pos,
}

new_chunk :: proc(c: ^Compiler, order: int, sub: string, pos: Pos) -> ^Chunk {
	chunk := new(Chunk)
	chunk.order = order
	chunk.sub = sub
	chunk.pos = pos
	append(&c.chunks, chunk)
	return chunk
}

emit :: proc(c: ^Compiler, format: string, args: ..any) {
	append(
		&c.out.lines,
		Line{fmt.aprintf(format, ..args) if len(args) > 0 else strings.clone(format), c.out.pos, c.out.indent},
	)
}

open :: proc(c: ^Compiler) {
	emit(c, "{")
	c.out.indent += 1
}

close :: proc(c: ^Compiler) {
	c.out.indent -= 1
	emit(c, "}")
}

// Takes back what was emitted since `mark`, to put it elsewhere
cut :: proc(c: ^Compiler, mark: int) -> []Line {
	lines := make([]Line, len(c.out.lines) - mark)
	copy(lines, c.out.lines[mark:])
	resize(&c.out.lines, mark)
	return lines
}

paste :: proc(c: ^Compiler, lines: []Line, deeper := 0) {
	for l in lines {
		l := l
		l.indent += deeper
		append(&c.out.lines, l)
	}
}

RESERVED := map[string]bool {
	"component"   = true,
	"singleton"   = true,
	"system"      = true,
	"mut"         = true,
	"var"         = true,
	"with"        = true,
	"without"     = true,
	"if"          = true,
	"else"        = true,
	"return"      = true,
	"true"        = true,
	"false"       = true,
	"switch"      = true,
	"case"        = true,
	"default"     = true,
	"break"       = true,
	"while"       = true,
	"for"         = true,
	"foreach"     = true,
	"parallel"    = true,
	"indexed"     = true,
	"continue"    = true,
	"this"        = true,
	"fail"        = true,
	"try"         = true,
	"await"       = true,
	"is"          = true,
	"null"        = true,
	// Special in some places only, and never worth finding out which
	"asset"       = true,
	"async"       = true,
	"at_"         = true,
	"build"       = true,
	"cached"      = true,
	"chunk"       = true,
	"command"     = true,
	"const"       = true,
	"data"        = true,
	"dev"         = true,
	"enum"        = true,
	"event"       = true,
	"extern"      = true,
	"external"    = true,
	"extrapolate" = true,
	"flags"       = true,
	"get"         = true,
	"input"       = true,
	"local"       = true,
	"lookup"      = true,
	"machine"     = true,
	"namespace"   = true,
	"operator"    = true,
	"out"         = true,
	"override"    = true,
	"ownership"   = true,
	"prefab"      = true,
	"prepare"     = true,
	"previous"    = true,
	"query"       = true,
	"sample"      = true,
	"sanitize"    = true,
	"scene"       = true,
	"set"         = true,
	"settings"    = true,
	"struct"      = true,
	"tree"        = true,
	"tweak"       = true,
	"using"       = true,
	"verified"    = true,
	"view"        = true,
	"virtual"     = true,
	"where"       = true,
	"worker"      = true,
	// Types and what's built in
	"bool"        = true,
	"byte"        = true,
	"char"        = true,
	"int"         = true,
	"long"        = true,
	"float"       = true,
	"double"      = true,
	"string"      = true,
	"void"        = true,
	"quaternion"  = true,
	"Math"        = true,
	"Time"        = true,
	"World"       = true,
	"Entity"      = true,
	"Debug"       = true,
	"Random"      = true,
	"Color"       = true,
	"Rect"        = true,
	"List"        = true,
	"Map"         = true,
	"Set"         = true,
	"Grid2"       = true,
	"Grid3"       = true,
	"Owner"       = true,
	"Transform"   = true,
	"Scene"       = true,
	"Spawn"       = true,
	"Send"        = true,
	"Wait"        = true,
	"Visibility"  = true,
	"Audience"    = true,
	"Prefab"      = true,
	"Task"        = true,
	"Devices"     = true,
	"Shards"      = true,
	"Storage"     = true,
	"Json"        = true,
	"PlayerID"    = true,
	"Input"       = true,
	"Frame"       = true,
	"File"        = true,
	"Path"        = true,
	"Web"         = true,
	"Application" = true,
	"Session"     = true,
	"Action"      = true,
	"Func"        = true,
}

// Purr's name for one of Odin's: the same, but for a word that means something there. What the translator names itself
// begins with odin_.
safe_name :: proc(name: string) -> string {
	if name in RESERVED ||
	   strings.has_prefix(name, "purr_") ||
	   strings.has_prefix(name, "odin_") ||
	   is_number_word(name) {
		return fmt.aprintf("%s_", name)
	}
	return name
}

// int2, float4x4, double3
is_number_word :: proc(name: string) -> bool {
	for p in ([]string{"int", "float", "double", "bool"}) {
		if !strings.has_prefix(name, p) do continue
		rest := name[len(p):]
		if len(rest) == 1 && rest[0] >= '2' && rest[0] <= '4' do return true
		if len(rest) == 3 && rest[1] == 'x' do return true
	}
	return false
}

// Purr's name for something declared at the top of a package: its own, with the package's before it when two packages
// have one of the same name. The simulation's own package never gives way.
//
// A procedure is called as Purr's own are: MovePlayers for move_players. More than looks depend on it. Cheetah makes an
// entity's id from the name of what spawns it, and goes through entities by their ids, so rules that are brought over
// from Purr play out as they did there.
global_name :: proc(c: ^Compiler, d: ^Decl) -> string {
	if d.purr_name != "" do return d.purr_name
	name := safe_name(d.name)
	if d.kind == .Procedure {
		if titled := title_name(d.name);
		   titled != d.name && titled == safe_name(titled) && !global_uses(c, titled) && !c.taken[titled] {
			of_sim := false
			// Cheetah's own type
			for n, other in c.sim.scope do of_sim |= other.kind == .Type && title_name(n) == titled
			if !of_sim do name = titled
		}
	}
	if d.pkg != c.root {
		shared := 0
		for p in c.ordered {
			if !p.api && d.name in p.scope do shared += 1
		}
		if shared > 1 || d.pkg.api do name = fmt.aprintf("%s_%s", d.pkg.name, d.name)
	}
	name = unique(c, name)
	d.purr_name = name
	return name
}

title_name :: proc(name: string) -> string {
	b: strings.Builder
	up := true
	for r in name {
		if r == '_' {
			up = true
			continue
		}
		strings.write_rune(&b, unicode.to_upper(r) if up else r)
		up = false
	}
	return strings.to_string(b)
}

// A small function of the translator's own, written into the Purr file once when something needs it
helper :: proc(c: ^Compiler, name, source: string) -> string {
	// Two types of Odin can be one of Purr's, and still need another helper each
	for n := 1;; n += 1 {
		own := name if n == 1 else fmt.tprintf("%s_of_%d", name, n)
		full := fmt.aprintf("odin_%s", own)
		// The first alone: the game can call something of its own that
		text, _ := strings.replace(source, " NAME(", fmt.tprintf(" %s(", full), 1)
		there, found := c.helpers[own]
		if !found do c.helpers[strings.clone(own)] = text
		if !found || there == text do return full
	}
}

identifier :: proc(key: string) -> string {
	b: strings.Builder
	for r in key {
		switch r {
		case 'a' ..= 'z', 'A' ..= 'Z', '0' ..= '9', '_':
			strings.write_rune(&b, r)
		case '<', '(', '[', ',':
			strings.write_byte(&b, '_')
		case '?':
			strings.write_string(&b, "_maybe")
		}
	}
	return strings.to_string(b)
}

// ------------------------------------------------------------------------------------------------------- types in Purr

// `[2][3]int` is int[2][3]: the first of the counts is the outer one in both, and only what they're of changes its side
@(private = "file")
array_type :: proc(c: ^Compiler, t: ^Type) -> string {
	counts: strings.Builder
	t := t
	for (t.kind == .Array || t.kind == .Enum_Array) && !is_vector(t) {
		fmt.sbprintf(&counts, "[%d]", t.count)
		t = t.elem
	}
	return fmt.aprintf("%s%s", purr_type(c, t), strings.to_string(counts))
}

purr_type :: proc(c: ^Compiler, t: ^Type) -> string {
	if t.purr != "" {
		text := t.purr
		for a, i in t.args do text, _ = strings.replace_all(text, fmt.tprintf("{{%d}}", i), purr_type(c, a))
		return text
	}
	switch t.kind {
	case .Basic:
		switch t.basic {
		case .Bool, .Untyped_Bool:
			return "bool"
		case .I8, .I16, .I32, .U16:
			return "int"
		case .I64, .Int, .U32, .U64, .Uint, .Untyped_Int:
			return "long"
		case .U8:
			return "byte"
		case .F32:
			return "float"
		case .F64, .Untyped_Float:
			return "double"
		case .Rune, .Untyped_Rune:
			return "char"
		case .String, .Untyped_String:
			return "string"
		case .None:
			return "void"
		case .Invalid, .Untyped_Nil, .Typeid, .Any:
		}
	case .Struct, .Enum:
		return declared_type(c, t)
	case .Union:
		return declared_type(c, t)
	case .Tuple:
		return declared_type(c, t)
	case .Maybe:
		return fmt.aprintf("%s?", purr_type(c, t.elem))
	case .Bit_Set:
		return "long" if wide_set(t) else "int"
	case .Array:
		if is_vector(t) do return fmt.aprintf("%s%d", purr_type(c, t.elem), t.count)
		return array_type(c, t)
	case .Enum_Array:
		return array_type(c, t)
	case .Dynamic, .Slice:
		return fmt.aprintf("List<%s>", purr_type(c, t.elem))
	case .Map:
		return fmt.aprintf("Map<%s, %s>", purr_type(c, t.map_key), purr_type(c, t.elem))
	case .Matrix:
		return fmt.aprintf("%s%dx%d", purr_type(c, t.elem), t.count, t.count)
	case .Quaternion:
		return "quaternion"
	case .Pointer:
		return purr_type(c, t.elem)
	case .Proc:
		return "proc"
	case .Number:
		return t.odin // Only in a name
	}
	return "void"
}
