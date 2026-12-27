package sim

import "base:runtime"
import "core:fmt"
import "core:strings"
import "core:unicode/utf8"

// Text in a match is counted in characters, where Odin's `len` counts bytes: `len(text)` is refused in a simulation.
@(purr="{0}.length")
char_count :: proc(text: string) -> i32 { return i32(utf8.rune_count_in_string(text)) }

// Its character at `index`, counted in characters. 0 past the end.
@(purr="{0}[{1}]")
char_at :: proc(text: string, index: i32) -> rune {
	i: i32
	for r in text { if i == index do return r; i += 1 }
	return 0
}

@(purr="{0}.Contains({1})")
contains :: proc(text, part: string) -> bool { return strings.contains(text, part) }
@(purr="{0}.StartsWith({1})")
starts_with :: proc(text, part: string) -> bool { return strings.has_prefix(text, part) }
@(purr="{0}.EndsWith({1})")
ends_with :: proc(text, part: string) -> bool { return strings.has_suffix(text, part) }
// In characters, or -1.
@(purr="{0}.IndexOf({1})")
index_of :: proc(text, part: string) -> i32 {
	at := strings.index(text, part)
	return -1 if at < 0 else i32(utf8.rune_count_in_string(text[:at]))
}
// `count` characters from `start`, or what there is of them.
@(purr="{0}.Substring({1}, {2})")
substring :: proc(text: string, start, count: i32) -> string {
	from, to, i := len(text), len(text), i64(0)
	first := i64(start) if start > 0 else 0
	past := first + (i64(count) if count > 0 else 0)
	for _, at in text {
		if i == first do from = at
		if i == past { to = at; break }
		i += 1
	}
	return text[from:to]
}
@(purr="{0}.Replace({1}, {2})")
replace :: proc(text, old, new: string) -> string {
	if old == "" do return text
	result, _ := strings.replace_all(text, old, new, context.temp_allocator)
	return result
}
@(purr="{0}.ToUpper()")
to_upper :: proc(text: string) -> string { return ascii(text, 'a', -32) }
@(purr="{0}.ToLower()")
to_lower :: proc(text: string) -> string { return ascii(text, 'A', 32) }

@(private)
ascii :: proc(text: string, from: byte, by: int) -> string {
	b := make([]byte, len(text), context.temp_allocator)
	for i in 0 ..< len(text) do b[i] = byte(int(text[i]) + by) if text[i] >= from && text[i] < from + 26 else text[i]
	return string(b)
}

// The pieces between each `by`: all of it, when it isn't there.
@(purr="{0}.Split({1})")
split :: proc(text, by: string) -> [dynamic]string {
	pieces := make([dynamic]string)
	if by == "" { append(&pieces, text); return pieces }
	rest := text
	for {
		at := strings.index(rest, by)
		if at < 0 do break
		append(&pieces, rest[:at])
		rest = rest[at + len(by):]
	}
	append(&pieces, rest)
	return pieces
}
@(purr="{0}.Trim()")
trim :: proc(text: string) -> string { return strings.trim(text, " \t\n\r") }

// Its bytes as UTF-8, for sim.save, and the text that bytes are: nil when they aren't UTF-8.
@(purr="{0}.ToBytes()")
to_bytes :: proc(text: string) -> [dynamic]u8 { bytes := make([dynamic]u8); append(&bytes, text); return bytes }
@(purr="string.FromBytes({0})")
from_bytes :: proc(bytes: [dynamic]u8) -> Maybe(string) {
	if !utf8.valid_string(string(bytes[:])) do return nil
	return strings.clone(string(bytes[:]))
}

// The number a whole text is: digits with a `-` before them, and for the f32 and the f64 a point and an exponent too. Nothing
// else: no spaces, no `+`, no hex. A number too large for the type isn't one, and a float is the nearest there is.
@(purr="int.TryParse({0}, out {r0})")
parse_i32 :: proc(text: string) -> (value: i32, ok: bool) { ok = cheetah_parse_int(raw_data(text), i32(len(text)), &value); return }
@(purr="long.TryParse({0}, out {r0})")
parse_i64 :: proc(text: string) -> (value: i64, ok: bool) { ok = cheetah_parse_long(raw_data(text), i32(len(text)), &value); return }
@(purr="float.TryParse({0}, out {r0})")
parse_f32 :: proc(text: string) -> (value: f32, ok: bool) { ok = cheetah_parse_float(raw_data(text), i32(len(text)), &value); return }
@(purr="double.TryParse({0}, out {r0})")
parse_f64 :: proc(text: string) -> (value: f64, ok: bool) { ok = cheetah_parse_double(raw_data(text), i32(len(text)), &value); return }

