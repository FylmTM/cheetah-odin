package build

import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:slice"
import "core:strings"

// `cheetah bind box2d` reads what a Purr package declares and writes it as Odin: the types with their fields, and each
// function as a procedure whose `purr` attribute says how it's called there. The translator needs nothing else to use
// it.

// `note`: the comment before it
@(private = "file")
Token :: struct {
	kind: enum u8 {
		Word,
		Number,
		Text,
		Sign,
		End,
	},
	text: string,
	line: int,
	on:   bool,
	note: string,
}

@(private = "file")
Purr_Type :: struct {
	name:  string,
	args:  []^Purr_Type,
	count: string,
	maybe: bool,
}

@(private = "file")
Purr_Value :: struct {
	name:             string,
	type:             ^Purr_Type,
	value:            []Token,
	note, attributes: string,
	out, mut:         bool,
}

// `uses`: what its body calls, and `Type.field` of its parameters. `view`: only a view can call it
@(private = "file")
Purr_Function :: struct {
	name, of: string,
	result:   ^Purr_Type,
	params:   []Purr_Value,
	mut:      bool,
	note:     string,
	line:     int,
	uses:     []string,
	view:     bool,
}

@(private = "file")
Purr_Decl :: struct {
	kind, name, attributes, note: string,
	fields:                       []Purr_Value,
	extends:                      string,
}

@(private = "file")
Purr_Package :: struct {
	name, space, folder: string, // box2d, Box2D
	needs:               [dynamic]string,
	using_:              [dynamic]string,
	decls:               [dynamic]Purr_Decl,
	functions:           [dynamic]Purr_Function,
	odin:                map[string]string, // Purr's name of a type -> Odin's
	local:               map[string]bool, // `Type.field` of those that a match can't read
}

@(private = "file")
Reader :: struct {
	tokens: []Token,
	at:     int,
	file:   string,
}

ODIN_WORDS :: []string {
	"asm",
	"auto_cast",
	"bit_field",
	"bit_set",
	"break",
	"case",
	"cast",
	"context",
	"continue",
	"defer",
	"distinct",
	"do",
	"dynamic",
	"else",
	"enum",
	"fallthrough",
	"false",
	"for",
	"foreign",
	"if",
	"import",
	"in",
	"map",
	"matrix",
	"nil",
	"not_in",
	"or_break",
	"or_continue",
	"or_else",
	"or_return",
	"package",
	"proc",
	"return",
	"struct",
	"switch",
	"transmute",
	"true",
	"typeid",
	"union",
	"using",
	"when",
	"where",
}

// Writes what a Purr package declares as an Odin package in the folder `to`, and says how much it was. `name` is one of
// Cheetah's own, which goes to cheetah/<name> without `to`, or else the folder of a package.
bind :: proc(r: ^Rules, name: string, to := "") -> (said: string, ok: bool) {
	own := strings.contains_any(name, "/\\.")
	from := absolute(name) if own else join(r.sdk, "src/packages", name)
	if !os.is_dir(from) {
		complain(
			r,
			"%s",
			fmt.tprintf("%s isn't there", from) if own else fmt.tprintf("Cheetah has no package %s. The folder of a package is said as ./%s", name, name),
		)
		return
	}
	folder := absolute(to) if to != "" else join(r.home, "cheetah", name)
	if own && to == "" {
		complain(r, "a package that isn't Cheetah's needs a folder for what's written")
		return
	}
	known: map[string]^Purr_Package
	p := read_purr_package(r, from, &known) or_return
	text, left := bound_text(p, folder, own, known)
	os.make_directory_all(folder)
	path := join(folder, fmt.tprintf("%s.odin", odin_name(p.name)))
	if old, err := os.read_entire_file(path, context.allocator);
	   err == nil && len(old) > 0 && !strings.has_prefix(string(old), "// Made by `cheetah bind ") {
		complain(r, "%s is there already, and nothing of `bind`", path)
		return
	}
	if err := os.write_entire_file(path, transmute([]byte)text); err != nil {
		complain(r, "%s can't be written: %v", path, err)
		return
	}
	types := 0
	for d in p.decls {
		if d.kind != "" do types += 1
	}
	return fmt.aprintf(
			"%s: %d types and %d functions of %s, %d left out",
			path,
			types,
			len(p.functions) - left,
			p.space,
			left,
		),
		true
}

// ------------------------------------------------------------------------------------------------------------- reading

