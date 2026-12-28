// Whether this program has a library loaded, as Windows says it.
package match

import win32 "core:sys/windows"

@(private)
is_loaded :: proc(path: string) -> bool {
	full: [win32.MAX_PATH_WIDE]u16
	name := win32.utf8_to_wstring(path, context.temp_allocator)
	// With slashes, or from the current folder, Windows finds none
	if n := win32.GetFullPathNameW(name, len(full), cstring16(&full[0]), nil); n == 0 || n >= len(full) do return false
	return win32.GetModuleHandleW(cstring16(&full[0])) != nil
}
