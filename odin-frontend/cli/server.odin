package cli

import "core:fmt"
import "core:os"
import "core:time"

server :: proc(p: Project, given: []string) -> int {
	if _, fine := lower(p); !fine do return 1
	line := make([dynamic]string)
	runs := false
	ends := false
	for a in given { if a == "--run" do runs = true; if a == "--frames" do ends = true }
	if runs do append(&line, p.purr, "run", join(p.build, "purr"), "--server", "--embedded-clients", "--anonymous", "--distribution")
	else do append(&line, p.purr, "build", join(p.build, "purr"), "--server", "--embedded-clients", "--distribution", "-o", join(p.build, "server"))
	for a in near(given) if runs else given do if a != "--run" do append(&line, a)
	if runs && !ends && os.get_env("PURR_HIDDEN", context.temp_allocator) == "1" do append(&line, "--frames", "1000000000") // Cheetah wants an end for one that only this machine reaches: this is after days
	if runs { unlock_build(); keep_children(); return run_here(line[:]) }
	start := time.tick_now()
	ran := run_quietly(line[:], p.dir)
	errors := translate(p, ran.err, ran_in = p.dir)
	fmt.print(ran.out)
	if ran.code != 0 { if errors == 0 do tell("%s", ran.err); return 1 }
	fmt.printfln("server      %s, in %s", took(start), join(p.build, "server"))
	return 0
}
