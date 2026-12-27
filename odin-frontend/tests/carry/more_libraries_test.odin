package carry_test

import "core:dynlib"
import "core:mem"
import "core:strings"
import "core:testing"
import "cheetah:carry"
import "parts"

// The old and new builds can define the same package and type name with different fields.
@(test)
case_union_changed_twin :: proc(t: ^testing.T) {
	load :: proc(t: ^testing.T, name: string) -> []parts.Part {
		path := strings.concatenate({LIBRARIES, "/", name, ".", dynlib.LIBRARY_FILE_EXTENSION}, context.temp_allocator)
		lib, ok := dynlib.load_library(path)
		if !testing.expect(t, ok) do return nil
		addr, found := dynlib.symbol_address(lib, "case_parts")
		if !testing.expect(t, found) do return nil
		return (parts.Parts)(addr)()
	}
	context.allocator = context.temp_allocator
	old, new := load(t,"old"), load(t,"new")
	if !testing.expect(t, len(old) == 1 && len(new) == 1) do return
	a, b := old[0], new[0]
	src, _ := mem.alloc(a.size, max(a.align,16))
	dest, _ := mem.alloc(b.size, max(b.align,16))
	a.make(src)
	to, from := carry.Info(b.info), carry.Info(a.info)
	if !testing.expect_value(t, carry.stuck(to,from), "") do return
	at, lost := carry.value(dest,src,to,from)
	testing.expect_value(t, at, "")
	testing.expect_value(t, len(lost), 0)
	got := b.check(dest)
	testing.expectf(t, got == "", "expected %s, got %s", "carry_library.Piece{7,false}", got)
}
