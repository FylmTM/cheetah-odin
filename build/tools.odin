// Where the tools are that a build needs, and whether they're new enough: Odin, Cheetah and this repository.
package build

import "core:os"
import "core:strings"

SDK :: "0.55.0" // The Cheetah that this is written for and tested with
ODIN :: "dev-2026-12" // And the oldest Odin

OUT :: ".out" // Where everything goes that's made or downloaded, if nothing else is said

Tools :: struct {
	home: string, // The folder of cheetah-odin
	sdk:  string, // Cheetah's
	purr: string, // Its compiler
	odin: string,
	say:  proc(text: string), // Hears of what takes long, such as a download. Nobody does if it's nil
}

// Fills in those of `r.tools` that are empty, and checks that they're there and new enough. Cheetah's SDK is downloaded
// the first time
find_tools :: proc(r: ^Rules) -> bool {
	find_odin(r) or_return
	if r.sdk == "" do r.sdk = find_sdk(r) or_return
	if r.purr == "" do r.purr = join(r.sdk, "bin/purr" + EXE)
	if !os.exists(r.purr) {
		complain(r, "there's no Cheetah in %s", r.sdk)
		return false
	}
	return true
}

// This repository, and the Odin that builds it
find_odin :: proc(r: ^Rules) -> bool {
	if r.home == "" do r.home = home_folder()
	if r.home == "" || !os.exists(join(r.home, "packages/sim/sim.odin")) {
		complain(r, "the folder of cheetah-odin isn't known: set CHEETAH_ODIN to it")
		return false
	}
	r.home = absolute(r.home)
	if r.odin == "" do r.odin = "odin"
	// "odin version dev-2026-12:1234567". Another one gives errors about anything but its age
	version := run({r.odin, "version"})
	if version.code != 0 {
		complain(r, "%s doesn't run: Odin %s has to be on the PATH", r.odin, ODIN)
		return false
	}
	if at := strings.last_index(version.out, " dev-"); at >= 0 && version.out[at + 1:] < ODIN {
		complain(r, "%s is on the PATH, and %s or newer is needed", strings.trim_space(version.out), ODIN)
		return false
	}
	return true
}

// CHEETAH_ODIN, or the folder that this program was built in: <home>/.out/cheetah
@(private)
home_folder :: proc() -> string {
	if own := os.get_env("CHEETAH_ODIN", context.allocator); own != "" do return own
	when #exists(#directory + "/../packages/sim/sim.odin") {
		return #directory + "/.."
	} else {
		return ""
	}
}
