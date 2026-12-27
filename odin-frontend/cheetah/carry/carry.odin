// Carries a value from one build of a program to the next, whose types may be other ones: the state of a game's view while
// `cheetah dev` swaps the view. Only what both types say is relied on, so it works on Odin's type information.
//
// That is each library's own: a type of a view isn't in the program's table, or is another one there, so nothing here may look
// one up by its typeid, as what core:reflect does with an `any` would.
package carry

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:mem"
import "core:reflect"
import "core:slice"
import "core:strings"

Info :: ^runtime.Type_Info

// Whether two builds' types are the same bytes with the same meaning. What's behind a pointer counts too, and what a
// procedure takes: the program's own memory is reached through them.
same :: proc(a, b: Info) -> bool {
	Seen :: struct { a, b: Info }
	list :: proc(a, b: []Info, seen: ^map[Seen]bool) -> bool {
		if len(a) != len(b) do return false
		for x, i in a do if !alike(x, b[i], seen) do return false
		return true
	}
	alike :: proc(a, b: Info, seen: ^map[Seen]bool) -> bool {
		if a == b do return true
		if a == nil || b == nil || a.size != b.size || a.align != b.align || a.type_flags != b.type_flags do return false
		if seen[{a, b}] do return true
		seen[{a, b}] = true
		switch x in a.variant {
		case ^runtime.Type_Info_Named: y, is := b.variant.(^runtime.Type_Info_Named); return is && x.name == y.name && alike(x.base, y.base, seen)
		case ^runtime.Type_Info_Struct:
			y, is := b.variant.(^runtime.Type_Info_Struct)
			if !is || x.field_count != y.field_count || x.flags != y.flags || x.soa_kind != y.soa_kind || x.soa_len != y.soa_len do return false
			for i in 0 ..< int(x.field_count) do if x.names[i] != y.names[i] || x.offsets[i] != y.offsets[i] || !alike(x.types[i], y.types[i], seen) do return false
			return true
		case ^runtime.Type_Info_Union:
			y, is := b.variant.(^runtime.Type_Info_Union)
			if !is || x.tag_offset != y.tag_offset || x.no_nil != y.no_nil || x.shared_nil != y.shared_nil || !list(x.variants, y.variants, seen) do return false
			for v, i in x.variants do if !same_packages(v, y.variants[i]) { // Two packages' types of one name may have changed places
				for other, k in y.variants do if k != i && twins(v, other) do return false
			}
			return true
		case ^runtime.Type_Info_Enum:
			y, is := b.variant.(^runtime.Type_Info_Enum)
			if !is || len(x.names) != len(y.names) || !alike(x.base, y.base, seen) do return false
			for name, i in x.names do if name != y.names[i] || x.values[i] != y.values[i] do return false
			return true
		case ^runtime.Type_Info_Procedure:
			y, is := b.variant.(^runtime.Type_Info_Procedure)
			return is && x.variadic == y.variadic && x.convention == y.convention && alike(x.params, y.params, seen) && alike(x.results, y.results, seen)
		case ^runtime.Type_Info_Parameters: y, is := b.variant.(^runtime.Type_Info_Parameters); return is && list(x.types, y.types, seen)
		case ^runtime.Type_Info_Pointer: y, is := b.variant.(^runtime.Type_Info_Pointer); return is && alike(x.elem, y.elem, seen)
		case ^runtime.Type_Info_Multi_Pointer: y, is := b.variant.(^runtime.Type_Info_Multi_Pointer); return is && alike(x.elem, y.elem, seen)
		case ^runtime.Type_Info_Soa_Pointer: y, is := b.variant.(^runtime.Type_Info_Soa_Pointer); return is && alike(x.elem, y.elem, seen)
		case ^runtime.Type_Info_Array: y, is := b.variant.(^runtime.Type_Info_Array); return is && x.count == y.count && alike(x.elem, y.elem, seen)
		case ^runtime.Type_Info_Enumerated_Array: y, is := b.variant.(^runtime.Type_Info_Enumerated_Array); return is && x.count == y.count && alike(x.elem, y.elem, seen) && alike(x.index, y.index, seen)
		case ^runtime.Type_Info_Fixed_Capacity_Dynamic_Array: y, is := b.variant.(^runtime.Type_Info_Fixed_Capacity_Dynamic_Array); return is && x.capacity == y.capacity && alike(x.elem, y.elem, seen)
		case ^runtime.Type_Info_Simd_Vector: y, is := b.variant.(^runtime.Type_Info_Simd_Vector); return is && x.count == y.count && alike(x.elem, y.elem, seen)
		case ^runtime.Type_Info_Dynamic_Array: y, is := b.variant.(^runtime.Type_Info_Dynamic_Array); return is && alike(x.elem, y.elem, seen)
		case ^runtime.Type_Info_Slice: y, is := b.variant.(^runtime.Type_Info_Slice); return is && alike(x.elem, y.elem, seen)
		case ^runtime.Type_Info_Map: y, is := b.variant.(^runtime.Type_Info_Map); return is && alike(x.key, y.key, seen) && alike(x.value, y.value, seen)
		case ^runtime.Type_Info_Bit_Set: y, is := b.variant.(^runtime.Type_Info_Bit_Set); return is && x.lower == y.lower && x.upper == y.upper && swapped(x.underlying) == swapped(y.underlying) && alike(x.elem, y.elem, seen)
		case ^runtime.Type_Info_Bit_Field:
			y, is := b.variant.(^runtime.Type_Info_Bit_Field)
			if !is || x.field_count != y.field_count || !alike(x.backing_type, y.backing_type, seen) do return false
			for i in 0 ..< x.field_count do if x.names[i] != y.names[i] || x.bit_sizes[i] != y.bit_sizes[i] || x.bit_offsets[i] != y.bit_offsets[i] || !alike(x.types[i], y.types[i], seen) do return false
			return true
		case ^runtime.Type_Info_Matrix: y, is := b.variant.(^runtime.Type_Info_Matrix); return is && x.row_count == y.row_count && x.column_count == y.column_count && x.elem_stride == y.elem_stride && x.layout == y.layout && alike(x.elem, y.elem, seen)
		case ^runtime.Type_Info_Integer: y, is := b.variant.(^runtime.Type_Info_Integer); return is && x.signed == y.signed && x.endianness == y.endianness && a.id == b.id // int isn't i64: a union can have both
		case ^runtime.Type_Info_Float: y, is := b.variant.(^runtime.Type_Info_Float); return is && x.endianness == y.endianness
		case ^runtime.Type_Info_String: y, is := b.variant.(^runtime.Type_Info_String); return is && x.is_cstring == y.is_cstring && x.encoding == y.encoding
		case ^runtime.Type_Info_Rune: _, is := b.variant.(^runtime.Type_Info_Rune); return is
		case ^runtime.Type_Info_Complex: _, is := b.variant.(^runtime.Type_Info_Complex); return is
		case ^runtime.Type_Info_Quaternion: _, is := b.variant.(^runtime.Type_Info_Quaternion); return is
		case ^runtime.Type_Info_Boolean: _, is := b.variant.(^runtime.Type_Info_Boolean); return is && a.id == b.id
		case ^runtime.Type_Info_Any: _, is := b.variant.(^runtime.Type_Info_Any); return is
		case ^runtime.Type_Info_Type_Id: _, is := b.variant.(^runtime.Type_Info_Type_Id); return is
		}
		return false
	}
	seen := make(map[Seen]bool, context.temp_allocator)
	return alike(a, b, &seen)
}

