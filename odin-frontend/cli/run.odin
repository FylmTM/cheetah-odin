package cli

import "core:fmt"
import "core:net"
import "core:os"
import "core:strings"
import "core:time"
import "cheetah:match"

program_line :: proc(p: Project, mode: Mode, args: []string) -> []string {
	line := make([dynamic]string)
	append(&line, program_path(p, mode.release))
	append(&line, ..args)
	return line[:]
}

// What's run while a game is made is reached from this machine alone, whoever hosts: no port opens to the network, so Windows'
// firewall has nothing to ask. `--lan` opens it, and so does joining a match that's somewhere else.
near :: proc(args: []string) -> []string {
	rest := make([dynamic]string)
	away, hosts := false, false
	for a in args do hosts |= a == "--host" // Cheetah does that whatever else it's told
	for a, i in args {
		if a == "--lan" { away = true; continue }
		if a == "--join" && !hosts do away = true
		if a == "--connect" && !hosts && i + 1 < len(args) && !strings.has_prefix(args[i + 1], "127.") && !strings.has_prefix(args[i + 1], "localhost") do away = true
		append(&rest, a)
	}
	if !away do match.only_this_machine(true)
	return rest[:]
}

run_game :: proc(p: Project, mode: Mode, args: []string) -> int {
	if !has_view(p) { complain("%s has no view: %s isn't there. `cheetah rules` runs the simulation alone", p.name, join(p.dir, VIEW)); return 1 }
	// --together <n>: as many programs in one match, on this machine
	args := args
	args = near(args)
	others := 0
	for a, i in args do if a == "--together" {
		if i + 1 >= len(args) { complain("--together needs how many"); return 1 }
		n, ok := parse_number(args[i + 1])
		if !ok || n < 2 || n > 16 { complain("--together takes 2 to 16, not %s", args[i + 1]); return 1 }
		others = n - 1
		rest := make([dynamic]string)
		append(&rest, ..args[:i])
		append(&rest, ..args[i + 2:])
		args = rest[:]
		break
	}
	if others > 0 do for a in args do switch a {
	case "--fast", "--steady", "--bench": complain("%s doesn't go with --together: programs in one match keep to the clock", a); return 2
	case "--host", "--connect", "--join": complain("%s doesn't go with --together, which has them meet by itself", a); return 2
	case "--stay": complain("%s is what --together already gives the first program", a); return 2
	}
	lock_build(p)
	if !build_all(p, mode) do return 1
	os.remove(join(p.build, "errors.txt"))
	unlock_build()
	keep_children()
	// They run in the caller's folder: a file it names is one there
	if others == 0 do return run_here(program_line(p, mode, args))
	port := free_port()
	if port == "" { complain("no UDP port is free on this machine"); return 1 }
	first := make([dynamic]string)
	append(&first, ..args)
	// Nobody's frames count until all are there. The match ends with the program that has it, so that one stays until the
	// others are done
	append(&first, "--host", port, "--players", fmt.aprint(others + 1), "--stay")
	programs := make([dynamic]os.Process)
	if program, ok := start_here(program_line(p, mode, first[:])); ok do append(&programs, program)
	else do return 1
	time.sleep(500 * time.Millisecond)
	for n in 0 ..< others {
		joins := make([dynamic]string)
		append(&joins, ..args)
		append(&joins, "--program", fmt.aprint(n + 2), "--connect", fmt.aprintf("127.0.0.1:%s", port), "--players", fmt.aprint(others + 1))
		if program, ok := start_here(program_line(p, mode, joins[:])); ok do append(&programs, program)
		else do return 1
	}
	code := 0
	for program in programs { state, _ := os.process_wait(program); if state.exit_code != 0 do code = state.exit_code }
	return code
}

// One that the first of them can have: Windows keeps ranges of them for itself, others are taken
free_port :: proc() -> string {
	from := 40000 + os.get_pid() % 20000
	for i in 0 ..< 200 {
		port := 40000 + (from - 40000 + i * 101) % 20000
		socket, err := net.make_bound_udp_socket(net.IP4_Loopback, port)
		if err != nil do continue
		net.close(socket)
		return fmt.aprint(port)
	}
	return ""
}
