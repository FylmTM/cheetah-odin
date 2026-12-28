package build

import "core:fmt"
import "core:os"

// Compiles Cheetah's own C, which native code that imports cheetah:sim links with (cheetah/native). It's the same for
// every game, so it goes into cheetah-odin's own .build, where cheetah/sim/native.odin has it from. It's only made
// again when Cheetah's or our sources change. Several programs can do this at once: each writes whole files, and all
// write the same.
native_objects :: proc(r: ^Rules) -> bool {
	folder := join(r.home, ".build/native")
	stamp := join(folder, "made-of")
	made_of := fmt.aprintf(
		"%s\n%v\n%v",
		r.sdk,
		newest(join(r.home, "cheetah/native")),
		newest(join(r.sdk, "src/engine/math64")),
	)
	objects := [?][2]string{{"native.c", "native.o"}, {"math64.cpp", "math64.o"}}
	old, _ := os.read_entire_file(stamp, context.allocator)
	fresh := string(old) == made_of
	for o in objects do fresh &&= os.exists(join(folder, o[1]))
	if fresh do return true
	os.make_directory_all(folder)
	for o in objects {
		new := fmt.aprintf("%s/%d-%d-%s", folder, os.get_pid(), os.get_current_thread_id(), o[1])
		ran := run({
			r.purr,
			"cc",
			"-c",
			"-O2",
			"-ffp-contract=off",
			"-I",
			join(r.sdk, "include"),
			"-I",
			join(r.sdk, "src/engine"),
			join(r.home, "cheetah/native", o[0]),
			"-o",
			new,
		})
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
	return os.write_entire_file(stamp, transmute([]byte)made_of) == nil
}

// What Odin's own attributes don't include
ATTRIBUTES :: "purr,with,data,simulation,waits,component,sparse,singleton,event,shown,input,scene,prefab,number,row,initial,settings,system,after,before,stage,fixed,on,each,field,command,channel,unordered,secret,task,sample,sanitize,extrapolate,prepare,dev"

// What every call of Odin needs for a package that has to do with the rules: check, build, run or test
odin_flags :: proc(r: Rules) -> []string {
	flags := make([dynamic]string)
	append(
		&flags,
		fmt.aprintf("-collection:cheetah=%s/cheetah", r.home),
		fmt.aprintf("-collection:gen=%s", generated(r)),
	)
	for name, path in r.collections do append(&flags, fmt.aprintf("-collection:%s=%s", name, path))
	append(&flags, "-custom-attribute:" + ATTRIBUTES, "-integer-division-by-zero:zero") // As a match divides
	return flags[:]
}

// Beside those, what a program needs that runs a match. Cheetah's library asks Windows for files in the machine's own
// code page, so without this no match would start from a folder with other letters in its name, such as that of a user
program_flags :: proc(r: Rules) -> []string {
	flags := make([dynamic]string)
	when ODIN_OS == .Windows do append(&flags, fmt.aprintf("-resource:%s/cheetah/native/utf8.rc", r.home))
	return flags[:]
}
