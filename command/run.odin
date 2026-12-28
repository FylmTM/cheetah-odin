// `cheetah run` and `cheetah profile`.
package command

import "../build"
import "core:encoding/json"
import "core:fmt"
import "core:os"
import "core:slice"

run :: proc(r: ^build.Rules, args: []string) -> int {
	code, out, said := build.run_rules(r, args)
	fmt.print(out)
	fmt.eprint(said)
	return code
}

// Runs them optimized, and prints where a tick's time went, by their own procedures
profile :: proc(r: ^build.Rules, args: []string) -> int {
	WARM_UP :: 60 // Frames that aren't measured
	file := fmt.aprintf("%s/profile.json", r.out)
	line := make([dynamic]string)
	append(&line, "--release", "--profile", file, "--profile-warmup", fmt.aprint(WARM_UP))
	if !slice.contains(args, "--frames") do append(&line, "--frames", "1200")
	append(&line, ..args)
	os.remove(file)
	if code := run(r, line[:]); code != 0 do return code
	data, err := os.read_entire_file(file, context.allocator)
	if err != nil {
		fmt.eprintfln("%s can't be read: %v", file, err)
		return 1
	}
	Source :: struct {
		name, file: string,
		line:       int,
	}
	System :: struct {
		source:                               Source,
		calls:                                int,
		total_ms, mean_call_ms, max_frame_ms: f64,
	}
	report: struct {
		ticks:   struct {
			count:                               int,
			systems_ms, changes_events_tasks_ms: f64,
		},
		systems: []System,
	}
	if e := json.unmarshal(data, &report); e != nil {
		fmt.eprintfln("%s can't be read: %v", file, e)
		return 1
	}
	if report.ticks.count == 0 {
		fmt.eprintfln(
			"nothing was measured: the match had no tick after the first %d frames, which are left out. Give it more --frames",
			WARM_UP,
		)
		return 1
	}
	slice.stable_sort_by(report.systems, proc(a, b: System) -> bool {return a.total_ms > b.total_ms})
	ticks := f64(report.ticks.count)
	fmt.printfln(
		"%d ticks, %.4f ms each: %.4f in systems, %.4f in what they set off",
		report.ticks.count,
		(report.ticks.systems_ms + report.ticks.changes_events_tasks_ms) / ticks,
		report.ticks.systems_ms / ticks,
		report.ticks.changes_events_tasks_ms / ticks,
	)
	for s in report.systems {
		fmt.printfln(
			"  %.4f ms a tick, at most %.3f   %s   %s(%d)",
			s.total_ms / ticks,
			s.max_frame_ms,
			s.source.name,
			s.source.file,
			s.source.line,
		)
	}
	fmt.printfln("all of it: %s", file)
	return 0
}