// A number for how a type is laid out, all the way down: what two programs that share it compare
hash :: proc(type: typeid, from := u64(14695981039346656037)) -> u64 {
	mix :: proc(h: ^u64, text: string) { for b in transmute([]u8)text do h^ = (h^ ~ u64(b)) * 1099511628211; h^ = (h^ ~ 0xFF) * 1099511628211 }
	walk :: proc(h: ^u64, t: Info, seen: ^map[Info]int) {
		if t == nil { mix(h, "nil"); return }
		if n, known := seen[t]; known { mix(h, fmt.tprint("again", n)); return }
		seen[t] = len(seen)
		mix(h, fmt.tprint(t.size, t.align, reflect.type_kind(t.id)))
		switch x in t.variant {
		case ^runtime.Type_Info_Named: mix(h, x.name); walk(h, x.base, seen)
		case ^runtime.Type_Info_Struct: for i in 0 ..< int(x.field_count) { mix(h, x.names[i]); mix(h, fmt.tprint(x.offsets[i])); walk(h, x.types[i], seen) }
		case ^runtime.Type_Info_Union: mix(h, fmt.tprint(x.tag_offset, x.no_nil, x.shared_nil)); for v in x.variants do walk(h, v, seen)
		case ^runtime.Type_Info_Enum: walk(h, x.base, seen); for name, i in x.names do mix(h, fmt.tprint(name, i64(x.values[i])))
		case ^runtime.Type_Info_Procedure: mix(h, fmt.tprint(x.variadic, x.convention)); walk(h, x.params, seen); walk(h, x.results, seen)
		case ^runtime.Type_Info_Parameters: for p in x.types do walk(h, p, seen)
		case ^runtime.Type_Info_Pointer: walk(h, x.elem, seen)
		case ^runtime.Type_Info_Multi_Pointer: walk(h, x.elem, seen)
		case ^runtime.Type_Info_Soa_Pointer: walk(h, x.elem, seen)
		case ^runtime.Type_Info_Array: walk(h, x.elem, seen)
		case ^runtime.Type_Info_Enumerated_Array: walk(h, x.index, seen); walk(h, x.elem, seen)
		case ^runtime.Type_Info_Fixed_Capacity_Dynamic_Array: walk(h, x.elem, seen)
		case ^runtime.Type_Info_Simd_Vector: walk(h, x.elem, seen)
		case ^runtime.Type_Info_Dynamic_Array: walk(h, x.elem, seen)
		case ^runtime.Type_Info_Slice: walk(h, x.elem, seen)
		case ^runtime.Type_Info_Map: walk(h, x.key, seen); walk(h, x.value, seen)
		case ^runtime.Type_Info_Bit_Set: mix(h, fmt.tprint(x.lower, x.upper, swapped(x.underlying))); walk(h, x.elem, seen)
		case ^runtime.Type_Info_Bit_Field: for i in 0 ..< x.field_count { mix(h, x.names[i]); mix(h, fmt.tprint(x.bit_sizes[i], x.bit_offsets[i])); walk(h, x.types[i], seen) }
		case ^runtime.Type_Info_Matrix: mix(h, fmt.tprint(x.row_count, x.column_count, x.elem_stride, x.layout)); walk(h, x.elem, seen)
		case ^runtime.Type_Info_Integer: mix(h, fmt.tprint(x.signed, x.endianness))
		case ^runtime.Type_Info_String: mix(h, fmt.tprint(x.is_cstring, x.encoding))
		case ^runtime.Type_Info_Float: mix(h, fmt.tprint(x.endianness))
		case ^runtime.Type_Info_Rune, ^runtime.Type_Info_Complex, ^runtime.Type_Info_Quaternion, ^runtime.Type_Info_Boolean, ^runtime.Type_Info_Any, ^runtime.Type_Info_Type_Id:
		}
	}
	h := from
	seen := make(map[Info]int, context.temp_allocator)
	walk(&h, type_info_of(type), &seen)
	return h
}

// Whether a value holds an address, so that zeros or other bytes in its place could end a program that counts on it
holds_address :: proc(type: Info) -> bool {
	walk :: proc(t: Info, seen: ^map[Info]bool) -> bool {
		if t == nil || seen[t] do return false
		seen[t] = true
		#partial switch x in t.variant {
		case ^runtime.Type_Info_Named: return walk(x.base, seen)
		case ^runtime.Type_Info_Struct: for i in 0 ..< int(x.field_count) do if walk(x.types[i], seen) do return true
		case ^runtime.Type_Info_Union: for v in x.variants do if walk(v, seen) do return true
		case ^runtime.Type_Info_Array: return walk(x.elem, seen)
		case ^runtime.Type_Info_Enumerated_Array: return walk(x.elem, seen)
		case ^runtime.Type_Info_Fixed_Capacity_Dynamic_Array: return walk(x.elem, seen)
		case ^runtime.Type_Info_Pointer, ^runtime.Type_Info_Multi_Pointer, ^runtime.Type_Info_Soa_Pointer, ^runtime.Type_Info_Procedure, ^runtime.Type_Info_Dynamic_Array, ^runtime.Type_Info_Slice,
		     ^runtime.Type_Info_Map, ^runtime.Type_Info_String, ^runtime.Type_Info_Any: return true
		}
		return false
	}
	seen := make(map[Info]bool, context.temp_allocator)
	return walk(type, &seen)
}

// The first thing in a value, or behind its pointers and lists, whose type only a typeid tells: an `any`, or one by itself.
// The next library can have another type by that id, or the same with other fields, and nothing would show it. "" for none.
// The program's own match is left out: it takes the types in anew.
unknown :: proc(type: Info) -> string {
	return first_that(type, proc(t: Info) -> bool {
		#partial switch _ in t.variant { case ^runtime.Type_Info_Any, ^runtime.Type_Info_Type_Id: return true }
		return false
	})
}

// The first #raw_union with addresses, of which nothing says whether it has them now: they can't follow what moves
blurred :: proc(type: Info) -> string {
	return first_that(type, proc(t: Info) -> bool {
		x := t.variant.(^runtime.Type_Info_Struct) or_return
		return .raw_union in x.flags && holds_address(t)
	})
}

