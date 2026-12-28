package match

import "base:runtime"
import "core:encoding/json"
import "core:fmt"
import "core:hash"
import "core:mem"
import "core:os"
import "core:reflect"
import "core:strings"

Shape_Kind :: enum {
	Other,
	Bool,
	Byte,
	Char,
	Int,
	Long,
	Float,
	Double,
	Quaternion,
	Color,
	Rect,
	Matrix,
	Double_Matrix,
	Enum,
	Prefab,
	Struct,
	Optional,
	Text,
	List,
	Map,
	Set,
	Grid,
	Array,
	Entity,
	Local_Entity,
	Player,
	Object,
}

@(private)
SHAPE_WORDS :: [Shape_Kind]string {
	.Other         = "other",
	.Bool          = "bool",
	.Byte          = "byte",
	.Char          = "char",
	.Int           = "int",
	.Long          = "long",
	.Float         = "float",
	.Double        = "double",
	.Quaternion    = "quaternion",
	.Color         = "color",
	.Rect          = "rect",
	.Matrix        = "matrix",
	.Double_Matrix = "doubleMatrix",
	.Enum          = "enum",
	.Prefab        = "prefab",
	.Struct        = "struct",
	.Optional      = "optional",
	.Text          = "text",
	.List          = "list",
	.Map           = "map",
	.Set           = "set",
	.Grid          = "grid",
	.Array         = "array",
	.Entity        = "entity",
	.Local_Entity  = "localEntity",
	.Player        = "player",
	.Object        = "object",
}

Shape :: struct {
	type:                               string,
	word:                               string `json:"kind"`,
	kind:                               Shape_Kind `json:"-"`,
	dim, size, count, ref, item, value: int,
}

Field :: struct {
	name, type, kind:         string,
	offset, size, dim, shape: int,
}

Type :: struct {
	name, kind: string,
	size:       int,
	fields:     []Field,
}

Enum :: struct {
	name:    string,
	members: []string,
	values:  []i64,
}

@(private)
Named :: struct {
	name: string,
	type: int,
}

// What the running build of the match has, as its compiler says it (schema.json), and how Odin's types stand to it
Schema :: struct {
	hash:                   u64,
	names_file:             string, // Which names.json is of this build
	tick_rate:              int,
	types:                  []Type,
	shapes:                 []Shape,
	enums:                  []Enum,
	components, singletons: []int, // Places in `types`
	commands, events:       []Named,
	inputs:                 []int,
	prefabs:                []string, // A sim.Prefab is a place in it, from 1
	names:                  Names,
	bindings:               map[Bound]^Binding,
	arena:                  mem.Dynamic_Arena,
}

// What the translator called things (names.json): Odin's name of a type, and the fields that go by another name in the
// match
@(private)
Names :: struct {
	types:            []Name,
	by_odin, by_purr: map[string]int,
}

// `types` are the fields' types in Odin, as `signature` writes them
// `partial`: Odin's has only some of the fields, as `cheetah bind` made it of a package's
@(private)
Name :: struct {
	odin, purr:    string,
	partial:       bool,
	fields, types: map[string]string,
}

// A command's values can have the type of another's
@(private)
Bound :: struct {
	id:   typeid,
	name: string,
}

@(private)
struct_fields :: proc(info: ^reflect.Type_Info) -> #soa[]reflect.Struct_Field {
	return reflect.struct_fields_zipped(info.id)
}

