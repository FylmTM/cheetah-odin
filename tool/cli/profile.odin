package cli

import "core:encoding/json"
import "core:fmt"
import "core:os"
import "core:slice"
import "core:strings"

@(private="file") WARM_UP :: 60 // Frames that aren't measured

// Where a tick's time goes, by the game's own procedures
profile :: proc(p: Project, given: []string) -> int {
	line := make([dynamic]string)
	file, wanted := join(p.build, "profile.json"), ""
	frames := false
	for i := 0; i < len(given); i += 1 {
		if given[i] == "--json" && (i + 1 == len(given) || strings.has_prefix(given[i + 1], "-")) { complain("--json needs a file to write"); return 2 }
		if given[i] == "--json" { wanted = absolute(given[i + 1]); i += 1; continue }
		if given[i] == "--frames" || given[i] == "--script" do frames = true
		append(&line, given[i])
	}
	if !frames do append(&line, "--frames", "1200")
	append(&line, "--profile", file, "--profile-warmup", fmt.aprint(WARM_UP))
	os.remove(file)
	if code := rules(p, {release = true}, line[:]); code != 0 do return code
	data, err := os.read_entire_file(file, context.allocator)
	if err != nil { complain("no profile was written: %s", file); return 1 }
	Source :: struct { name, file: string, line: int }
	System :: struct { source: Source, calls: int, total_ms, mean_call_ms, max_frame_ms: f64 }
	report: struct { ticks: struct { count: int, systems_ms, changes_events_tasks_ms: f64 }, systems: []System }
	if e := json.unmarshal(data, &report); e != nil { complain("%s can't be read: %v", file, e); return 1 }
	slice.stable_sort_by(report.systems, proc(a, b: System) -> bool { return a.total_ms > b.total_ms })
	if report.ticks.count == 0 do complain("nothing was measured: the first %d frames are left out, so give --frames more than that", WARM_UP)
	ticks := f64(max(report.ticks.count, 1))
	fmt.printfln("%d ticks, %.4f ms each: %.4f in systems, %.4f in what they set off", report.ticks.count, (report.ticks.systems_ms + report.ticks.changes_events_tasks_ms) / ticks, report.ticks.systems_ms / ticks, report.ticks.changes_events_tasks_ms / ticks)
	for s in report.systems {
		path := slashes(s.source.file)
		if strings.has_prefix(path, p.dir) do path = path[len(p.dir) + 1:]
		fmt.printfln("  %.4f ms a tick, at most %.3f   %s   %s(%d)", s.total_ms / ticks, s.max_frame_ms, s.source.name, path, s.source.line)
	}
	if wanted != "" { if !write_whole(wanted, string(data)) do return 1; file = wanted }
	fmt.printfln("all of it: %s", file)
	return 0
}
