// Reading the match: the components, singletons and events of the frame, as the simulation's own Odin types.
package match

import "base:runtime"
import "cheetah:sim"
import "core:mem"
import "core:slice"

// The component's own fields are the row's too. One that has a field called entity, place or mine can't be read so: see
// `values`
Row :: struct($T: typeid) {
	entity:          sim.Entity,
	place:           int, // Among the packet's entities
	mine:            bool, // This machine's player owns it
	using component: T,
}

// An event comes twice: as this machine guessed it, at once, and again when the server confirmed its tick. Show what
// the player waits for as it's predicted, and what can't be taken back (a score kept, a match won) once it's verified.
Hearing :: enum u32 {
	Predicted,
	Verified,
}

// The frame's packet, or the one of the world that the server has confirmed. Cheetah writes that only when it's asked for
@(private)
packet_of :: proc(m: ^Match, hearing: Hearing) -> ^Packet {
	if hearing == .Predicted do return &m.packet
	if m.confirmed_at != m.frames {
		m.confirmed_at = m.frames
		size: u32
		data := m.api.view_verified(m.handle, &size) if runs(m) && !m.unread else nil
		packet_open(m, &m.confirmed, data, size)
	}
	return &m.confirmed
}

// Every entity that has T, with its T as the frame shows it: between two ticks, and with corrections eased in.
// `.Verified`: as the server has confirmed it, a little earlier, without what this machine only guesses. A `place` is
// then one of m.confirmed.entities. The same goes for `values`, `get`, `singleton` and `exists`.
rows :: proc(m: ^Match, $T: typeid, hearing: Hearing = .Predicted, loc := #caller_location) -> []Row(T) {
	b := bind(m, T)
	p := packet_of(m, hearing)
	s, places, from := column(m, p, b, "rows", loc)
	out := make([]Row(T), len(places), mem.dynamic_arena_allocator(&m.arena))
	for &o, i in out {
		row := &p.entities[places[i]]
		o.place, o.entity, o.mine = int(places[i]), row.entity, .Mine in row.flags
		if s.stride > 0 do take(m, p, b, &p.bytes[from + i * int(s.stride)], &o.component)
	}
	return out
}

// The same in two lists, for a component whose own fields are called as a Row's: `places` are among m.packet.entities
values :: proc(
	m: ^Match,
	$T: typeid,
	hearing: Hearing = .Predicted,
	loc := #caller_location,
) -> (
	values: []T,
	places: []u32,
) {
	p := packet_of(m, hearing)
	b := bind(m, T)
	s, there, from := column(m, p, b, "values", loc)
	out := make([]T, len(there), mem.dynamic_arena_allocator(&m.arena))
	for &o, i in out {
		if s.stride > 0 do take(m, p, b, &p.bytes[from + i * int(s.stride)], &o)
	}
	return out, there
}

@(private)
column :: proc(
	m: ^Match,
	p: ^Packet,
	b: ^Binding,
	call: string,
	loc: runtime.Source_Code_Location,
) -> (
	s: ^Section,
	places: []u32,
	from: int,
) {
	if !fits(m, b, {.Component}, call, loc) do return
	body: int
	found: bool
	s, body, found = find_section(p, COMPONENT, b.type)
	if !found || s.count == 0 do return
	return s, slice.from_ptr(at(p, body, u32), int(s.count)), body + align8(4 * int(s.count))
}

// One entity's
get :: proc(
	m: ^Match,
	entity: sim.Entity,
	$T: typeid,
	hearing: Hearing = .Predicted,
	loc := #caller_location,
) -> (
	value: T,
	ok: bool,
) {
	p := packet_of(m, hearing)
	b := bind(m, T)
	if !fits(m, b, {.Component}, "get", loc) do return
	place := place_of(m, p, entity) or_return
	s, body := find_section(p, COMPONENT, b.type) or_return
	values := body + align8(4 * int(s.count))
	for i in 0 ..< int(s.count) {
		if at(p, body + 4 * i, u32)^ != place do continue
		if s.stride > 0 do take(m, p, b, &p.bytes[values + i * int(s.stride)], &value)
		return value, true
	}
	return
}