@(private)
first_that :: proc(type: Info, is: proc(t: Info) -> bool) -> string {
	walk :: proc(t: Info, is: proc(t: Info) -> bool, seen: ^map[Info]bool, path: string) -> string {
		if t == nil || seen[t] do return ""
		seen[t] = true
		if is(t) do return path if path != "" else "?"
		here := path
		#partial switch x in t.variant {
		case ^runtime.Type_Info_Named:
			if x.pkg == "match" && x.name == "Match" || x.pkg == "app" && x.name == "App" do return ""
			return walk(x.base, is, seen, path)
		case ^runtime.Type_Info_Struct: for i in 0 ..< int(x.field_count) do if at := walk(x.types[i], is, seen, in_path(path, x.names[i])); at != "" do return at
		case ^runtime.Type_Info_Union: for v in x.variants do if at := walk(v, is, seen, path); at != "" do return at
		case ^runtime.Type_Info_Pointer: return walk(x.elem, is, seen, path)
		case ^runtime.Type_Info_Multi_Pointer: return walk(x.elem, is, seen, path)
		case ^runtime.Type_Info_Soa_Pointer: return walk(x.elem, is, seen, path)
		case ^runtime.Type_Info_Array: return walk(x.elem, is, seen, path)
		case ^runtime.Type_Info_Enumerated_Array: return walk(x.elem, is, seen, path)
		case ^runtime.Type_Info_Fixed_Capacity_Dynamic_Array: return walk(x.elem, is, seen, path)
		case ^runtime.Type_Info_Dynamic_Array: return walk(x.elem, is, seen, path)
		case ^runtime.Type_Info_Slice: return walk(x.elem, is, seen, path)
		case ^runtime.Type_Info_Map: if at := walk(x.key, is, seen, path); at != "" do return at; return walk(x.value, is, seen, path)
		}
		return ""
	}
	seen := make(map[Info]bool, context.temp_allocator)
	return walk(type, is, &seen, "")
}

// The first field that a value of `from` can't be carried over with: it changed its type, and holds addresses. "" when all
// can. Such a value has to be made anew.
stuck :: proc(to, from: Info, path := "") -> string {
	seen := make(map[[2]Info]bool, context.temp_allocator)
	return stuck_in(to, from, path, &seen)
}
@(private)
stuck_in :: proc(to, from: Info, path: string, seen: ^map[[2]Info]bool) -> string {
	if seen[{to, from}] || same(to, from) do return ""
	seen[{to, from}] = true // One that has lists of itself is being looked at already
	a, b := reflect.type_info_base(to), reflect.type_info_base(from)
	#partial switch x in a.variant {
	case ^runtime.Type_Info_Struct:
		y, is := b.variant.(^runtime.Type_Info_Struct)
		if !is || .raw_union in x.flags || .raw_union in y.flags || x.soa_kind != .None || y.soa_kind != .None do break
		for i in 0 ..< int(x.field_count) do for k in 0 ..< int(y.field_count) do if x.names[i] == y.names[k] {
			if at := stuck_in(x.types[i], y.types[k], in_path(path, x.names[i]), seen); at != "" do return at
		}
		return ""
	case ^runtime.Type_Info_Array: if y, is := b.variant.(^runtime.Type_Info_Array); is do return stuck_in(x.elem, y.elem, fmt.tprintf("%s[]", path), seen)
	case ^runtime.Type_Info_Enumerated_Array: if y, is := b.variant.(^runtime.Type_Info_Enumerated_Array); is do return stuck_in(x.elem, y.elem, fmt.tprintf("%s[]", path), seen)
	case ^runtime.Type_Info_Fixed_Capacity_Dynamic_Array: if y, is := b.variant.(^runtime.Type_Info_Fixed_Capacity_Dynamic_Array); is do return stuck_in(x.elem, y.elem, fmt.tprintf("%s[]", path), seen)
	case ^runtime.Type_Info_Dynamic_Array: if y, is := b.variant.(^runtime.Type_Info_Dynamic_Array); is do return stuck_in(x.elem, y.elem, fmt.tprintf("%s[]", path), seen)
	case ^runtime.Type_Info_Pointer: if y, is := b.variant.(^runtime.Type_Info_Pointer); is && same_name(x.elem, y.elem) do return "" // `value` sees where it points
	}
	return path if holds_address(to) || holds_address(from) else ""
}

@(private)
same_name :: proc(a, b: Info) -> bool {
	if a == nil || b == nil do return false
	x, named := a.variant.(^runtime.Type_Info_Named)
	y, named2 := b.variant.(^runtime.Type_Info_Named)
	return named && named2 && x.name == y.name
}

// What a type is made of, down to what has a name, in their order
@(private)
named_in :: proc(t: Info) -> []^runtime.Type_Info_Named {
	walk :: proc(t: Info, all: ^[dynamic]^runtime.Type_Info_Named) {
		if t == nil do return
		#partial switch x in t.variant {
		case ^runtime.Type_Info_Named: append(all, x)
		case ^runtime.Type_Info_Pointer: walk(x.elem, all)
		case ^runtime.Type_Info_Multi_Pointer: walk(x.elem, all)
		case ^runtime.Type_Info_Soa_Pointer: walk(x.elem, all)
		case ^runtime.Type_Info_Slice: walk(x.elem, all)
		case ^runtime.Type_Info_Dynamic_Array: walk(x.elem, all)
		case ^runtime.Type_Info_Array: walk(x.elem, all)
		case ^runtime.Type_Info_Fixed_Capacity_Dynamic_Array: walk(x.elem, all)
		case ^runtime.Type_Info_Enumerated_Array: walk(x.index, all); walk(x.elem, all)
		case ^runtime.Type_Info_Map: walk(x.key, all); walk(x.value, all)
		case ^runtime.Type_Info_Bit_Set: walk(x.elem, all)
		case ^runtime.Type_Info_Procedure: walk(x.params, all); walk(x.results, all)
		case ^runtime.Type_Info_Parameters: for p in x.types do walk(p, all)
		case ^runtime.Type_Info_Struct: for i in 0 ..< int(x.field_count) do walk(x.types[i], all)
		case ^runtime.Type_Info_Union: for v in x.variants do walk(v, all)
		}
	}
	all := make([dynamic]^runtime.Type_Info_Named, context.temp_allocator)
	walk(t, &all)
	return all[:]
}
@(private)
same_packages :: proc(a, b: Info) -> bool {
	x, y := named_in(a), named_in(b)
	if len(x) != len(y) do return false
	for n, i in x do if n.pkg != y[i].pkg do return false
	return true
}
// Of the same names, whichever packages they're from, and both by themselves or both behind a pointer or in a list
@(private)
twins :: proc(a, b: Info) -> bool {
	if a == nil || b == nil || reflect.get_union_variant_raw_tag(a.variant) != reflect.get_union_variant_raw_tag(b.variant) do return false
	x, y := named_in(a), named_in(b)
	if len(x) == 0 || len(x) != len(y) do return false
	for n, i in x do if n.name != y[i].name do return false
	return true
}

