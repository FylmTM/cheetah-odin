// Builds the rules of a Cheetah match that are written in Odin. The `cheetah` command is one user of this package, and
// a game's own build tool can be another:
//
//	r := build.Rules{folder = "game/simulation", out = ".build"}
//	r.collections["game"] = "game"
//	ok := build.open(&r) && build.translate(&r)
//	if ok do ok = build.compile(&r, {dev = true}, ".build/match")
//	for m in r.messages do fmt.eprintln(build.message_text(m))
//
// Nothing is printed here, and nothing is kept outside of `Rules`. Steps that run at the same time each take a copy of
// it with messages of their own. Everything is allocated with context.allocator and nothing is freed: a tool that goes
// on for long gives each build an arena.
package build

import "../compiler"
import "core:os"

Rules :: struct {
	folder:      string, // The package with the rules
	out:         string, // What's made goes here: .build if it's empty
	collections: map[string]string, // Odin's collections and their folders, beside `cheetah` and `gen`

	using tools: Tools, // What's empty is looked for by `open`

	messages:         [dynamic]Message, // What was wrong, from every step
	// From `translate`: among others the `packages` that the rules are made of, and the `loads`
	using translated: compiler.Result,
}

// Finds what the other steps need, and makes the paths absolute
open :: proc(r: ^Rules) -> bool {
	find_tools(r) or_return
	r.out = absolute(r.out if r.out != "" else ".build")
	for _, &path in r.collections do path = absolute(path)
	if r.folder != "" {
		r.folder = absolute(r.folder)
		if !has_sources(r.folder) {
			complain(r, "%s has no Odin sources", r.folder)
			return false
		}
	}
	// Odin wants the folder of every collection to be there
	if gen := join(generated(r^), "commands"); !os.is_dir(gen) {
		if e := os.make_directory_all(gen); e != nil {
			complain(r, "%s can't be made: %v", gen, e)
			return false
		}
	}
	return true
}

// Where `gen:` is: the package `commands`
@(private)
generated :: proc(r: Rules) -> string {return join(r.out, "gen")}
