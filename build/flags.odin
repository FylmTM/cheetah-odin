// The flags that Odin needs for code that uses the rules or cheetah:match.
package build

import "../compiler"
import "core:fmt"

// What every call of Odin needs for a package that has to do with the rules: check, build, run or test
odin_flags :: proc(r: Rules) -> []string {
	flags := make([dynamic]string)
	append(
		&flags,
		fmt.aprintf("-collection:cheetah=%s/packages", r.home),
		fmt.aprintf("-collection:gen=%s", generated(r)),
	)
	for name, path in r.collections do append(&flags, fmt.aprintf("-collection:%s=%s", name, path))
	append(&flags, fmt.aprintf("-custom-attribute:%s", compiler.attribute_words())) // Odin refuses those it doesn't know
	append(&flags, "-integer-division-by-zero:zero") // As a match divides
	return flags[:]
}

// Beside those, what a program needs that runs a match. Cheetah's library asks Windows for files in the machine's own
// code page, so without this no match would start from a folder with other letters in its name, such as that of a user
program_flags :: proc(r: Rules) -> []string {
	flags := make([dynamic]string)
	when ODIN_OS == .Windows do append(&flags, fmt.aprintf("-resource:%s/packages/native/utf8.rc", r.home))
	return flags[:]
}