@(private)
read_schema :: proc(m: ^Match) -> (ok: bool) {
	defer m.unread = !ok
	size: u32
	text := m.api.schema(m.handle, &size)
	if text == nil do return false
	free_schema(&m.layout)
	s := &m.layout
	mem.dynamic_arena_init(&s.arena, m.allocator, m.allocator)
	context.allocator = mem.dynamic_arena_allocator(&s.arena)
	parsed: struct {
		hash:                           string,
		tickRate:                       int,
		types:                          []Type,
		shapes:                         []Shape,
		enums:                          []Enum,
		components, singletons, inputs: []int,
		commands, events:               []Named,
		prefabs:                        []string,
	}
	if err := json.unmarshal(text[:size], &parsed); err != nil {
		note(m, fmt.tprintf("the match's schema can't be read: %v", err))
		return false
	}
	for digit in parsed.hash {
		value := u64(digit - '0') if digit <= '9' else u64(digit - 'A') + 10
		s.hash = s.hash << 4 | value
	}
	// Cheetah's own, where nothing says
	s.tick_rate = m.tick_rate if m.tick_rate > 0 else parsed.tickRate if parsed.tickRate > 0 else 60
	s.types, s.shapes, s.enums = parsed.types, parsed.shapes, parsed.enums
	s.components, s.singletons, s.inputs, s.commands, s.events =
		parsed.components, parsed.singletons, parsed.inputs, parsed.commands, parsed.events
	s.prefabs = parsed.prefabs
	words := SHAPE_WORDS
	for &shape in s.shapes {
		for word, kind in words {
			if word == shape.word do shape.kind = kind
		}
	}
	// Each build's are kept beside it, by what it has: the one that runs needn't be the newest. Its name is a number
	// for what it says, so another's, or one that was changed, is never taken for it: a value could end up in another
	// field
	s.names_file = strings.clone(names_file(text[:size]))
	if s.names_file == "" {
		note(
			m,
			fmt.tprintf(
				"the match in %s wasn't built by `cheetah`: a type that differs from its own can go unseen",
				m.folder,
			),
		)
	} else {
		path := fmt.tprintf("%s/%s", m.folder, s.names_file)
		data, err := os.read_entire_file(path, context.allocator)
		if err != nil {
			note(m, fmt.tprintf("%s can't be read: %v. Build the game again", path, err))
			return false
		}
		if s.names_file != fmt.tprintf("names-%016x.json", hash.fnv64a(data)) {
			note(m, fmt.tprintf("%s isn't as it was written: build the game again", path))
			return false
		}
		if e := json.unmarshal(data, &s.names.types); e != nil {
			note(m, fmt.tprintf("%s can't be read: %v", path, e))
			return false
		}
	}
	for n, i in s.names.types {
		if n.odin != "" do s.names.by_odin[n.odin] = i
		s.names.by_purr[n.purr] = i
	}
	return true
}

// The file that says what Odin calls things in a build, by its schema.json or by the library itself, which has that in
// it. "" when none was made by `cheetah`.
names_file :: proc(build: []u8) -> string {
	MARK :: "OdinNames_" // compiler/bindings.odin
	text := string(build)
	for at := strings.index(text, MARK); at >= 0; at = strings.index(text, MARK) {
		text = text[at + len(MARK):]
		if len(text) < 16 do break
		digits := text[:16]
		if strings.trim_left(digits, "0123456789abcdef") == "" do return fmt.tprintf("names-%s.json", digits)
	}
	return ""
}

// For a program that loads another library with the game's types in it: they are looked at anew
forget_types :: proc(m: ^Match) {
	if m != nil && m.handle != nil && m.layout.hash != 0 do read_schema(m)
}

@(private)
free_schema :: proc(s: ^Schema) {
	if s.arena.block_size > 0 do mem.dynamic_arena_destroy(&s.arena)
	s^ = {}
}

// Its place among the schema's types, or -1
type_named :: proc(s: ^Schema, name: string) -> int {
	for t, i in s.types {
		if t.name == name && t.kind != "struct" do return i
	}
	for i in s.inputs {
		if s.types[i].name == name do return i
	}
	for c in s.commands {
		if c.name == name do return c.type
	}
	for e in s.events {
		if e.name == name do return e.type
	}
	return -1
}

// What Odin calls a command by its procedure, place_enemies, is PlaceEnemies in the match. Either will do
@(private)
command_name :: proc(s: ^Schema, name: string) -> string {
	if i, known := s.names.by_odin[name]; known do return s.names.types[i].purr
	return name
}

@(private)
field_named :: proc(t: ^Type, name: string) -> (^Field, bool) {
	for &f in t.fields {
		if f.name == name do return &f, true
	}
	return nil, false
}

// ---------------------------------------------------------------------------------------- Odin's types and the match's

@(private)
Step_Kind :: enum {
	Copy, // The same bytes on both sides
	Integer, // Of another width in Odin
	// By the value's own steps
	Text,
	List,
	Map,
	Set,
	Grid,
	Optional,
	Union,
	Struct,
	Array,
	Constant, // One of the simulation's constants, which the match keeps as a number: nothing here
}

