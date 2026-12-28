// Purr's constants as Odin writes them, for `cheetah bind`: what a field begins with, a default value, a `const`.
package build

import "core:fmt"
import "core:slice"
import "core:strings"

// A constant in Odin, for a place of type `t`. `zero` says that it's what Odin's zeros are.
@(private)
value_text :: proc(w: ^Writer, value: []Token, t: ^Purr_Type) -> (text: string, zero, ok: bool) {
	if len(value) == 0 do return "", true, true
	if len(value) == 2 && value[0].text == "[" && value[1].text == "]" do return "{}", true, true
	if len(value) == 1 {
		known: bool
		if text, zero, ok, known = single_text(w, value[0], t); known do return
	}
	if value[0].kind == .Word {
		if len(value) == 3 && value[1].text == "." do return member_text(w, value[0].text, value[2].text)
		if len(value) > 2 && value[1].text == "{" do return literal_text(w, value[0].text, value[2:])
		if len(value) > 3 && value[1].text == "(" && value[len(value) - 1].text == ")" {
			return vector_text(w, value[0].text, value[2:len(value) - 1])
		}
	}
	return sum_text(w, value)
}

// `known`: it's one of those that stand alone, and not a constant's name
@(private = "file")
single_text :: proc(w: ^Writer, v: Token, t: ^Purr_Type) -> (text: string, zero, ok, known: bool) {
	#partial switch v.kind {
	case .Number:
		one := t.name != "quaternion" && !strings.contains_any(t.name[max(len(t.name) - 1, 0):], "234")
		if !one do return "", false, false, true
		n := number_text(v.text)
		return n, strings.trim(n, "0.") == "", true, true
	case .Text:
		return v.text, v.text == `""`, v.text[0] == '"' || t.name == "char", true
	}
	switch v.text {
	case "true":
		return "true", false, true, true
	case "false":
		return "false", true, true, true
	case "default", "null":
		if v.text == "default" {
			if constant := begins_as(w, t.name); constant != "" do return constant, false, true, true
		}
		switch t.name {
		case "bool":
			return "false", true, true, true
		case "string":
			return `""`, true, true, true
		case "int", "long", "byte", "float", "double":
			return "0", true, true, true
		}
		return "{}", true, true, true
	}
	return
}

// quaternion.identity, Shape.Box
@(private = "file")
member_text :: proc(w: ^Writer, of, name: string) -> (text: string, zero, ok: bool) {
	if of == "quaternion" && name == "identity" do return "1", false, true
	if of == "Math" && name == "PI" do return "3.14159265358979323846", false, true
	for d in w.p.decls {
		if d.kind != "enum" || d.name != of do continue
		for m, i in d.fields {
			if m.name == name do return fmt.aprintf(".%s", m.name), i == 0 && len(m.value) == 0, true
		}
	}
	return
}

// Friction { peak = 1, slip = 0.5 }: `value` begins behind the brace. Not ok when it leaves out a field that begins with
// something, which a literal in Odin doesn't
@(private = "file")
literal_text :: proc(w: ^Writer, name: string, value: []Token) -> (text: string, zero, ok: bool) {
	fields: []Purr_Value
	for d in w.p.decls {
		if d.name == name && d.kind != "enum" && d.kind != "const" do fields = d.fields
	}
	if fields == nil do return
	parts := make([dynamic]string)
	set := make(map[string]bool)
	r := Reader {
		tokens = slice.concatenate([][]Token{value, {Token{kind = .End}}}),
	}
	for peek(&r).text != "}" {
		field := take(&r).text
		if !took_sign(&r, "=") do return
		given := read_value(&r)
		for f in fields {
			if f.name != field do continue
			part, _ := value_text(w, given, f.type) or_return
			append(&parts, fmt.aprintf("%s = %s", odin_name(field), part))
			set[field] = true
		}
		if !set[field] do return
		took_sign(&r, ",")
	}
	for f in fields {
		if len(f.value) > 0 && !set[f.name] do return
	}
	return fmt.aprintf("{{%s}}", strings.join(parts[:], ", ")), false, true
}

