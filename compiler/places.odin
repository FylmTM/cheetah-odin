// Places in memory: whether two can be the same one, and whether a pointer still points at what it did after something
// was written. Purr has no pointers, so each stands for its place written out again.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

// ----------------------------------------------------------------------------------------------- one place and another

// The first part of a place's text: `name`, `.name` or `[...]`
next_part :: proc(s: string) -> (part, rest: string) {
	depth := 0
	quoted, escaped := false, false
	for r, i in s {
		if quoted {
			if escaped {
				escaped = false
			} else if r == '\\' {
				escaped = true
			} else if r == '"' {
				quoted = false

			}
			continue
		}
		switch r {
		case '"':
			quoted = true
		case '(':
			depth += 1
		case ')':
			depth -= 1
		case '[':
			if depth == 0 && i > 0 do return s[:i], s[i:]
			depth += 1
		case ']':
			depth -= 1
			if depth == 0 && s[0] == '[' do return s[:i + 1], s[i + 1:]
		case '.':
			if depth == 0 && i > 0 do return s[:i], s[i:]
		}
	}
	return s, ""
}

// Whether `place` can be an element of the map or list `of`, and which: the text of its key
element_of :: proc(place, of: string) -> (key: string, ok: bool) {
	count :: proc(s: string) -> (n: int) {
		for rest := s; rest != ""; n += 1 do _, rest = next_part(rest)
		return
	}
	n := count(of)
	rest, part := place, ""
	for _ in 0 ..< n do _, rest = next_part(rest)
	if rest == "" || rest[0] != '[' || !overlap(place[:len(place) - len(rest)], of) do return
	part, rest = next_part(rest)
	if rest != "" do return
	return part[1:len(part) - 1], true
}

// Whether two places can be the same one, or one a part of the other: `a.b[i]` and `a.b[j]` can, whatever i and j are
// now
overlap :: proc(a, b: string) -> bool {
	a, b := a, b
	next :: next_part
	number :: proc(s: string) -> bool {
		for r in s[1:len(s) - 1] {
			if r < '0' || r > '9' do return false

		}
		return true
	}
	axes :: proc(s: string) -> bool {
		for r in s[1:] {
			if r < 'w' || r > 'z' do return false

		}
		return true
	}
	for a != "" && b != "" {
		x, y: string
		x, a = next(a)
		y, b = next(b)
		if x == y do continue
		if x[0] == '[' && y[0] == '[' {
			if number(x) && number(y) do return false
			continue
		}
		// Parts of a vector, or fields of these names
		if x[0] == '.' && y[0] == '.' && axes(x) && axes(y) {
			for r in x[1:] {
				if strings.contains_rune(y[1:], r) do return true
			}
			return false
		}
		return false
	}
	return true
}

root_of :: proc(text: string) -> string {
	for r, i in text {
		if r == '.' || r == '[' || r == '(' do return text[:i]
	}
	return text
}

// Whether a text has this name in it
has_name :: proc(text, name: string) -> bool {
	part :: proc(b: u8) -> bool {
		return b == '_' || b >= '0' && b <= '9' || b >= 'a' && b <= 'z' || b >= 'A' && b <= 'Z'
	}
	for from := 0; from < len(text); {
		at := strings.index(text[from:], name)
		if at < 0 do return false
		at += from
		if (at == 0 || !part(text[at - 1]) && text[at - 1] != '.') &&
		   (at + len(name) == len(text) || !part(text[at + len(name)])) {
			return true
		}
		from = at + len(name)
	}
	return false
}

// ---------------------------------------------------------------------------------------------- what changes, and when

Pointer_Use :: struct {
	local: ^Local,
	node:  ^ast.Node,
}

// Says that the place `text` is changed here, or could be
wrote :: proc(c: ^Compiler, text: string) {
	append(&c.f.writes, text)
	append(&c.f.log, text)
}

read_from :: proc(c: ^Compiler, op: Operand) -> Operand {
	op := op
	op.at = len(c.f.writes)
	if op.mode == .Place || op.type != nil && (op.type.kind == .Pointer || op.type.kind == .Slice) {
		op.origin = op.text
	}
	return op
}

with_one_more :: proc(list: []string, text: string) -> []string {
	result := make([]string, len(list) + 1)
	copy(result, list)
	result[len(list)] = text
	return result
}

// Whether changing `written` can put another list where `list` is, or move what's in it: it's the list, or it's around
// it
replaces :: proc(written, list: string) -> bool {
	depth :: proc(s: string) -> (n: int) {
		nested := 0
		for r in s {
			switch r {
			case '(', '[':
				if nested == 0 && r == '[' do n += 1
				nested += 1
			case ')', ']':
				nested -= 1
			case '.':
				if nested == 0 do n += 1
			}
		}
		return
	}
	return depth(written) <= depth(list) && overlap(written, list)
}

// Whether a pointer still names in a match what it points at in Odin: there it keeps to the memory it was made from,
// and here to its place in the list
points_still :: proc(c: ^Compiler, l: ^Local, node: ^ast.Node, writes: []string) -> bool {
	for list in l.place.lists {
		for w in writes {
			if replaces(w, list) {
				fail(
					c,
					node,
					fmt.aprintf(
						"%s points into %s, which may be another one or somewhere else by now",
						l.name,
						readable(list),
					),
					"take the pointer anew after what changes the list, or keep an index",
				)
				return false
			}
		}
	}
	return true
}

// A loop's body runs again after what's at its end: a pointer from before it can't be used in it if anything there
// moves what it points at
check_loop :: proc(c: ^Compiler, writes, uses, made: int) {
	defer {
		append(&c.f.writes, ..c.f.late[:])
		c.f.late = {}
	}
	if writes >= len(c.f.writes) do return
	for u in c.f.uses[min(uses, len(c.f.uses)):] {
		if u.local.made <= made {
			if !points_still(c, u.local, u.node, c.f.writes[writes:]) do return
		}
	}
}

// A name for an error: helpers' names and temporaries mean nothing to who wrote the Odin
readable :: proc(text: string) -> string {return "this list" if strings.contains(text, "odin_") else text}

// Odin reads a map's key once more when the element is put there, if it's a variable: `m[i] = next(&i)` goes to the new
// i, and `m[i + 0] = next(&i)` to the old one. Nobody means either.
key_changes :: proc(c: ^Compiler, place: Operand, node: ^ast.Node) -> bool {
	if moved(c, place, node) do return true
	if place.key == "" do return false
	for w in c.f.writes[min(place.at, len(c.f.writes)):] {
		if has_name(place.key, root_of(w)) {
			fail(
				c,
				node,
				"the key could be changed before the element is put there",
				"work the value out in a statement before",
			)
			return true
		}
	}
	return false
}

// Odin works out where a place is before what goes there. When that puts another list where the place's was, Odin
// writes to the old one, which nobody sees again
moved :: proc(c: ^Compiler, place: Operand, node: ^ast.Node) -> bool {
	for w in c.f.writes[min(place.at, len(c.f.writes)):] {
		for list in place.lists {
			if replaces(w, list) {
				fail(
					c,
					node,
					fmt.aprintf(
						"this changes %s before the element's place in it is used, and Odin would still use the old one",
						readable(list),
					),
					"work the value out in a statement before",
				)
				return true
			}
		}
	}
	return false
}
