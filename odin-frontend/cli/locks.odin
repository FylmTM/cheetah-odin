package cli

import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:time"

// The library that tests run with, and the program they're in, stay while they run. Native: what all games share, in the
// frontend's own folder
Lock :: enum { Build, Tests, Native }

@(private) held: [Lock]rawptr

// Two builds of a game at once would write over each other. The second waits, and a build that's killed lets go. What it had
// begun to put in place is finished first.
lock_build :: proc(p: Project, what := Lock.Build) {
	if held[what] != nil do return
	path := join(p.frontend, ".build/native.lock") if what == .Native else join(p.build, "build.lock" if what == .Build else "tests.lock")
	os.make_directory_all(filepath.dir(path))
	since, said := time.tick_now(), false
	for {
		handle, taken, why := take_lock(path)
		if why != 0 { complain("%s can't be opened, so nothing would keep two builds apart: the system says %d", path, why); os.exit(1) }
		if !taken { held[what] = handle; if what == .Build do recover(p); return }
		if !said && time.tick_since(since) > time.Second { said = true; fmt.eprintfln("cheetah: another cheetah is at work on %s: waiting for it", p.name) }
		time.sleep(20 * time.Millisecond)
	}
}

unlock_build :: proc(what := Lock.Build) {
	if held[what] != nil do drop_lock(held[what])
	held[what] = nil
}

when ODIN_OS == .Windows {
	@(private="file")
	take_lock :: proc(path: string) -> (handle: rawptr, taken: bool, why: u32) {
		wide := make([]u16, len(path) + 1, context.temp_allocator)
		at := 0
		for r in path {
			if r < 0x10000 { wide[at] = u16(r); at += 1 } else { wide[at] = u16(0xD800 + (r - 0x10000) >> 10); wide[at + 1] = u16(0xDC00 + (r - 0x10000) & 0x3FF); at += 2 }
		}
		// Nobody else can open it meanwhile. The file itself stays, whatever is in it
		handle = CreateFileW(raw_data(wide), 0x40000000, 0, nil, 4, 0, nil)
		if handle != rawptr(~uintptr(0)) do return
		why = GetLastError()
		if why == 32 || why == 33 do return nil, true, 0 // Another has it
		return nil, false, max(why, 1)
	}
	@(private="file")
	drop_lock :: proc(handle: rawptr) { CloseHandle(handle) }
	@(private="file") foreign import kernel32 "system:Kernel32.lib"
	@(private="file", default_calling_convention="system")
	foreign kernel32 {
		CreateFileW :: proc(name: [^]u16, access, share: u32, security: rawptr, creation, flags: u32, template: rawptr) -> rawptr ---
		CloseHandle :: proc(handle: rawptr) -> b32 ---
		GetLastError :: proc() -> u32 ---
	}
} else {
	@(private="file")
	take_lock :: proc(path: string) -> (handle: rawptr, taken: bool, why: u32) {
		file, err := os.open(path, {.Write, .Create})
		if err != nil do return nil, false, 1
		if flock(i32(os.fd(file)), 2 | 4) != 0 { os.close(file); return nil, true, 0 }
		return file, false, 0
	}
	@(private="file")
	drop_lock :: proc(handle: rawptr) { os.close((^os.File)(handle)) }
	@(private="file") foreign import libc "system:c"
	@(private="file")
	foreign libc { flock :: proc "c" (fd, operation: i32) -> i32 --- }
}
