package match

import "base:intrinsics"
import "base:runtime"
import "cheetah:sim"
import "core:fmt"
import "core:mem"
import "core:reflect"
import "core:slice"
import "core:strconv"
import "core:strings"

// ---------------------------------------------------------------------- the frame's packet (purr/embed_game.h says it)

NONE :: max(u32)

Entity_Flag :: enum u32 {
	Mine,
	Owned,
	Local,
}

// An entity of the frame. `parent` is its parent's place among them, or NONE.
Entity_Row :: struct {
	using entity:      sim.Entity,
	flags:             bit_set[Entity_Flag;u32],
	prefab, parent, _: u32,
}

#assert(size_of(Entity_Row) == 32)

@(private)
Section :: struct {
	kind, type, count, stride, bytes, stamp: u32,
}

Packet :: struct {
	bytes:         []u8,
	game_hash:     u64,
	in_match:      bool,
	tick:          int, // Shown now: predicted
	verified_tick: int, // Confirmed by the server
	alpha:         f32, // How far between the tick before and this one the frame is
	entities:      []Entity_Row,
	sections:      int,
	places:        map[sim.Entity]u32,
	texts:         []([2]u32), // STRINGS: offset and length
	text_bytes:    []u8,
}

@(private)
COMPONENT :: 1
@(private)
SINGLETON :: 2
@(private)
STRINGS :: 5
@(private)
EVENTS :: 6

@(private)
at :: proc(p: ^Packet, offset: int, $T: typeid) -> ^T {return cast(^T)&p.bytes[offset]}
@(private)
align8 :: proc(n: int) -> int {return (n + 7) &~ 7}

@(private)
packet_open :: proc(m: ^Match, p: ^Packet, data: [^]u8, size: u32) {
	p^ = {}
	if data == nil || size < 48 do return
	p.bytes = data[:size]
	if at(p, 0, u32)^ != 0x56444954 || at(p, 4, u32)^ != 6 {
		p^ = {}
		problem(m, "the match's frame isn't one this program reads: they are of different versions of Cheetah")
		return
	}
	p.game_hash = at(p, 8, u64)^
	p.in_match = at(p, 20, u32)^ & 1 != 0
	p.tick = int(at(p, 24, u32)^)
	p.verified_tick = int(at(p, 28, u32)^)
	p.alpha = at(p, 32, f32)^
	count := int(at(p, 36, u32)^)
	if count > 0 do p.entities = slice.from_ptr(cast([^]Entity_Row)&data[48], count)
	p.sections = int(at(p, 40, u32)^)
	if s, body, ok := find_section(p, STRINGS, -1); ok && s.count > 0 {
		p.texts = slice.from_ptr(cast([^][2]u32)&p.bytes[body], int(s.count))
		p.text_bytes = p.bytes[body + 8 * int(s.count):][:int(s.bytes) - 8 * int(s.count)]
	}
}

@(private)
find_section :: proc(p: ^Packet, kind: u32, type: int) -> (s: ^Section, body: int, ok: bool) {
	offset := 48 + 32 * len(p.entities)
	for _ in 0 ..< p.sections {
		offset = align8(offset)
		s = at(p, offset, Section)
		body = offset + size_of(Section)
		if s.kind == kind && (type < 0 || int(s.type) == type) do return s, body, true
		offset = body + int(s.bytes)
	}
	return nil, 0, false
}

// The frame's bytes without its stamps, which can be others for the same frame
@(private)
unstamped :: proc(p: ^Packet, allocator: mem.Allocator) -> []u8 {
	if len(p.bytes) < 48 do return nil
	out := slice.clone(p.bytes, allocator)
	(^u32)(&out[44])^ = 0
	offset := 48 + 32 * len(p.entities)
	for _ in 0 ..< p.sections {
		offset = align8(offset)
		s := (^Section)(&out[offset])
		s.stamp = 0
		offset += size_of(Section) + int(s.bytes)
	}
	return out
}

// ------------------------------------------------------------------------------------------------- what the view reads

// The component's own fields are the row's too. One that has a field called entity, place or mine can't be read so: see
// `values`
Row :: struct($T: typeid) {
	entity:          sim.Entity,
	place:           int, // Among the packet's entities
	mine:            bool, // This machine's player owns it
	using component: T,
}

