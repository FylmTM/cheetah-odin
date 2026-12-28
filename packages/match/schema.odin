// What the match has: its types, fields, enums, commands and prefabs. The library says that itself, as JSON, and
// `cheetah build` puts names-*.json beside it with what Odin calls them.
package match

import "core:encoding/json"
import "core:fmt"
import "core:hash"
import "core:mem"
import "core:os"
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
	names_file:             string, // Which names-*.json is of this build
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

// What the translator called things (names-*.json): Odin's name of a type, and the fields that go by another name in the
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

// Something doesn't fit: said among the messages, and counted
@(private)
problem :: proc(m: ^Match, format: string, args: ..any) {note(m, fmt.tprintf(format, ..args))}
