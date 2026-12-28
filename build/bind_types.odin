// Purr's types as Odin writes them, for `cheetah bind`.
package build

import "core:fmt"
import "core:slice"
import "core:strings"

// Writes one package
@(private)
Writer :: struct {
	p:     ^Purr_Package,
	known: map[string]^Purr_Package,
	uses:  map[string]string, // The Odin packages it imports, and from where
	b:     strings.Builder, // What it says so far
	no:    strings.Builder, // What there is no way to say
}

@(private = "file")
PLAIN := [][2]string {
	{"bool", "bool"},
	{"int", "i32"},
	{"long", "i64"},
	{"byte", "u8"},
	{"float", "f32"},
	{"double", "f64"},
	{"char", "rune"},
	{"string", "string"},
	{"quaternion", "quaternion128"},
	{"float2x2", "matrix[2, 2]f32"},
	{"float3x3", "matrix[3, 3]f32"},
	{"float4x4", "matrix[4, 4]f32"},
}
@(private = "file")
OF_SIM := [][2]string {
	{"Entity", "Entity"},
	{"PlayerID", "Player_Id"},
	{"World", "World"},
	{"Time", "Time"},
	{"Transform", "Transform"},
	{"Random", "Random"},
	{"Color", "Color"},
	{"Rect", "Rect"},
	{"Owner", "Owner"},
	{"Audience", "Audience"},
	{"ViewTime", "View_Time"},
	{"VisibilityGroup", "Visibility_Group"},
	{"Visibility", "Visibility"},
	{"Task", "Task"},
}

// Odin's name of a type, or "" when the frontend has none
@(private)
type_text :: proc(w: ^Writer, t: ^Purr_Type) -> string {
	if t == nil do return ""
	if t.maybe {
		inner := t^
		inner.maybe = false
		text := type_text(w, &inner)
		return fmt.aprintf("Maybe(%s)", text) if text != "" else ""
	}
	if t.count != "" {
		text := type_text(w, t.args[0])
		return(
			fmt.aprintf("[%s]%s", t.count if digit(t.count[0]) else constant_name(t.count), text) if text != "" else "" \
		)
	}
	for one in PLAIN {
		if one[0] == t.name do return one[1]
	}
	for one in ([]string{"float", "double", "int"}) {
		if len(t.name) == len(one) + 1 && strings.has_prefix(t.name, one) {
			n := t.name[len(one)]
			if n >= '2' && n <= '4' {
				return fmt.aprintf("[%c]%s", n, "f32" if one == "float" else "f64" if one == "double" else "i32")
			}
		}
	}
	args := make([]string, len(t.args))
	for a, i in t.args {
		args[i] = type_text(w, a)
		if args[i] == "" do return ""
	}
	switch t.name {
	case "List":
		return fmt.aprintf("[dynamic]%s", args[0])
	case "Map":
		return fmt.aprintf("map[%s]%s", args[0], args[1])
	case "Set", "Grid2", "Grid3":
		w.uses["sim"] = "cheetah:sim"
		return fmt.aprintf("sim.%s(%s)", t.name, args[0])
	case "Entity":
		if len(args) == 1 {
			w.uses["sim"] = "cheetah:sim"
			return fmt.aprintf("sim.Ref(%s)", args[0])
		}
	}
	if len(t.args) > 0 do return ""
	if own, ok := w.p.odin[t.name]; ok do return own
	space, name := "", t.name
	if dot := strings.last_index_byte(name, '.'); dot > 0 {
		space = name[:dot]
		name = name[dot + 1:]
	}
	if space == w.p.space {
		if own, ok := w.p.odin[name]; ok do return own
	}
	for _, other in w.known {
		if other == nil || other.space != space && !(space == "" && slice.contains(w.p.using_[:], other.space)) {
			continue
		}
		if theirs, ok := other.odin[name]; ok {
			package_name := odin_name(other.name)
			w.uses[package_name] = fmt.aprintf("cheetah:%s", package_name)
			return fmt.aprintf("%s.%s", package_name, theirs)
		}
	}
	for one in OF_SIM {
		if one[0] == t.name {
			w.uses["sim"] = "cheetah:sim"
			return fmt.aprintf("sim.%s", one[1])
		}
	}
	return ""
}