// Reads the world that the server has confirmed: `swap` puts it where the predicted one is, and that one back
@(private)
confirmed :: proc(m: ^Match, hearing: Hearing) -> (swapped: bool) {
	if hearing == .Predicted do return false
	// Cheetah writes it only when it's asked for
	if m.confirmed_at != m.frames {
		m.confirmed_at = m.frames
		size: u32
		data := m.api.view_verified(m.handle, &size) if !m.unread else nil
		packet_open(m, &m.confirmed, data, size)
	}
	swap(m)
	return true
}

@(private)
swap :: proc(m: ^Match) {m.packet, m.confirmed = m.confirmed, m.packet}

// Every entity that has T, with its T as the frame shows it: between two ticks, and with corrections eased in.
// `.Verified`: as the server has confirmed it, a little earlier, without what this machine only guesses. A `place` is
// then one of m.confirmed.entities. The same goes for `values`, `get`, `singleton` and `exists`.
rows :: proc(m: ^Match, $T: typeid, hearing: Hearing = .Predicted, loc := #caller_location) -> []Row(T) {
	b := bind(m, T)
	swapped := confirmed(m, hearing)
	defer if swapped do swap(m)
	s, places, from := column(m, b, "rows", loc)
	out := make([]Row(T), len(places), mem.dynamic_arena_allocator(&m.arena))
	for &o, i in out {
		row := &m.packet.entities[places[i]]
		o.place, o.entity, o.mine = int(places[i]), row.entity, .Mine in row.flags
		if s.stride > 0 do take(m, b, &m.packet.bytes[from + i * int(s.stride)], &o.component)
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
	swapped := confirmed(m, hearing)
	defer if swapped do swap(m)
	b := bind(m, T)
	s, there, from := column(m, b, "values", loc)
	out := make([]T, len(there), mem.dynamic_arena_allocator(&m.arena))
	for &o, i in out {
		if s.stride > 0 do take(m, b, &m.packet.bytes[from + i * int(s.stride)], &o)
	}
	return out, there
}

@(private)
column :: proc(
	m: ^Match,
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
	s, body, found = find_section(&m.packet, COMPONENT, b.type)
	if !found || s.count == 0 do return
	return s, slice.from_ptr(at(&m.packet, body, u32), int(s.count)), body + align8(4 * int(s.count))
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
	swapped := confirmed(m, hearing)
	defer if swapped do swap(m)
	b := bind(m, T)
	if !fits(m, b, {.Component}, "get", loc) do return
	place := place_of(m, entity) or_return
	s, body := find_section(&m.packet, COMPONENT, b.type) or_return
	values := body + align8(4 * int(s.count))
	for i in 0 ..< int(s.count) {
		if at(&m.packet, body + 4 * i, u32)^ != place do continue
		if s.stride > 0 do take(m, b, &m.packet.bytes[values + i * int(s.stride)], &value)
		return value, true
	}
	return
}

exists :: proc(m: ^Match, entity: sim.Entity, hearing: Hearing = .Predicted) -> bool {
	swapped := confirmed(m, hearing)
	defer if swapped do swap(m)
	_, ok := place_of(m, entity)
	return ok
}

@(private)
place_of :: proc(m: ^Match, entity: sim.Entity) -> (u32, bool) {
	if m.packet.places == nil {
		m.packet.places = make(map[sim.Entity]u32, len(m.packet.entities), mem.dynamic_arena_allocator(&m.arena))
		for e, i in m.packet.entities do m.packet.places[e.entity] = u32(i)
	}
	return m.packet.places[entity]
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
	swapped := confirmed(m, hearing)
	defer if swapped do swap(m)
	b := bind(m, T)
	if !fits(m, b, {.Singleton}, "singleton", loc) do return
	_, body := find_section(&m.packet, SINGLETON, b.type) or_return
	if b.size > 0 do take(m, b, &m.packet.bytes[body], &value)
	return value, true
}

// An event comes twice: as this machine guessed it, at once, and again when the server confirmed its tick. Show what
// the player waits for as it's predicted, and what can't be taken back (a score kept, a match won) once it's verified.
Hearing :: enum u32 {
	Predicted,
	Verified,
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
		if int(at(&m.packet, offset + 4, u32)^) == b.type &&
		   at(&m.packet, offset + 8, u32)^ & (1 << u32(hearing)) != 0 {
			heard: Heard(T)
			heard.sent_tick = int(at(&m.packet, offset + 12, u32)^)
			heard.sent_to = at(&m.packet, offset + 16, sim.Entity)^
			if b.size > 0 do take(m, b, &m.packet.bytes[offset + 40], &heard.event)
			append(&out, heard)
		}
		offset += int(at(&m.packet, offset, u32)^)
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
		size := int(at(&m.packet, offset, u32)^)
		type := &m.layout.types[at(&m.packet, offset + 4, u32)^]
		append(&out, Any_Event {
			type.name,
			int(at(&m.packet, offset + 12, u32)^),
			.Verified if at(&m.packet, offset + 8, u32)^ & 2 != 0 else .Predicted,
			at(&m.packet, offset + 16, sim.Entity)^,
			m.packet.bytes[offset + 40:][:type.size],
		})
		offset += size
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

// ------------------------------------------------------------------------------------ from the match's bytes to Odin's

@(private)
raw_integer :: proc(from: rawptr, size: int, signed: bool) -> i128 {
	switch size {
	case 1:
		return i128((^i8)(from)^) if signed else i128((^u8)(from)^)
	case 2:
		return i128((^i16)(from)^) if signed else i128((^u16)(from)^)
	case 4:
		return i128((^i32)(from)^) if signed else i128((^u32)(from)^)
	case 8:
		return i128((^i64)(from)^) if signed else i128((^u64)(from)^)
	}
	return 0
}

@(private)
set_integer :: proc(to: rawptr, size: int, value: i128) {
	switch size {
	case 1:
		(^u8)(to)^ = u8(value & 0xFF)
	case 2:
		(^u16)(to)^ = u16(value & 0xFFFF)
	case 4:
		(^u32)(to)^ = u32(value & 0xFFFF_FFFF)
	case 8:
		(^u64)(to)^ = u64(value & 0xFFFF_FFFF_FFFF_FFFF)
	}
}

@(private)
moved :: proc(p: rawptr, by: int) -> rawptr {return rawptr(uintptr(p) + uintptr(by))}

@(private)
stored :: proc(m: ^Match, from: rawptr) -> []u8 {
	n := (^u32)(from)^
	if n == 0 || int(n) > len(m.packet.texts) do return nil
	entry := m.packet.texts[n - 1]
	return m.packet.text_bytes[entry[0]:][:entry[1]]
}

@(private)
take :: proc(m: ^Match, b: ^Binding, from, to: rawptr) {
	allocator := mem.dynamic_arena_allocator(&m.arena)
	for &s in b.steps {
		src, dst := moved(from, s.from), moved(to, s.to)
		switch s.kind {
		case .Copy:
			intrinsics.mem_copy_non_overlapping(dst, src, s.size)
		case .Integer:
			set_integer(
				dst,
				s.wide,
				raw_integer(src, s.size, s.signed || s.size == 8 && s.shift == 0) >> uint(s.shift),
			)
		case .Constant:
		case .Struct:
			take(m, s.inner, src, dst)
		case .Array:
			for i in 0 ..< s.count do take(m, s.inner, moved(src, i * s.inner.size), moved(dst, i * s.type.size))
		case .Text:
			(^string)(dst)^ = string(stored(m, src))
		case .List:
			(^runtime.Raw_Dynamic_Array)(dst)^ = take_list(m, &s, stored(m, src), allocator)
		case .Set:
			bytes := stored(m, src)
			if len(bytes) >= 8 {
				(^runtime.Raw_Dynamic_Array)(dst)^ = take_list(
					m,
					&s,
					bytes[8:][:int((^u32)(&bytes[0])^) * s.inner.size],
					allocator,
				)
			}
		case .Grid:
			take_grid(m, &s, stored(m, src), dst, allocator)
		case .Map:
			bytes := stored(m, src)
			if len(bytes) < 8 do continue
			count := int((^u32)(&bytes[0])^)
			info := s.type.variant.(^reflect.Type_Info_Map)
			raw := (^runtime.Raw_Map)(dst)
			raw.allocator = allocator
			key := make([]u8, info.key.size, allocator)
			value := make([]u8, info.value.size, allocator)
			values := align8(8 + count * s.key.size)
			for i in 0 ..< count {
				slice.zero(key)
				slice.zero(value)
				take(m, s.key, &bytes[8 + i * s.key.size], raw_data(key))
				take(m, s.inner, &bytes[values + i * s.inner.size], raw_data(value))
				hash := info.map_info.key_hasher(raw_data(key), runtime.map_seed(raw^))
				runtime.__dynamic_map_set(raw, info.map_info, hash, raw_data(key), raw_data(value))
			}
		case .Optional:
			if !(^bool)(moved(from, s.offset))^ do continue
			u := s.type.variant.(^reflect.Type_Info_Union)
			take(m, s.inner, src, dst)
			if u.tag_type != nil && u.tag_offset > 0 do set_integer(moved(dst, int(u.tag_offset)), u.tag_type.size, 1)
		case .Union:
			tag := int((^i32)(moved(from, s.offset))^)
			if tag <= 0 || tag > len(s.parts) do continue
			u := s.type.variant.(^reflect.Type_Info_Union)
			take(m, s.parts[tag - 1], moved(from, s.from + m.layout.types[s.extra].fields[tag].offset), dst)
			set_integer(moved(dst, int(u.tag_offset)), u.tag_type.size, i128(tag - 1 if u.no_nil else tag))
		}
	}
}

@(private)
take_list :: proc(m: ^Match, s: ^Step, bytes: []u8, allocator: mem.Allocator) -> runtime.Raw_Dynamic_Array {
	if len(bytes) == 0 || s.inner.size == 0 do return {allocator = allocator}
	n := len(bytes) / s.inner.size
	data, _ := mem.alloc(n * s.type.size, max(s.type.align, 8), allocator)
	for i in 0 ..< n do take(m, s.inner, &bytes[i * s.inner.size], moved(data, i * s.type.size))
	return {data = data, len = n, cap = n, allocator = allocator}
}

// Twelve numbers {dimensions, a cell's bytes, a chunk's cells as shifts [3], the size [3], chunks, 0, 0, 0}, and then
// each chunk: its position [3], 0, and its cells to 8 bytes. A cell of no chunk is zero
@(private)
take_grid :: proc(m: ^Match, s: ^Step, bytes: []u8, to: rawptr, allocator: mem.Allocator) {
	if len(bytes) < 48 do return
	head := (^[12]i32)(raw_data(bytes))^
	shift, size := [3]u32{u32(head[2]), u32(head[3]), u32(head[4])}, [3]int{int(head[5]), int(head[6]), int(head[7])}
	if s.count == 2 {
		(^[2]i32)(to)^ = {head[5], head[6]}
		size.z = 1
	} else {
		(^[3]i32)(to)^ = {head[5], head[6], head[7]}
	}
	cells := size.x * size.y * size.z
	open := head[5] == 0 || head[6] == 0 || s.count == 3 && head[7] == 0 // One axis is enough
	if !open && cells <= 0 || s.inner.size != int(head[1]) do return
	info := s.wide_type.variant.(^reflect.Type_Info_Map)
	raw := (^runtime.Raw_Map)(moved(to, s.extra))
	raw.allocator = allocator
	cell := make([]u8, s.type.size, allocator) // Of an open one
	data: rawptr
	if !open {
		data, _ = mem.alloc(cells * s.type.size, max(s.type.align, 8), allocator)
		(^runtime.Raw_Dynamic_Array)(moved(to, s.offset))^ = {
			data      = data,
			len       = cells,
			cap       = cells,
			allocator = allocator,
		}
	}
	side := [3]int{1 << shift.x, 1 << shift.y, 1 << shift.z}
	chunk := 16 + align8(side.x * side.y * side.z * s.inner.size)
	for c in 0 ..< int(head[8]) {
		from := 48 + c * chunk
		if from + chunk > len(bytes) do return
		place := (^[3]i32)(&bytes[from])^
		for z in 0 ..< side.z {
			for y in 0 ..< side.y {
				for x in 0 ..< side.x {
					at := [3]int{int(place.x) * side.x + x, int(place.y) * side.y + y, int(place.z) * side.z + z}
					if head[5] != 0 && (at.x < 0 || at.x >= int(head[5])) ||
					   head[6] != 0 && (at.y < 0 || at.y >= int(head[6])) ||
					   head[7] != 0 && (at.z < 0 || at.z >= int(head[7])) {
						continue
					}
					stands := &bytes[from + 16 + (x | y << shift.x | z << (shift.x + shift.y)) * s.inner.size]
					if open {
						slice.zero(cell)
						take(m, s.inner, stands, raw_data(cell))
						key := [3]i32{i32(at.x), i32(at.y), i32(at.z)} // Two of them for a Grid2
						if !slice.all_of(cell, 0) {
							runtime.__dynamic_map_set(
								raw,
								info.map_info,
								info.map_info.key_hasher(&key, runtime.map_seed(raw^)),
								&key,
								raw_data(cell),
							)
						}
						continue
					}
					take(m, s.inner, stands, moved(data, ((at.z * size.y + at.y) * size.x + at.x) * s.type.size))
				}
			}
		}
	}
}

// -------------------------------------------------------------------------------------- and from Odin's to the match's

@(private)
Outgoing :: struct {
	bytes: [dynamic]u8,
	texts: [dynamic][2]u32,
	text:  [dynamic]u8,
	m:     ^Match,
	unfit: string,
	sent:  bool,
}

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
unfit :: proc(m: ^Match, what: string) -> bool {
	if m.unfit == "" do return false
	problem(m, "%s: %s", what, m.unfit)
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
		src, dst := moved(from, s.to), moved(to, s.from)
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
			for i in 0 ..< s.count do give_value(o, s.inner, moved(src, i * s.type.size), moved(dst, i * s.inner.size))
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
				give_value(o, s.inner, moved(list.data, i * s.type.size), &bytes[head + i * s.inner.size])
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
			// In an order that only its keys decide: two maps with the same in them are the same bytes
			Entry :: struct {
				key, value: rawptr,
				says:       []u8,
			}
			entries := make([dynamic]Entry, 0, count, context.temp_allocator)
			it := 0
			for key, value in reflect.iterate_map(any_map, &it) {
				alone := Outgoing {
					m = o.m,
				}
				says := make([]u8, s.key.size, context.temp_allocator)
				give_value(&alone, s.key, key.data, raw_data(says))
				append(&entries, Entry {
					key.data,
					value.data,
					slice.concatenate([][]u8{alone.text[:], says}, context.temp_allocator),
				})
			}
			slice.sort_by(entries[:], proc(a, b: Entry) -> bool {return string(a.says) < string(b.says)})
			for e, i in entries {
				give_value(o, s.key, e.key, &bytes[8 + i * s.key.size])
				give_value(o, s.inner, e.value, &bytes[values + i * s.inner.size])
			}
			(^u32)(dst)^ = keep_bytes(o, bytes)
		case .Optional:
			if reflect.is_nil(any{src, s.type.id}) do continue
			(^bool)(moved(to, s.offset))^ = true
			give_value(o, s.inner, src, dst)
		case .Union:
			u := s.type.variant.(^reflect.Type_Info_Union)
			tag := int(raw_integer(moved(src, int(u.tag_offset)), u.tag_type.size, false)) + (1 if u.no_nil else 0)
			(^i32)(moved(to, s.offset))^ = i32(tag)
			if tag > 0 {
				give_value(o, s.parts[tag - 1], src, moved(to, s.from + o.m.layout.types[s.extra].fields[tag].offset))
			}
		}
	}
}