@(private = "file")
read_purr_package :: proc(
	rules: ^Rules,
	folder: string,
	known: ^map[string]^Purr_Package,
) -> (
	p: ^Purr_Package,
	ok: bool,
) {
	if there, is := known[folder]; is do return there, true
	list, err := os.read_entire_file(join(folder, "purr.packages"), context.allocator)
	if err != nil {
		complain(rules, "%s is no package: it has no purr.packages", folder)
		return
	}
	p = new(Purr_Package)
	p.folder = folder
	p.name = filepath.base(folder)
	known[folder] = p
	rest := string(list)
	for l in strings.split_lines_iterator(&rest) {
		line := strings.trim_space(strings.split(l, "#")[0])
		if strings.has_prefix(line, "package ") {
			p.space = strings.trim_space(line[8:])
		} else if line != "" {
			append(&p.needs, line)
		}
	}
	if p.space == "" {
		complain(rules, "%s/purr.packages doesn't name the package: `package Name`", folder)
		return
	}
	entries, e := os.read_all_directory_by_path(folder, context.allocator)
	if e != nil {
		complain(rules, "%s can't be read: %v", folder, e)
		return
	}
	paths := make([dynamic]string)
	for entry in entries {
		if entry.type != .Directory && strings.has_suffix(entry.name, ".purr") {
			append(&paths, join(folder, entry.name))
		}
	}
	slice.sort(paths[:])
	for path in paths {
		data, err2 := os.read_entire_file(path, context.allocator)
		if err2 != nil {
			complain(rules, "%s can't be read: %v", path, err2)
			return
		}
		r := Reader {
			tokens = tokens_of(string(data), p.needs[:]),
			file   = slashes(path),
		}
		read_purr_file(&r, p)
	}
	for d in p.decls {
		if d.kind != "const" do p.odin[d.name] = ada(d.name)
	}
	for need in p.needs {
		at :=
			join(rules.sdk, "src/packages", need) if !strings.contains_any(need, "/\\.") else absolute(join(folder, need))
		if _, fine := read_purr_package(rules, at, known); !fine {
			complain(rules, "%s needs the package %s", p.folder, need)
			return
		}
	}
	return p, true
}

@(private = "file")
tokens_of :: proc(source: string, needs: []string) -> []Token {
	result := make([dynamic]Token)
	note: strings.Builder
	line, note_line := 1, 0
	on := make([dynamic]bool) // Of each #if around this
	is_on :: proc(on: []bool) -> bool {
		for o in on {
			if !o do return false

		}
		return true
	}
	i := 0
	for i < len(source) {
		c := source[i]
		switch {
		case c == '\n':
			line += 1
			i += 1
		case c == ' ' || c == '\t' || c == '\r':
			i += 1
		case strings.has_prefix(source[i:], "//"):
			end := strings.index_byte(source[i:], '\n')
			if end < 0 do end = len(source) - i
			text := strings.trim_right_space(source[i:][:end])
			// Beside what it's about
			if len(result) > 0 && result[len(result) - 1].line == line {
				if result[len(result) - 1].note == "" do result[len(result) - 1].note = strings.clone(text)
			} else {
				if note_line != line - 1 do strings.builder_reset(&note)
				fmt.sbprintf(&note, "%s\n", text)
				note_line = line
			}
			i += end
		case strings.has_prefix(source[i:], "/*"):
			end := strings.index(source[i:], "*/")
			if end < 0 do end = len(source) - i - 2
			line += strings.count(source[i:][:end], "\n")
			i += end + 2
		case c == '#':
			end := strings.index_byte(source[i:], '\n')
			if end < 0 do end = len(source) - i
			words := strings.trim_space(source[i:][:end])
			switch {
			case strings.has_prefix(words, "#if"):
				append(&on, condition(words[3:], needs))
			case strings.has_prefix(words, "#elif"):
				if len(on) > 0 do on[len(on) - 1] = !on[len(on) - 1] && condition(words[5:], needs)
			case strings.has_prefix(words, "#else"):
				if len(on) > 0 do on[len(on) - 1] = !on[len(on) - 1]
			case strings.has_prefix(words, "#endif"):
				if len(on) > 0 do pop(&on)
			}
			i += end
		case:
			start := i
			t := Token {
				line = line,
				kind = .Sign,
			}
			switch {
			case letter(c):
				for i < len(source) && (letter(source[i]) || digit(source[i])) do i += 1
				t.kind = .Word
			case digit(c) || c == '.' && i + 1 < len(source) && digit(source[i + 1]):
				for i < len(source) &&
				    (letter(source[i]) ||
						    digit(source[i]) ||
						    source[i] == '.' && i + 1 < len(source) && digit(source[i + 1]) ||
						    (source[i] == '-' || source[i] == '+') &&
							    (source[i - 1] == 'e' || source[i - 1] == 'E') &&
							    !strings.has_prefix(source[start:], "0x")) {
					i += 1
				}
				t.kind = .Number
			case c == '"' || c == '\'':
				i += 1
				for i < len(source) && source[i] != c {
					if source[i] == '\\' do i += 1
					i += 1
				}
				i = min(i + 1, len(source))
				t.kind = .Text
			case:
				i += 1
			}
			t.text = source[start:i]
			if note_line == line - 1 {
				t.note = strings.clone(strings.to_string(note))
				strings.builder_reset(&note)
			}
			if is_on(on[:]) do append(&result, t)
		}
	}
	append(&result, Token{kind = .End, line = line})
	return result[:]
}