// JSON of a plain struct, a list, a sim.Set or a map, and back: nil when the text isn't JSON, or isn't of that type. A field is
// called what it's called here, or what its tag says: `max_players: i32 `purr:"json=maxPlayers"``. Those the JSON doesn't have
// are zeros, and what it has besides is passed over; a `[3]i32` or another vector wants exactly its numbers. Enums are written by
// name, and a Maybe of nothing isn't. It's for a match's own files and for what
// comes from elsewhere: tools have core:encoding/json.
read_json :: proc{read_json_text, read_json_bytes}
@(purr="Json.Read<{T}>({0})", simulation)
read_json_text :: proc(text: string, $T: typeid) -> Maybe(T) { only_in_a_match() }
@(purr="Json.Read<{T}>({0})", simulation)
read_json_bytes :: proc(bytes: [dynamic]u8, $T: typeid) -> Maybe(T) { only_in_a_match() }
@(purr="Json.Write({0})", simulation)
write_json :: proc(value: $T) -> string { only_in_a_match() }

// Text from values: `%v`, `%d` with a width and zeros, `%.2f`, `%s`, `%x`, `%X`, `%c`, `%t`. The simulation takes no other
// verbs, and the format has to be written there. It isn't fmt's: a match writes numbers its own way (half a last decimal
// rounds away from zero, and nothing is written as -0.00), and native code gets the same text from the same engine.
@(purr="format")
format :: proc(format: string, args: ..any) -> string {
	b := strings.builder_make(context.temp_allocator)
	next := 0
	for i := 0; i < len(format); i += 1 {
		if format[i] != '%' { strings.write_byte(&b, format[i]); continue }
		i += 1
		if i < len(format) && format[i] == '%' { strings.write_byte(&b, '%'); continue }
		width, precision := 0, -1
		for i < len(format) && format[i] >= '0' && format[i] <= '9' { width = width * 10 + int(format[i] - '0'); i += 1 }
		if i < len(format) && format[i] == '.' {
			i += 1
			precision = 0
			for i < len(format) && format[i] >= '0' && format[i] <= '9' { precision = precision * 10 + int(format[i] - '0'); i += 1 }
		}
		assert(i < len(format) && next < len(args), "the format asks for more than it's given")
		write(&b, args[next], format[i], width, precision)
		next += 1
	}
	assert(next == len(args), "the format doesn't write everything it's given")
	return strings.to_string(b)
}

@(private)
write :: proc(b: ^strings.Builder, value: any, verb: byte, width, precision: int) {
	style :: proc(letter: byte, digits: int) -> i32 { return i32(letter) << 8 | i32(digits) }
	whole: i32 // How a whole number is written
	switch {
	case verb == 'x' || verb == 'X': whole = style(verb, width)
	case width > 0: whole = style('D', width)
	}
	decimals: i32
	if verb == 'f' || precision >= 0 do decimals = style('F', precision if precision >= 0 else 3)
	buffer: [512]byte
	n: i32
	small: i32
	large: i64
	wide := false
	base := any{value.data, runtime.typeid_base(value.id)}
	switch &v in base {
	case i8: small = i32(v)
	case u8: small = i32(v)
	case i16: small = i32(v)
	case u16: small = i32(v)
	case i32: small = v
	case u32: large = i64(v); wide = true
	case i64: large = v; wide = true
	case int: large = i64(v); wide = true
	case f32:
		n = cheetah_write_float(&v, decimals, &buffer)
		strings.write_bytes(b, buffer[:n])
		return
	case f64:
		n = cheetah_write_double(&v, decimals, &buffer)
		strings.write_bytes(b, buffer[:n])
		return
	case: fmt.sbprint(b, value); return
	}
	n = cheetah_write_long(&large, whole, &buffer) if wide else cheetah_write_int(&small, whole, &buffer)
	strings.write_bytes(b, buffer[:n])
}

foreign import native {"../../../.build/native/cheetah_native.o", "../../../.build/native/__cos.o", "../../../.build/native/__rem_pio2.o", "../../../.build/native/__rem_pio2_large.o", "../../../.build/native/__sin.o", "../../../.build/native/__tan.o", "../../../.build/native/acos.o", "../../../.build/native/asin.o", "../../../.build/native/atan.o", "../../../.build/native/atan2.o", "../../../.build/native/cos.o", "../../../.build/native/exp.o", "../../../.build/native/exp2.o", "../../../.build/native/log.o", "../../../.build/native/log10.o", "../../../.build/native/log2.o", "../../../.build/native/pow.o", "../../../.build/native/scalbn.o", "../../../.build/native/sin.o", "../../../.build/native/tan.o"}

@(private, default_calling_convention="c")
foreign native {
	cheetah_write_int    :: proc(v: ^i32, format: i32, to: ^[512]byte) -> i32 ---
	cheetah_write_long   :: proc(v: ^i64, format: i32, to: ^[512]byte) -> i32 ---
	cheetah_write_float  :: proc(v: ^f32, format: i32, to: ^[512]byte) -> i32 ---
	cheetah_write_double :: proc(v: ^f64, format: i32, to: ^[512]byte) -> i32 ---
	cheetah_parse_int    :: proc(text: [^]u8, size: i32, v: ^i32) -> bool ---
	cheetah_parse_long   :: proc(text: [^]u8, size: i32, v: ^i64) -> bool ---
	cheetah_parse_float  :: proc(text: [^]u8, size: i32, v: ^f32) -> bool ---
	cheetah_parse_double :: proc(text: [^]u8, size: i32, v: ^f64) -> bool ---
}
