// `cheetah bind`: a Purr package's declarations as an Odin package, so that rules in Odin can use it. This file has
// what's read of the package; bind_read.odin reads it, and bind_write.odin writes the Odin.
package build

import "core:fmt"
import "core:os"
import "core:strings"

// `cheetah bind box2d` reads what a Purr package declares and writes it as Odin: the types with their fields, and each
// function as a procedure whose `purr` attribute says how it's called there. The translator needs nothing else to use
// it.

// `note`: the comment before it
@(private)
Token :: struct {
	kind: enum u8 {
		Word,
		Number,
		Text,
		Sign,
		End,
	},
	text: string,
	line: int,
	on:   bool,
	note: string,
}

@(private)
Purr_Type :: struct {
	name:  string,
	args:  []^Purr_Type,
	count: string,
	maybe: bool,
}

@(private)
Purr_Value :: struct {
	name:             string,
	type:             ^Purr_Type,
	value:            []Token,
	note, attributes: string,
	out, mut:         bool,
}

// `uses`: what its body calls, and `Type.field` of its parameters. `view`: only a view can call it
@(private)
Purr_Function :: struct {
	name, of: string,
	result:   ^Purr_Type,
	params:   []Purr_Value,
	mut:      bool,
	note:     string,
	line:     int,
	uses:     []string,
	view:     bool,
}

@(private)
Purr_Decl :: struct {
	kind, name, attributes, note: string,
	fields:                       []Purr_Value,
	extends:                      string,
}

@(private)
Purr_Package :: struct {
	name, space, folder: string, // box2d, Box2D
	needs:               [dynamic]string,
	using_:              [dynamic]string,
	decls:               [dynamic]Purr_Decl,
	functions:           [dynamic]Purr_Function,
	odin:                map[string]string, // Purr's name of a type -> Odin's
	local:               map[string]bool, // `Type.field` of those that a match can't read
}

@(private)
Reader :: struct {
	tokens: []Token,
	at:     int,
	file:   string,
}

// Writes what a Purr package declares as an Odin package in the folder `to`, and says how much it was. `name` is one of
// Cheetah's own, which goes to packages/<name> without `to`, or else the folder of a package.
bind :: proc(r: ^Rules, name: string, to := "") -> (said: string, ok: bool) {
	own := strings.contains_any(name, "/\\.")
	from := absolute(name) if own else join(r.sdk, "src/packages", name)
	if !os.is_dir(from) {
		complain(
			r,
			"%s",
			fmt.tprintf("%s isn't there", from) if own else fmt.tprintf("Cheetah has no package %s. The folder of a package is said as ./%s", name, name),
		)
		return
	}
	folder := absolute(to) if to != "" else join(r.home, "packages", name)
	if own && to == "" {
		complain(r, "a package that isn't Cheetah's needs a folder for what's written")
		return
	}
	known: map[string]^Purr_Package
	p := read_purr_package(r, from, &known) or_return
	text, left := bound_text(p, folder, own, known)
	os.make_directory_all(folder)
	path := join(folder, fmt.tprintf("%s.odin", odin_name(p.name)))
	if old, err := os.read_entire_file(path, context.allocator);
	   err == nil && len(old) > 0 && !strings.has_prefix(string(old), "// Made by `cheetah bind ") {
		complain(r, "%s is there already, and nothing of `bind`", path)
		return
	}
	if err := os.write_entire_file(path, transmute([]byte)text); err != nil {
		complain(r, "%s can't be written: %v", path, err)
		return
	}
	types := 0
	for d in p.decls {
		if d.kind != "" do types += 1
	}
	return fmt.aprintf(
			"%s: %d types and %d functions of %s, %d left out",
			path,
			types,
			len(p.functions) - left,
			p.space,
			left,
		),
		true
}