@(private = "file")
letter :: proc(c: u8) -> bool {
	return c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z' || c == '_' || c >= 0x80
}
@(private = "file")
digit :: proc(c: u8) -> bool {return c >= '0' && c <= '9'}

// `PACKAGE_BOX3D`: the game has that package too, which one that this package needs always is. `PACKAGE_NAMED_x`: the
// game says that name, which it does by using it.
@(private = "file")
condition :: proc(text: string, needs: []string) -> bool {
	for either in strings.split(text, "||") {
		all := true
		for one in strings.split(either, "&&") {
			word := strings.trim(strings.trim_space(one), "()")
			no := strings.has_prefix(word, "!")
			word = strings.trim_prefix(word, "!")
			yes := strings.has_prefix(word, "PACKAGE_NAMED_")
			for need in needs {
				if strings.equal_fold(word, fmt.tprintf("PACKAGE_%s", filepath.base(need))) do yes = true
			}
			all &&= yes != no
		}
		if all do return true
	}
	return false
}

@(private = "file")
peek :: proc(r: ^Reader, by := 0) -> Token {return r.tokens[min(r.at + by, len(r.tokens) - 1)]}
@(private = "file")
take :: proc(r: ^Reader) -> Token {
	t := peek(r)
	if r.at < len(r.tokens) - 1 do r.at += 1
	return t
}
@(private = "file")
took_sign :: proc(r: ^Reader, text: string) -> bool {
	if peek(r).text != text || peek(r).kind == .Text do return false
	take(r)
	return true
}

// Past what's in the brackets that begin here
@(private = "file")
skip_brackets :: proc(r: ^Reader) {
	depth := 0
	for peek(r).kind != .End {
		t := take(r)
		if t.kind == .Text do continue
		switch t.text {
		case "{", "(", "[":
			depth += 1
		case "}", ")", "]":
			depth -= 1
			if depth <= 0 do return
		}
	}
}

@(private = "file")
read_attributes :: proc(r: ^Reader) -> string {
	b: strings.Builder
	for peek(r).text == "[" {
		from := r.at
		skip_brackets(r)
		for t in r.tokens[from:r.at] do strings.write_string(&b, t.text)
	}
	return strings.to_string(b)
}

@(private = "file")
read_type :: proc(r: ^Reader) -> ^Purr_Type {
	if peek(r).kind != .Word do return nil
	t := new(Purr_Type)
	b: strings.Builder
	strings.write_string(&b, take(r).text)
	for peek(r).text == "." && peek(r, 1).kind == .Word {
		take(r)
		fmt.sbprintf(&b, ".%s", take(r).text)
	}
	t.name = strings.to_string(b)
	if took_sign(r, "<") {
		args := make([dynamic]^Purr_Type)
		for {
			a := read_type(r)
			if a == nil do return nil
			append(&args, a)
			if took_sign(r, ",") do continue
			if !took_sign(r, ">") do return nil
			break
		}
		t.args = args[:]
	}
	for {
		if peek(r).text == "[" && peek(r, 2).text == "]" {
			take(r)
			inner := new_clone(t^)
			t^ = {
				args  = nil,
				count = take(r).text,
			}
			t.args = slice.clone([]^Purr_Type{inner})
			take(r)
			continue
		}
		if peek(r).text == "?" {
			take(r)
			t.maybe = true
			continue
		}
		break
	}
	return t
}

// A value up to a ',' or a ';' or a closing bracket that isn't its own
@(private = "file")
read_value :: proc(r: ^Reader) -> []Token {
	from := r.at
	depth := 0
	for peek(r).kind != .End {
		t := peek(r)
		if t.kind != .Text {
			switch t.text {
			case "{", "(", "[":
				depth += 1
			case "}", ")", "]":
				if depth == 0 do return r.tokens[from:r.at]
				depth -= 1
			case ",", ";":
				if depth == 0 do return r.tokens[from:r.at]
			}
		}
		take(r)
	}
	return r.tokens[from:r.at]
}

