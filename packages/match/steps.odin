// How one value of the match becomes Odin's, and the other way round, as a list of steps: this many bytes as they are, a
// number that has another width, a list by its elements. `bind_value` makes the steps by comparing the match's schema with
// Odin's type info, and says it when the two don't go together. decode.odin and encode.odin follow them.
package match

import "core:fmt"
import "core:reflect"
import "core:strings"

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
	count:         int, // An array's; a grid's dimensions
	type:          ^reflect.Type_Info,
	wide_type:     ^reflect.Type_Info, // Of the map that has an open grid's cells
	inner:         ^Binding, // The value's, or an element's
	key:           ^Binding, // A map's keys'
	parts:         []^Binding, // A union's variants
	// Where an optional's or a union's flag is in the match's; in Odin's, by its type. Of a grid, where Odin's has the
	// cells of one with a size, and of an open one
	offset, extra: int,
}

// A value of the match's schema and the one of Odin's that stands for it
@(private)
Pair :: struct {
	m:          ^Match,
	b:          ^Binding, // Whose steps it adds to
	shape:      ^Shape,
	type, base: ^reflect.Type_Info,
	from, to:   int, // Where it begins in each
	path:       string, // What messages call it
}

@(private)
bind_value :: proc(m: ^Match, b: ^Binding, shape_at, from, to: int, type: ^reflect.Type_Info, path: string) {
	p := Pair{m, b, &m.layout.shapes[shape_at], type, reflect.type_info_base(type), from, to, path}
	ok: bool
	switch p.shape.kind {
	case .Bool:
		_, is := p.base.variant.(^reflect.Type_Info_Boolean)
		ok = is && p.base.size == 1 && copy_whole(p, 1)
	case .Player:
		ok = is_of_sim(type, "Player_Id") && copy_whole(p, 4)
	case .Quaternion:
		_, is := p.base.variant.(^reflect.Type_Info_Quaternion)
		ok = is && p.base.size == 16 && copy_whole(p, 16)
	case .Color:
		ok = is_of_sim(type, "Color") && copy_whole(p, 16)
	case .Rect:
		ok = is_of_sim(type, "Rect") && copy_whole(p, 16)
	case .Entity:
		ok = p.base.size == 16 && (is_of_sim(type, "Entity") || is_of_sim(type, "Ref")) && copy_whole(p, 16)
	case .Enum:
		ok = bind_constant(p) || bind_enum(p)
	case .Byte, .Char:
		ok = is_integer(p.base)
		if ok do integer_step(b, from, to, p.shape.size, p.base, path)
	case .Int, .Long:
		ok = bind_integers(p)
	case .Float, .Double:
		ok = bind_floats(p)
	case .Matrix, .Double_Matrix:
		ok = bind_matrix(p)
	case .Text:
		_, is := p.base.variant.(^reflect.Type_Info_String)
		ok = is && p.base.size == 16
		if ok do append(&b.steps, Step{kind = .Text, from = from, to = to, name = strings.clone(path)})
	case .List:
		ok = bind_list(p)
	case .Set:
		ok = bind_set(p)
	case .Map:
		ok = bind_map(p)
	case .Grid:
		ok = bind_grid(p)
	case .Optional:
		ok = bind_optional(p)
	case .Array:
		ok = bind_array(p)
	case .Struct:
		#partial switch _ in p.base.variant {
		case ^reflect.Type_Info_Union:
			ok = bind_union(p)
		case ^reflect.Type_Info_Struct:
			ok = bind_opaque(p) if is_opaque(type) else bind_struct_within(p)
		case:
			ok = bind_opaque(p)
		}
	case .Other, .Prefab, .Local_Entity, .Object:
		ok = bind_opaque(p)
	}
	if !ok {
		problem(m, "%s is a %v here and a %s in the match: they are of different sources", path, type.id, p.shape.type)
		b.wrong = true
	}
}

// ------------------------------------------------------ each kind of value, false when the two don't go together

@(private)
copy_whole :: proc(p: Pair, size: int) -> bool {
	copy_step(p.b, p.from, p.to, size)
	return true
}

// One of the simulation's constants, a struct with slices in it, is a number in the match. Here it's an empty one, and
// stays so
@(private)
bind_constant :: proc(p: Pair) -> bool {
	s, is := p.base.variant.(^reflect.Type_Info_Struct)
	if !is do return false
	for f in s.types[:s.field_count] {
		if _, slice := reflect.type_info_base(f).variant.(^reflect.Type_Info_Slice); slice {
			p.b.kept = strings.clone(p.path)
			append(&p.b.steps, Step {
				kind = .Constant,
				from = p.from,
				to   = p.to,
				wide = p.type.size,
				name = p.b.kept,
			})
			return true
		}
	}
	return false
}

