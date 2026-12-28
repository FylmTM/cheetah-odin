// The player's input, with the procedures that fill it from the devices, clean it and guess it.
package compiler

import "core:fmt"
import "core:strings"

input_name :: proc(c: ^Compiler, t: ^Type) -> string {
	declared_type(c, t)
	return c.inputs[t]
}

// An input's declaration, with what the game says of how it's sampled, cleaned and guessed
declare_input :: proc(c: ^Compiler, t: ^Type) {
	name := input_name(c, t)
	c.out = new_chunk(c, t.decl.order, name, t.decl.ident.pos)
	f := Function {
		env = {file = t.decl.file},
	}
	c.f = &f
	emit(c, "input %s", name)
	open(c)
	declare_fields(c, t, "input")
	for word in ([]string{"sample", "sanitize", "extrapolate"}) {
		found: ^Decl
		for d in declarations(c) {
			if d.kind != .Procedure || !attribute(d, word) do continue
			params := input_parameters(c, d, word, t)
			if params == nil do continue
			if found != nil {
				error_at(c, d.ident.pos, fmt.aprintf("%s has its @(%s) already: %s", t.odin, word, found.name))
				continue
			}
			found = d
			if check_input_procedure(c, d, word, params) do call_input_procedure(c, d, word, params, t)
		}
	}
	close(c)
	c.f = nil
}

// The parameters of a procedure that's marked with this word, when it's for the input `t`: nil for another's, and for
// one that takes none, which is said
@(private = "file")
input_parameters :: proc(c: ^Compiler, d: ^Decl, word: string, t: ^Type) -> []Param {
	TAKES :: "a @(%s) procedure takes the input to change: `controls: ^Controls`"
	params := params_of(c, d, nil)
	if len(params) == 0 {
		error_at(c, d.ident.pos, fmt.aprintf(TAKES, word))
		return nil
	}
	if params[0].node == nil do return nil // It has been said
	if params[0].variadic || len(params) > 1 && (params[1].variadic || params[1].node == nil) {
		error_at(
			c,
			d.ident.pos,
			fmt.aprintf("a @(%s) procedure's parameters are single ones, with their types", word),
			SAMPLE_FORM if word == "sample" else "`proc(controls: ^Controls)`",
		)
		return nil
	}
	of := need_type(c, {file = d.file}, params[0].node)
	if of.kind != .Pointer || role_of(of.elem) != "input" {
		error_at(c, d.ident.pos, fmt.aprintf(TAKES, word))
		return nil
	}
	params[0].type = of
	return params if of.elem == t else nil
}

@(private = "file")
SAMPLE_FORM :: "`proc(controls: ^Controls, devices: sim.Devices)`"

@(private = "file")
check_input_procedure :: proc(c: ^Compiler, d: ^Decl, word: string, params: []Param) -> bool {
	if lit := proc_lit_of(d); lit.type.results != nil && len(lit.type.results.list) > 0 {
		error_at(
			c,
			d.ident.pos,
			fmt.aprintf("a @(%s) procedure gives nothing back", word),
			"it changes the input that it's given: `controls: ^Controls`",
		)
		return false
	}
	if word == "sample" {
		if len(params) == 2 do params[1].type = need_type(c, {file = d.file}, params[1].node)
		if len(params) != 2 || !api_named(params[1].type, "Devices") {
			error_at(c, d.ident.pos, "a @(sample) procedure takes the input and the devices", SAMPLE_FORM)
			return false
		}
	} else if len(params) != 1 {
		error_at(c, d.ident.pos, fmt.aprintf("a @(%s) procedure takes the input alone", word))
		return false
	}
	return true
}

// Purr's own function for it, which has the input's fields as its own variables: they go into a struct for the
// procedure and back
@(private = "file")
call_input_procedure :: proc(c: ^Compiler, d: ^Decl, word: string, params: []Param, t: ^Type) {
	inst := instance(c, d, params, nil, d.ident.pos)
	if inst == nil do return
	if calls_the_match(c, d) {
		error_at(c, d.ident.pos, fmt.aprintf("a @(%s) procedure can't read or change the match", word))
	}
	c.out.pos = d.ident.pos
	devices := word == "sample"
	name := "Sample" if devices else "Sanitize" if word == "sanitize" else "Extrapolate"
	emit(c, "%s(%s)", name, "Devices odin_devices" if devices else "")
	open(c)
	emit(c, "mut var odin_all = %s;", struct_from(c, t, ""))
	emit(c, "%s(odin_all%s);", inst.name, ", odin_devices" if devices else "")
	back: [dynamic]string
	for field in t.fields {
		if field.name != "_" do append(&back, fmt.aprintf("%s = odin_all.%s;", field.purr, field.purr))
	}
	emit(c, "%s", strings.join(back[:], " "))
	close(c)
}