// One field, or a run of fields that are the same bytes in both
@(private)
Step :: struct {
	kind:          Step_Kind,
	from, to:      int, // In the match's value and in Odin's
	size, wide:    int, // Of Copy, the bytes; of Integer, both sizes
	signed:        bool,
	// Of a set: Odin's first bit is the value of this number, and the match has each at its value's place
	shift:         int,
	name:          string, // Whose value might not fit the match's
	count:         int, // An array's
	type:          ^reflect.Type_Info,
	wide_type:     ^reflect.Type_Info, // Of the map that has an open grid's cells
	inner:         ^Binding, // The value's, or an element's
	key:           ^Binding, // A map's keys'
	parts:         []^Binding, // A union's variants
	offset, extra: int, // Where an optional's or a union's flag is in the match's; in Odin's, by its type
}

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

@(private)
Problem :: struct {
	m:  ^Match,
	of: string,
}

bind :: proc(m: ^Match, id: typeid, command := "") -> ^Binding {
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
problem :: proc(m: ^Match, format: string, args: ..any) {note(m, fmt.tprintf(format, ..args))}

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

// A binding for a value inside another: an element, a key, what an optional holds
@(private)
bind_inner :: proc(m: ^Match, shape: int, type: ^reflect.Type_Info, path: string, outer: ^Binding) -> ^Binding {
	b := new(Binding)
	b.type = -1
	b.info = type
	b.size = m.layout.shapes[shape].size
	bind_value(m, b, shape, 0, 0, type, path)
	outer.wrong |= b.wrong
	if b.shown != "" do outer.shown = b.shown
	if b.kept != "" do outer.kept = b.kept
	return b
}

@(private)
bind_value :: proc(m: ^Match, b: ^Binding, shape_at, from, to: int, type: ^reflect.Type_Info, path: string) {
	shape := &m.layout.shapes[shape_at]
	base := reflect.type_info_base(type)
	plain :: proc(b: ^Binding, from, to, size: int) {
		if n := len(b.steps); n > 0 {
			last := &b.steps[n - 1]
			if last.kind == .Copy && last.from + last.size == from && last.to + last.size == to {
				last.size += size
				return
			}
		}
		append(&b.steps, Step{kind = .Copy, from = from, to = to, size = size})
	}
	wrong :: proc(m: ^Match, b: ^Binding, path: string, type: ^reflect.Type_Info, shape: ^Shape) {
		problem(m, "%s is a %v here and a %s in the match: they are of different sources", path, type.id, shape.type)
		b.wrong = true
	}
	// A vector is an array with a number of lanes
	lanes, element := 1, base
	if a, is := base.variant.(^reflect.Type_Info_Array); is {
		lanes, element = a.count, reflect.type_info_base(a.elem)
	} else if e, by_enum := base.variant.(^reflect.Type_Info_Enumerated_Array); by_enum {
		lanes, element = e.count, reflect.type_info_base(e.elem)
	}
	is_integer :: proc(t: ^reflect.Type_Info) -> bool {
		#partial switch _ in t.variant {
		case ^reflect.Type_Info_Integer, ^reflect.Type_Info_Enum, ^reflect.Type_Info_Bit_Set, ^reflect.Type_Info_Rune:
			return true
		}
		return false
	}
	integer :: proc(b: ^Binding, from, to, size: int, type: ^reflect.Type_Info, path: string) {
		shift := 0
		name := path if size < type.size else ""
		signed := true
		base := reflect.type_info_base(reflect.type_info_core(type))
		if i, is := base.variant.(^reflect.Type_Info_Integer); is do signed = i.signed
		if set, is := base.variant.(^reflect.Type_Info_Bit_Set); is do signed, shift, name = false, int(set.lower), ""
		if size == type.size && shift == 0 {
			plain(b, from, to, size)
			return
		}
		append(&b.steps, Step {
			kind   = .Integer,
			from   = from,
			to     = to,
			size   = size,
			wide   = type.size,
			signed = signed,
			shift  = shift,
			name   = strings.clone(name),
		})
	}
	is_named :: proc(t: ^reflect.Type_Info, name: string) -> bool {
		n, is := t.variant.(^reflect.Type_Info_Named)
		return(
			is &&
			n.pkg == "sim" &&
			(n.name == name || len(n.name) > len(name) && n.name[:len(name)] == name && n.name[len(name)] == '(') \
		)
	}
	// With slices in it
	is_constant :: proc(t: ^reflect.Type_Info) -> bool {
		s, is := t.variant.(^reflect.Type_Info_Struct)
		if is {
			for f in s.types[:s.field_count] {
				if _, slice := reflect.type_info_base(f).variant.(^reflect.Type_Info_Slice); slice do return true
			}
		}
		return false
	}
	// Here it's an empty one, and stays so
	if shape.kind == .Enum && is_constant(base) {
		b.kept = strings.clone(path)
		append(&b.steps, Step{kind = .Constant, from = from, to = to, wide = type.size, name = b.kept})
		return
	}
	switch shape.kind {
	case .Bool:
		if _, is := base.variant.(^reflect.Type_Info_Boolean); !is || base.size != 1 {
			wrong(m, b, path, type, shape)
			return
		}
		plain(b, from, to, 1)
	case .Player:
		if !is_named(type, "Player_Id") {
			wrong(m, b, path, type, shape)
			return
		}
		plain(b, from, to, 4)
	case .Byte, .Char, .Enum:
		if !is_integer(base) {
			wrong(m, b, path, type, shape)
			return
		}
		if shape.kind == .Enum do check_enum(m, b, shape.ref, base, path)
		integer(b, from, to, shape.size, base, path)
	case .Int, .Long:
		dim := max(shape.dim, 1)
		if dim != lanes || !is_integer(element) {
			wrong(m, b, path, type, shape)
			return
		}
		for i in 0 ..< dim {
			integer(b, from + i * shape.size / dim, to + i * element.size, shape.size / dim, element, path)
		}
	case .Float, .Double:
		dim := max(shape.dim, 1)
		_, float := element.variant.(^reflect.Type_Info_Float)
		if dim != lanes || !float || element.size != shape.size / dim {
			wrong(m, b, path, type, shape)
			return
		}
		plain(b, from, to, shape.size)
	case .Quaternion:
		if _, is := base.variant.(^reflect.Type_Info_Quaternion); !is || base.size != 16 {
			wrong(m, b, path, type, shape)
			return
		}
		plain(b, from, to, 16)
	case .Color, .Rect:
		if !is_named(type, "Color" if shape.kind == .Color else "Rect") {
			wrong(m, b, path, type, shape)
			return
		}
		plain(b, from, to, 16)
	case .Matrix, .Double_Matrix:
		x, is := base.variant.(^reflect.Type_Info_Matrix)
		if !is ||
		   x.row_count != shape.dim ||
		   x.column_count != shape.dim ||
		   x.elem.size != (4 if shape.kind == .Matrix else 8) {
			wrong(m, b, path, type, shape)
			return
		}
		for column in 0 ..< shape.dim {
			plain(
				b,
				from + column * shape.dim * x.elem.size,
				to + column * x.elem_stride * x.elem.size,
				shape.dim * x.elem.size,
			)
		}
	case .Entity:
		if base.size != 16 || !(is_named(type, "Entity") || is_named(type, "Ref")) {
			wrong(m, b, path, type, shape)
			return
		}
		plain(b, from, to, 16)
	case .Text:
		if _, is := base.variant.(^reflect.Type_Info_String); !is || base.size != 16 {
			wrong(m, b, path, type, shape)
			return
		}
		append(&b.steps, Step{kind = .Text, from = from, to = to, name = strings.clone(path)})
	case .List:
		d, is := base.variant.(^reflect.Type_Info_Dynamic_Array)
		if !is {
			wrong(m, b, path, type, shape)
			return
		}
		append(&b.steps, Step {
			kind  = .List,
			from  = from,
			to    = to,
			type  = d.elem,
			inner = bind_inner(m, shape.item, d.elem, fmt.tprintf("%s[]", path), b),
		})
	case .Set:
		fields := reflect.struct_fields_zipped(base.id)
		if !is_named(type, "Set") || len(fields) != 1 {
			wrong(m, b, path, type, shape)
			return
		}
		d := reflect.type_info_base(fields[0].type).variant.(^reflect.Type_Info_Dynamic_Array)
		append(&b.steps, Step {
			kind  = .Set,
			from  = from,
			to    = to,
			type  = d.elem,
			inner = bind_inner(m, shape.item, d.elem, fmt.tprintf("%s[]", path), b),
		})
	case .Map:
		d, is := base.variant.(^reflect.Type_Info_Map)
		if !is {
			wrong(m, b, path, type, shape)
			return
		}
		append(&b.steps, Step {
			kind  = .Map,
			from  = from,
			to    = to,
			type  = base,
			key   = bind_inner(m, shape.item, d.key, fmt.tprintf("%s's keys", path), b),
			inner = bind_inner(m, shape.value, d.value, fmt.tprintf("%s[]", path), b),
		})
	case .Optional:
		u, is := base.variant.(^reflect.Type_Info_Union)
		if !is || len(u.variants) != 1 {
			wrong(m, b, path, type, shape)
			return
		}
		inside := &m.layout.types[shape.ref]
		value, _ := field_named(inside, "value")
		flag, _ := field_named(inside, "ok")
		append(&b.steps, Step {
			kind   = .Optional,
			from   = from + value.offset,
			to     = to,
			offset = from + flag.offset,
			type   = base,
			inner  = bind_inner(m, shape.item, u.variants[0], path, b),
		})
	case .Array:
		if lanes != shape.count {
			wrong(m, b, path, type, shape)
			return
		}
		of: ^reflect.Type_Info
		#partial switch a in base.variant {
		case ^reflect.Type_Info_Array:
			of = a.elem
		case ^reflect.Type_Info_Enumerated_Array:
			of = a.elem
		case:
			wrong(m, b, path, type, shape)
			return
		}
		append(&b.steps, Step {
			kind  = .Array,
			from  = from,
			to    = to,
			count = shape.count,
			type  = of,
			inner = bind_inner(m, shape.item, of, fmt.tprintf("%s[]", path), b),
		})
	case .Struct:
		inside := &m.layout.types[shape.ref]
		if is_opaque(type) {
			opaque(m, b, from, to, type, path, shape, plain, wrong)
			return
		}
		// {tag, v1, v2, ...}
		if u, is := base.variant.(^reflect.Type_Info_Union); is {
			tag, tagged := field_named(inside, "tag")
			if !tagged || len(inside.fields) != len(u.variants) + 1 {
				wrong(m, b, path, type, shape)
				return
			}
			parts := make([]^Binding, len(u.variants))
			for v, i in u.variants do parts[i] = bind_inner(m, inside.fields[i + 1].shape, v, path, b)
			append(&b.steps, Step {
				kind   = .Union,
				from   = from,
				to     = to,
				offset = from + tag.offset,
				extra  = shape.ref,
				type   = base,
				parts  = parts,
			})
			return
		}
		if _, is := base.variant.(^reflect.Type_Info_Struct); !is {
			wrong(m, b, path, type, shape)
			return
		}
		inner := new(Binding)
		inner.type, inner.info = -1, type
		bind_struct(m, inner, shape.ref, path)
		b.wrong |= inner.wrong
		if inner.shown != "" do b.shown = inner.shown
		if inner.kept != "" {
			b.kept = inner.kept
		} else if is_named(type, "Random") {
			// The state of the match's own generator
			b.kept = strings.clone(path)
		}
		if len(inner.steps) == 1 && inner.steps[0].kind == .Copy {
			plain(b, from + inner.steps[0].from, to + inner.steps[0].to, inner.steps[0].size)
		} else {
			append(&b.steps, Step{kind = .Struct, from = from, to = to, inner = inner})
		}
	case .Grid:
		fields := reflect.struct_fields_zipped(base.id)
		if !is_named(type, "Grid2") && !is_named(type, "Grid3") || len(fields) != 3 || shape.size > 8 {
			wrong(m, b, path, type, shape)
			return
		}
		d := reflect.type_info_base(fields[1].type).variant.(^reflect.Type_Info_Dynamic_Array)
		append(&b.steps, Step {
			kind      = .Grid,
			from      = from,
			to        = to,
			offset    = int(fields[1].offset),
			count     = 2 if is_named(type, "Grid2") else 3,
			extra     = int(fields[2].offset),
			type      = d.elem,
			wide_type = reflect.type_info_base(fields[2].type),
			inner     = bind_inner(m, shape.item, d.elem, fmt.tprintf("%s[]", path), b),
		})
		b.shown = strings.clone(path)
	case .Other, .Prefab, .Local_Entity, .Object:
		if !is_opaque(type) {
			wrong(m, b, path, type, shape)
			return
		}
		opaque(m, b, from, to, type, path, shape, plain, wrong)
	}
	// Cheetah's own numbers, which mean something to the match alone. They can be compared
	is_opaque :: proc(type: ^reflect.Type_Info) -> bool {
		for name in ([]string{"Task", "Prefab", "Audience", "Visibility_Group"}) {
			if is_named(type, name) do return true
		}
		return false
	}
	opaque :: proc(
		m: ^Match,
		b: ^Binding,
		from, to: int,
		type: ^reflect.Type_Info,
		path: string,
		shape: ^Shape,
		plain: proc(b: ^Binding, from, to, size: int),
		wrong: proc(m: ^Match, b: ^Binding, path: string, type: ^reflect.Type_Info, shape: ^Shape),
	) {
		if shape.size != type.size {
			wrong(m, b, path, type, shape)
			return
		}
		plain(b, from, to, shape.size)
		b.kept = strings.clone(path)
	}
}