// Whether two are built alike down to what has a name: the same lists and pointers, and arrays as long
@(private)
same_shape :: proc(a, b: Info) -> bool {
	a, b := a, b
	for a != nil && b != nil && reflect.get_union_variant_raw_tag(a.variant) == reflect.get_union_variant_raw_tag(b.variant) do #partial switch x in a.variant {
	case ^runtime.Type_Info_Pointer: a, b = x.elem, b.variant.(^runtime.Type_Info_Pointer).elem
	case ^runtime.Type_Info_Multi_Pointer: a, b = x.elem, b.variant.(^runtime.Type_Info_Multi_Pointer).elem
	case ^runtime.Type_Info_Slice: a, b = x.elem, b.variant.(^runtime.Type_Info_Slice).elem
	case ^runtime.Type_Info_Dynamic_Array: a, b = x.elem, b.variant.(^runtime.Type_Info_Dynamic_Array).elem
	case ^runtime.Type_Info_Array:
		y := b.variant.(^runtime.Type_Info_Array)
		if x.count != y.count do return false
		a, b = x.elem, y.elem
	case ^runtime.Type_Info_Fixed_Capacity_Dynamic_Array:
		y := b.variant.(^runtime.Type_Info_Fixed_Capacity_Dynamic_Array)
		if x.capacity != y.capacity do return false
		a, b = x.elem, y.elem
	case ^runtime.Type_Info_Enumerated_Array:
		y := b.variant.(^runtime.Type_Info_Enumerated_Array)
		if !same_name(x.index, y.index) do return false
		a, b = x.elem, y.elem
	case ^runtime.Type_Info_Struct:
		y := b.variant.(^runtime.Type_Info_Struct)
		if x.field_count != y.field_count do return false
		for i in 0 ..< int(x.field_count) do if x.names[i] != y.names[i] || !same_shape(x.types[i], y.types[i]) do return false
		return true
	case: return true
	}
	return false
}

// Where something of the old value is now. One of the `wholes` is laid out anew, so only what points to all of it can follow.
// The others are the same bytes, and what points anywhere into them can
@(private) Moved :: struct { from: uintptr, size: int, to: uintptr, type, was: Info } // The new type, and the old one
@(private) Region :: struct { from: uintptr, size: int, reach: uintptr } // `reach`: the furthest end of it and those before, once they're sorted. Old memory that all has another place now, or none
@(private) Pointer :: struct { at: ^rawptr, elem, was: Info, path: string } // To a value whose layout changed
@(private) Used :: struct { at: rawptr, path: string }
@(private) List :: struct { new: rawptr, elem: Info, count: int, allocator: runtime.Allocator, path: string, at: int, lost: [dynamic]Loss, told: map[string]bool } // One that was made anew, the element it's at, and what it lost
@(private) Loss :: struct { path: string, at: int } // In which element first
@(private) Empty :: struct { to: ^runtime.Raw_Dynamic_Array, old: runtime.Raw_Dynamic_Array, elem: Info, path: string } // A list without elements, whose room another may share
@(private) Behind :: struct { data: rawptr, count: int, elem: Info, path: string, key: bool } // Still to be looked at, behind an address
@(private)
Carrying :: struct {
	bytes, wholes: [dynamic]Moved, // By their addresses, once all are known
	regions:       [dynamic]Region,
	state:         Region, // All of the old value itself
	sorted:        bool,
	pointers:      [dynamic]Pointer,
	lost:          [dynamic]string,
	allocators:    [dynamic]Used, // That new lists were made with
	lists:         [dynamic]List,
	empty:         [dynamic]Empty,
	told:          map[string]bool, // What's in `lost`
	list_of:       map[rawptr]int, // By the old one's address
	inside:        int, // The list whose elements are being carried, and 1 more
	longest:       map[rawptr]int, // Of the fields that share a list, by its address: how many elements the one with the most has
	measuring:     bool, // Only to know that: what's made is thrown away
	todo:          [dynamic]Behind,
	addresses:     map[Info]bool, // `holds_address`, once for each type
	stands:        string,
	writing:       bool, // The pointers are looked at once before any is changed: when one can't follow, nothing was done
}

// Puts what `from` has in `to`, which is zero: a field goes to the one of its name, and numbers change their kind. New fields
// stay zero. Ask `stuck` first. What pointed into the old value, or into a list that had to move, points to the same thing
// in the new one afterwards. The old memory isn't freed: what the types don't tell of may point there still.
//
// `stands` is a field in the way, if there's one that only shows now: what it points to isn't there any more, or is outside
// of the value and would have to be laid out anew as well. `to` is of no use then, and all else is as it was. `lost` are
// fields whose new type can't hold all that they had, with zeros for that. What the new type has no place for isn't
// among them: a field or an index that's gone, or the end of an array that's shorter now.
value :: proc(to, from: rawptr, to_type, from_type: Info) -> (stands: string, lost: []string) {
	begin :: proc(from: rawptr, type: Info) -> (c: Carrying) {
		temp := context.temp_allocator
		c.bytes.allocator, c.wholes.allocator, c.regions.allocator, c.pointers.allocator, c.lost.allocator, c.allocators.allocator = temp, temp, temp, temp, temp, temp
		c.lists.allocator, c.empty.allocator, c.todo.allocator, c.addresses.allocator, c.list_of.allocator, c.told.allocator, c.longest.allocator = temp, temp, temp, temp, temp, temp, temp
		c.state = Region{from = uintptr(from), size = type.size}
		append(&c.regions, c.state)
		return
	}
	first := begin(from, from_type)
	first.measuring = true
	if away, err := mem.alloc(max(to_type.size, 1), max(to_type.align, 1), context.temp_allocator); err == nil do put(away, from, to_type, from_type, &first, "")
	if first.stands != "" do return first.stands, nil
	c := begin(from, from_type)
	c.longest = first.longest
	defer if stands != "" do for l in c.lists do if l.new != nil do mem.free(l.new, l.allocator)
	put(to, from, to_type, from_type, &c, "")
	if c.stands != "" do return c.stands, nil
	for e, i in c.empty { // They go on with the room of the one they share
		known, is := c.list_of[e.old.data]
		if !is { // None has elements. Room for as many as they had, if there's another of them
			shared := false
			for other in c.empty[i + 1:] do if other.old.data == e.old.data do shared = true
			if !shared do continue
			allocator := e.old.allocator if e.old.allocator.procedure != nil else context.allocator
			if _, found := now_at(allocator.data, 1, nil, &c); found != .Elsewhere do return e.path if e.path != "" else "?", nil
			room, err := mem.alloc(e.old.cap * e.elem.size, max(e.elem.align, 8), allocator)
			if err != nil do continue
			append(&c.allocators, Used{allocator.data, e.path})
			known = len(c.lists)
			c.list_of[e.old.data] = known
			append(&c.lists, List{new = room, elem = e.elem, count = e.old.cap, allocator = allocator, path = e.path})
		}
		l := c.lists[known]
		if !same(l.elem, e.elem) do continue
		e.to^ = {l.new, 0, l.count, l.allocator}
	}
	slice.sort_by(c.regions[:], proc(a, b: Region) -> bool { return a.from < b.from })
	reach: uintptr
	for &r in c.regions { reach = max(reach, r.from + uintptr(max(r.size, 1))); r.reach = reach }
	c.sorted = true
	for a in c.allocators do if _, found := now_at(a.at, 1, nil, &c); found != .Elsewhere do return a.path, nil
	by_address :: proc(a, b: Moved) -> bool { return a.from < b.from }
	slice.sort_by(c.bytes[:], by_address)
	slice.sort_by(c.wholes[:], by_address)
	next: for p in c.pointers {
		if p.at^ == nil do continue
		for i := first_at(c.wholes[:], uintptr(p.at^)); i < len(c.wholes) && c.wholes[i].from == uintptr(p.at^); i += 1 do if same(c.wholes[i].type, p.elem) && same(c.wholes[i].was, p.was) { // Not its first field, which begins there too
			p.at^ = rawptr(c.wholes[i].to)
			continue next
		}
		return p.path, nil
	}
	for writing in ([]bool{false, true}) {
		c.writing = writing
		seen := make(map[Place]bool, context.temp_allocator)
		clear(&c.todo)
		append(&c.todo, Behind{to, 1, to_type, "", false})
		for next := 0; next < len(c.todo); next += 1 { // One after another, not each inside the last: a chain can be as long as it likes
			b := c.todo[next]
			for i in 0 ..< b.count do point_anew(at(b.data, i * b.elem.size), b.elem, &c, &seen, b.path, b.key)
			if c.stands != "" do return c.stands, nil
		}
	}
	return "", c.lost[:]
}

