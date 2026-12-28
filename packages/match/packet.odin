// The bytes of a frame, as Cheetah's `purr_embed_view` hands them over (purr/embed_game.h): a head, the entities, and then a
// section for each component, singleton, the events and the text. Nothing is copied: a `Packet` is a look into them, good
// until the next frame.
package match

import "cheetah:sim"
import "core:mem"
import "core:slice"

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
Packet_Head :: struct {
	magic, version:  u32,
	game_hash:       u64,
	_, flags:        u32, // The first bit: there is a match
	tick, verified:  u32,
	alpha:           f32,
	entities:        u32,
	sections, stamp: u32,
}

#assert(size_of(Packet_Head) == 48)

@(private)
PACKET_MAGIC :: 0x56444954
@(private)
PACKET_VERSION :: 6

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

// In the section EVENTS, and the event's value after it
@(private)
Event_Head :: struct {
	size, type: u32, // The size is with the head and up to the next
	heard:      bit_set[Hearing;u32],
	tick:       u32,
	to:         sim.Entity,
	_:          u64,
}

#assert(size_of(Event_Head) == 40)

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
	if data == nil || size < size_of(Packet_Head) do return
	p.bytes = data[:size]
	head := at(p, 0, Packet_Head)
	if head.magic != PACKET_MAGIC || head.version != PACKET_VERSION {
		p^ = {}
		problem(m, "the match's frame isn't one this program reads: they are of different versions of Cheetah")
		return
	}
	p.game_hash = head.game_hash
	p.in_match = head.flags & 1 != 0
	p.tick, p.verified_tick, p.alpha = int(head.tick), int(head.verified), head.alpha
	if head.entities > 0 {
		p.entities = slice.from_ptr(at(p, size_of(Packet_Head), Entity_Row), int(head.entities))
	}
	p.sections = int(head.sections)
	if s, body, ok := find_section(p, STRINGS, -1); ok && s.count > 0 {
		p.texts = slice.from_ptr(cast([^][2]u32)&p.bytes[body], int(s.count))
		p.text_bytes = p.bytes[body + 8 * int(s.count):][:int(s.bytes) - 8 * int(s.count)]
	}
}

@(private)
find_section :: proc(p: ^Packet, kind: u32, type: int) -> (s: ^Section, body: int, ok: bool) {
	offset := size_of(Packet_Head) + size_of(Entity_Row) * len(p.entities)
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
	if len(p.bytes) < size_of(Packet_Head) do return nil
	out := slice.clone(p.bytes, allocator)
	(^Packet_Head)(raw_data(out)).stamp = 0
	offset := size_of(Packet_Head) + size_of(Entity_Row) * len(p.entities)
	for _ in 0 ..< p.sections {
		offset = align8(offset)
		s := (^Section)(&out[offset])
		s.stamp = 0
		offset += size_of(Section) + int(s.bytes)
	}
	return out
}