exists :: proc(m: ^Match, entity: sim.Entity, hearing: Hearing = .Predicted) -> bool {
	p := packet_of(m, hearing)
	_, ok := place_of(m, p, entity)
	return ok
}

@(private)
place_of :: proc(m: ^Match, p: ^Packet, entity: sim.Entity) -> (u32, bool) {
	if p.places == nil {
		p.places = make(map[sim.Entity]u32, len(p.entities), mem.dynamic_arena_allocator(&m.arena))
		for e, i in p.entities do p.places[e.entity] = u32(i)
	}
	return p.places[entity]
}

singleton :: proc(
	m: ^Match,
	$T: typeid,
	hearing: Hearing = .Predicted,
	loc := #caller_location,
) -> (
	value: T,
	ok: bool,
) #optional_ok {
	p := packet_of(m, hearing)
	b := bind(m, T)
	if !fits(m, b, {.Singleton}, "singleton", loc) do return
	_, body := find_section(p, SINGLETON, b.type) or_return
	if b.size > 0 do take(m, p, b, &p.bytes[body], &value)
	return value, true
}

Heard :: struct($T: typeid) {
	sent_to:     sim.Entity, // Or none
	sent_tick:   int,
	using event: T,
}

events :: proc(m: ^Match, $T: typeid, hearing: Hearing = .Predicted, loc := #caller_location) -> []Heard(T) {
	b := bind(m, T)
	if !fits(m, b, {.Event}, "events", loc) do return nil
	s, body, found := find_section(&m.packet, EVENTS, -1)
	if !found do return nil
	out := make([dynamic]Heard(T), mem.dynamic_arena_allocator(&m.arena))
	offset := body
	for _ in 0 ..< s.count {
		head := at(&m.packet, offset, Event_Head)
		if int(head.type) == b.type && hearing in head.heard {
			heard := Heard(T) {
				sent_to   = head.to,
				sent_tick = int(head.tick),
			}
			if b.size > 0 do take(m, &m.packet, b, &m.packet.bytes[offset + size_of(Event_Head)], &heard.event)
			append(&out, heard)
		}
		offset += int(head.size)
	}
	return out[:]
}

// Every event of the frame, in the order they came, by the schema's type: for logs and tests
Any_Event :: struct {
	type:    string,
	tick:    int,
	hearing: Hearing,
	to:      sim.Entity,
	bytes:   []u8,
}

all_events :: proc(m: ^Match) -> []Any_Event {
	s, body, found := find_section(&m.packet, EVENTS, -1)
	if !found do return nil
	out := make([dynamic]Any_Event, mem.dynamic_arena_allocator(&m.arena))
	offset := body
	for _ in 0 ..< s.count {
		head := at(&m.packet, offset, Event_Head)
		type := &m.layout.types[head.type]
		append(&out, Any_Event {
			type    = type.name,
			tick    = int(head.tick),
			hearing = .Verified if .Verified in head.heard else .Predicted,
			to      = head.to,
			bytes   = m.packet.bytes[offset + size_of(Event_Head):][:type.size],
		})
		offset += int(head.size)
	}
	return out[:]
}

// The bytes of an entity's component, by its place among the packet's entities, or of a singleton for place -1: for an
// inspector that shows whatever the schema has
bytes_of :: proc(m: ^Match, type: int, place := -1) -> []u8 {
	size := m.layout.types[type].size
	if place < 0 {
		_, body, found := find_section(&m.packet, SINGLETON, type)
		return m.packet.bytes[body:][:size] if found else nil
	}
	s, body, found := find_section(&m.packet, COMPONENT, type)
	if !found do return nil
	for i in 0 ..< int(s.count) {
		if int(at(&m.packet, body + 4 * i, u32)^) != place do continue
		return m.packet.bytes[body + align8(4 * int(s.count)) + i * int(s.stride):][:size]
	}
	return nil
}
