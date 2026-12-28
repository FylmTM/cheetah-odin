// Builds the C that native Odin code links: Cheetah's own math and random numbers, which give the same bits there as in
// a match.
package build

import "core:fmt"
import "core:os"
import "core:slice"
import "core:strings"

// Compiles Cheetah's own C, which native code that imports cheetah:sim links with (packages/native). It's the same for
// every game, so it goes into cheetah-odin's own .out, where packages/sim/native.odin has it from. It's only made
// again when Cheetah's or our sources change. Several programs can do this at once: each writes whole files, and all
// write the same.
native_objects :: proc(r: ^Rules) -> bool {
	folder := join(r.home, ".out/native")
	stamp := join(folder, "made-of")
	made_of := fmt.aprintf(
		"%s\n%v\n%v",
		r.sdk,
		newest(join(r.home, "packages/native")),
		newest(join(r.sdk, "src/engine/math64")),
	)
	objects := [?][2]string{{"native.c", "native.o"}, {"math64.cpp", "math64.o"}}
	old, _ := os.read_entire_file(stamp, context.allocator)
	fresh := string(old) == made_of
	for o in objects do fresh &&= os.exists(join(folder, o[1]))
	if fresh do return true
	os.make_directory_all(folder)
	// Cheetah's Clang has no headers of macOS with it. They come with Apple's, which Odin needs to link
	system: []string
	if ODIN_OS == .Darwin {
		if os.get_env("SDKROOT", context.allocator) == "" {
			found := run(r, {"xcrun", "--sdk", "macosx", "--show-sdk-path"})
			if found.code != 0 {
				complain(r, "macOS's headers aren't there: `xcode-select --install` gets them")
				note(r, "%s", found.err)
				return false
			}
			system = slice.clone([]string{"-isysroot", strings.trim_space(found.out)})
		}
	}
	for o in objects {
		new := fmt.aprintf("%s/%d-%d-%s", folder, os.get_pid(), os.get_current_thread_id(), o[1])
		line := make([dynamic]string)
		append(&line, r.purr, "cc", "-c", "-O2", "-ffp-contract=off")
		append(&line, ..system)
		append(&line, "-I", join(r.sdk, "include"), "-I", join(r.sdk, "src/engine"))
		append(&line, join(r.home, "packages/native", o[0]), "-o", new)
		ran := run(r, line[:])
		if ran.code != 0 {
			complain(r, "%s doesn't compile", o[0])
			note(r, "%s", ran.err)
			return false
		}
		if e := move_file(new, join(folder, o[1])); e != nil {
			complain(r, "%s/%s can't be written: %v", folder, o[1], e)
			return false
		}
	}
	if e := os.write_entire_file(stamp, transmute([]byte)made_of); e != nil {
		complain(r, "%s can't be written: %v", stamp, e)
		return false
	}
	return true
}
