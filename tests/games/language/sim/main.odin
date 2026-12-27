// Runs every case below in a match. native/main.odin runs the same ones as an ordinary program: the lines have to match.
package language

import "cheetah:sim"

@(settings) SETTINGS :: sim.Settings{title = "Language", tick_rate = 60}
@(scene) Main :: struct {}

Out :: struct { lines: [dynamic]string, part: string }

@(on)
run :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	out: Out
	run_all(&out)
	for line in out.lines do sim.print(line)
}

run_all :: proc(out: ^Out) {
	out.part = "numbers";  numbers(out)
	out.part = "vectors";  vectors(out)
	out.part = "control";  control(out)
	out.part = "lists";    lists(out)
	out.part = "maps";     maps(out)
	out.part = "structs";  structs(out)
	out.part = "unions";   unions(out)
	out.part = "generics"; generics(out)
	out.part = "calls";    calls(out)
	out.part = "text";     text(out)
	out.part = "maths";    maths(out)
	out.part = "sets";     sets(out)
	out.part = "order";    order(out)
	out.part = "storage";  storage(out)
	out.part = "paths";    paths(out)
	out.part = "choices";  choices(out)
	out.part = "sizes";    sizes(out)
	out.part = "records";  records(out)
	out.part = "scopes";   scopes(out)
	out.part = "literals"; literals(out)
	out.part = "again";    again(out); nothing_yet(out)
	out.part = "overloads"; overloads(out)
	out.part = "finer";    finer(out)
	out.part = "places";   matrix_places(out); rest_of_it(out); kept_places(out); held(out); long_switches(out)
	out.part = "rvorder"; rvorder(out)
	out.part = "rvplaces"; rvplaces(out)
	out.part = "rvswitch"; rvswitch(out)
	out.part = "rvresults"; rvresults(out)
	out.part = "rvcopies"; rvcopies(out)
	out.part = "rvmath"; rvmath(out)
	out.part = "uneven"; uneven(out)
	out.part = "gapped"; gapped(out)
	out.part = "zeros"; zeros(out)
}

say :: proc{say_i32, say_i64, say_bool, say_f32, say_f64, say_text, say_v2, say_v3, say_i32s, say_u64, say_int, say_u8, say_u32, say_u16, say_i8, say_i16, say_rune}
say_text :: proc(out: ^Out, name, value: string) { append(&out.lines, sim.format("%s.%s = %s", out.part, name, value)) }
say_i32 :: proc(out: ^Out, name: string, value: i32) { say_text(out, name, sim.format("%d", value)) }
say_i64 :: proc(out: ^Out, name: string, value: i64) { say_text(out, name, sim.format("%d", value)) }
say_int :: proc(out: ^Out, name: string, value: int) { say_text(out, name, sim.format("%d", value)) }
say_u8 :: proc(out: ^Out, name: string, value: u8) { say_text(out, name, sim.format("%d", value)) }
say_u16 :: proc(out: ^Out, name: string, value: u16) { say_text(out, name, sim.format("%d", value)) }
say_i8 :: proc(out: ^Out, name: string, value: i8) { say_text(out, name, sim.format("%d", value)) }
say_i16 :: proc(out: ^Out, name: string, value: i16) { say_text(out, name, sim.format("%d", value)) }
say_u32 :: proc(out: ^Out, name: string, value: u32) { say_text(out, name, sim.format("%d", value)) }
say_rune :: proc(out: ^Out, name: string, value: rune) { say_text(out, name, sim.format("%c", value)) }
say_u64 :: proc(out: ^Out, name: string, value: u64) { say_text(out, name, sim.format("%d %d", i64(value >> 32), i64(value & 0xffffffff))) }
say_bool :: proc(out: ^Out, name: string, value: bool) { say_text(out, name, "yes" if value else "no") }
say_f32 :: proc(out: ^Out, name: string, value: f32) { say_text(out, name, sim.format("%08x", transmute(i32)value)) }
say_f64 :: proc(out: ^Out, name: string, value: f64) {
	// All of its bits: the power of two and the digits after it
	v, power := abs(value), 0
	if !(v > 0) || v > 1.7976931348623157e308 { say_text(out, name, sim.format("%08x", transmute(i32)f32(value))); return }
	for v >= 2 { v /= 2; power += 1 }
	for v < 1 { v *= 2; power -= 1 }
	say_text(out, name, sim.format("%s%d*2^%d", "-" if value < 0 else "", i64(v*4503599627370496), power))
}
say_v2 :: proc(out: ^Out, name: string, value: [2]f32) { say_text(out, name, sim.format("%08x %08x", transmute(i32)value.x, transmute(i32)value.y)) }
say_v3 :: proc(out: ^Out, name: string, value: [3]f32) { say_text(out, name, sim.format("%08x %08x %08x", transmute(i32)value.x, transmute(i32)value.y, transmute(i32)value.z)) }
say_i32s :: proc(out: ^Out, name: string, values: []i32) {
	n: i64 = 17
	for v in values do n = n * 31 + i64(v)
	say_text(out, name, sim.format("%d of them, %d", len(values), n))
}