@(private)
bind_enum :: proc(p: Pair) -> bool {
	if !is_integer(p.base) do return false
	check_enum(p.m, p.b, p.shape.ref, p.base, p.path)
	integer_step(p.b, p.from, p.to, p.shape.size, p.base, p.path)
	return true
}

@(private)
bind_integers :: proc(p: Pair) -> bool {
	count, element := lanes_of(p.base)
	if count != max(p.shape.dim, 1) || !is_integer(element) do return false
	size := p.shape.size / count
	for i in 0 ..< count do integer_step(p.b, p.from + i * size, p.to + i * element.size, size, element, p.path)
	return true
}

@(private)
bind_floats :: proc(p: Pair) -> bool {
	count, element := lanes_of(p.base)
	_, float := element.variant.(^reflect.Type_Info_Float)
	if count != max(p.shape.dim, 1) || !float || element.size != p.shape.size / count do return false
	return copy_whole(p, p.shape.size)
}

@(private)
bind_matrix :: proc(p: Pair) -> bool {
	x, is := p.base.variant.(^reflect.Type_Info_Matrix)
	size := 4 if p.shape.kind == .Matrix else 8
	if !is || x.row_count != p.shape.dim || x.column_count != p.shape.dim || x.elem.size != size do return false
	for column in 0 ..< p.shape.dim {
		copy_step(p.b, p.from + column * p.shape.dim * size, p.to + column * x.elem_stride * size, p.shape.dim * size)
	}
	return true
}

@(private)
bind_list :: proc(p: Pair) -> bool {
	d, is := p.base.variant.(^reflect.Type_Info_Dynamic_Array)
	if !is do return false
	append(&p.b.steps, Step {
		kind  = .List,
		from  = p.from,
		to    = p.to,
		type  = d.elem,
		inner = bind_elements(p, d.elem),
	})
	return true
}

@(private)
bind_set :: proc(p: Pair) -> bool {
	fields := reflect.struct_fields_zipped(p.base.id)
	if !is_of_sim(p.type, "Set") || len(fields) != 1 do return false
	d := reflect.type_info_base(fields[0].type).variant.(^reflect.Type_Info_Dynamic_Array)
	append(&p.b.steps, Step {
		kind  = .Set,
		from  = p.from,
		to    = p.to,
		type  = d.elem,
		inner = bind_elements(p, d.elem),
	})
	return true
}

@(private)
bind_map :: proc(p: Pair) -> bool {
	d, is := p.base.variant.(^reflect.Type_Info_Map)
	if !is do return false
	append(&p.b.steps, Step {
		kind  = .Map,
		from  = p.from,
		to    = p.to,
		type  = p.base,
		key   = bind_inner(p.m, p.shape.item, d.key, fmt.tprintf("%s's keys", p.path), p.b),
		inner = bind_inner(p.m, p.shape.value, d.value, fmt.tprintf("%s[]", p.path), p.b),
	})
	return true
}

// Its fields in Odin are the size, the cells of one that has a size, and those of an open one
@(private)
bind_grid :: proc(p: Pair) -> bool {
	fields := reflect.struct_fields_zipped(p.base.id)
	flat := is_of_sim(p.type, "Grid2")
	if !flat && !is_of_sim(p.type, "Grid3") || len(fields) != 3 || p.shape.size > 8 do return false
	d := reflect.type_info_base(fields[1].type).variant.(^reflect.Type_Info_Dynamic_Array)
	append(&p.b.steps, Step {
		kind      = .Grid,
		from      = p.from,
		to        = p.to,
		offset    = int(fields[1].offset),
		count     = 2 if flat else 3,
		extra     = int(fields[2].offset),
		type      = d.elem,
		wide_type = reflect.type_info_base(fields[2].type),
		inner     = bind_elements(p, d.elem),
	})
	p.b.shown = strings.clone(p.path)
	return true
}

@(private)
bind_optional :: proc(p: Pair) -> bool {
	u, is := p.base.variant.(^reflect.Type_Info_Union)
	if !is || len(u.variants) != 1 do return false
	inside := &p.m.layout.types[p.shape.ref]
	value := field_named(inside, "value") or_return
	flag := field_named(inside, "ok") or_return
	append(&p.b.steps, Step {
		kind   = .Optional,
		from   = p.from + value.offset,
		to     = p.to,
		offset = p.from + flag.offset,
		type   = p.base,
		inner  = bind_inner(p.m, p.shape.item, u.variants[0], p.path, p.b),
	})
	return true
}

@(private)
bind_array :: proc(p: Pair) -> bool {
	element: ^reflect.Type_Info
	count := 0
	#partial switch a in p.base.variant {
	case ^reflect.Type_Info_Array:
		element, count = a.elem, a.count
	case ^reflect.Type_Info_Enumerated_Array:
		element, count = a.elem, a.count
	}
	if element == nil || count != p.shape.count do return false
	append(&p.b.steps, Step {
		kind  = .Array,
		from  = p.from,
		to    = p.to,
		count = count,
		type  = element,
		inner = bind_elements(p, element),
	})
	return true
}

