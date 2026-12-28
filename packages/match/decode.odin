// Reads values of the match out of a frame's packet, by the steps of their type (steps.odin). The text, the lists and the
// maps in them stand in the match's arena until the next frame.
package match

import "base:intrinsics"
import "base:runtime"
import "core:mem"
import "core:reflect"
import "core:slice"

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
past :: proc(p: rawptr, by: int) -> rawptr {return rawptr(uintptr(p) + uintptr(by))}

// What a text or a list has beside the value, which keeps only its number there
@(private)
stored :: proc(p: ^Packet, from: rawptr) -> []u8 {
	n := (^u32)(from)^
	if n == 0 || int(n) > len(p.texts) do return nil
	entry := p.texts[n - 1]
	return p.text_bytes[entry[0]:][:entry[1]]
}

// Reads a value: `from` are the match's bytes in the packet, `to` is a zeroed value of Odin's type
@(private)
take :: proc(m: ^Match, p: ^Packet, b: ^Binding, from, to: rawptr) {
	allocator := mem.dynamic_arena_allocator(&m.arena)
	for &s in b.steps {
		src, dst := past(from, s.from), past(to, s.to)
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
			take(m, p, s.inner, src, dst)
		case .Array:
			for i in 0 ..< s.count do take(m, p, s.inner, past(src, i * s.inner.size), past(dst, i * s.type.size))
		case .Text:
			(^string)(dst)^ = string(stored(p, src))
		case .List:
			(^runtime.Raw_Dynamic_Array)(dst)^ = take_list(m, p, &s, stored(p, src), allocator)
		case .Set:
			bytes := stored(p, src)
			if len(bytes) >= 8 {
				(^runtime.Raw_Dynamic_Array)(dst)^ = take_list(
					m,
					p,
					&s,
					bytes[8:][:int((^u32)(&bytes[0])^) * s.inner.size],
					allocator,
				)
			}
		case .Grid:
			take_grid(m, p, &s, stored(p, src), dst, allocator)
		case .Map:
			bytes := stored(p, src)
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
				take(m, p, s.key, &bytes[8 + i * s.key.size], raw_data(key))
				take(m, p, s.inner, &bytes[values + i * s.inner.size], raw_data(value))
				hash := info.map_info.key_hasher(raw_data(key), runtime.map_seed(raw^))
				runtime.__dynamic_map_set(raw, info.map_info, hash, raw_data(key), raw_data(value))
			}
		case .Optional:
			if !(^bool)(past(from, s.offset))^ do continue
			u := s.type.variant.(^reflect.Type_Info_Union)
			take(m, p, s.inner, src, dst)
			if u.tag_type != nil && u.tag_offset > 0 do set_integer(past(dst, int(u.tag_offset)), u.tag_type.size, 1)
		case .Union:
			tag := int((^i32)(past(from, s.offset))^)
			if tag <= 0 || tag > len(s.parts) do continue
			u := s.type.variant.(^reflect.Type_Info_Union)
			take(m, p, s.parts[tag - 1], past(from, s.from + m.layout.types[s.extra].fields[tag].offset), dst)
			set_integer(past(dst, int(u.tag_offset)), u.tag_type.size, i128(tag - 1 if u.no_nil else tag))
		}
	}
}

@(private)
take_list :: proc(
	m: ^Match,
	p: ^Packet,
	s: ^Step,
	bytes: []u8,
	allocator: mem.Allocator,
) -> runtime.Raw_Dynamic_Array {
	if len(bytes) == 0 || s.inner.size == 0 do return {allocator = allocator}
	n := len(bytes) / s.inner.size
	data, _ := mem.alloc(n * s.type.size, max(s.type.align, 8), allocator)
	for i in 0 ..< n do take(m, p, s.inner, &bytes[i * s.inner.size], past(data, i * s.type.size))
	return {data = data, len = n, cap = n, allocator = allocator}
}

// Twelve numbers {dimensions, a cell's bytes, a chunk's cells as shifts [3], the size [3], chunks, 0, 0, 0}, and then
// each chunk: its position [3], 0, and its cells to 8 bytes. A cell of no chunk is zero
@(private)
take_grid :: proc(m: ^Match, p: ^Packet, s: ^Step, bytes: []u8, to: rawptr, allocator: mem.Allocator) {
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
	raw := (^runtime.Raw_Map)(past(to, s.extra))
	raw.allocator = allocator
	cell := make([]u8, s.type.size, allocator) // Of an open one
	data: rawptr
	if !open {
		data, _ = mem.alloc(cells * s.type.size, max(s.type.align, 8), allocator)
		(^runtime.Raw_Dynamic_Array)(past(to, s.offset))^ = {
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
						take(m, p, s.inner, stands, raw_data(cell))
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
					take(m, p, s.inner, stands, past(data, ((at.z * size.y + at.y) * size.x + at.x) * s.type.size))
				}
			}
		}
	}
}
