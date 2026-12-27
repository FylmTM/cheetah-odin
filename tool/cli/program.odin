// The program around a game, and the view that it calls
package cli

import "base:intrinsics"
import "core:dynlib"
import "core:fmt"
import "core:odin/ast"
import "core:odin/parser"
import "core:odin/tokenizer"
import "core:os"
import "core:path/filepath"
import "core:strings"
import "core:time"
import "cheetah:match"

_ :: dynlib // Not on Windows alone

EXPORT :: "@(export) cheetah_view :: proc() -> app.View { return app.view(State, start, frame, stop) }"

// Whether the view has the procedure that a program finds it by. A library without it builds as well as any
view_exported :: proc(p: Project) -> bool {
	dir := join(p.dir, VIEW)
	found, exported, renamed := false, false, false
	for d in declared_in(dir) do if d.name == "cheetah_view" {
		found = true
		for a in d.attributes { exported |= a == "export"; renamed |= a == "link_name" }
	}
	if exported && !renamed do return true
	if exported do complain("cheetah_view in %s is exported by another name, and the program looks for that one: `%s`", dir, EXPORT)
	else if found do complain("cheetah_view in %s isn't exported: `%s`", dir, EXPORT)
	else do complain("the view in %s has no `%s`", dir, EXPORT)
	return false
}

Declared :: struct { name: string, attributes: []string, of: string } // `of`: its package

// What the files of a folder declare at their top, as far as they can be read: whoever builds them says what's wrong with them
declared_in :: proc(dir: string) -> []Declared {
	result := make([dynamic]Declared)
	entries, err := os.read_all_directory_by_path(dir, context.allocator)
	if err != nil do return nil
	for e in entries {
		if e.type == .Directory || !strings.has_suffix(e.name, ".odin") do continue
		text, err2 := os.read_entire_file(join(dir, e.name), context.allocator)
		if err2 != nil do continue
		file := ast.File{src = string(text), fullpath = join(dir, e.name)}
		reader := parser.default_parser()
		quiet :: proc(pos: tokenizer.Pos, format: string, args: ..any) {}
		reader.err, reader.warn = quiet, quiet
		parser.parse_file(&reader, &file)
		from := len(result)
		for s in file.decls do add_declared(&result, s)
		for &d in result[from:] do d.of = file.pkg_name
	}
	return result[:]
}

@(private)
add_declared :: proc(result: ^[dynamic]Declared, s: ^ast.Stmt) {
	#partial switch d in s.derived_stmt {
	case ^ast.Value_Decl:
		attributes := make([dynamic]string)
		for a in d.attributes do for e in a.elems {
			named := e
			if f, is := e.derived_expr.(^ast.Field_Value); is do named = f.field
			if id, is := named.derived_expr.(^ast.Ident); is do append(&attributes, id.name)
		}
		for n in d.names do if id, is := n.derived_expr.(^ast.Ident); is do append(result, Declared{id.name, attributes[:], ""})
	case ^ast.When_Stmt:
		add_declared(result, d.body)
		if d.else_stmt != nil do add_declared(result, d.else_stmt)
	case ^ast.Block_Stmt: for inner in d.stmts do add_declared(result, inner)
	}
}

GENERATED :: "// Made by `cheetah`: changes here are lost.\n"
PROGRAM :: ".exe" when ODIN_OS == .Windows else ""

program_path :: proc(p: Project, release: bool) -> string {
	return fmt.aprintf("%s/%s%s%s", p.build, "release/" if release else "", p.name, PROGRAM)
}

// The program with the window. In development it loads the view and swaps it, and is only made again when something of its
// own changed; a release has the view built in. It's made in a folder of its own, and staged for where it's run.
stage_program :: proc(p: Project, mode: Mode, all: ^Publication) -> bool {
	start := time.tick_now()
	target := program_path(p, mode.release)
	made := made_program(p, mode.release)
	text := program_text(p, mode.release, match_work(p, true))
	stamp := made_of_file(target)
	if os.exists(target) && !is_program(target) { complain("%s is there already, and `cheetah` didn't make it: move it away, or give the game another \"name\" in cheetah.json", target); return false }
	if data, err := os.read_entire_file(symbols_of(target), context.allocator); err == nil && !strings.has_prefix(string(data), "Microsoft C/C++ MSF") { complain("%s is there already, and `cheetah` didn't make it: move it away", symbols_of(target)); return false }
	made_of := fmt.aprintf("%s\n%v\n%v\n%s\n%s\n%s", text, newest(join(p.home, "frontend/cheetah")), newest(p.engine_dir), odin_version(p), p.home, p.sdk_dir)
	if !mode.release && os.exists(target) do if old, err := os.read_entire_file(stamp, context.allocator); err == nil && string(old) == made_of do return true
	if !make_program(p, mode, text) do return false
	if !put_library(p, filepath.dir(target), mode.release) do return false
	if !mode.release do stage_gone(all, stamp) // What it says is of another program from here on
	if !stage_file(all, made, target, true) do return false
	if os.exists(symbols_of(made)) && !stage_file(all, symbols_of(made), symbols_of(target), true) do return false
	if !mode.release && !stage_text(all, stamp, made_of) do return false
	fmt.printfln("program     %s", took(start))
	return true
}

