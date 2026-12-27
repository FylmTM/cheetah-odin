// What the test asks of each library: states to make in one build and to look at in the next
package carry_parts

Part :: struct {
	name:  string,
	info:  rawptr, // Its ^Type_Info, in the library's own table
	size, align: int,
	make:  proc(p: rawptr),
	check: proc(p: rawptr) -> string, // What's wrong with it, or ""
}
Parts :: proc() -> []Part

part :: proc(name: string, $T: typeid, make: proc(s: ^T), check: proc(s: ^T) -> string) -> Part {
	return {name, type_info_of(T), size_of(T), align_of(T), auto_cast make, auto_cast check}
}
