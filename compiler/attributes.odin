// The attributes that a simulation marks its declarations with: `@(component)`, `@(system, after=move)`.
//
// This is the one place that knows them all. `build` tells Odin's compiler about them from here too.
package compiler

import "core:fmt"
import "core:slice"
import "core:strings"

// What an attribute makes of what it marks. A declaration has one role at most
Role :: struct {
	word:   string,
	marks:  Marked,
	beside: []string, // What can go beside it
}

Marked :: enum {
	Struct,
	Procedure,
	Value,
}

ROLES := []Role {
	{"component", .Struct, {"sparse"}},
	{"singleton", .Struct, {}},
	{"event", .Struct, {"shown"}},
	{"input", .Struct, {}},
	{"scene", .Struct, {"number"}},
	{"prefab", .Struct, {}},
	{"row", .Struct, {}},
	{"system", .Procedure, {"after", "before", "stage", "fixed", "dev"}},
	{"on", .Procedure, {"after", "before", "stage", "each", "field", "dev"}},
	{"command", .Procedure, {"channel", "unordered", "secret", "dev"}},
	{"task", .Procedure, {}},
	{"settings", .Value, {}},
	{"initial", .Value, {}},
	{"sample", .Procedure, {}},
	{"sanitize", .Procedure, {}},
	{"extrapolate", .Procedure, {}},
	{"prepare", .Procedure, {}},
}

// Those that go beside a role, and whether each is written with a value: `stage=Stage.Late`
BESIDE := []struct {
	word:  string,
	value: bool,
} {
	{"sparse", false},
	{"shown", false},
	{"number", true},
	{"after", true},
	{"before", true},
	{"stage", true},
	{"fixed", false},
	{"each", false},
	{"field", true},
	{"channel", true},
	{"unordered", false},
	{"secret", false},
	{"dev", false},
}

// Those of the frontend's own packages, which say what a declaration is in Purr
API_WORDS := []string{"purr", "with", "data", "simulation", "reads", "waits"}

// All of them, as Odin's -custom-attribute takes them
attribute_words :: proc() -> string {
	words: [dynamic]string
	append(&words, ..API_WORDS)
	for r in ROLES do append(&words, r.word)
	for b in BESIDE do append(&words, b.word)
	return strings.join(words[:], ",")
}

// The declaration's role; nil for none. False after an error
@(private)
marked_role :: proc(c: ^Compiler, d: ^Decl) -> (role: ^Role, ok: bool) {
	for &r in ROLES {
		if !attribute(d, r.word) do continue
		if role != nil {
			error_at(c, d.ident.pos, fmt.aprintf("%s can't be both a %s and a %s", d.name, role.word, r.word))
			return nil, false
		}
		role = &r
	}
	if role != nil do return role, true
	for b in BESIDE {
		if attribute(d, b.word) {
			error_at(
				c,
				d.ident.pos,
				fmt.aprintf("@(%s) says nothing by itself", b.word),
				"it goes beside @(system), @(on), @(command), @(component), @(event) or @(scene)",
			)
			return nil, false
		}
	}
	return nil, true
}

// Whether the role goes on this kind of declaration, with what's beside it
@(private)
check_marks :: proc(c: ^Compiler, d: ^Decl, role: ^Role) -> bool {
	switch role.marks {
	case .Struct:
		if t := type_of_decl(c, d); t == nil || t.kind != .Struct {
			if t == nil || !is_invalid(t) { 	// Else it's said what's wrong with it
				error_at(c, d.ident.pos, fmt.aprintf("@(%s) goes on a struct", role.word))
			}
			return false
		}
	case .Procedure:
		if d.kind != .Procedure {
			error_at(c, d.ident.pos, fmt.aprintf("@(%s) goes on a procedure", role.word))
			return false
		}
	case .Value: // It says so itself
	}
	for a in d.attributes {
		if a != role.word && a != "private" && a != "require" && !slice.contains(role.beside, a) {
			error_at(c, d.ident.pos, fmt.aprintf("@(%s) says nothing on a %s", a, role.word))
		}
	}
	for a, value in d.attributes {
		if a == "private" do continue
		needs_value := false
		for b in BESIDE do needs_value |= b.word == a && b.value
		if needs_value && value == nil {
			error_at(c, d.ident.pos, fmt.aprintf("@(%s) needs a value", a), fmt.aprintf("`%s=...`", a))
		} else if !needs_value && value != nil {
			error_at(c, value.pos, fmt.aprintf("@(%s) takes no value: it's there or it isn't", a))
		}
	}
	return true
}