// Whether the match has a command by this name: a release has none that are marked `dev`
has_command :: proc(m: ^Match, name: string) -> bool {
	type := type_named(&m.layout, command_name(&m.layout, name))
	for c in m.layout.commands {
		if type >= 0 && c.type == type do return true
	}
	return false
}

// Whether the running build takes lines for `console`: one for development does, a release doesn't
has_console :: proc(m: ^Match) -> bool {return m.handle != nil && m.api.console != nil}

// Does what a line says, as someone would type it, and gives the answer: a `dev` command with its values, `give_gold
// 100`, or a tool of Cheetah's: `help`, `entities`, `inspect <row>`, `network`, `hash`, `calc`. For consoles, scripts
// and tests.
console :: proc(m: ^Match, line: string) -> (answer: string, ok: bool) {
	if !has_console(m) do return "a release has no console", false
	text := ask_console(m, line, .Submit)
	if text == "" do return
	return text[1:], text[0] != '!'
}

// What a console of one's own asks while a line is written. `line` is what's before the caret. The answer is there
// until the frame's end (context.temp_allocator).
ask_console :: proc(m: ^Match, line: string, mode: Console_Mode) -> string {
	if !has_console(m) do return ""
	line := line
	// Cheetah would read it until there
	if strings.contains_rune(line, 0) do return "!A line can't have a zero character in it"
	#partial switch mode {
	case .Open:
		m.entered_at = len(m.entered)
	case .Up, .Down:
		// As they were written, and not as the match had them
		m.entered_at = clamp(m.entered_at + (-1 if mode == .Up else 1), 0, len(m.entered))
		return strings.clone(m.entered[m.entered_at], context.temp_allocator) if m.entered_at < len(m.entered) else ""
	case .Submit:
		if said := strings.trim_space(line);
		   said != "" && (len(m.entered) == 0 || m.entered[len(m.entered) - 1] != said) {
			if len(m.entered) >= 100 {
				delete(m.entered[0], m.allocator)
				ordered_remove(&m.entered, 0)
			}
			append(&m.entered, strings.clone(said, m.allocator))
		}
		m.entered_at = len(m.entered)
	}
	// A command is called as it is in Odin or as it is in the match: `odd_names 1`, `bind F6 odd_names 1`, `help
	// odd_names`
	if mode == .Submit {
		words, whole := console_words(line)
		if !whole do return "!a quote is open: it needs another at its end"
		if len(words) > 0 {
			for tool in ([]string{"entities", "inspect", "network", "hash", "calc", "bind", "binds", "unbind"}) {
				if strings.equal_fold(words[0].says, tool) && typed_command(m, words[0].says) != "" {
					return fmt.tprintf(
						"!%s is a tool of the console's own, so the game's command %s can't be called here: give that another name",
						tool,
						words[0].says,
					)
				}
			}
		}
		at := 0
		if len(words) > 1 && strings.equal_fold(words[0].says, "help") do at = 1
		if len(words) > 2 && strings.equal_fold(words[0].says, "bind") do at = 2
		if len(words) > at {
			if name := typed_command(m, words[at].says); name != "" {
				written, why := name, ""
				if at != 1 {
					if written, why = as_the_match_has_it(m, name, line, words[at:]); why != "" {
						return fmt.tprintf("!%s", why)
					}
				}
				line = fmt.tprintf(
					"%s%s%s",
					line[:words[at].from],
					written,
					line[words[at].to if at == 1 else len(line):],
				)
			}
		}
	}
	return strings.clone_from_cstring(
		m.api.console(m.handle, strings.clone_to_cstring(line, context.temp_allocator), mode),
		context.temp_allocator,
	)
}

