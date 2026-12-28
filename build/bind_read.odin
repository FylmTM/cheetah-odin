// Reads a Purr package's sources, for `cheetah bind`: what it declares, and what its functions use. It's no whole parser of
// Purr, only as much as a declaration needs.
package build

import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:slice"
import "core:strings"

@(private)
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

// The words, numbers and signs of a file, without what its #if leave out
@(private = "file")
tokens_of :: proc(source: string, needs: []string) -> []Token {
	result := make([dynamic]Token)
	branches := make([dynamic]Branch)
	note: strings.Builder // The comment lines above what comes next
	line, note_line := 1, 0
	for i := 0; i < len(source); {
		rest := source[i:]
		end := strings.index_byte(rest, '\n')
		if end < 0 do end = len(rest)
		switch {
		case rest[0] == '\n':
			line += 1
			i += 1
		case rest[0] == ' ' || rest[0] == '\t' || rest[0] == '\r':
			i += 1
		case strings.has_prefix(rest, "//"):
			text := strings.trim_right_space(rest[:end])
			// Beside what it's about
			if len(result) > 0 && result[len(result) - 1].line == line {
				if result[len(result) - 1].note == "" do result[len(result) - 1].note = strings.clone(text)
			} else {
				if note_line != line - 1 do strings.builder_reset(&note)
				fmt.sbprintf(&note, "%s\n", text)
				note_line = line
			}
			i += end
		case strings.has_prefix(rest, "/*"):
			close := strings.index(rest, "*/")
			if close < 0 do close = len(rest) - 2
			line += strings.count(rest[:close], "\n")
			i += close + 2
		case rest[0] == '#':
			take_branch(&branches, strings.trim_space(rest[:end]), needs)
			i += end
		case:
			t := next_token(rest)
			t.line = line
			if note_line == line - 1 {
				t.note = strings.clone(strings.to_string(note))
				strings.builder_reset(&note)
			}
			if all_on(branches[:]) do append(&result, t)
			i += len(t.text)
		}
	}
	append(&result, Token{kind = .End, line = line})
	return result[:]
}

// The one that `text` begins with: a word, a number, a text or a sign
@(private = "file")
next_token :: proc(text: string) -> Token {
	number_at :: proc(text: string, i: int) -> bool {
		return digit(text[i]) || text[i] == '.' && i + 1 < len(text) && digit(text[i + 1])
	}
	end := 1
	switch c := text[0]; true {
	case letter(c):
		for end < len(text) && (letter(text[end]) || digit(text[end])) do end += 1
		return {kind = .Word, text = text[:end]}
	case number_at(text, 0):
		// 0x1F, 1.5e-3f: a sign belongs to it behind an exponent's e
		hex := strings.has_prefix(text, "0x")
		for ; end < len(text); end += 1 {
			exponent :=
				!hex && (text[end - 1] == 'e' || text[end - 1] == 'E') && (text[end] == '-' || text[end] == '+')
			if !letter(text[end]) && !number_at(text, end) && !exponent do break
		}
		return {kind = .Number, text = text[:end]}
	case c == '"' || c == '\'':
		for end < len(text) && text[end] != c do end += 2 if text[end] == '\\' else 1
		return {kind = .Text, text = text[:min(end + 1, len(text))]}
	}
	return {kind = .Sign, text = text[:1]}
}

// Of an #if around this. `taken`: one of its branches was on already, so that no other is
@(private = "file")
Branch :: struct {
	on, taken: bool,
}

@(private = "file")
take_branch :: proc(branches: ^[dynamic]Branch, line: string, needs: []string) {
	next :: proc(branches: ^[dynamic]Branch, wanted: bool) {
		if len(branches) == 0 do return
		b := &branches[len(branches) - 1]
		b.on = wanted && !b.taken
		b.taken ||= b.on
	}
	switch {
	case strings.has_prefix(line, "#if"):
		on := condition(line[3:], needs)
		append(branches, Branch{on, on})
	case strings.has_prefix(line, "#elif"):
		next(branches, condition(line[5:], needs))
	case strings.has_prefix(line, "#else"):
		next(branches, true)
	case strings.has_prefix(line, "#endif"):
		if len(branches) > 0 do pop(branches)
	}
}

@(private = "file")
all_on :: proc(branches: []Branch) -> bool {
	for b in branches {
		if !b.on do return false
	}
	return true
}

@(private = "file")
letter :: proc(c: u8) -> bool {
	return c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z' || c == '_' || c >= 0x80
}
@(private)
digit :: proc(c: u8) -> bool {return c >= '0' && c <= '9'}

// `PACKAGE_BOX3D`: the game has that package too, which one that this package needs always is. `PACKAGE_NAMED_x`: the
// game says that name, which it does by using it.
@(private = "file")
condition :: proc(text: string, needs: []string) -> bool {
	rest := text
	return either(&rest, needs)

	either :: proc(rest: ^string, needs: []string) -> bool {
		yes := both(rest, needs)
		for next(rest, "||") {
			other := both(rest, needs)
			yes ||= other
		}
		return yes
	}
	both :: proc(rest: ^string, needs: []string) -> bool {
		yes := one(rest, needs)
		for next(rest, "&&") {
			other := one(rest, needs)
			yes &&= other
		}
		return yes
	}
	one :: proc(rest: ^string, needs: []string) -> bool {
		if next(rest, "!") do return !one(rest, needs)
		if next(rest, "(") {
			yes := either(rest, needs)
			next(rest, ")")
			return yes
		}
		end := 0
		for end < len(rest) && (letter(rest[end]) || digit(rest[end])) do end += 1
		word := rest[:end]
		rest^ = rest[end:]
		if strings.has_prefix(word, "PACKAGE_NAMED_") do return true
		for need in needs {
			if strings.equal_fold(word, fmt.tprintf("PACKAGE_%s", filepath.base(need))) do return true
		}
		return false
	}
	next :: proc(rest: ^string, sign: string) -> bool {
		rest^ = strings.trim_left_space(rest^)
		if !strings.has_prefix(rest^, sign) do return false
		rest^ = rest[len(sign):]
		return true
	}
}

@(private)
peek :: proc(r: ^Reader, by := 0) -> Token {return r.tokens[min(r.at + by, len(r.tokens) - 1)]}
@(private)
take :: proc(r: ^Reader) -> Token {
	t := peek(r)
	if r.at < len(r.tokens) - 1 do r.at += 1
	return t
}
@(private)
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
@(private)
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
