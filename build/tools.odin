// Where the tools are that a build needs: Odin, Cheetah and this repository.
package build

import "core:os"

SDK :: "0.55.0" // The Cheetah that this is written for and tested with
ODIN :: "dev-2026-12" // And the oldest Odin

OUT :: ".out" // Where everything goes that's made or downloaded, if nothing else is said

Tools :: struct {
	home: string, // The folder of cheetah-odin
	sdk:  string, // Cheetah's
	purr: string, // Its compiler
	odin: string,
	say:  proc(text: string), // Hears of what takes long, such as a download. Nobody does if it's nil
	show: proc(command: string), // Gets each command that starts another program, as one types it, before it does
}

// One that lacks a package this imports, or knows no `#+` of it, stops before it gets here
#assert(ODIN_VERSION >= ODIN, "This Odin is too old: see ODIN in build/tools.odin")

// Fills in those of `r.tools` that are empty, and checks that they're there. Cheetah's SDK is downloaded the first time
find_tools :: proc(r: ^Rules) -> bool {
	if r.odin == "" do r.odin = "odin"
	if r.home == "" do r.home = home_folder()
	if r.home == "" || !os.exists(join(r.home, "packages/sim/sim.odin")) {
		complain(r, "the folder of cheetah-odin isn't known: set CHEETAH_ODIN to it")
		return false
	}
	r.home = absolute(r.home)
	if r.sdk == "" do r.sdk = find_sdk(r) or_return
	if r.purr == "" do r.purr = join(r.sdk, "bin/purr" + EXE)
	if !os.exists(r.purr) {
		complain(r, "there's no Cheetah in %s", r.sdk)
		return false
	}
	return true
}

// CHEETAH_ODIN, or where this package was when the program was built
@(private)
home_folder :: proc() -> string {
	if own := os.get_env("CHEETAH_ODIN", context.allocator); own != "" do return own
	when #exists(#directory + "/../packages/sim/sim.odin") {
		return #directory + "/.."
	} else {
		return ""
	}
}