@(private)
at :: proc(p: rawptr, by: int) -> rawptr { return rawptr(uintptr(p) + uintptr(by)) }

// Of a long one its beginning and its end: a name longer for each link of a chain would be more than there's memory for
@(private)
in_path :: proc(path, name: string) -> string {
	if path == "" do return name
	if len(path) <= 100 do return fmt.tprintf("%s.%s", path, name)
	cut := strings.index(path, "...")
	return fmt.tprintf("%s...%s", path[:cut] if cut >= 0 else path, name)
}
// ...and where there can be as many as there are values, the beginning is enough
@(private)
begins :: proc(path, name: string) -> string { return path if len(path) > 100 else in_path(path, name) }

@(private)
put :: proc(to, from: rawptr, to_type, from_type: Info, c: ^Carrying, path: string) {
	if same(to_type, from_type) {
		mem.copy(to, from, to_type.size)
		append(&c.bytes, Moved{uintptr(from), to_type.size, uintptr(to), to_type, from_type})
		return
	}
	append(&c.wholes, Moved{uintptr(from), from_type.size, uintptr(to), to_type, from_type})
	if !put_changed(to, from, to_type, from_type, c, path) && (says_with_zero(from_type) || no_zero(to_type, from_type) || !mem.check_zero_ptr(from, from_type.size)) do loses(c, path)
}

@(private)
loses :: proc(c: ^Carrying, path: string) {
	if c.measuring do return
	if c.inside == 0 { if !c.told[path] { c.told[path] = true; append(&c.lost, path) }; return }
	l := &c.lists[c.inside - 1] // Which of the fields that share the list have this element, `loses_of` sees
	if l.told[path] do return
	if l.told == nil do l.told, l.lost = make(map[string]bool, context.temp_allocator), make([dynamic]Loss, context.temp_allocator)
	l.told[path] = true
	append(&l.lost, Loss{path, l.at})
}
// What a field lost that has the first `count` elements of a list
@(private)
loses_of :: proc(c: ^Carrying, list: int, path: string, count: int) {
	l := c.lists[list]
	for loss in l.lost do if loss.at < count {
		if path == l.path do loses(c, loss.path)
		else do loses(c, strings.concatenate({path, loss.path[len(l.path):]}, context.temp_allocator) if strings.has_prefix(loss.path, l.path) else path)
	}
}

// Whether a zero, or a nil, is something that `to` has nothing for
@(private)
no_zero :: proc(to, from: Info) -> bool {
	#partial switch x in reflect.type_info_base(to).variant {
	case ^runtime.Type_Info_Enum: return is_number(reflect.type_info_core(from))
	case ^runtime.Type_Info_Union: _, is := reflect.type_info_base(from).variant.(^runtime.Type_Info_Union); return is && x.no_nil
	}
	return false
}
@(private)
is_number :: proc(t: Info) -> bool {
	#partial switch _ in t.variant { case ^runtime.Type_Info_Integer, ^runtime.Type_Info_Float, ^runtime.Type_Info_Boolean, ^runtime.Type_Info_Rune: return true }
	return false
}

@(private)
says_with_zero :: proc(t: Info) -> bool { // That a value is all zeros doesn't mean that nobody set it
	#partial switch x in reflect.type_info_base(t).variant {
	case ^runtime.Type_Info_Enum: return true
	case ^runtime.Type_Info_Union: return x.no_nil
	}
	return false
}