@(private = "file")
read_purr_file :: proc(r: ^Reader, p: ^Purr_Package) {
	for peek(r).kind != .End {
		first := peek(r)
		attributes := read_attributes(r)
		word := peek(r)
		note := first.note if first.note != "" else word.note
		switch word.text {
		case "namespace", "using":
			take(r)
			name := read_type(r)
			if word.text == "using" && name != nil do append(&p.using_, name.name)
			took_sign(r, ";")
		case "extern", "tweak", "dev":
			for peek(r).kind != .End && peek(r).text != ";" && peek(r).text != "{" do take(r)
			if peek(r).text == "{" {
				skip_brackets(r)
			} else {
				take(r)
			}
		case "struct", "component", "event", "singleton", "enum", "data":
			if word.text == "event" && peek(r, 1).text == "(" {
				skip_declaration(r)
				continue
			}
			take(r)
			d := Purr_Decl {
				kind       = word.text,
				name       = take(r).text,
				attributes = attributes,
				note       = note,
			}
			// A generic one
			if peek(r).text == "<" {
				skip_declaration(r)
				continue
			}
			if peek(r).text != "{" {
				skip_declaration(r)
				continue
			}
			if d.kind == "enum" {
				d.fields = read_members(r)
			} else {
				d.fields = read_body(r, p, d.name)
			}
			append(&p.decls, d)
		case "const":
			take(r)
			type := read_type(r)
			name := take(r).text
			if type == nil || !took_sign(r, "=") {
				skip_declaration(r)
				continue
			}
			fields := make([]Purr_Value, 1)
			fields[0] = {
				name  = name,
				type  = type,
				value = read_value(r),
			}
			append(&p.decls, Purr_Decl{kind = "const", name = name, note = note, fields = fields})
			took_sign(r, ";")
		case "system", "command", "view", "worker", "input", "scene", "prefab", "settings", "machine", "task", "async":
			skip_declaration(r)
		case:
			if !read_function(r, p, "", note) do skip_declaration(r)
		}
	}
}

@(private = "file")
skip_declaration :: proc(r: ^Reader) {
	from := r.at
	for peek(r).kind != .End {
		t := peek(r)
		if t.text == ";" && t.kind == .Sign {
			take(r)
			return
		}
		if t.text == "{" && t.kind == .Sign {
			skip_brackets(r)
			return
		}
		if t.text == "(" && t.kind == .Sign {
			skip_brackets(r)
			continue
		}
		take(r)
	}
	if r.at == from do take(r)
}

@(private = "file")
read_members :: proc(r: ^Reader) -> []Purr_Value {
	result := make([dynamic]Purr_Value)
	take(r)
	for peek(r).kind != .End && !took_sign(r, "}") {
		read_attributes(r)
		t := take(r)
		v := Purr_Value {
			name = t.text,
			note = t.note,
		}
		if took_sign(r, "=") do v.value = read_value(r)
		if peek(r).text == "," {
			if peek(r).note != "" do v.note = peek(r).note
			take(r)
		} else if r.at > 0 && peek(r, -1).note != "" {
			v.note = peek(r, -1).note
		}
		append(&result, v)
	}
	return result[:]
}

@(private = "file")
read_body :: proc(r: ^Reader, p: ^Purr_Package, of: string) -> []Purr_Value {
	result := make([dynamic]Purr_Value)
	take(r)
	for peek(r).kind != .End && !took_sign(r, "}") {
		first := peek(r)
		attributes := read_attributes(r)
		note := first.note if first.note != "" else peek(r).note
		if read_function(r, p, of, note) do continue
		if peek(r).text == "local" {
			from := r.at
			skip_declaration(r)
			for t, i in r.tokens[from:r.at] {
				if i > 0 && (t.text == "=" || t.text == ";") {
					p.local[fmt.aprintf("%s.%s", of, r.tokens[from + i - 1].text)] = true
					break
				}
			}
			continue
		}
		if word := peek(r).text;
		   word == "local" || word == "static" || word == "private" || word == "operator" || word == "const" {
			skip_declaration(r)
			continue
		}
		start := r.at
		type := read_type(r)
		if type == nil || peek(r).kind != .Word {
			r.at = start
			skip_declaration(r)
			continue
		}
		if peek(r, 1).text == "(" {
			r.at = start
			skip_declaration(r)
			continue
		}
		for {
			v := Purr_Value {
				name       = take(r).text,
				type       = type,
				attributes = attributes,
				note       = note,
			}
			if took_sign(r, "=") do v.value = read_value(r)
			if peek(r).note != "" do v.note = peek(r).note
			append(&result, v)
			if !took_sign(r, ",") do break
		}
		if !took_sign(r, ";") do skip_declaration(r)
	}
	return result[:]
}

