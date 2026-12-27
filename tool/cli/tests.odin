package cli

import "core:fmt"
import "core:os"
import "core:slice"
import "core:strings"
import "core:time"
import "cheetah:match"

has_sources :: proc(dir: string) -> bool {
	files, err := os.read_all_directory_by_path(dir, context.temp_allocator)
	if err == nil do for f in files do if strings.has_suffix(f.name, ".odin") do return true
	return false
}

run_tests :: proc(p: Project, mode: Mode, args: []string) -> int {
	match.only_this_machine()
	dir := join(p.dir, TESTS)
	if !has_sources(dir) { complain("%s has no tests: %s has no .odin file", p.name, dir); return 1 }
	names, flags := make([dynamic]string), make([dynamic]string)
	for a in args do append(&flags if strings.has_prefix(a, "-") else &names, a)
	known := make([dynamic]string)
	of, draws := "", false
	for d in declared_in(dir) { of = d.of; for a in d.attributes do if a == "test" do append(&known, d.name) }
	if len(known) == 0 { complain("%s has no tests: nothing in it has @(test)", dir); return 1 }
	for f in flags { // It's by these lines that a test is known to have run
		level := strings.trim_prefix(f, "-define:ODIN_TEST_LOG_LEVEL=")
		if strings.has_prefix(f, "-define:ODIN_TEST_LOG_STATE_CHANGES=") || level != f && level != "debug" && level != "info" { complain("%s doesn't go with `cheetah test`, which reads there which tests ran", f); return 2 }
	}
	for &n in names { // Odin's own runner takes a name that nothing has for a test that's fine
		there := false
		for k in known do if n == k || n == fmt.aprintf("%s.%s", of, k) { there = true; n = fmt.aprintf("%s.%s", of, k); break }
		if !there { complain("%s has no test %s. It has %s", dir, n, strings.join(known[:], ", ")); return 1 }
	}
	entries, _ := os.read_all_directory_by_path(dir, context.allocator)
	for e in entries do if text, err := os.read_entire_file(join(dir, e.name), context.allocator); err == nil do draws |= strings.contains(string(text), fmt.aprintf("\"vendor:%s", p.engine.vendor)) || strings.contains(string(text), fmt.aprintf("\"%s:%s\"", p.engine_name, p.engine.name)) || strings.contains(string(text), fmt.aprintf("/%s\"", VIEW)) || strings.contains(string(text), fmt.aprintf(":%s\"", VIEW))
	if !ensure_native(p) || (draws || has_view(p)) && !put_library(p, p.build, false) || !build_match(p, mode, tests_match(p)) do return 1
	unlock_build()
	start := time.tick_now()
	line := make([dynamic]string)
	append(&line, ..odin_line(p, "test", dir, mode, fmt.aprintf("-out:%s/tests.exe", p.build), "-define:ODIN_TEST_THREADS=1", "-define:ODIN_TEST_FANCY=false",
		fmt.aprintf("-define:CHEETAH_MATCH=%s", tests_match(p)), fmt.aprintf("-define:CHEETAH_GAME=%s", p.dir), program = true, linked = .Shared if draws else .None)) // They import the view
	append(&line, ..flags[:])
	if len(names) > 0 do append(&line, fmt.aprintf("-define:ODIN_TEST_NAMES=%s", strings.join(names[:], ",")))
	// Odin's runner is as content with a test that a `when` leaves out as with one that's fine
	append(&line, "-define:ODIN_TEST_LOG_STATE_CHANGES=true")
	left := make(map[string]bool)
	for name in (names[:] if len(names) > 0 else known[:]) do left[name[strings.last_index_byte(name, '.') + 1:]] = true
	wanted := len(left)
	code := run_heard(line[:], &left, proc(line: string, left: ^map[string]bool) -> bool {
		at, ends := strings.index(line, "Test #"), strings.index(line, " changed state to ")
		if at < 0 || ends < at do return false
		name := line[at:ends]
		delete_key(left, name[strings.last_index_byte(name, '.') + 1:])
		return true
	})
	if code == 0 && len(left) > 0 {
		out, _ := slice.map_keys(left, context.allocator)
		slice.sort(out)
		complain("not run, as a `when` leaves %s out: %s", "it" if len(out) == 1 else "them", strings.join(out, ", "))
		if len(names) > 0 || len(left) == wanted do code = 1
	}
	fmt.printfln("tests       %s", took(start))
	return code
}