// A word of a line, as Cheetah has them apart: what's in quotes or in parentheses is one, and \" is a quote in it
@(private)
Word :: struct {
	from, to: int,
	says:     string,
}

@(private)
console_words :: proc(line: string) -> (all: []Word, whole: bool) {
	space :: proc(b: u8) -> bool {return b == ' ' || b >= 9 && b <= 13}
	words := make([dynamic]Word, context.temp_allocator)
	i := 0
	for {
		for i < len(line) && space(line[i]) do i += 1
		if i >= len(line) do return words[:], true
		says := make([dynamic]u8, context.temp_allocator)
		from, depth, quoted := i, 0, false
		for ; i < len(line) && (depth > 0 || quoted || !space(line[i])); i += 1 {
			switch {
			case line[i] == '"':
				quoted = !quoted
				continue
			case quoted:
			case line[i] == '(':
				depth += 1
			case line[i] == ')' && depth > 0:
				depth -= 1
			}
			if line[i] == '\\' && i + 1 < len(line) && (line[i + 1] == '"' || line[i + 1] == '\\') do i += 1
			append(&says, line[i])
		}
		append(&words, Word{from, i, string(says[:])})
		if quoted do return words[:], false
	}
}

// Which command of the match a typed name is, however its letters are: its name in Odin, in the match, or what's behind
// an underscore there. "" when it's none or could be several, which Cheetah says itself
@(private)
typed_command :: proc(m: ^Match, typed: string) -> (name: string) {
	s := &m.layout
	if strings.contains_rune(typed, '.') do return ""
	if own := command_name(s, typed); own in s.names.by_purr do return own
	for c in s.commands {
		if strings.equal_fold(c.name, typed) do return c.name
	}
	for odin, i in s.names.by_odin {
		if strings.equal_fold(odin, typed) {
			for c in s.commands {
				if c.name == s.names.types[i].purr do return c.name
			}
		}
	}
	for c in s.commands {
		for at := strings.index_byte(c.name, '_'); at >= 0 && at + 1 < len(c.name); at += 1 {
			if c.name[at] != '_' || !strings.equal_fold(c.name[at + 1:], typed) do continue
			if name != "" && name != c.name do return ""
			name = c.name
		}
	}
	return
}

