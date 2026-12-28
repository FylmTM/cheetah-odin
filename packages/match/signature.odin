// Types as text, the way names-*.json has them. The tool writes the text of each field's type when it builds the game, and a
// program that shows the match writes it of its own types: where the two differ, they are of different sources.
package match

import "core:fmt"
import "core:reflect"
import "core:strings"

// A type as the translator writes it in names-*.json. What's in a struct isn't in it: that has its own entry there.
@(private)
signature :: proc(type: ^reflect.Type_Info) -> string {
	list :: proc(types: []^reflect.Type_Info, between: string) -> string {
		parts := make([]string, len(types), context.temp_allocator)
		for p, i in types do parts[i] = signature(p)
		return strings.join(parts, between, context.temp_allocator)
	}
	name := ""
	if n, is := type.variant.(^reflect.Type_Info_Named); is {
		name = n.name
		at := strings.index_byte(name, '(')
		// A generic one is what it was made with
		if s, is_struct := reflect.type_info_base(type).variant.(^reflect.Type_Info_Struct); at >= 0 && is_struct {
			return fmt.tprintf("%s.%s{{%s}}", n.pkg, name, list(s.types[:s.field_count], ","))
		}
		if at >= 0 do name = name[:at]
		if name == "Maybe" {
			if u, one := reflect.type_info_base(type).variant.(^reflect.Type_Info_Union); one && len(u.variants) == 1 {
				return fmt.tprintf("Maybe(%s)", signature(u.variants[0]))
			}
		}
		name = fmt.tprintf("%s.%s", n.pkg, name)
	}
	base := reflect.type_info_base(type)
	text := "?"
	#partial switch t in base.variant {
	case ^reflect.Type_Info_Struct:
		return name if name != "" else "struct"
	case ^reflect.Type_Info_Enum:
		parts := make([]string, len(t.names), context.temp_allocator)
		for n, i in t.names do parts[i] = fmt.tprintf("%s=%d", n, i64(t.values[i]))
		return fmt.tprintf("%s:%s{{%s}}", name, signature(t.base), strings.join(parts, ",", context.temp_allocator))
	case ^reflect.Type_Info_Union:
		return fmt.tprintf("%s{{%s}}", name, list(t.variants, "|"))
	case ^reflect.Type_Info_Bit_Set:
		text = fmt.tprintf(
			"bit_set[%s;%d%s]",
			signature(t.elem),
			t.upper + 1,
			fmt.tprintf(";%d", t.lower) if t.lower != 0 else "",
		)
	case ^reflect.Type_Info_Array:
		text = fmt.tprintf("[%d]%s", t.count, signature(t.elem))
	case ^reflect.Type_Info_Enumerated_Array:
		text = fmt.tprintf("[%s]%s", signature(t.index), signature(t.elem))
	case ^reflect.Type_Info_Dynamic_Array:
		text = fmt.tprintf("[dynamic]%s", signature(t.elem))
	case ^reflect.Type_Info_Slice:
		text = fmt.tprintf("[]%s", signature(t.elem))
	case ^reflect.Type_Info_Map:
		text = fmt.tprintf("map[%s]%s", signature(t.key), signature(t.value))
	case ^reflect.Type_Info_Matrix:
		text = fmt.tprintf("matrix[%d,%d]%s", t.row_count, t.column_count, signature(t.elem))
	case:
		text = fmt.tprint(base.id)
	}
	return fmt.tprintf("%s:%s", name, text) if name != "" else text
}
