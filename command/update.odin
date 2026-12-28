// The command builds itself again when its sources are newer than it is, as after a `git pull`.
package command

import "../build"
import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:slice"
import "core:strings"
import "core:time"

HOME :: #directory + "/.."
SOURCES :: []string{"command", "build", "compiler", "packages/match", "packages/sim", "packages/native"}
UPDATED :: "CHEETAH_UPDATED" // Set for the new one alone, so that it doesn't do the same once more

// Builds the new command, puts it in this one's place and runs it with the same arguments. `done` is false if there's
// nothing to do, and this one goes on.
update :: proc() -> (code: int, done: bool) {
	home, _ := filepath.abs(HOME, context.allocator)
	home, _ = strings.replace_all(home, "\\", "/")
	own, e := os.get_executable_path(context.allocator)
	own, _ = strings.replace_all(own, "\\", "/")
	// Only the one that cheetah.cmd and the script `cheetah` built
	program := fmt.aprintf("%s/%s/cheetah%s", home, build.OUT, build.EXE)
	if e != nil || !strings.equal_fold(own, program) do return
	if os.get_env(UPDATED, context.allocator) != "" {
		os.unset_env(UPDATED) // What it starts can be another cheetah
		return
	}
	built, _ := os.stat(own, context.allocator)
	is_newer := false
	for folder in SOURCES {
		is_newer ||= time.diff(built.modification_time, build.newest(fmt.aprintf("%s/%s", home, folder))) > 0
	}
	if !is_newer do return

	fmt.eprintln("cheetah: its sources have changed, so it's built again")
	r: build.Rules
	if !build.find_odin(&r) do return finish(&r, false), true
	new := fmt.aprintf("%s/%s/cheetah-%d%s", home, build.OUT, os.get_pid(), build.EXE)
	line := []string {
		r.odin,
		"build",
		fmt.aprintf("%s/command", home),
		fmt.aprintf("-out:%s", new),
		"-o:none",
		fmt.aprintf("-collection:cheetah=%s/packages", home),
		"-ignore-unknown-attributes",
	}
	if code = pass_on(line, build.program_flags(r)); code != 0 do return code, true

	// Windows lets a program that runs be renamed, but not removed: the next update does that
	old := fmt.aprintf("%s/%s/cheetah-old%s", home, build.OUT, build.EXE)
	os.remove(old)
	os.rename(own, old)
	if os.rename(new, own) != nil {
		os.remove(new)
		if !os.exists(own) {
			fmt.eprintfln("cheetah: %s can't be written", own)
			return 1, true
		}
		// Another cheetah was updating at the same time, and has put its own there
	}
	os.set_env(UPDATED, "1")
	again := slice.concatenate([][]string{{own}, os.args[1:]})
	return pass_on(again), true
}
