// The programs that this one starts
package cli

import "core:os"
import "core:slice"
import "core:strings"

Ran :: struct { code: int, out, err: string }

run_quietly :: proc(command: []string, dir := "") -> Ran {
	if !can_be_given(command) do return {code = 2}
	state, out, err, e := os.process_exec({command = command, working_dir = dir}, context.allocator)
	if e != nil { complain("%s didn't start: %v", command[0], e); return {code = 1} }
	return {state.exit_code, string(out), string(err)}
}

// Odin's library starts a program with one line of text on Windows, in which it leaves out an empty argument and parts one at a tab
can_be_given :: proc(command: []string) -> bool {
	when ODIN_OS == .Windows do for a in command {
		if a == "" { complain("an argument is empty: %s", strings.join(command[1:], " ")); return false }
		if strings.contains_any(a, "\t\r\n") && !strings.contains_any(a, "()[]{}^=;!'+,`~\" ") { complain("a tab or a new line in an argument can't be passed on: %q", a); return false }
	}
	return true
}


// With this console as its own. It ends with this program.
run_here :: proc(command: []string, dir := "", env: []string = nil) -> int {
	if !can_be_given(command) do return 2
	p, e := os.process_start({command = command, working_dir = dir, env = env, stdout = os.stdout, stderr = os.stderr, stdin = os.stdin})
	if e != nil { complain("%s didn't start: %v", command[0], e); return 1 }
	state, _ := os.process_wait(p)
	return state.exit_code
}


// The same, but each line that it logs is heard first, and isn't shown when `hear` says that it was meant for that alone
run_heard :: proc(command: []string, data: ^$T, hear: proc(line: string, data: ^T) -> bool) -> int {
	if !can_be_given(command) do return 2
	read, write, piped := os.pipe()
	if piped != nil { complain("no pipe can be made: %v", piped); return 1 }
	defer os.close(read)
	p, e := os.process_start({command = command, stdout = os.stdout, stderr = write, stdin = os.stdin})
	os.close(write)
	if e != nil { complain("%s didn't start: %v", command[0], e); return 1 }
	kept := make([dynamic]u8)
	some: [4096]u8
	for {
		n, err := os.read(read, some[:])
		if n > 0 do append(&kept, ..some[:n])
		from := 0
		for at := slice.linear_search(kept[from:], '\n') or_else -1; at >= 0; at = slice.linear_search(kept[from:], '\n') or_else -1 {
			line := kept[from:][:at + 1]
			if !hear(string(line), data) do os.write(os.stderr, line)
			from += at + 1
		}
		remove_range(&kept, 0, from)
		if err != nil || n <= 0 do break
	}
	if len(kept) > 0 && !hear(string(kept[:]), data) do os.write(os.stderr, kept[:])
	state, _ := os.process_wait(p)
	return state.exit_code
}

start_here :: proc(command: []string) -> (p: os.Process, ok: bool) {
	if !can_be_given(command) do return
	e: os.Error
	p, e = os.process_start({command = command, stdout = os.stdout, stderr = os.stderr, stdin = os.stdin})
	if e != nil { complain("%s didn't start: %v", command[0], e); return }
	return p, true
}

// Whatever this program starts ends with it, however it ends
keep_children :: proc() {
	when ODIN_OS == .Windows {
		job := CreateJobObjectW(nil, nil)
		if job == nil do return
		limits: [144]u8
		(^u32)(&limits[16])^ = 0x2000 // JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE
		SetInformationJobObject(job, 9, &limits, size_of(limits))
		AssignProcessToJobObject(job, rawptr(~uintptr(0))) // This process, and those it starts from here on
	}
}

when ODIN_OS == .Windows {
	foreign import kernel32 "system:Kernel32.lib"
	@(default_calling_convention="system")
	foreign kernel32 {
		CreateJobObjectW         :: proc(attributes, name: rawptr) -> rawptr ---
		SetInformationJobObject  :: proc(job: rawptr, class: i32, info: rawptr, size: u32) -> b32 ---
		AssignProcessToJobObject :: proc(job, process: rawptr) -> b32 ---
	}
}