// False, and nothing read, when this isn't one that Odin can call
@(private = "file")
read_function :: proc(r: ^Reader, p: ^Purr_Package, of, note: string) -> bool {
	start := r.at
	f := Purr_Function {
		of   = of,
		note = note,
		line = peek(r).line,
	}
	if took_sign(r, "mut") do f.mut = true
	f.result = read_type(r)
	if f.result == nil || peek(r).kind != .Word || peek(r, 1).text != "(" {
		r.at = start
		return false
	}
	f.name = take(r).text
	take(r)
	params := make([dynamic]Purr_Value)
	for !took_sign(r, ")") {
		v: Purr_Value
		if took_sign(r, "out") do v.out = true
		if took_sign(r, "mut") do v.mut = true
		v.type = read_type(r)
		if v.type == nil || peek(r).kind != .Word {
			r.at = start
			return false
		}
		v.name = take(r).text
		if took_sign(r, "=") do v.value = read_value(r)
		append(&params, v)
		took_sign(r, ",")
		if peek(r).kind == .End do return false
	}
	f.params = params[:]
	from := r.at
	if peek(r).text == ";" {
		take(r)
	} else if peek(r).text == "{" {
		skip_brackets(r)
	} else {
		skip_declaration(r)
	}
	uses := make([dynamic]string)
	body := r.tokens[from:r.at]
	for t, i in body {
		if t.kind == .Word && i + 1 < len(body) {
			if body[i + 1].text == "(" && (i == 0 || body[i - 1].text != ".") do append(&uses, t.text)
			if body[i + 1].text == "." && i + 2 < len(body) {
				for v in params {
					if v.name == t.text do append(&uses, fmt.aprintf("%s.%s", v.type.name, body[i + 2].text))
				}
			}
		}
	}
	f.uses = uses[:]
	f.view = of != "" && f.name == "Interpolate" // How a type is blended between two ticks
	append(&p.functions, f)
	return true
}

// ------------------------------------------------------------------------------------------------------------- writing

// RayHit -> Ray_Hit
@(private = "file")
ada :: proc(name: string) -> string {
	b: strings.Builder
	for i in 0 ..< len(name) {
		c := name[i]
		upper := c >= 'A' && c <= 'Z'
		if i > 0 && upper && name[i - 1] != '_' {
			before := name[i - 1]
			next_lower := i + 1 < len(name) && name[i + 1] >= 'a' && name[i + 1] <= 'z'
			if before >= 'a' && before <= 'z' || next_lower && !(before >= '0' && before <= '9') {
				strings.write_byte(&b, '_')
			}
		}
		strings.write_byte(&b, c - 32 if i == 0 && c >= 'a' && c <= 'z' else c)
	}
	return strings.to_string(b)
}

// castAll -> cast_all
@(private = "file")
odin_name :: proc(name: string) -> string {
	text := strings.to_lower(ada(name))
	text, _ = strings.replace_all(text, "-", "_")
	if slice.contains(ODIN_WORDS, text) do return fmt.aprintf("%s_", text)
	if text != "" && text[0] >= '0' && text[0] <= '9' do return fmt.aprintf("package_%s", text)
	return text
}

