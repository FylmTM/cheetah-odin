// Where the tools are that a build needs, and whether they're new enough: Odin, Cheetah and this repository.
package build

import "core:os"
import "core:slice"
import "core:strings"

SDK :: "0.54.0" // The Cheetah that this is written for and tested with
ODIN :: "dev-2026-12" // And the oldest Odin

Tools :: struct {
	home: string, // The folder of cheetah-odin
	sdk:  string, // Cheetah's
	purr: string, // Its compiler
	odin: string,
}

// Fills in those of `r.tools` that are empty, and checks that they're there and new enough
find_tools :: proc(r: ^Rules) -> bool {
	if r.home == "" do r.home = home_folder()
	if r.home == "" || !os.exists(join(r.home, "packages/sim/sim.odin")) {
		complain(r, "the folder of cheetah-odin isn't known: set CHEETAH_ODIN to it")
		return false
	}
	r.home = absolute(r.home)
	if r.sdk == "" do r.sdk = find_sdk(SDK)
	if r.sdk == "" {
		complain(r, "Cheetah %s isn't installed: set CHEETAH_SDK to its folder", SDK)
		return false
	}
	if r.purr == "" do r.purr = join(r.sdk, "bin/purr.exe" when ODIN_OS == .Windows else "bin/purr")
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

// CHEETAH_ODIN, or the folder that this program was built in: <home>/.build/cheetah.exe
@(private)
home_folder :: proc() -> string {
	if own := os.get_env("CHEETAH_ODIN", context.allocator); own != "" do return own
	when #exists(#directory + "/../packages/sim/sim.odin") {
		return #directory + "/.."
	} else {
		return ""
	}
}

// CHEETAH_SDK, or where Cheetah's installer puts this version
find_sdk :: proc(version: string) -> string {
	if own := os.get_env("CHEETAH_SDK", context.allocator); own != "" do return absolute(own)
	when ODIN_OS == .Windows {
		from := join(slashes(os.get_env("LOCALAPPDATA", context.allocator)), "PurrNet/Cheetah/purr")
	} else {
		from := join(os.get_env("HOME", context.allocator), ".local/share/PurrNet/Cheetah/purr")
	}
	found := make([dynamic]string)
	entries, _ := os.read_all_directory_by_path(from, context.allocator)
	// 0.54.0-63979c6d9872. The file says it as 0.54.0, or as 0.54.0-dev for one that this isn't written for
	for e in entries {
		folder := join(from, e.name)
		said, err := os.read_entire_file(join(folder, "VERSION"), context.allocator)
		if err == nil &&
		   strings.trim_space(string(said)) == version &&
		   os.exists(join(folder, "include/purr/embed.h")) {
			append(&found, folder)
		}
	}
	slice.sort(found[:])
	return found[len(found) - 1] if len(found) > 0 else ""
}
