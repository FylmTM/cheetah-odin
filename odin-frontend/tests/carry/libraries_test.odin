package carry_test

import "core:dynlib"
import "core:mem"
import "core:strings"
import "core:testing"
import "cheetah:carry"
import "parts"

LIBRARIES :: #config(CARRY_LIBRARIES, ".build/carry")

// As it happens in `cheetah dev`: each build of a view is a library with a table of types of its own, and the program that
// carries its state has a third
@(test)
between_libraries :: proc(t: ^testing.T) {
	parts_of :: proc(t: ^testing.T, name: string) -> []parts.Part {
		library, ok := dynlib.load_library(strings.concatenate({LIBRARIES, "/", name, ".", dynlib.LIBRARY_FILE_EXTENSION}, context.temp_allocator))
		if !testing.expectf(t, ok, "%s: %s", name, dynlib.last_error()) do return nil
		address, found := dynlib.symbol_address(library, "carry_parts")
		if !testing.expect(t, found) do return nil
		return (parts.Parts)(address)()
	}
	context.allocator = context.temp_allocator // The states are left as they are
	before, after := parts_of(t, "old"), parts_of(t, "new")
	if !testing.expect(t, len(before) == 9 && len(after) == 9) do return
	for from, i in before {
		to := after[i]
		testing.expect_value(t, to.name, from.name)
		old, _ := mem.alloc(from.size, max(from.align, 16))
		new, _ := mem.alloc(to.size, max(to.align, 16))
		from.make(old)
		a, b := carry.Info(to.info), carry.Info(from.info)
		stuck, lost := carry.stuck(a, b), []string{}
		if stuck == "" do stuck, lost = carry.value(new, old, a, b)
		testing.expectf(t, len(lost) == 0, "%s: %v is lost", from.name, lost)
		if refused := strings.has_suffix(from.name, " in an arena"); refused {
			testing.expect_value(t, stuck, "m" if from.name[0] == 'm' else "items")
			continue
		}
		if !testing.expectf(t, stuck == "", "%s: %s is stuck", from.name, stuck) do continue
		mem.set(old, 0xDD, from.size) // Nothing leads there any more
		why := to.check(new)
		testing.expectf(t, why == "", "%s: %s", from.name, why)
	}
}