// In the match it's a struct of {tag, v1, v2, …}
@(private)
bind_union :: proc(p: Pair) -> bool {
	u := p.base.variant.(^reflect.Type_Info_Union)
	inside := &p.m.layout.types[p.shape.ref]
	tag := field_named(inside, "tag") or_return
	if len(inside.fields) != len(u.variants) + 1 do return false
	parts := make([]^Binding, len(u.variants))
	for v, i in u.variants do parts[i] = bind_inner(p.m, inside.fields[i + 1].shape, v, p.path, p.b)
	append(&p.b.steps, Step {
		kind   = .Union,
		from   = p.from,
		to     = p.to,
		offset = p.from + tag.offset,
		extra  = p.shape.ref,
		type   = p.base,
		parts  = parts,
	})
	return true
}

@(private)
bind_struct_within :: proc(p: Pair) -> bool {
	inner := new(Binding)
	inner.type, inner.info = -1, p.type
	bind_struct(p.m, inner, p.shape.ref, p.path)
	p.b.wrong |= inner.wrong
	if inner.shown != "" do p.b.shown = inner.shown
	if inner.kept != "" {
		p.b.kept = inner.kept
	} else if is_of_sim(p.type, "Random") {
		p.b.kept = strings.clone(p.path) // The state of the match's own generator
	}
	if len(inner.steps) == 1 && inner.steps[0].kind == .Copy {
		only := inner.steps[0]
		copy_step(p.b, p.from + only.from, p.to + only.to, only.size)
	} else {
		append(&p.b.steps, Step{kind = .Struct, from = p.from, to = p.to, inner = inner})
	}
	return true
}

// Cheetah's own numbers, which mean something to the match alone. They can be compared
@(private)
bind_opaque :: proc(p: Pair) -> bool {
	if !is_opaque(p.type) || p.shape.size != p.type.size do return false
	p.b.kept = strings.clone(p.path)
	return copy_whole(p, p.shape.size)
}

// ----------------------------------------------------------------------------------------------------- what they share

@(private)
copy_step :: proc(b: ^Binding, from, to, size: int) {
	if n := len(b.steps); n > 0 {
		last := &b.steps[n - 1]
		if last.kind == .Copy && last.from + last.size == from && last.to + last.size == to {
			last.size += size
			return
		}
	}
	append(&b.steps, Step{kind = .Copy, from = from, to = to, size = size})
}

@(private)
integer_step :: proc(b: ^Binding, from, to, size: int, type: ^reflect.Type_Info, path: string) {
	signed, shift := true, 0
	name := path if size < type.size else ""
	#partial switch v in reflect.type_info_base(reflect.type_info_core(type)).variant {
	case ^reflect.Type_Info_Integer:
		signed = v.signed
	case ^reflect.Type_Info_Bit_Set:
		signed, shift, name = false, int(v.lower), ""
	}
	if size == type.size && shift == 0 {
		copy_step(b, from, to, size)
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
bind_elements :: proc(p: Pair, element: ^reflect.Type_Info) -> ^Binding {
	return bind_inner(p.m, p.shape.item, element, fmt.tprintf("%s[]", p.path), p.b)
}

// A vector is an array with a number of lanes, and any other value has one
@(private)
lanes_of :: proc(base: ^reflect.Type_Info) -> (count: int, element: ^reflect.Type_Info) {
	#partial switch a in base.variant {
	case ^reflect.Type_Info_Array:
		return a.count, reflect.type_info_base(a.elem)
	case ^reflect.Type_Info_Enumerated_Array:
		return a.count, reflect.type_info_base(a.elem)
	}
	return 1, base
}

@(private)
is_integer :: proc(base: ^reflect.Type_Info) -> bool {
	#partial switch _ in base.variant {
	case ^reflect.Type_Info_Integer, ^reflect.Type_Info_Enum, ^reflect.Type_Info_Bit_Set, ^reflect.Type_Info_Rune:
		return true
	}
	return false
}

// Whether it's sim.<name>, or one that was made of the generic sim.<name>
@(private)
is_of_sim :: proc(type: ^reflect.Type_Info, name: string) -> bool {
	n, is := type.variant.(^reflect.Type_Info_Named)
	if !is || n.pkg != "sim" || !strings.has_prefix(n.name, name) do return false
	return len(n.name) == len(name) || n.name[len(name)] == '('
}

@(private)
is_opaque :: proc(type: ^reflect.Type_Info) -> bool {
	for name in ([]string{"Task", "Prefab", "Audience", "Visibility_Group"}) {
		if is_of_sim(type, name) do return true
	}
	return false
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
