// Compares what two builds of the arena tell the world about themselves: the numbers and layouts of what is sent, the layouts
// of what is kept, and the order the systems run in. Names count without their style: PlaceEnemies is place_enemies.
//   wire <build> <build>, each a folder `purr unity` wrote
package wire

import "core:encoding/json"
import "core:fmt"
import "core:os"
import "core:strings"

main :: proc() {
	context.allocator = context.temp_allocator
	a, b := describe(os.args[1]), describe(os.args[2])
	fine := len(a) == len(b)
	for line, i in a do if i >= len(b) || b[i] != line {
		fmt.printfln("%s\n  %s\n%s\n  %s", os.args[1], line, os.args[2], b[i] if i < len(b) else "(nothing)")
		fine = false
		break
	}
	if !fine do os.exit(1)
	fmt.printfln("the same on the wire, in the world and in the schedule: %d lines", len(a))
}

describe :: proc(folder: string) -> []string {
	lines := make([dynamic]string)
	schema := read(folder, "schema.json")
	types := schema["types"].(json.Array)
	append(&lines, fmt.tprintf("tick rate %v", schema["tickRate"]))
	for kind in ([]string{"components", "inputs", "commands", "events", "singletons"}) {
		for entry, i in schema[kind].(json.Array) {
			at := entry.(json.Object)["type"].(json.Float) if is_object(entry) else entry.(json.Float)
			own := entry.(json.Object)["name"].(json.String) if is_object(entry) else ""
			append(&lines, fmt.tprintf("%s %d %s %s", kind, i, plain(own), layout(types, int(at))))
		}
	}
	for e in schema["enums"].(json.Array) {
		enum_ := e.(json.Object)
		if name := plain(enum_["name"].(json.String)); name == "gemsize" || name == "upgrade" do continue // The port has names for these, and the original has numbers
		append(&lines, fmt.tprintf("enum %s, %v bytes: %v %v", plain(enum_["name"].(json.String)), enum_["size"], plain(fmt.tprint(enum_["members"])), enum_["values"]))
	}
	// The numbers in a packet, which C code gets by name
	header, _ := os.read_entire_file(fmt.tprintf("%s/gen/game.h", folder), context.allocator)
	rest := string(header)
	for line in strings.split_lines_iterator(&rest) {
		// ...and which components a view draws corrected (their position)
		if at := strings.index(line, " // "); strings.contains(line, "purr_attached purr_corrections_") { append(&lines, plain(strings.trim_space(line[:at] if at >= 0 else line))); continue }
		if strings.has_prefix(line, "#define PURR_COMMAND_ID_") || strings.has_prefix(line, "#define PURR_EVENT_ID_") do append(&lines, plain(line))
	}
	for line, i in read(folder, "schedule.json")["lines"].(json.Array) {
		if i == 0 do continue // The game's name
		text: strings.Builder
		for span in line.(json.Object)["spans"].(json.Array) do strings.write_string(&text, span.(json.Object)["text"].(json.String))
		s := strings.to_string(text)
		if strings.has_prefix(s, "Loops that skip rows") do break // How fast each finds its rows, not what it does
		if at := strings.index(s, "   <- hint"); at >= 0 do s = s[:at]
		// Where it is in the source, with some advice about it
		if strings.contains(s, "on one thread: ") do for advice in ([]string{" (", ": if it only", ": through"}) {
			if at := strings.index(s, advice); at >= 0 do s = s[:at]
		}
		append(&lines, plain(s))
	}
	return lines[:]
}

is_object :: proc(v: json.Value) -> bool { _, is := v.(json.Object); return is }

read :: proc(folder, name: string) -> json.Object {
	data, err := os.read_entire_file(fmt.tprintf("%s/%s", folder, name), context.allocator)
	if err != nil { fmt.eprintfln("%s/%s can't be read: %v", folder, name, err); os.exit(2) }
	value, wrong := json.parse(data)
	if wrong != nil { fmt.eprintfln("%s/%s isn't JSON: %v", folder, name, wrong); os.exit(2) }
	return value.(json.Object)
}

layout :: proc(types: json.Array, at: int) -> string {
	b: strings.Builder
	type := types[at].(json.Object)
	fmt.sbprintf(&b, "%s, %v bytes:", plain(type["name"].(json.String)), type["size"])
	for f in type["fields"].(json.Array) {
		field := f.(json.Object)
		type := field["type"].(json.String)
		if field["kind"].(json.String) == "enum" && plain(type) == "gemsize" do type = "int"
		fmt.sbprintf(&b, " %s %s %v at %v;", plain(field["name"].(json.String)), plain(type), field["size"], field["offset"])
	}
	return strings.to_string(b)
}

plain :: proc(s: string) -> string { // PlaceEnemies, placeEnemies, place_enemies and Place_Enemies are all placeenemies
	without, _ := strings.remove_all(s, "_")
	return strings.to_lower(without)
}