// False when nothing of the new type can be made of it
@(private)
put_changed :: proc(to, from: rawptr, to_type, from_type: Info, c: ^Carrying, path: string) -> bool {
	a, b := reflect.type_info_base(to_type), reflect.type_info_base(from_type)
	#partial switch x in a.variant {
	case ^runtime.Type_Info_Struct:
		y := b.variant.(^runtime.Type_Info_Struct) or_return
		if .raw_union in x.flags || .raw_union in y.flags || x.soa_kind != .None || y.soa_kind != .None do return false
		for i in 0 ..< int(x.field_count) do for k in 0 ..< int(y.field_count) do if x.names[i] == y.names[k] {
			put(at(to, int(x.offsets[i])), at(from, int(y.offsets[k])), x.types[i], y.types[k], c, in_path(path, x.names[i]))
		}
		return true
	case ^runtime.Type_Info_Array:
		y := b.variant.(^runtime.Type_Info_Array) or_return
		for i in 0 ..< min(x.count, y.count) do put(at(to, i * x.elem_size), at(from, i * y.elem_size), x.elem, y.elem, c, path)
		return true
	case ^runtime.Type_Info_Enumerated_Array:
		y := b.variant.(^runtime.Type_Info_Enumerated_Array) or_return
		// By the names of what they're indexed with, which may have others between them now
		theirs, ours := reflect.type_info_base(y.index).variant.(^runtime.Type_Info_Enum), reflect.type_info_base(x.index).variant.(^runtime.Type_Info_Enum)
		for name, i in ours.names do for other, k in theirs.names do if name == other {
			put(at(to, int(ours.values[i] - x.min_value) * x.elem_size), at(from, int(theirs.values[k] - y.min_value) * y.elem_size), x.elem, y.elem, c, path)
		}
		return true
	case ^runtime.Type_Info_Fixed_Capacity_Dynamic_Array:
		y := b.variant.(^runtime.Type_Info_Fixed_Capacity_Dynamic_Array) or_return
		had := (^int)(at(from, int(y.len_offset)))^
		count := min(had, x.capacity)
		if count < had do loses(c, path)
		for i in 0 ..< count do put(at(to, i * x.elem_size), at(from, i * y.elem_size), x.elem, y.elem, c, path)
		(^int)(at(to, int(x.len_offset)))^ = count
		return true
	case ^runtime.Type_Info_Dynamic_Array:
		y := b.variant.(^runtime.Type_Info_Dynamic_Array) or_return
		old := (^runtime.Raw_Dynamic_Array)(from)^
		allocator := old.allocator if old.allocator.procedure != nil else context.allocator
		(^runtime.Raw_Dynamic_Array)(to)^ = {allocator = old.allocator}
		if old.data != nil do append(&c.regions, Region{from = uintptr(old.data), size = old.cap * y.elem_size})
		if old.len == 0 { if old.data != nil && y.elem_size != 0 do append(&c.empty, Empty{(^runtime.Raw_Dynamic_Array)(to), old, x.elem, path}); return true }
		// One that's in the old value, an arena, is copied with it: what's taken from either would be given out by the other too
		if len(c.allocators) == 0 || c.allocators[len(c.allocators) - 1].at != allocator.data {
			if _, found := now_at(allocator.data, 1, nil, c); found != .Elsewhere { c.stands = path if path != "" else "?"; return true }
			append(&c.allocators, Used{allocator.data, path})
		}
		can_share := old.data != nil && y.elem_size != 0
		known, is := c.list_of[old.data]
		is &&= can_share // Another field has the same one, and both go on with one
		if is && !same(c.lists[known].elem, x.elem) { c.stands = path if path != "" else "?"; return true }
		if c.measuring {
			done := c.longest[old.data] if can_share else 0
			if !is { if can_share do c.list_of[old.data] = len(c.lists); append(&c.lists, List{elem = x.elem}) }
			if old.len <= done do return true
			if can_share do c.longest[old.data] = old.len
			data, err := mem.alloc((old.len - done) * x.elem_size, max(x.elem.align, 8), context.temp_allocator)
			if err == nil do for i in done ..< old.len do put(at(data, (i - done) * x.elem_size), at(old.data, i * y.elem_size), x.elem, y.elem, c, path)
			return true
		}
		if !is {
			count := max(old.len, c.longest[old.data] if can_share else 0)
			data, err := mem.alloc(count * x.elem_size, max(x.elem.align, 8), allocator)
			if err != nil do return false
			known = len(c.lists)
			if can_share do c.list_of[old.data] = known
			append(&c.lists, List{new = data, elem = x.elem, count = count, allocator = allocator, path = path})
			outer := c.inside
			c.inside = known + 1
			for i in 0 ..< count { c.lists[known].at = i; put(at(data, i * x.elem_size), at(old.data, i * y.elem_size), x.elem, y.elem, c, path) }
			c.inside = outer
		}
		(^runtime.Raw_Dynamic_Array)(to)^ = {c.lists[known].new, old.len, c.lists[known].count, allocator}
		loses_of(c, known, path, old.len)
		return true
	case ^runtime.Type_Info_Pointer:
		y := b.variant.(^runtime.Type_Info_Pointer) or_return
		(^rawptr)(to)^ = (^rawptr)(from)^
		append(&c.pointers, Pointer{(^rawptr)(to), x.elem, y.elem, path})
		return true
	case ^runtime.Type_Info_Union: // The variant that it had, if there's still one
		y := b.variant.(^runtime.Type_Info_Union) or_return
		had := variant_of(from, y, b.size)
		if had < 0 do return x.no_nil == y.no_nil
		pick := -1
		if len(named_in(y.variants[had])) != 0 { // Two packages can have a type of one name: then only its own is the same one, whatever became of it
			ours, theirs, best, as_good := 0, 0, -1, 0
			for v in y.variants do if twins(v, y.variants[had]) do theirs += 1
			for v, i in x.variants do if twins(v, y.variants[had]) {
				ours += 1
				rank := (4 if same_packages(v, y.variants[had]) else 0) + (2 if same(v, y.variants[had]) else 0) + (1 if same_shape(v, y.variants[had]) else 0)
				if rank == best do as_good += 1
				if rank > best do pick, best, as_good = i, rank, 1
			}
			if best < 4 && (ours > 1 || theirs > 1) do return false // One that moved to another package has no other of its name
			if as_good > 1 do return false // Nothing says which
		} else do for v, i in x.variants do if same(v, y.variants[had]) do pick = i
		if pick < 0 do for v, i in x.variants { // An i64 that was an int, when there's no int
			ours := v.variant.(^runtime.Type_Info_Integer) or_continue
			theirs := y.variants[had].variant.(^runtime.Type_Info_Integer) or_continue
			if ours.signed == theirs.signed && ours.endianness == theirs.endianness && v.size == y.variants[had].size do pick = i
		}
		if pick < 0 do return false
		put(to, from, x.variants[pick], y.variants[had], c, path)
		if !reflect.type_info_union_is_pure_maybe(x^) { tag := pick + (0 if x.no_nil else 1); mem.copy(at(to, int(x.tag_offset)), &tag, x.tag_type.size) }
		return true
	case ^runtime.Type_Info_Bit_Set:
		y := b.variant.(^runtime.Type_Info_Bit_Set) or_return
		ours, by_name := reflect.type_info_base(x.elem).variant.(^runtime.Type_Info_Enum)
		theirs, named := reflect.type_info_base(y.elem).variant.(^runtime.Type_Info_Enum)
		if by_name != named do return false
		if a.size > 16 || b.size > 16 do return false
		all := true
		had, has := bits_of(from, b.size, swapped(y.underlying)), u128(0)
		for n in y.lower ..= y.upper {
			// The first bit is 0 for an enum's in an integer that's named: a member's bit is its value there
			if had & (1 << uint(n - y.lower)) == 0 do continue
			now, found := n, !named
			if named do for v, k in theirs.values do if i64(v) == n do for name, i in ours.names do if name == theirs.names[k] do now, found = i64(ours.values[i]), true
			if !found || now < x.lower || now > x.upper { all = false; continue }
			has |= 1 << uint(now - x.lower)
		}
		set_bits(to, a.size, swapped(x.underlying), has)
		return all
	case ^runtime.Type_Info_Enum:
		y, is := b.variant.(^runtime.Type_Info_Enum)
		if !is {
			put_number(to, a, b, from, whole = true) or_return
			for v in x.values do if member_bits(v, a.size) == bits_of(to, a.size, swapped(x.base)) do return true
			mem.zero(to, a.size) // No name has this number
			return false
		}
		named := false // By its name, which may have another number now
		for v, k in y.values do if member_bits(v, b.size) == bits_of(from, b.size, swapped(y.base)) {
			named = true
			for name, i in x.names do if name == y.names[k] { set_bits(to, a.size, swapped(x.base), member_bits(x.values[i], a.size)); return true }
		}
		return !named && mem.check_zero_ptr(from, b.size) // Nobody ever set it
	case ^runtime.Type_Info_Integer, ^runtime.Type_Info_Float, ^runtime.Type_Info_Boolean, ^runtime.Type_Info_Rune: return put_number(to, a, b, from)
	}
	return false
}

// Which of its variants a union has, or -1
@(private)
variant_of :: proc(p: rawptr, u: ^runtime.Type_Info_Union, size: int) -> int {
	if reflect.type_info_union_is_pure_maybe(u^) do return -1 if mem.check_zero_ptr(p, size) else 0 // Of one pointer, which says it itself
	tag := 0
	mem.copy(&tag, at(p, int(u.tag_offset)), min(u.tag_type.size, size_of(tag)))
	tag -= 0 if u.no_nil else 1
	return tag if tag < len(u.variants) else -1
}