// The Odin packages it imports, and from where
@(private = "file")
Writer :: struct {
	p:     ^Purr_Package,
	known: map[string]^Purr_Package,
	uses:  map[string]string,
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
@(private = "file")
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

// A constant in Odin, for a place of type `t`. `zero` says that it's what Odin's zeros are.
@(private = "file")
value_text :: proc(w: ^Writer, value: []Token, t: ^Purr_Type) -> (text: string, zero, ok: bool) {
	if len(value) == 0 do return "", true, true
	if len(value) == 1 {
		v := value[0]
		switch {
		case v.text == "default" && begins_as(w, t.name) != "":
			return begins_as(w, t.name), false, true
		case v.text == "default" || v.text == "null":
			return "{}" if !is_plain(t.name) else "0" if t.name != "string" && t.name != "bool" else `""` if t.name == "string" else "false",
				true,
				true
		case v.text == "true":
			return "true", false, true
		case v.text == "false":
			return "false", true, true
		case v.kind == .Number:
			n := number_text(v.text)
			nothing := strings.trim(n, "0.") == ""
			if t.name == "quaternion" ||
			   strings.has_suffix(t.name, "2") ||
			   strings.has_suffix(t.name, "3") ||
			   strings.has_suffix(t.name, "4") {
				return "", false, false
			}
			return n, nothing, true
		case v.kind == .Text:
			return v.text, v.text == `""`, v.text[0] == '"' || t.name == "char"
		}
	}
	if len(value) == 2 && value[0].text == "[" && value[1].text == "]" do return "{}", true, true
	if len(value) == 3 && value[1].text == "." {
		if value[0].text == "quaternion" && value[2].text == "identity" do return "1", false, true
		for d in w.p.decls {
			if d.kind == "enum" && d.name == value[0].text {
				for m, i in d.fields {
					if m.name == value[2].text do return fmt.aprintf(".%s", m.name), i == 0 && len(m.value) == 0, true
				}
			}
		}
		if value[0].text == "Math" && value[2].text == "PI" do return "3.14159265358979323846", false, true
	}
	// Friction { peak = 1, slip = 0.5 }
	if value[0].kind == .Word && len(value) > 2 && value[1].text == "{" {
		for d in w.p.decls {
			if d.name == value[0].text && d.kind != "enum" && d.kind != "const" {
				set: strings.Builder
				r := Reader {
					tokens = slice.concatenate([][]Token{value[2:], {Token{kind = .End}}}),
				}
				for peek(&r).text != "}" {
					name := take(&r).text
					if !took_sign(&r, "=") do return "", false, false
					given := read_value(&r)
					found := false
					for f in d.fields {
						if f.name == name {
							part, _, fine := value_text(w, given, f.type)
							if !fine do return "", false, false
							fmt.sbprintf(
								&set,
								"%s%s = %s",
								", " if strings.builder_len(set) > 0 else "",
								odin_name(name),
								part,
							)
							found = true
						}
					}
					if !found do return "", false, false
					took_sign(&r, ",")
				}
				for f in d.fields {
					if len(f.value) > 0 &&
					   !strings.contains(strings.to_string(set), fmt.tprintf("%s = ", odin_name(f.name))) {
						return "", false, false
					}
				}
				return fmt.aprintf("{{%s}}", strings.to_string(set)), false, true
			}
		}
	}
	// float3(0, 1, 0)
	if value[0].kind == .Word && len(value) > 3 && value[1].text == "(" && value[len(value) - 1].text == ")" {
		n := value[0].text
		size := int(n[len(n) - 1] - '0')
		if type_text(w, &Purr_Type{name = n}) == "" || size < 2 || size > 4 do return "", false, false
		parts := make([dynamic]string)
		r := Reader {
			tokens = value[2:len(value) - 1],
		}
		all := true
		from := 0
		inner := value[2:len(value) - 1]
		depth := 0
		for i in 0 ..= len(inner) {
			if i < len(inner) {
				if inner[i].text == "(" do depth += 1
				if inner[i].text == ")" do depth -= 1
			}
			if i < len(inner) && (inner[i].text != "," || depth > 0) do continue
			part, nothing, fine := value_text(w, inner[from:i], &Purr_Type{name = "float"})
			if !fine do return "", false, false
			all &&= nothing
			append(&parts, part)
			from = i + 1
		}
		_ = r
		if len(parts) == 1 {
			for len(parts) < size do append(&parts, parts[0])
		}
		if len(parts) != size do return "", false, false
		return fmt.aprintf("{{%s}}", strings.join(parts[:], ", ")), all, true
	}
	// Numbers with signs between them
	b: strings.Builder
	for v in value {
		switch {
		case v.kind == .Number:
			strings.write_string(&b, number_text(v.text))
		case v.kind == .Sign && strings.contains(("+-*/()"), v.text):
			strings.write_string(
				&b,
				v.text if v.text == "(" || v.text == ")" || strings.builder_len(b) == 0 else fmt.tprintf(" %s ", v.text),
			)
		case v.kind == .Word:
			found := false
			for d in w.p.decls {
				if d.kind == "const" && d.name == v.text {
					strings.write_string(&b, constant_name(d.name))
					found = true
				}
			}
			if !found do return "", false, false
		case:
			return "", false, false
		}
	}
	return strings.to_string(b), false, true
}
@(private = "file")
is_plain :: proc(name: string) -> bool {
	return slice.contains([]string{"bool", "int", "long", "byte", "float", "double", "string"}, name)
}

// 0.5f, 10L, 1e-6d
@(private = "file")
number_text :: proc(text: string) -> string {
	if strings.has_prefix(text, "0x") do return strings.trim_right(text, "L")
	return strings.trim_right(text, "fdL")
}

// `box2d.Body` begins with what `box2d.BODY` says
@(private = "file")
initial_name :: proc(name: string) -> string {
	return strings.to_upper(name) if strings.to_upper(name) != name else fmt.aprintf("%s_START", name)
}

// The constant that a Purr type's `default` is, or "" when it's all zeros
@(private = "file")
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

@(private = "file")
constant_name :: proc(name: string) -> string {return strings.to_upper(ada(name))}

@(private = "file")
write_note :: proc(b: ^strings.Builder, note: string, indent := "") {
	rest := note
	for l in strings.split_lines_iterator(&rest) {
		if l != "" do fmt.sbprintf(b, "%s%s\n", indent, l)
	}
}

@(private = "file")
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
	b: strings.Builder
	no: strings.Builder
	for d in p.decls {
		name := p.odin[d.name]
		switch d.kind {
		case "const":
			value, _, ok := value_text(&w, d.fields[0].value, d.fields[0].type)
			type := type_text(&w, d.fields[0].type)
			if !ok || type == "" {
				fmt.sbprintf(&no, "//	const %s\n", d.name)
				continue
			}
			strings.write_string(&b, "\n")
			write_note(&b, d.note)
			fmt.sbprintf(&b, "%s : %s : %s\n", constant_name(d.name), type, value)
		case "enum":
			strings.write_string(&b, "\n")
			write_note(&b, d.note)
			fmt.sbprintf(&b, "@(purr=\"%s.%s\")\n%s :: enum i32 {{\n", p.space, d.name, name)
			for m in d.fields {
				above := goes_above(m.note)
				if above do write_note(&b, m.note, "\t")
				fmt.sbprintf(&b, "\t%s", m.name)
				if value, _, ok := value_text(&w, m.value, &Purr_Type{name = "int"}); ok && len(m.value) > 0 {
					fmt.sbprintf(&b, " = %s", value)
				}
				fmt.sbprintf(&b, ",%s%s\n", " " if m.note != "" && !above else "", one_line(m.note) if !above else "")
			}
			strings.write_string(&b, "}\n")
		case:
			strings.write_string(&b, "\n")
			write_note(&b, d.note)
			fmt.sbprintf(
				&b,
				"@(purr=\"%s.%s\"%s%s)\n%s :: struct {{\n",
				p.space,
				d.name,
				fmt.tprintf(", %s", d.kind) if d.kind != "struct" else "",
				", sparse" if strings.contains(d.attributes, "[Sparse]") else "",
				name,
			)
			begins: strings.Builder
			for f in d.fields {
				if strings.contains(f.attributes, "[Native]") do continue // The package's own, that nobody else reads
				type := type_text(&w, f.type)
				if type == "" {
					fmt.sbprintf(&no, "//	%s.%s, a %s\n", d.name, f.name, f.type.name)
					continue
				}
				// A constant's
				if d.kind == "data" && strings.has_prefix(type, "[dynamic]") {
					type = fmt.aprintf("[]%s", type[len("[dynamic]"):])
				}
				field := odin_name(f.name)
				tag := ""
				if camel_case(field) != f.name do tag = fmt.aprintf(" `purr:\"%s\"`", f.name)
				above := goes_above(f.note)
				if above do write_note(&b, f.note, "\t")
				fmt.sbprintf(
					&b,
					"\t%s: %s%s,%s\n",
					field,
					type,
					tag,
					fmt.tprintf(" %s", f.note) if f.note != "" && !above else "",
				)
				value, zero, ok := value_text(&w, f.value, f.type)
				// What's in it begins as it does by itself
				if len(f.value) == 0 && !f.type.maybe && f.type.count == "" {
					if own := begins_as(&w, f.type.name); own != "" do value, zero = own, false
				}
				if !ok {
					fmt.sbprintf(&no, "//	what %s.%s begins with\n", d.name, f.name)
					continue
				}
				if !zero {
					fmt.sbprintf(&begins, "%s%s = %s", ", " if strings.builder_len(begins) > 0 else "", field, value)
				}
			}
			strings.write_string(&b, "}\n")
			if strings.builder_len(begins) > 0 {
				fmt.sbprintf(
					&b,
					"// What a %s begins with. A literal without it is zero where it says nothing.\n@(initial) %s :: %s{{%s}}\n",
					name,
					initial_name(name),
					name,
					strings.to_string(begins),
				)
			}
		}
	}

	// Functions, those of one name together
	groups: map[string][dynamic]string // Odin's name -> the procedures of it
	order := make([dynamic]string)
	texts: map[string]string
	for more := true; more; {
		more = false
		for &f in p.functions {
			if !f.view {
				for u in f.uses {
					f.view = p.local[u]
					if !f.view {
						for g in p.functions {
							if g.view && g.name == u do f.view = true
						}
					}
					if f.view {
						more = true
						break
					}
				}
			}
		}
	}
	for f in p.functions {
		if f.view {
			left += 1
			fmt.sbprintf(&no, "//	%s, which only a view can call\n", f.name)
			continue
		}
		out: strings.Builder
		name := odin_name(f.name)
		call, params, results: strings.Builder
		bad := ""
		n, r := 0, 0
		if f.of != "" {
			fmt.sbprintf(&params, "%s: %s%s", odin_name(f.of), "^" if f.mut else "", p.odin[f.of])
			if p.odin[f.of] == "" do bad = f.of
			fmt.sbprintf(&call, "{{0}}.%s(", f.name)
			n = 1
		} else {
			fmt.sbprintf(&call, "%s.%s(", p.space, f.name)
		}
		for v, i in f.params {
			type := type_text(&w, v.type)
			if type == "" do bad = v.type.name
			// One that's only read
			if v.type.name == "List" && !v.type.maybe && !v.out && !v.mut && type != "" {
				type = fmt.aprintf("[]%s", type[len("[dynamic]"):])
			}
			if i > 0 do strings.write_string(&call, ", ")
			if v.out {
				fmt.sbprintf(&call, "out {{r%d}}", r)
				fmt.sbprintf(&results, "%s%s: %s", ", " if r > 0 else "", odin_name(v.name), type)
				r += 1
				continue
			}
			fmt.sbprintf(&call, "{{%d}}", n)
			pname := odin_name(v.name)
			if f.of != "" && pname == odin_name(f.of) do pname = fmt.aprintf("%s_", pname)
			fmt.sbprintf(&params, "%s%s: %s%s", ", " if n > 0 else "", pname, "^" if v.mut else "", type)
			if len(v.value) > 0 {
				value, zero, ok := value_text(&w, v.value, v.type)
				if !ok {
					bad = "a default value"
				} else if zero && value == "{}" {
					fmt.sbprintf(&params, " = {{}}")
				} else {
					fmt.sbprintf(&params, " = %s", value)
				}
			}
			n += 1
		}
		strings.write_byte(&call, ')')
		gives := ""
		if f.result.name == "void" {
			if r > 0 do gives = fmt.aprintf(" -> (%s)", strings.to_string(results))
		} else {
			type := type_text(&w, f.result)
			if type == "" do bad = f.result.name
			if r == 0 {
				gives = fmt.aprintf(" -> %s", type)
			} else {
				gives = fmt.aprintf(
					" -> (%s, %s: %s)",
					strings.to_string(results),
					"ok" if type == "bool" else "result",
					type,
				)
			}
		}
		if bad != "" {
			left += 1
			fmt.sbprintf(&no, "//	%s%s, for %s\n", fmt.tprintf("%s.", f.of) if f.of != "" else "", f.name, bad)
			continue
		}
		if name not_in groups {
			groups[name] = make([dynamic]string)
			append(&order, name)
		}
		write_note(&out, f.note)
		fmt.sbprintf(
			&out,
			"@(purr=\"%s\", simulation)\nNAME :: proc(%s)%s {{ sim.only_in_a_match() }}\n",
			strings.to_string(call),
			strings.to_string(params),
			gives,
		)
		w.uses["sim"] = "cheetah:sim"
		list := &groups[name]
		append(list, strings.to_string(out))
	}
	for name in order {
		list := groups[name]
		strings.write_string(&b, "\n")
		if len(list) > 1 {
			fmt.sbprintf(&b, "%s :: proc{{", name)
			for _, i in list do fmt.sbprintf(&b, "%s%s_%d", ", " if i > 0 else "", name, i + 1)
			strings.write_string(&b, "}\n")
		}
		for one, i in list {
			own_name := name if len(list) == 1 else fmt.tprintf("%s_%d", name, i + 1)
			whole, _ := strings.replace(one, "\nNAME :: ", fmt.tprintf("\n%s :: ", own_name), 1)
			strings.write_string(&b, whole)
		}
	}
	_ = texts

	head: strings.Builder
	said := p.name
	if own {
		way, err := filepath.rel(folder, p.folder, context.allocator)
		said = slashes(way) if err == nil else p.folder
		if !strings.contains(said, "/") do said = fmt.aprintf("./%s", said)
	}
	fmt.sbprintf(
		&head,
		"// Made by `cheetah bind %s` from the package's own Purr sources: changes here are lost.\npackage %s\n\n",
		p.name if !own else said,
		odin_name(p.name),
	)
	names := make([dynamic]string)
	for name in w.uses do append(&names, name)
	slice.sort(names[:])
	for name in names do fmt.sbprintf(&head, "import \"%s\"\n", w.uses[name])
	fmt.sbprintf(&head, "\n// Which package a match with this in it is built with\nPURR_PACKAGE :: \"%s\"\n", said)
	if strings.builder_len(no) > 0 {
		fmt.sbprintf(&b, "\n// What there is no way to say in Odin yet:\n%s", strings.to_string(no))
	}
	return strings.concatenate({strings.to_string(head), strings.to_string(b)}), left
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

// linear_damping -> linearDamping, as the translator reads a field's name
@(private = "file")
camel_case :: proc(name: string) -> string {
	b: strings.Builder
	up := false
	for r, i in name {
		if r == '_' && i > 0 {
			up = true
			continue
		}
		strings.write_rune(&b, r - 32 if up && r >= 'a' && r <= 'z' else r)
		up = false
	}
	return strings.to_string(b)
}