// A typed command with its values as Cheetah's console takes them, or what's wrong with one: that knows an i8 as an int
// and would take any, and it has no unsigned numbers of 64 bits. words[0] is the command's name.
@(private)
as_the_match_has_it :: proc(m: ^Match, command, line: string, words: []Word) -> (written, why: string) {
	s := &m.layout
	at := type_named(s, command)
	i, known := s.names.by_purr[command]
	as_it_is := fmt.tprintf("%s%s", command, line[words[0].to:])
	if at < 0 || !known do return as_it_is, ""
	name, fields := s.names.types[i], s.types[at].fields
	given := words[1:]
	// One more at the end is the entity that it goes to
	target := len(given) == len(fields) + 1 && strings.has_prefix(given[len(given) - 1].says, "@")
	if len(given) - int(target) != len(fields) do return as_it_is, "" // Cheetah says so itself
	b := strings.builder_make(context.temp_allocator)
	strings.write_string(&b, command)
	each: for f, k in fields {
		own := f.name
		for odin, purr in name.fields {
			if purr == f.name do own = odin
		}
		element, word := name.types[own], given[k]
		low, high: i128
		size, shift: uint
		if !strings.contains_any(element, "[{(") do element = element[strings.last_index_byte(element, ':') + 1:]
		switch element {
		case "i8":
			low, high = i128(min(i8)), i128(max(i8))
		case "i16":
			low, high = i128(min(i16)), i128(max(i16))
		case "u16":
			high = i128(max(u16))
		case "u32":
			high = i128(max(u32))
		case "u8":
			high = i128(max(u8))
		case "u64", "uint":
			high, size = i128(max(u64)), 8
		case:
			if members := enum_members(element); members != nil {
				// By its name in Odin, and else however its letters are, if that's one alone. The match can have
				// another name for it
				typed := strings.trim_prefix(word.says, ".")
				value, found, several := "", false, false
				for member in members {
					if member[0] == typed {
						value, found = member[1], true
						break
					}
				}
				if !found {
					for member in members {
						if strings.equal_fold(member[0], typed) {
							several |= found && value != member[1]
							value, found = member[1], true
						}
					}
				}
				if several {
					return "", fmt.tprintf(
						"%s: more than one is called %s but for its letters' case. Write it as in Odin",
						own,
						typed,
					)
				}
				if n, _ := strconv.parse_i64(value); found {
					for e in s.enums {
						if e.name == f.type {
							for v, j in e.values {
								if v == n {
									fmt.sbprintf(&b, " %s", e.members[j])
									continue each
								}
							}
						}
					}
				}
				fmt.sbprintf(&b, " %s", line[word.from:word.to])
				continue
			}
			// A set, by Odin's number of what's in it: the first bit is its first value, and the match has each at its
			// value's place
			from := strings.index(element, "bit_set[")
			if from < 0 || strings.contains_any(element[:from], "[(") {
				fmt.sbprintf(&b, " %s", line[word.from:word.to])
				continue
			}
			inside := strings.split(element[from + len("bit_set["):len(element) - 1], ";", context.temp_allocator)
			first := 0
			if n := len(inside); n >= 3 {
				if l, is := strconv.parse_int(inside[n - 1], 10); is {
					if _, two := strconv.parse_int(inside[n - 2], 10); two do first, inside = l, inside[:n - 1]
				}
			}
			count, _ := strconv.parse_int(inside[len(inside) - 1], 10)
			high, size, shift = i128(1) << uint(max(count - first, 0)) - 1, uint(f.size), uint(first)
		}
		n, whole := strconv.parse_i128(word.says)
		if !whole do return "", fmt.tprintf("%s is a %s: write the number itself, not %s", own, element, word.says)
		if n < low || n > high {
			return "", fmt.tprintf("%s is a %s, from %d to %d: it can't be %s", own, element, low, high, word.says)
		}
		n <<= shift
		// The same bits, as the signed number that the match has
		switch size {
		case 4:
			n = i128(i32(u32(n)))
		case 8:
			n = i128(i64(u64(n)))
		}
		fmt.sbprintf(&b, " %d", n)
	}
	if target do fmt.sbprintf(&b, " %s", line[given[len(given) - 1].from:])
	return strings.to_string(b), ""
}