// Whether a number's bytes are in the order that this machine hasn't
@(private)
swapped :: proc(t: Info) -> bool {
	if t == nil do return false
	of: runtime.Platform_Endianness
	#partial switch x in reflect.type_info_core(t).variant {
	case ^runtime.Type_Info_Integer: of = x.endianness
	case ^runtime.Type_Info_Float: of = x.endianness
	}
	return of == (.Big when ODIN_ENDIAN == .Little else .Little)
}
@(private)
bits_of :: proc(p: rawptr, size: int, swap: bool) -> u128 {
	bytes: [16]u8
	mem.copy(&bytes, p, size)
	if swap do slice.reverse(bytes[:size])
	return transmute(u128)bytes
}
@(private)
set_bits :: proc(p: rawptr, size: int, swap: bool, bits: u128) {
	bytes := transmute([16]u8)bits
	if swap do slice.reverse(bytes[:size])
	mem.copy(p, &bytes, size)
}
@(private)
member_bits :: proc(v: runtime.Type_Info_Enum_Value, size: int) -> u128 { return u128(i128(v)) & (max(u128) >> uint(128 - size * 8)) }

// A number as another kind of one, if it fits. `whole`: and only if it's a whole one
@(private)
put_number :: proc(to: rawptr, type, from_type: Info, from: rawptr, whole := false) -> bool {
	n: u128 // A whole one's bits, as an i128 when it's below zero
	real: f64
	negative, is_whole := false, true
	is_signed :: proc(t: Info) -> bool { i, is := t.variant.(^runtime.Type_Info_Integer); return is && i.signed || !is && t.size == 4 } // A rune is one too
	b := reflect.type_info_core(from_type)
	bits := bits_of(from, b.size, swapped(b)) if b.size <= 16 else 0
	#partial switch _ in b.variant {
	case ^runtime.Type_Info_Integer, ^runtime.Type_Info_Rune:
		n = bits
		negative = is_signed(b) && bits >> uint(b.size * 8 - 1) & 1 == 1
		if negative && b.size < 16 do n |= max(u128) << uint(b.size * 8)
	case ^runtime.Type_Info_Boolean: n = 0 if bits == 0 else 1
	case ^runtime.Type_Info_Float:
		switch b.size { case 2: real = f64(transmute(f16)u16(bits)); case 4: real = f64(transmute(f32)u32(bits)); case 8: real = transmute(f64)u64(bits); case: return false }
		is_whole = false
	case: return false
	}
	a := reflect.type_info_core(type)
	#partial switch _ in a.variant {
	case ^runtime.Type_Info_Float:
		single := f32(real)
		if is_whole {
			real = f64(transmute(i128)n) if negative else f64(n)
			single = f32(transmute(i128)n) if negative else f32(n) // At once: by way of an f64 it would be rounded twice
		}
		if abs(real) <= max(f64) && (a.size == 2 && abs(f16(real)) > max(f16) || a.size == 4 && abs(single) > max(f32)) do return false
		switch a.size {
		case 2: set_bits(to, 2, swapped(a), u128(transmute(u16)f16(real)))
		case 4: set_bits(to, 4, swapped(a), u128(transmute(u32)single))
		case 8: set_bits(to, 8, swapped(a), u128(transmute(u64)real))
		case: return false
		}
		return true
	case ^runtime.Type_Info_Boolean:
		(^u8)(to)^ = 1 if n != 0 || real != 0 else 0
		return true
	case ^runtime.Type_Info_Integer, ^runtime.Type_Info_Rune:
		room := uint(a.size * 8)
		if !is_whole {
			cut := math.trunc(real)
			if whole && cut != real do return false
			limit := math.ldexp(f64(1), int(room) - (1 if is_signed(a) else 0))
			if !(cut < limit && cut >= (-limit if is_signed(a) else 0)) do return false // NaN isn't either
			negative = cut < 0
			n = transmute(u128)i128(cut) if negative else u128(cut)
		}
		if is_signed(a) { if (~n if negative else n) >> (room - 1) != 0 do return false }
		else if negative || room < 128 && n >> room != 0 do return false
		set_bits(to, a.size, swapped(a), n)
		return true
	}
	return false
}

// ------------------------------------------------------------------------------------------------ what pointed to the old

@(private) Place :: struct { at: rawptr, type: Info }

// The first at or after an address
@(private)
first_at :: proc(moves: []Moved, address: uintptr) -> int {
	low, high := 0, len(moves)
	for low < high { middle := (low + high) / 2; if moves[middle].from < address do low = middle + 1; else do high = middle }
	return low
}

@(private) Found :: enum { Elsewhere, Moved, Gone } // Not in the old value at all; in it, and still there; in it, and not any more

// Where `size` bytes from an old address on are now, all of them in the same order. `elem`: what they are, or nil when the
// types don't say. An `arena` that an allocator is of can be the first of the State, but isn't all of it
@(private)
now_at :: proc(p: rawptr, size: int, elem: Info, c: ^Carrying, arena := false) -> (rawptr, Found) {
	p := uintptr(p)
	if elem != nil && elem.size == 0 { // Behind the last of a struct, maybe: its address is the first that's not the struct's
		for moves in ([][]Moved{c.bytes[:], c.wholes[:]}) {
			for i := first_at(moves, p); i < len(moves) && moves[i].from == p; i += 1 do if moves[i].size == 0 && same(moves[i].type, elem) do return rawptr(moves[i].to), .Moved
		}
	}
	old := false
	if c.sorted {
		low, high := 0, len(c.regions) // How many begin at or before it
		for low < high { middle := (low + high) / 2; if c.regions[middle].from <= p do low = middle + 1; else do high = middle }
		old = low > 0 && p < c.regions[low - 1].reach
	} else do for r in c.regions do if p >= r.from && p < r.from + uintptr(max(r.size, 1)) do old = true
	if !old do return nil, .Elsewhere
	whole: uintptr // What's laid out anew and begins here
	for i := first_at(c.wholes[:], p); i < len(c.wholes) && c.wholes[i].from == p; i += 1 {
		if arena && c.wholes[i].from == c.state.from && c.wholes[i].size == c.state.size do continue
		if elem == nil { if whole != 0 && whole != c.wholes[i].to do return nil, .Gone; whole = c.wholes[i].to }
		else if size == elem.size && same(c.wholes[i].type, elem) && same(c.wholes[i].was, elem) do return rawptr(c.wholes[i].to), .Moved
	}
	start: uintptr
	for done := 0; done < max(size, 1); {
		here := p + uintptr(done)
		i := first_at(c.bytes[:], here + 1) - 1
		for i >= 0 && c.bytes[i].size == 0 do i -= 1
		if i < 0 || here >= c.bytes[i].from + uintptr(c.bytes[i].size) do return nil, .Gone
		now := c.bytes[i].to + (here - c.bytes[i].from)
		if done == 0 do start = now
		else if now != start + uintptr(done) do return nil, .Gone
		done += int(c.bytes[i].from + uintptr(c.bytes[i].size) - here)
	}
	if whole != 0 && whole != start do return nil, .Gone // It could be either's
	return rawptr(start), .Moved
}

@(private)
has_address :: proc(type: Info, c: ^Carrying) -> bool {
	if known, ok := c.addresses[type]; ok do return known
	c.addresses[type] = holds_address(type)
	return c.addresses[type]
}