// float3(0, 1, 0), or float3(1) for all of them
@(private = "file")
vector_text :: proc(w: ^Writer, type: string, value: []Token) -> (text: string, zero, ok: bool) {
	size := int(type[len(type) - 1]) - '0'
	if type_text(w, &Purr_Type{name = type}) == "" || size < 2 || size > 4 do return
	parts := make([dynamic]string)
	all := true
	from, depth := 0, 0
	for i in 0 ..= len(value) {
		if i < len(value) {
			if value[i].text == "(" do depth += 1
			if value[i].text == ")" do depth -= 1
			if value[i].text != "," || depth > 0 do continue
		}
		part, nothing := value_text(w, value[from:i], &Purr_Type{name = "float"}) or_return
		all &&= nothing
		append(&parts, part)
		from = i + 1
	}
	if len(parts) == 1 {
		for len(parts) < size do append(&parts, parts[0])
	}
	if len(parts) != size do return
	return fmt.aprintf("{{%s}}", strings.join(parts[:], ", ")), all, true
}

// Numbers and constants with signs between them
@(private = "file")
sum_text :: proc(w: ^Writer, value: []Token) -> (text: string, zero, ok: bool) {
	b: strings.Builder
	for v in value {
		switch {
		case v.kind == .Number:
			strings.write_string(&b, number_text(v.text))
		case v.kind == .Sign && strings.contains("+-*/()", v.text):
			alone := v.text == "(" || v.text == ")" || strings.builder_len(b) == 0
			strings.write_string(&b, v.text if alone else fmt.tprintf(" %s ", v.text))
		case v.kind == .Word && is_constant(w, v.text):
			strings.write_string(&b, constant_name(v.text))
		case:
			return "", false, false
		}
	}
	return strings.to_string(b), false, true
}

@(private = "file")
is_constant :: proc(w: ^Writer, name: string) -> bool {
	for d in w.p.decls {
		if d.kind == "const" && d.name == name do return true
	}
	return false
}

// 0.5f, 10L, 1e-6d
@(private = "file")
number_text :: proc(text: string) -> string {
	if strings.has_prefix(text, "0x") do return strings.trim_right(text, "L")
	return strings.trim_right(text, "fdL")
}

// The constant that a Purr type's `default` is, or "" when it's all zeros
@(private)
begins_as :: proc(w: ^Writer, name: string) -> string {
	space, own := "", name
	if dot := strings.last_index_byte(name, '.'); dot > 0 {
		space = name[:dot]
		own = name[dot + 1:]
	}
	of := w.p
	if space != "" && space != w.p.space || own not_in w.p.odin {
		of = nil
		for _, other in w.known {
			if other != nil &&
			   own in other.odin &&
			   (other.space == space || space == "" && slice.contains(w.p.using_[:], other.space)) {
				of = other
			}
		}
		if of == nil do return ""
	}
	inner := Writer {
		p     = of,
		known = w.known,
	}
	inner.uses = make(map[string]string)
	// Which constant a `data` is says nothing at first
	for d in of.decls {
		if d.name == own && d.kind != "enum" && d.kind != "const" && d.kind != "data" {
			for f in d.fields {
				if strings.contains(f.attributes, "[Native]") || f.type.maybe || f.type.count != "" do continue
				_, zero, ok := value_text(&inner, f.value, f.type)
				if ok && !zero || len(f.value) == 0 && f.type.name != name && begins_as(&inner, f.type.name) != "" {
					if of == w.p do return initial_name(of.odin[own])
					w.uses[odin_name(of.name)] = fmt.aprintf("cheetah:%s", odin_name(of.name))
					return fmt.aprintf("%s.%s", odin_name(of.name), initial_name(of.odin[own]))
				}
			}
		}
	}
	return ""
}
