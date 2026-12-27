// Cheetah's own C, for the native side of `sim`
package cli

import "core:fmt"
import "core:os"

NATIVE :: []string{"__cos", "__rem_pio2", "__rem_pio2_large", "__sin", "__tan", "acos", "asin", "atan", "atan2", "cos", "exp", "exp2", "log", "log10", "log2", "pow", "scalbn", "sin", "tan"}

// The procedures of `sim` that are Cheetah's own C (math, random numbers, numbers as text) are compiled for native code from
// the SDK's sources, once for each SDK.
ensure_native :: proc(p: Project) -> bool {
	folder := join(p.home, ".build/native")
	stamp := join(folder, "made-of")
	made_of := fmt.aprintf("%s\n%v\n%v\n%v", p.sdk_dir, newest(join(p.home, "frontend/native")), newest(join(p.sdk_dir, "src/engine/math64")), newest(join(p.sdk_dir, "include/purr")))
	there :: proc(folder, stamp, made_of: string) -> bool {
		old, err := os.read_entire_file(stamp, context.allocator)
		if err != nil || string(old) != made_of || !os.exists(join(folder, "cheetah_native.o")) do return false
		for name in NATIVE do if !os.exists(fmt.aprintf("%s/%s.o", folder, name)) do return false
		return true
	}
	if there(folder, stamp, made_of) do return true
	lock_build(p, .Native)
	defer unlock_build(.Native)
	if there(folder, stamp, made_of) do return true // Another did it meanwhile
	os.make_directory_all(folder)
	os.remove(stamp) // It says nothing of what's half made
	compile :: proc(p: Project, source, object: string) -> bool {
		ran := run_quietly({p.purr, "cc", "-c", "-O2", "-ffp-contract=off", "-I", join(p.sdk_dir, "include"), "-I", join(p.sdk_dir, "src/engine"), source, "-o", object})
		if ran.code != 0 do complain("%s doesn't compile:\n%s", source, ran.err)
		return ran.code == 0
	}
	if !compile(p, join(p.home, "frontend/native/native.c"), join(folder, "cheetah_native.o")) do return false
	for name in NATIVE do if !compile(p, fmt.aprintf("%s/src/engine/math64/%s.c", p.sdk_dir, name), fmt.aprintf("%s/%s.o", folder, name)) do return false
	return os.write_entire_file(stamp, transmute([]byte)made_of) == nil
}