@(private)
point_anew :: proc(p: rawptr, type: Info, c: ^Carrying, seen: ^map[Place]bool, path: string, key := false) {
	if c.stands != "" || p == nil || type == nil || type.size == 0 || seen[{p, type}] || !has_address(type, c) do return
	seen[{p, type}] = true
	base := reflect.type_info_base(type)
	// The address at `p`, of `size` bytes: where it leads from now on
	turn :: proc(p: rawptr, size: int, elem: Info, c: ^Carrying, path: string, key: bool, arena := false, align := 1) -> rawptr {
		was := (^rawptr)(p)^
		if was == nil do return nil
		now, found := now_at(was, size, elem, c, arena)
		if found == .Elsewhere do return was
		if found == .Gone || key { c.stands = path if path != "" else "?"; return nil } // A map finds its keys by what they were
		if uintptr(now) % uintptr(align) != 0 && uintptr(was) % uintptr(align) == 0 { c.stands = path if path != "" else "?"; return nil } // An arena isn't where it was between two lines
		if c.writing do (^rawptr)(p)^ = now
		return now
	}
	each :: proc(data: rawptr, count: int, elem: Info, c: ^Carrying, path: string, key := false) {
		if data == nil || count <= 0 || !has_address(elem, c) || !readable(data, count * elem.size) do return
		append(&c.todo, Behind{data, count, elem, path, key})
	}
	// A list of `count`: an empty one can be anywhere
	list :: proc(p: rawptr, count: int, elem: Info, c: ^Carrying, path: string, key: bool) -> rawptr {
		if count > 0 do return turn(p, count * elem.size, elem if count == 1 else type_info_of(u8), c, path, key, align = elem.align)
		if _, found := now_at((^rawptr)(p)^, 0, nil, c); found != .Elsewhere && c.writing do (^rawptr)(p)^ = nil
		return nil
	}
	#partial switch x in base.variant {
	case ^runtime.Type_Info_Struct:
		if .raw_union in x.flags do return // `blurred` has told
		if x.soa_kind == .Slice || x.soa_kind == .Dynamic { // A column of each field, and how long they are
			count, room := 0, 0 // An empty one keeps its room
			for i in 0 ..< int(x.field_count) do switch x.names[i] {
			case "__$len": count = (^int)(at(p, int(x.offsets[i])))^
			case "__$cap": room = (^int)(at(p, int(x.offsets[i])))^
			}
			for i in 0 ..< int(x.field_count) {
				column, here := at(p, int(x.offsets[i])), begins(path, x.names[i])
				if many, is := x.types[i].variant.(^runtime.Type_Info_Multi_Pointer); is do each(list(column, max(count, room), many.elem, c, here, key), count, many.elem, c, here, key)
				else if x.names[i] == "allocator" do turn(&(^runtime.Allocator)(column).data, 1, nil, c, here, key, true)
			}
			return
		}
		for i in 0 ..< int(x.field_count) do point_anew(at(p, int(x.offsets[i])), x.types[i], c, seen, begins(path, x.names[i]), key)
	case ^runtime.Type_Info_Union:
		if had := variant_of(p, x, base.size); had >= 0 do point_anew(p, x.variants[had], c, seen, path, key)
	case ^runtime.Type_Info_Array: for i in 0 ..< x.count do point_anew(at(p, i * x.elem_size), x.elem, c, seen, path, key)
	case ^runtime.Type_Info_Enumerated_Array: for i in 0 ..< x.count do point_anew(at(p, i * x.elem_size), x.elem, c, seen, path, key)
	case ^runtime.Type_Info_Fixed_Capacity_Dynamic_Array: for i in 0 ..< (^int)(at(p, int(x.len_offset)))^ do point_anew(at(p, i * x.elem_size), x.elem, c, seen, path, key)
	case ^runtime.Type_Info_Pointer:
		now := turn(p, x.elem.size if x.elem != nil else 1, x.elem, c, path, key, align = x.elem.align if x.elem != nil else 1)
		if x.elem != nil do each(now, 1, x.elem, c, path, key)
	case ^runtime.Type_Info_Soa_Pointer: each(turn(p, x.elem.size, x.elem, c, path, key), 1, x.elem, c, path, key) // To the columns, and beside it which of them
	case ^runtime.Type_Info_Multi_Pointer: turn(p, x.elem.size if x.elem != nil else 1, x.elem, c, path, key)
	case ^runtime.Type_Info_Any: turn(p, 1, nil, c, path, key)
	case ^runtime.Type_Info_String: // One that's a key is found by what it says, wherever that is
		one := 1 if x.encoding == .UTF_8 else 2
		if !x.is_cstring { list(p, (^runtime.Raw_String)(p).len * one, type_info_of(u8), c, path, false); return }
		// As far as its end, which has to come along: else it would go on into what's behind it now
		text := ([^]u8)((^rawptr)(p)^)
		if _, found := now_at(text, 1, nil, c); text == nil || found == .Elsewhere do return
		size := one
		for ; text[size - 1] != 0 || text[size - one] != 0; size += one do if !readable(&text[size], one) do break
		turn(p, size, type_info_of(u8), c, path, false)
	case ^runtime.Type_Info_Slice:
		s := (^runtime.Raw_Slice)(p)
		each(list(p, s.len, x.elem, c, path, key), s.len, x.elem, c, path, key)
	case ^runtime.Type_Info_Dynamic_Array:
		d := (^runtime.Raw_Dynamic_Array)(p)
		turn(&d.allocator.data, 1, nil, c, path, key, true)
		each(list(p, d.cap, x.elem, c, path, key), d.len, x.elem, c, path, key)
	case ^runtime.Type_Info_Map:
		m := (^runtime.Raw_Map)(p)
		turn(&m.allocator.data, 1, nil, c, path, key, true)
		if runtime.map_cap(m^) == 0 || x.map_info == nil do return
		// Where its keys are depends on where all of it is
		if _, found := now_at(rawptr(runtime.map_data(m^)), 1, nil, c); found != .Elsewhere { c.stands = path if path != "" else "?"; return }
		keys, values, hashes, _, _ := runtime.map_kvh_data_dynamic(m^, x.map_info)
		for i in 0 ..< uintptr(runtime.map_cap(m^)) do if runtime.map_hash_is_valid(hashes[i]) {
			point_anew(rawptr(runtime.map_cell_index_dynamic(keys, x.map_info.ks, i)), x.key, c, seen, path, true)
			point_anew(rawptr(runtime.map_cell_index_dynamic(values, x.map_info.vs, i)), x.value, c, seen, path)
		}
	}
}

// Whether the memory is this program's at all: a value can hold an address that nobody set right after it was freed
@(private)
readable :: proc(p: rawptr, size: int) -> bool {
	when ODIN_OS == .Windows {
		Region :: struct { base, allocation: rawptr, protect_first: u32, partition: u16, size: uint, state, protect, type: u32 }
		from, to := uintptr(p), uintptr(p) + uintptr(size)
		for from < to {
			region: Region
			if VirtualQuery(rawptr(from), &region, size_of(region)) == 0 || region.state != 0x1000 || region.protect & 0x101 != 0 || region.protect & 0xCC == 0 do return false
			from = uintptr(region.base) + uintptr(region.size)
		}
	}
	return p != nil
}

when ODIN_OS == .Windows {
	foreign import kernel32 "system:Kernel32.lib"
	@(private, default_calling_convention="system")
	foreign kernel32 { VirtualQuery :: proc(at, region: rawptr, size: uint) -> uint --- }
}