// `game.Suit:int{Clubs=0,Hearts=1}` as {"Clubs", "0"} …, or nil when it's no enum
@(private)
enum_members :: proc(type: string) -> [][2]string {
	open := strings.index_byte(type, '{')
	if open < 0 ||
	   !strings.has_suffix(type, "}") ||
	   strings.contains_any(type[:open], "[(") ||
	   !strings.contains(type[:open], ":") {
		return nil
	}
	result := make([dynamic][2]string, context.temp_allocator)
	for part in strings.split(type[open + 1:len(type) - 1], ",", context.temp_allocator) {
		if at := strings.last_index_byte(part, '='); at > 0 do append(&result, [2]string{part[:at], part[at + 1:]})
	}
	return result[:]
}

// Sends a command by its name, its values in a struct of the same fields: the game's generated `commands` package calls
// this with the right ones. False says why in the messages.
send_command :: proc(m: ^Match, name: string, value: $T, to := sim.NONE, loc := #caller_location) -> bool {
	b := bind(m, T, command_name(&m.layout, name))
	if !can_give(m, b, {.Command}, "send_command", loc) do return false
	value := value
	bytes := give_whole(m, b, &value)
	if unfit(m, fmt.tprintf("%s wasn't sent", name)) do return false
	if m.api.command(m.handle, u32(b.type), to.birth, to.lineage, raw_data(bytes), u32(len(bytes))) do return true
	problem(m, "%s %s", name, m.api.refused(m.handle))
	return false
}

