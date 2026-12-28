// How the types of this program stand to the match's. A `Binding` is made the first time a type is asked for: it finds
// the type in the match's schema, compares the two field by field and keeps the steps from one to the other (steps.odin).
// Whatever doesn't go together is said once, as a problem, and the type can't be used then.
package match

import "base:runtime"
import "core:fmt"
import "core:mem"
import "core:reflect"
import "core:strings"

// How a type of the simulation is read from the match's bytes and written to them
Binding :: struct {
	type:  int, // In the schema: -1 when the match has none of the name
	name:  string,
	size:  int, // In the match
	info:  ^reflect.Type_Info,
	steps: [dynamic]Step,
	wrong: bool, // Something of it doesn't fit, and it was said
	shown: string, // A field of it that native code only reads: a grid
	kept:  string, // ...or that's Cheetah's own, inside it
	held:  [dynamic]Held, // Which of its fields have such a one
	roles: Roles, // What the match has it as
	told:  Roles, // What it was asked for as and isn't
}

@(private)
Role :: enum {
	Component,
	Singleton,
	Event,
	Command,
	Input,
}

@(private)
Roles :: bit_set[Role]
@(private)
Held :: struct {
	offset: int,
	path:   string,
}

// Whether it can be used as what a procedure asks for. When not, that's said once
@(private)
fits :: proc(m: ^Match, b: ^Binding, as: Roles, call: string, at: runtime.Source_Code_Location) -> bool {
	if b.type < 0 || b.wrong do return false
	if b.roles & as != {} do return true
	if as <= b.told do return false
	b.told += as
	WHAT := [Role]string {
		.Component = "a component",
		.Singleton = "a singleton",
		.Event     = "an event",
		.Command   = "a command",
		.Input     = "the input",
	}
	READ := [Role]string {
		.Component = "match.rows, values or get",
		.Singleton = "match.singleton",
		.Event     = "match.events",
		.Command   = "the game's commands",
		.Input     = "match.set_input",
	}
	for role in Role {
		if role in b.roles {
			problem(
				m,
				"match.%s can't take %s: it's %s of this match, which is for %s. %s(%d)",
				call,
				b.name,
				WHAT[role],
				READ[role],
				at.file_path,
				at.line,
			)
			return false
		}
	}
	problem(m, "match.%s can't take %s: it's no such thing of this match. %s(%d)", call, b.name, at.file_path, at.line)
	return false
}

bind :: proc(m: ^Match, id: typeid, command := "") -> ^Binding {
	if !runs(m) {
		@(static) none := Binding {
			type  = -1,
			wrong = true,
		}
		return &none
	}
	s := &m.layout
	if b, found := s.bindings[{id, command}]; found do return b
	context.allocator = mem.dynamic_arena_allocator(&s.arena)
	b := new(Binding)
	b.info = type_info_of(id)
	b.type = -1
	name := strings.clone(command) // The caller's can be gone before the match is
	s.bindings[{id, name}] = b
	purr := name
	if purr == "" {
		named, is := b.info.variant.(^reflect.Type_Info_Named)
		if !is {
			problem(m, "%v isn't a type of the simulation: it has no name", id)
			b.wrong = true
			return b
		}
		purr = named.name
		if i, known := s.names.by_odin[fmt.tprintf("%s.%s", named.pkg, named.name)]; known {
			purr = s.names.types[i].purr
		} else if len(s.names.types) > 0 && named.pkg != "sim" && type_named(s, purr) >= 0 {
			problem(m, "%v isn't of this match's simulation, though it has another %s", id, purr)
			b.wrong = true
			return b
		}
	}
	b.name = purr
	b.type = type_named(s, purr)
	if b.type < 0 {
		problem(
			m,
			"the match has no %s: %v isn't one of its components, singletons, events or inputs, or the match and this program are of different sources",
			purr,
			id,
		)
		b.wrong = true
		return b
	}
	for i in s.components {
		if i == b.type do b.roles += {.Component}
	}
	for i in s.singletons {
		if i == b.type do b.roles += {.Singleton}
	}
	for e in s.events {
		if e.type == b.type do b.roles += {.Event}
	}
	for c in s.commands {
		if c.type == b.type do b.roles += {.Command}
	}
	for i in s.inputs {
		if i == b.type do b.roles += {.Input}
	}
	bind_struct(m, b, b.type, purr)
	return b
}

// Where the match's schema has a type of the simulation, or -1: for `bytes_of` and `poke_field`
type_of :: proc(m: ^Match, id: typeid) -> int {return bind(m, id).type}

@(private)
bind_struct :: proc(m: ^Match, b: ^Binding, type: int, path: string) {
	s := &m.layout
	t := &s.types[type]
	b.size = t.size
	names, types: map[string]string
	partial := false
	place, known := s.names.by_purr[t.name]
	if known {
		names, types, partial = s.names.types[place].fields, s.names.types[place].types, s.names.types[place].partial
	}
	seen := make([]bool, len(t.fields), context.temp_allocator)
	for f in struct_fields(b.info) {
		if f.name == "_" do continue
		name := f.name
		if other, renamed := names[f.name]; renamed do name = other
		field, found := field_named(t, name)
		if known && f.name not_in types do found = false // What it's called in the match isn't its name
		if !found {
			problem(m, "the match has no %s.%s: this program and the match are of different sources", path, f.name)
			b.wrong = true
			continue
		}
		for &other, i in t.fields {
			if &other == field do seen[i] = true
		}
		// Most differences show in the bytes, which `bind_value` compares. Not all do: a number whose type got
		// narrower, an enum's members that changed names
		if theirs, said := types[f.name]; said {
			if ours := signature(f.type); ours != theirs {
				problem(
					m,
					"%s.%s is %s here and %s in the match: they are of different sources",
					path,
					f.name,
					ours,
					theirs,
				)
				b.wrong = true
				continue
			}
		}
		kept := b.kept
		b.kept = ""
		bind_value(m, b, field.shape, field.offset, int(f.offset), f.type, fmt.tprintf("%s.%s", path, f.name))
		if b.kept != "" {
			append(&b.held, Held{field.offset, b.kept})
		} else {
			b.kept = kept
		}
	}
	if !partial {
		for f, i in t.fields {
			if !seen[i] {
				theirs := false
				for name in types {
					if (names[name] or_else name) == f.name do theirs = true
				}
				if !theirs && strings.has_prefix(f.name, "purr") do continue // Cheetah's own
				problem(
					m,
					"this program has no %s.%s, which the match has: they are of different sources",
					path,
					f.name,
				)
				b.wrong = true
			}
		}
	}
}

@(private)
struct_fields :: proc(info: ^reflect.Type_Info) -> #soa[]reflect.Struct_Field {
	return reflect.struct_fields_zipped(info.id)
}

// For a program that loads another library with the game's types in it: they are looked at anew
forget_types :: proc(m: ^Match) {
	if m != nil && runs(m) && m.layout.hash != 0 do read_schema(m)
}
