// Which types can be made again from bytes or from JSON, where anything could be written.
package compiler

import "core:fmt"

// What's wrong with a cell that was read from bytes: Purr has an int where Odin has something narrower. False when
// nothing can say it
cell_checks :: proc(c: ^Compiler, t: ^Type, text: string, checks: ^[dynamic]string) -> bool {
	#partial switch t.kind {
	case .Basic, .Enum:
		b := t.basic if t.kind == .Basic else t.base.basic
		#partial switch b {
		case .I8:
			append(checks, fmt.aprintf("int(%s) < -128 || int(%s) > 127", text, text))
		case .I16:
			append(checks, fmt.aprintf("int(%s) < -32768 || int(%s) > 32767", text, text))
		case .U16:
			append(checks, fmt.aprintf("int(%s) < 0 || int(%s) > 65535", text, text))
		case .U8:
			if t.kind == .Enum do append(checks, fmt.aprintf("int(%s) < 0 || int(%s) > 255", text, text))
		case .U32, .Uint, .U64:
			if t.kind == .Enum {
				append(checks, fmt.aprintf("int(%s) < 0", text))
			} else {
				return b != .U32
			}
		}
	case .Struct:
		if t.decl != nil && t.decl.pkg.api do return true
		for f in t.fields {
			if f.name != "_" do cell_checks(c, f.type, fmt.aprintf("%s.%s", text, f.purr), checks) or_return
		}
	case .Array, .Enum_Array, .Matrix, .Maybe, .Bit_Set, .Union:
		inner: [dynamic]string
		e := t.elem
		if t.kind == .Bit_Set || t.kind == .Union do return false
		if !cell_checks(c, e, "", &inner) || len(inner) > 0 do return false
	}
	return true
}

// Why a type can't be read from JSON, or written as it. What Purr has no type for as Odin has it could come back as
// something that Odin's can't be.
not_json :: proc(t: ^Type, write: bool) -> (why, hint: string) {
	seen: map[^Type]bool
	return not_json_inside(t, write, true, &seen)
}

@(private = "file")
not_json_inside :: proc(t: ^Type, write, outermost: bool, seen: ^map[^Type]bool) -> (why, hint: string) {
	if seen[t] do return
	seen[t] = true
	#partial switch t.kind {
	case .Struct:
		if role := role_of(t); role != "" {
			return fmt.aprintf("JSON holds plain structs, and %s is a %s", t.odin, role),
				"copy what it needs into a struct"
		}
		if is_entity(t) || api_named(t, "Player_Id") {
			return fmt.aprintf("JSON can't hold a %s", t.odin), "it means something in this match alone"
		}
		if t.decl != nil && t.decl.pkg.api && !api_named(t, "Set") && !api_named(t, "Color") && !api_named(t, "Rect") {
			return fmt.aprintf("JSON can't hold a %s", t.odin), ""
		}
		for a in t.args {
			if why, hint = not_json_inside(a, write, false, seen); why != "" do return
		}
		if t.decl != nil && t.decl.pkg.api do return
		for f in t.fields {
			if why, hint = not_json_inside(f.type, write, false, seen); why != "" do return
		}
		return
	case .Dynamic, .Array, .Enum_Array, .Maybe:
		if outermost && t.kind != .Dynamic do break
		return not_json_inside(t.elem, write, false, seen)
	case .Map:
		if why, hint = not_json_inside(t.map_key, write, false, seen); why != "" do return
		return not_json_inside(t.elem, write, false, seen)
	case .Enum:
		if outermost do break
		for v in t.values {
			if v.purr != v.name {
				return fmt.aprintf("JSON would call %s.%s %s, a word of Cheetah's own", t.odin, v.name, v.purr),
					"give it another name"
			}
		}
		return
	case .Basic:
		if outermost do break
		#partial switch t.basic {
		case .U64, .Uint:
			return "JSON can't hold a u64", "an i64 holds up to half as much"
		case .I8, .I16, .U16, .U32:
			if !write {
				return fmt.aprintf("JSON could have a number here that a %s can't hold", t.odin),
					"read it as an i32 or an i64, and convert it when you've looked"
			}
		}
		return
	case .Quaternion:
		if !outermost do return
	case .Union:
		return fmt.aprintf("JSON can't hold %s, a union", t.odin), "a struct of Maybes, or an enum beside the values"
	case .Bit_Set:
		return fmt.aprintf("JSON can't hold %s, a bit_set", t.odin), "a list of the enum's values"
	}
	if outermost {
		return fmt.aprintf(
				"JSON is read into a struct, a [dynamic] list, a sim.Set or a map, and written from one: not a %s",
				t.odin,
			),
			"a struct with the value in it"
	}
	return fmt.aprintf("JSON can't hold a %s", t.odin), ""
}
