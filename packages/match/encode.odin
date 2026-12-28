// Writes values of this program as the match lays them out, by the steps of their type (steps.odin): for commands, inputs
// and `poke`. What can't be in the match, such as a number of more than 32 bits, is found here, before anything is sent.
package match

import "base:intrinsics"
import "base:runtime"
import "core:fmt"
import "core:mem"
import "core:reflect"
import "core:slice"
import "core:strings"

// A value on its way into the match
@(private)
Outgoing :: struct {
	m:     ^Match,
	bytes: [dynamic]u8,
	texts: [dynamic][2]u32, // What it has beside it: where each begins in `text`, and its size
	text:  [dynamic]u8,
	unfit: string, // Why something in it can't be in the match
	sent:  bool, // In a command
}

// Puts them beside the value, whose own bytes have the number that comes back
@(private)
keep_bytes :: proc(o: ^Outgoing, bytes: []u8) -> u32 {
	if len(bytes) == 0 do return 0
	for len(o.text) % 8 != 0 do append(&o.text, 0)
	append(&o.texts, [2]u32{u32(len(o.text)), u32(len(bytes))})
	append(&o.text, ..bytes)
	return u32(len(o.texts))
}

// The value as the match lays it out, and what goes after it: its text and lists
@(private)
give :: proc(m: ^Match, b: ^Binding, value: rawptr, only: ^Field = nil) -> (bytes: []u8, stored: []u8) {
	context.allocator = context.temp_allocator
	o := Outgoing {
		m    = m,
		sent = .Command in b.roles,
	}
	o.bytes = make([dynamic]u8, b.size)
	give_value(&o, b, value, raw_data(o.bytes), only)
	if o.unfit != "" do m.unfit = o.unfit
	if len(o.texts) == 0 do return o.bytes[:], nil
	after: [dynamic]u8
	count := u32(len(o.texts))
	append(&after, ..mem.ptr_to_bytes(&count))
	for t in o.texts {
		t := t
		append(&after, ..mem.ptr_to_bytes(&t))
	}
	append(&after, ..o.text[:])
	return o.bytes[:], after[:]
}

@(private)
give_whole :: proc(m: ^Match, b: ^Binding, value: rawptr) -> []u8 {
	bytes, after := give(m, b, value)
	if len(after) == 0 do return bytes
	whole := make([]u8, len(bytes) + len(after), context.temp_allocator)
	copy(whole, bytes)
	copy(whole[len(bytes):], after)
	return whole
}

// Whether something in the value that was made ready can't be in the match, which is then said
@(private)
unfit :: proc(m: ^Match, what: string, args: ..any) -> bool {
	if m.unfit == "" do return false
	problem(m, "%s: %s", fmt.tprintf(what, ..args), m.unfit)
	m.unfit = ""
	return true
}

@(private)
can_give :: proc(m: ^Match, b: ^Binding, as: Roles, call: string, loc: runtime.Source_Code_Location) -> bool {
	if !fits(m, b, as, call, loc) do return false
	if b.shown != "" {
		problem(m, "%s is a grid, which only the simulation can change: send a command that does it", b.shown)
		return false
	}
	return true
}

@(private)
give_value :: proc(o: ^Outgoing, b: ^Binding, from, to: rawptr, only: ^Field = nil) {
	for &s in b.steps {
		if only != nil && (s.from < only.offset || s.from >= only.offset + only.size) do continue
		src, dst := past(from, s.to), past(to, s.from)
		switch s.kind {
		case .Copy:
			intrinsics.mem_copy_non_overlapping(dst, src, s.size)
		case .Integer:
			n := raw_integer(src, s.wide, s.signed) << uint(s.shift)
			if s.name != "" && (n < i128(min(i32)) || n > i128(max(i32))) {
				o.unfit = fmt.tprintf("%s is %d, and a match keeps it in 32 bits", s.name, n)
			}
			set_integer(dst, s.size, n)
		case .Constant:
			for byte in slice.bytes_from_ptr(src, s.wide) {
				if byte != 0 {
					o.unfit = fmt.tprintf("%s is one of the simulation's constants, which only it can choose", s.name)
					break
				}
			}
		case .Struct:
			give_value(o, s.inner, src, dst)
		case .Array:
			for i in 0 ..< s.count do give_value(o, s.inner, past(src, i * s.type.size), past(dst, i * s.inner.size))
		case .Text:
			text := (^string)(src)^
			if o.sent && strings.contains_rune(text, 0) {
				o.unfit = fmt.tprintf("%s has a zero character in it, which no text of a command can have", s.name)
			}
			(^u32)(dst)^ = keep_bytes(o, transmute([]u8)text)
		case .List, .Set:
			list := (^runtime.Raw_Dynamic_Array)(src)
			head := 8 if s.kind == .Set else 0
			size := head + list.len * s.inner.size
			bytes := make([]u8, align8(size) if s.kind == .Set else size)
			if s.kind == .Set && list.len > 0 do (^u32)(&bytes[0])^ = u32(list.len)
			for i in 0 ..< list.len {
				give_value(o, s.inner, past(list.data, i * s.type.size), &bytes[head + i * s.inner.size])
			}
			(^u32)(dst)^ = keep_bytes(o, bytes if list.len > 0 else nil)
		case .Grid: // `can_give` has refused it
		case .Map:
			any_map := any{src, s.type.id}
			count := reflect.length(any_map)
			if count == 0 do continue
			values := align8(8 + count * s.key.size)
			bytes := make([]u8, values + count * s.inner.size)
			(^u32)(&bytes[0])^ = u32(count)
			entries := ordered_entries(o.m, &s, any_map)
			for e, i in entries {
				give_value(o, s.key, e.key, &bytes[8 + i * s.key.size])
				give_value(o, s.inner, e.value, &bytes[values + i * s.inner.size])
			}
			(^u32)(dst)^ = keep_bytes(o, bytes)
		case .Optional:
			if reflect.is_nil(any{src, s.type.id}) do continue
			(^bool)(past(to, s.offset))^ = true
			give_value(o, s.inner, src, dst)
		case .Union:
			u := s.type.variant.(^reflect.Type_Info_Union)
			tag := int(raw_integer(past(src, int(u.tag_offset)), u.tag_type.size, false)) + (1 if u.no_nil else 0)
			(^i32)(past(to, s.offset))^ = i32(tag)
			if tag > 0 {
				give_value(o, s.parts[tag - 1], src, past(to, s.from + o.m.layout.types[s.extra].fields[tag].offset))
			}
		}
	}
}

@(private)
Map_Entry :: struct {
	key, value: rawptr,
	says:       []u8, // Its key as the match has it
}

// In an order that only the keys decide: two maps with the same in them are the same bytes
@(private)
ordered_entries :: proc(m: ^Match, s: ^Step, of: any) -> []Map_Entry {
	entries := make([dynamic]Map_Entry, 0, reflect.length(of), context.temp_allocator)
	it := 0
	for key, value in reflect.iterate_map(of, &it) {
		alone := Outgoing {
			m = m,
		}
		says := make([]u8, s.key.size, context.temp_allocator)
		give_value(&alone, s.key, key.data, raw_data(says))
		append(&entries, Map_Entry {
			key.data,
			value.data,
			slice.concatenate([][]u8{alone.text[:], says}, context.temp_allocator),
		})
	}
	slice.sort_by(entries[:], proc(a, b: Map_Entry) -> bool {return string(a.says) < string(b.says)})
	return entries[:]
}