// The input this machine's player sends from the next tick on, until it's set again. The simulation's @(sample)
// procedure starts from it.
set_input :: proc(m: ^Match, input: $T, loc := #caller_location) -> bool {
	b := bind(m, T)
	if !can_give(m, b, {.Input}, "set_input", loc) do return false
	input := input
	bytes := give_whole(m, b, &input)
	if unfit(m, "the input wasn't set") do return false
	if m.api.local_value(m.handle, u32(b.type), 0, 0, raw_data(bytes), u32(len(bytes))) do return true
	problem(m, "the input wasn't set: %s", m.api.refused(m.handle))
	return false
}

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
	now := bytes_of(m, b.type, -1 if of == sim.NONE else int(place_of(m, of) or_else NONE))
	if now == nil {
		problem(m, "%s wasn't written: the match has none there", type.name)
		return false
	}
	before: T
	take(m, b, raw_data(now), &before)
	// Each write is a change of the match's course, which lets the ticks after it go, so what can't be written is found
	// before the first, and what might be refused for its value goes first
	Write :: struct {
		field:    Field,
		new, was: []u8,
		order:    int,
	}
	writes := make([dynamic]Write, context.temp_allocator)
	bytes, _ := give(m, b, &value)
	if unfit(m, fmt.tprintf("%s wasn't written", type.name)) do return false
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