@(private)
symbols_of :: proc(program: string) -> string { return fmt.aprintf("%s.pdb", strings.trim_suffix(program, PROGRAM)) }

@(private)
made_of_file :: proc(program: string) -> string { return fmt.aprintf("%s.made-of", program) }

// Whether a file is a program that this made, by what each has in it: the name it finds its view by
@(private)
is_program :: proc(path: string) -> bool {
	data, err := os.read_entire_file(path, context.allocator)
	defer delete(data)
	return err == nil && strings.contains(string(data), "cheetah_view")
}

@(private)
program_text :: proc(p: Project, release: bool, library: string) -> string { // `library`: the folder of the match that a release goes with
	return fmt.aprintf("%spackage main\n\nimport \"core:os\"\nimport \"%s:app\"\nimport engine \"%s:%s\"\n%s\nmain :: proc() {{ os.exit(app.run({{window = engine.WINDOW, name = %q, title = %q, size = {{%d, %d}}, assets = %q, view = %s, library = %d}})) }}\n", GENERATED, p.engine_name, p.engine_name, p.engine.name,
		fmt.aprintf("import view \"game:%s\"\n", VIEW) if release else "", p.name, p.title, p.window.x, p.window.y, ASSETS, "view.cheetah_view()" if release else "{}", match.library_mark(library) if release else 0)
}

@(private)
make_program :: proc(p: Project, mode: Mode, text: string) -> bool {
	made := made_program(p, mode.release)
	folder := filepath.dir(made)
	os.make_directory_all(folder)
	path := join(folder, "main.odin")
	if old, err := os.read_entire_file(path, context.allocator); err != nil || string(old) != text do if !write_whole(path, text) do return false
	return odin(odin_line(p, "build", folder, mode, fmt.aprintf("-out:%s", made),
		"-source-code-locations:filename" if mode.release else "-source-code-locations:normal", program = true, linked = .Inside if mode.release else .Shared)) // One for others says nothing of the folders on this machine
}

@(private)
made_program :: proc(p: Project, release: bool) -> string { return fmt.aprintf("%s/gen/%s/%s%s", p.build, "release" if release else "main", p.name, PROGRAM) }

// A program that calls the view as the game's does, for Odin to check: a library with another cheetah_view builds as well.
// Empty when it can't be written.
@(private)
calls_view :: proc(p: Project) -> []string {
	folder := join(p.build, "gen/view_check")
	os.make_directory_all(folder)
	text := fmt.aprintf("%spackage main\n\nimport \"%s:app\"\nimport view \"game:%s\"\n\nmain :: proc() {{ called: proc() -> app.View = view.cheetah_view; _ = called }}\n", GENERATED, p.engine_name, VIEW)
	path := join(folder, "main.odin")
	if old, err := os.read_entire_file(path, context.allocator); err != nil || string(old) != text do if !write_whole(path, text) do return nil
	return odin_line(p, "check", folder, {})
}

// Whether the library has cheetah_view under that name. Nothing in it runs for that
exports_view :: proc(path: string) -> bool {
	when ODIN_OS == .Windows {
		data, err := os.read_entire_file(path, context.allocator)
		if err != nil do return false
		defer delete(data)
		whole :: proc(data: []u8, at: int, $T: typeid) -> int { return int(intrinsics.unaligned_load((^T)(&data[at]))) if at >= 0 && at + size_of(T) <= len(data) else 0 }
		pe := whole(data, 0x3C, u32)
		if whole(data, pe, u32) != 0x4550 || whole(data, pe + 24, u16) != 0x20B do return false
		sections, first := whole(data, pe + 6, u16), pe + 24 + whole(data, pe + 20, u16)
		// Where something that's loaded at an address is in the file
		place :: proc(data: []u8, first, sections, address: int) -> int {
			for i in 0 ..< sections {
				at := first + 40 * i
				from := whole(data, at + 12, u32)
				if address >= from && address < from + whole(data, at + 16, u32) do return address - from + whole(data, at + 20, u32)
			}
			return -1
		}
		exports := place(data, first, sections, whole(data, pe + 24 + 112, u32))
		if exports < 0 do return false
		names := place(data, first, sections, whole(data, exports + 32, u32))
		NAME :: "cheetah_view"
		for i in 0 ..< whole(data, exports + 24, u32) {
			at := place(data, first, sections, whole(data, names + 4 * i, u32))
			if at > 0 && at + len(NAME) < len(data) && string(data[at:][:len(NAME)]) == NAME && data[at + len(NAME)] == 0 do return true
		}
		return false
	} else {
		library, loaded := dynlib.load_library(path)
		if !loaded do return false
		_, found := dynlib.symbol_address(library, "cheetah_view")
		dynlib.unload_library(library)
		return found
	}
}
