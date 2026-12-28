// What `cheetah bind` calls things in Odin: Ray_Hit for RayHit, cast_all for castAll, and nothing by a word of Odin's own.
package build

import "core:fmt"
import "core:slice"
import "core:strings"

// RayHit -> Ray_Hit
@(private)
ada :: proc(name: string) -> string {
	b: strings.Builder
	for i in 0 ..< len(name) {
		c := name[i]
		upper := c >= 'A' && c <= 'Z'
		if i > 0 && upper && name[i - 1] != '_' {
			before := name[i - 1]
			next_lower := i + 1 < len(name) && name[i + 1] >= 'a' && name[i + 1] <= 'z'
			if before >= 'a' && before <= 'z' || next_lower && !(before >= '0' && before <= '9') {
				strings.write_byte(&b, '_')
			}
		}
		strings.write_byte(&b, c - 32 if i == 0 && c >= 'a' && c <= 'z' else c)
	}
	return strings.to_string(b)
}

// castAll -> cast_all
@(private)
odin_name :: proc(name: string) -> string {
	text := strings.to_lower(ada(name))
	text, _ = strings.replace_all(text, "-", "_")
	if slice.contains(ODIN_WORDS, text) do return fmt.aprintf("%s_", text)
	if text != "" && text[0] >= '0' && text[0] <= '9' do return fmt.aprintf("package_%s", text)
	return text
}

@(private = "file")
ODIN_WORDS :: []string {
	"asm",
	"auto_cast",
	"bit_field",
	"bit_set",
	"break",
	"case",
	"cast",
	"context",
	"continue",
	"defer",
	"distinct",
	"do",
	"dynamic",
	"else",
	"enum",
	"fallthrough",
	"false",
	"for",
	"foreign",
	"if",
	"import",
	"in",
	"map",
	"matrix",
	"nil",
	"not_in",
	"or_break",
	"or_continue",
	"or_else",
	"or_return",
	"package",
	"proc",
	"return",
	"struct",
	"switch",
	"transmute",
	"true",
	"typeid",
	"union",
	"using",
	"when",
	"where",
}

@(private)
constant_name :: proc(name: string) -> string {return strings.to_upper(ada(name))}

// `box2d.Body` begins with what `box2d.BODY` says
@(private)
initial_name :: proc(name: string) -> string {
	return strings.to_upper(name) if strings.to_upper(name) != name else fmt.aprintf("%s_START", name)
}
