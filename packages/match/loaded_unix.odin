#+build linux, darwin
// Whether this program has a library loaded, as macOS and Linux say it.
package match

import "core:c"
import "core:strings"
import "core:sys/posix"

@(private)
is_loaded :: proc(path: string) -> bool {
	NOLOAD :: 0x10 when ODIN_OS == .Darwin else 0x4 // RTLD_NOLOAD, which core:sys/posix lacks
	flags := transmute(posix.RTLD_Flags)(transmute(c.int)posix.RTLD_Flags{.NOW} | NOLOAD)
	library := posix.dlopen(strings.clone_to_cstring(path, context.temp_allocator), flags)
	if library == nil do return false
	posix.dlclose(library) // It counts who has it, and this was one more
	return true
}