@(private)
check_enum :: proc(m: ^Match, b: ^Binding, ref: int, type: ^reflect.Type_Info, path: string) {
	e, is := type.variant.(^reflect.Type_Info_Enum)
	if !is || ref < 0 do return
	theirs := &m.layout.enums[ref]
	same := len(theirs.members) == len(e.names)
	if same && len(theirs.values) == len(e.values) {
		for v, i in e.values {
			if i64(v) != theirs.values[i] do same = false
		}
	}
	if !same {
		problem(m, "the enum of %s has other members in the match: they are of different sources", path)
		b.wrong = true
	}
}

// A type as the translator writes it in names.json. What's in a struct isn't in it: that has its own entry there.
@(private)
signature :: proc(type: ^reflect.Type_Info) -> string {
	list :: proc(types: []^reflect.Type_Info, between: string) -> string {
		parts := make([]string, len(types), context.temp_allocator)
		for p, i in types do parts[i] = signature(p)
		return strings.join(parts, between, context.temp_allocator)
	}
	name := ""
	if n, is := type.variant.(^reflect.Type_Info_Named); is {
		name = n.name
		at := strings.index_byte(name, '(')
		// A generic one is what it was made with
		if s, is_struct := reflect.type_info_base(type).variant.(^reflect.Type_Info_Struct); at >= 0 && is_struct {
			return fmt.tprintf("%s.%s{{%s}}", n.pkg, name, list(s.types[:s.field_count], ","))
		}
		if at >= 0 do name = name[:at]
		if name == "Maybe" {
			if u, one := reflect.type_info_base(type).variant.(^reflect.Type_Info_Union); one && len(u.variants) == 1 {
				return fmt.tprintf("Maybe(%s)", signature(u.variants[0]))
			}
		}
		name = fmt.tprintf("%s.%s", n.pkg, name)
	}
	base := reflect.type_info_base(type)
	text := "?"
	#partial switch t in base.variant {
	case ^reflect.Type_Info_Struct:
		return name if name != "" else "struct"
	case ^reflect.Type_Info_Enum:
		parts := make([]string, len(t.names), context.temp_allocator)
		for n, i in t.names do parts[i] = fmt.tprintf("%s=%d", n, i64(t.values[i]))
		return fmt.tprintf("%s:%s{{%s}}", name, signature(t.base), strings.join(parts, ",", context.temp_allocator))
	case ^reflect.Type_Info_Union:
		return fmt.tprintf("%s{{%s}}", name, list(t.variants, "|"))
	case ^reflect.Type_Info_Bit_Set:
		text = fmt.tprintf(
			"bit_set[%s;%d%s]",
			signature(t.elem),
			t.upper + 1,
			fmt.tprintf(";%d", t.lower) if t.lower != 0 else "",
		)
	case ^reflect.Type_Info_Array:
		text = fmt.tprintf("[%d]%s", t.count, signature(t.elem))
	case ^reflect.Type_Info_Enumerated_Array:
		text = fmt.tprintf("[%s]%s", signature(t.index), signature(t.elem))
	case ^reflect.Type_Info_Dynamic_Array:
		text = fmt.tprintf("[dynamic]%s", signature(t.elem))
	case ^reflect.Type_Info_Slice:
		text = fmt.tprintf("[]%s", signature(t.elem))
	case ^reflect.Type_Info_Map:
		text = fmt.tprintf("map[%s]%s", signature(t.key), signature(t.value))
	case ^reflect.Type_Info_Matrix:
		text = fmt.tprintf("matrix[%d,%d]%s", t.row_count, t.column_count, signature(t.elem))
	case:
		text = fmt.tprint(base.id)
	}
	return fmt.tprintf("%s:%s", name, text) if name != "" else text
}
