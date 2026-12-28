// Writing into a running match, for an editor or a debugger.
package match

import "cheetah:sim"
import "core:mem"
import "core:slice"

// Writes a component or a singleton of the running match, as a debugger does: only on the machine that runs it. An
// editor's. What differs from the frame's is written, all of it, or nothing when this machine can't, or the match has
// no such entity: false then, and the messages say why. While the match is paused that's the tick shown, from which it
// goes on: the ones after it are let go.
poke :: proc(m: ^Match, value: $T, of := sim.NONE, loc := #caller_location) -> bool {
	b := bind(m, T)
	if !can_give(m, b, {.Component, .Singleton}, "poke", loc) do return false
	if m.moved {
		problem(
			m,
			"%s wasn't written: another tick is to be shown, and the frame isn't of it yet. Run a frame first",
			b.name,
		)
		return false
	}
	value := value
	type := &m.layout.types[b.type]
	now := bytes_of(m, b.type, -1 if of == sim.NONE else int(place_of(m, &m.packet, of) or_else NONE))
	if now == nil {
		problem(m, "%s wasn't written: the match has none there", type.name)
		return false
	}
	before: T
	take(m, &m.packet, b, raw_data(now), &before)
	// Each write is a change of the match's course, which lets the ticks after it go, so what can't be written is found
	// before the first, and what might be refused for its value goes first
	Write :: struct {
		field:    Field,
		new, was: []u8,
		order:    int,
	}
	writes := make([dynamic]Write, context.temp_allocator)
	bytes, _ := give(m, b, &value)
	if unfit(m, "%s wasn't written", type.name) do return false
	old, _ := give(m, b, &before)
	for &f in type.fields {
		w := Write{f, bytes[f.offset:][:f.size], old[f.offset:][:f.size], 0 if holds_entity(&m.layout, f.shape) else 1}
		if holds_text(&m.layout, f.shape) do w.new, w.was = give_field(m, b, &f, &value), give_field(m, b, &f, &before)
		if earlier, again := m.poked[{b.type, f.offset, of}]; again {
			w.was = slice.clone(earlier, context.temp_allocator)
		}
		if slice.equal(w.new, w.was) do continue
		for h in b.held {
			if h.offset == f.offset {
				problem(
					m,
					"%s wasn't written: %s is Cheetah's own, which only the simulation can change",
					type.name,
					h.path,
				)
				return false
			}
		}
		append(&writes, w)
	}
	slice.stable_sort_by(writes[:], proc(a, b: Write) -> bool {return a.order < b.order})
	for w, i in writes {
		if write_field(m, b.type, w.field, of, w.new) do continue
		problem(m, "%s wasn't written: %s. %s", type.name, w.field.name, m.api.refused(m.handle))
		#reverse for u in writes[:i] {
			if !write_field(m, b.type, u.field, of, u.was) {
				problem(m, "%s.%s couldn't be put back: %s", type.name, u.field.name, m.api.refused(m.handle))
			}
		}
		return false
	}
	return true
}

// A field that holds text or a list, with what goes after it: its own alone
@(private)
give_field :: proc(m: ^Match, b: ^Binding, f: ^Field, value: rawptr) -> []u8 {
	bytes, after := give(m, b, value, f)
	return field_bytes(bytes, after, f^, true)
}

@(private)
Poked :: struct {
	type, offset: int,
	of:           sim.Entity,
}

// A field with what goes after it
@(private)
field_bytes :: proc(value, after: []u8, f: Field, holds: bool) -> []u8 {
	if !holds || len(after) == 0 do return value[f.offset:][:f.size]
	whole := make([]u8, f.size + len(after), context.temp_allocator)
	copy(whole, value[f.offset:][:f.size])
	copy(whole[f.size:], after)
	return whole
}

@(private)
write_field :: proc(m: ^Match, type: int, f: Field, of: sim.Entity, whole: []u8) -> bool {
	if !m.api.match_field(m.handle, u32(type), u32(f.offset), of.birth, of.lineage, raw_data(whole), u32(len(whole))) {
		return false
	}
	context.allocator = mem.dynamic_arena_allocator(&m.arena)
	if m.poked == nil do m.poked = make(map[Poked][]u8)
	m.poked[{type, f.offset, of}] = slice.clone(whole)
	return true
}

// One field, by the schema: its bytes, and what `stored` has for a text or a list in it
poke_field :: proc(m: ^Match, type: int, field: Field, of: sim.Entity, value: rawptr, stored: []u8 = nil) -> bool {
	if m.moved {
		problem(
			m,
			"%s wasn't written: another tick is to be shown, and the frame isn't of it yet. Run a frame first",
			field.name,
		)
		return false
	}
	alone := field
	alone.offset = 0
	return write_field(m, type, field, of, field_bytes(slice.bytes_from_ptr(value, field.size), stored, alone, true))
}

@(private)
holds_entity :: proc(s: ^Schema, shape: int) -> bool {
	of := &s.shapes[shape]
	#partial switch of.kind {
	case .Entity:
		return true
	case .Array, .Optional, .List, .Set:
		return holds_entity(s, of.item)
	case .Map:
		return holds_entity(s, of.item) || holds_entity(s, of.value)
	case .Struct:
		for f in s.types[of.ref].fields {
			if holds_entity(s, f.shape) do return true
		}
	}
	return false
}

@(private)
holds_text :: proc(s: ^Schema, shape: int) -> bool {
	of := &s.shapes[shape]
	#partial switch of.kind {
	case .Text, .List, .Map, .Set, .Grid:
		return true
	case .Array:
		return holds_text(s, of.item)
	case .Optional:
		return holds_text(s, of.item)
	case .Struct:
		for f in s.types[of.ref].fields {
			if holds_text(s, f.shape) do return true
		}
	}
	return false
}
