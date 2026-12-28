


package compiler

import "core:fmt"
import "core:math"
import "core:odin/ast"
import "core:odin/tokenizer"
import "core:strconv"
import "core:strings"

Local_Kind :: enum {
	Variable,
	Parameter, // By value: it never changes
	Pointer, // A `^T` parameter, or a local pointer: another name for a place
	Constant,
	Type,
	Procedure, // A parameter of a procedure type, or a procedure declared inside another
	Query,
	Row,
}

Local :: struct {
	name:       string,
	kind:       Local_Kind,
	type:       ^Type,
	text:       string, // Purr, for a variable its name
	place:      Operand,
	offset:     int, // Where it's declared
	file:       ^Source_File,
	row:        ^Row,
	asked:      []bool, // Of a query and its rows: which of their fields something uses
	split:      []string, // Of a row that's a parameter: its fields' names
	decl:       ^Decl, // A procedure's
	read_only:  bool, // A `[]T` parameter that nothing in the procedure writes through
	narrow:     string, // Its text as a Purr int, when it always fits one
	steady:     bool, // A variable that never changes
	live:       bool, // A parameter of a system's: the match's own, which something else can change
	raw:        string, // An input's name in Purr, whose values `text` has in a struct
	raw_used:   bool,
	any_offset: bool,
	itself:     bool, // A singleton's parameter
	born:       int, // A pointer's: how much had been changed when it was made
	made:       int, // Which it is of all that have been declared
}

Function :: struct {
	decl:                         ^Decl,
	env:                          Env,
	instance:                     ^Instance,
	scopes:                       [dynamic]map[string]^Local,
	names:                        map[string]bool,
	temps:                        int,
	results:                      []^Type,
	named:                        [dynamic]^Local, // The results' variables, when they have names
	targets:                      [dynamic]^Target,
	jumps:                        int,
	// One whose values go into a singleton's fields, each by itself: Purr can't copy a grid
	filled:                       ^ast.Comp_Lit,
	mutated:                      map[int]bool, // Declared at these offsets, and changed or pointed at somewhere
	effects:                      bool, // It changes something it was given, or the match
	waits:                        bool, // A task
	system:                       string, // What runs it, for errors; "" for a helper
	defers:                       [dynamic]Deferred,
	constant:                     bool, // No procedure at all: the value of a constant
	copied:                       ^ast.Expr, // Is put somewhere, and Purr copies it there
	target:                       ^ast.Node, // What's being changed: a place, and not what's in it
	pin:                          int, // Above 0: a place outlives this statement, so what its indices are now is kept
	generic:                      bool, // Odin's export has the generic procedure, not this instance of it
	holders:                      int,
	held:                         [dynamic]Held,
	raised:                       [dynamic]Raised,
	serial:                       int,
	clauses:                      []^ast.Case_Clause,
	next_clause:                  ^ast.Case_Clause,
	// Every place that's been changed, in the order the statements have. Of two branches, neither sees the other's
	writes:                       [dynamic]string,
	aside:                        [dynamic]string, // Those of the branches beside this one
	whole:                        [dynamic]string, // Those that were given another value whole, or could be
	late:                         [dynamic]string, // Those before a break, for what's after the loop
	log:                          [dynamic]string, // All of them, whichever way they were on
	made:                         int, // How many names have been declared
	uses:                         [dynamic]Pointer_Use,
	clause_defers, clause_scopes: int, // How many there were when the case began
	clause_types:                 map[string]^Type,
	outside:                      [dynamic]map[string]^Type, // `env.types` before each scope
}

Pointer_Use :: struct {
	local: ^Local,
	node:  ^ast.Node,
}

// A scope's constants are what a generic name was around it, so what's known of those goes with it too
push_scope :: proc(c: ^Compiler) {
	append(&c.f.scopes, map[string]^Local{})
	append(&c.f.outside, c.f.env.types)
}

pop_scope :: proc(c: ^Compiler) {
	pop(&c.f.scopes)
	c.f.env.types = pop(&c.f.outside)
}

find_local :: proc(c: ^Compiler, name: string) -> ^Local {
	#reverse for s in c.f.scopes {
		if l, ok := s[name]; ok do return l
	}
	return nil
}

// A name for the Purr function that nothing else in it has
fresh_name :: proc(c: ^Compiler, name: string) -> string {
	base := safe_name(name)
	result := base
	for i := 2; c.f.names[result] || c.taken[result] || global_uses(c, result, true); i += 1 {
		result = fmt.aprintf("%s_%d", base, i)
	}
	c.f.names[result] = true
	c.inside[result] = true
	return result
}

// Whether something at the top of a package could come to have this name in Purr. A procedure that's called by its
// title there leaves its own name to others
global_uses :: proc(c: ^Compiler, name: string, titled := false) -> bool {
	for p in c.ordered {
		if !p.api {
			if d, found := p.scope[name]; found && (!titled || d.kind != .Procedure || global_name(c, d) == name) {
				return true
			}
			for d in p.private {
				if d.name == name && (!titled || d.kind != .Procedure || global_name(c, d) == name) do return true
			}
		}
	}
	return false
}

declare :: proc(c: ^Compiler, l: Local) -> ^Local {
	result := new(Local)
	result^ = l
	result.born = len(c.f.writes)
	c.f.made += 1
	result.made = c.f.made
	c.f.scopes[len(c.f.scopes) - 1][l.name] = result
	return result
}

temp_name :: proc(c: ^Compiler) -> string {
	c.f.temps += 1
	return fmt.aprintf("odin_t%d", c.f.temps)
}

// The match's singleton as a value: a struct of what its fields are now
its_values :: proc(c: ^Compiler, op: Operand) -> Operand {
	if !op.itself || op.type.kind != .Struct do return op
	b: strings.Builder
	fmt.sbprintf(&b, "%s {{ ", purr_type(c, op.type))
	n := 0
	for f in op.type.fields {
		if f.name != "_" {
			fmt.sbprintf(&b, "%s%s = %s.%s", ", " if n > 0 else "", f.purr, op.text, f.purr)
			n += 1
		}
	}
	strings.write_string(&b, " }")
	op := op
	op.mode, op.itself, op.text = .Value, false, strings.to_string(b)
	if op.origin == "" {
		op.origin =
			op.local.text if op.local != nil && op.local.text != "" else op.local.place.text if op.local != nil else ""
	}
	return op
}

// Keeps what `op` gives now in a variable of its own
keep :: proc(c: ^Compiler, op: Operand, mutable := false) -> Operand {
	if op.mode != .Value && op.mode != .Place do return op
	if op.type.kind == .Pointer do return op // A place stays one
	if op.itself do return keep(c, its_values(c, op), mutable)
	name := temp_name(c)
	emit(c, "%s %s = %s;", declares(c, op.type, mutable), name, op.text)
	return {
		mode   = .Value,
		type   = op.type,
		text   = name,
		node   = op.node,
		owned  = op.owned,
		origin = op.origin,
		at     = op.at,
		key    = op.key,
	}
}

// A literal has its type from where it goes in Purr, and here it goes nowhere. In a constant there's no place to keep
// it, and Purr takes `[1, 2][0]`
typed :: proc(c: ^Compiler, op: Operand) -> Operand {
	return(
		keep(c, op) if op.mode == .Value && !c.f.constant && (strings.has_prefix(op.text, "[") || op.text == "default") else op \
	)
}

// `default.x` and `default[1]` are nothing in Purr: a part of zeros is zero
@(private = "file")
part_of :: proc(c: ^Compiler, whole, part: Operand) -> Operand {
	part := part
	if c.f.constant && whole.mode == .Value && whole.text == "default" && part.mode == .Value {
		part.text = zero_text(c, part.type)
	}
	return part
}

// What's worked out and then not used: whatever it changes is changed all the same, and it can still go wrong
discard :: proc(c: ^Compiler, op: Operand) {
	if op.mode == .Value && (op.effects || strings.contains_rune(op.text, '(')) do emit(c, "_ = %s;", op.text)
}

// Makes ready for texts that are used in another order than they're written in, more than once or not at all: when one
// of them changes something, each is worked out now, in order
once :: proc(c: ^Compiler, ops: []Operand) {
	effects := false
	for op in ops do effects |= op.effects
	if effects {
		for &op in ops {
			if !settled(op) do op = keep(c, op)
		}
	}
}

// Whether giving it later gives the same: a constant, or something this function never changes
settled :: proc(op: Operand) -> bool {return op.mode != .Value && op.mode != .Place || !op.reads && !op.effects}

// Lowers several expressions in order. When a later one needs statements of its own first, what the earlier ones give
// is kept from before those, so that everything still happens left to right.
Pending :: struct {
	expr:   ^ast.Expr,
	hint:   ^Type,
	copied: bool,
}

lower_list :: proc(c: ^Compiler, list: []Pending) -> []Operand {
	result := make([]Operand, len(list))
	for p, i in list {
		mark := len(c.out.lines)
		if p.copied do c.f.copied = ast.unparen_expr(p.expr)
		result[i] = read_from(c, lower_expr(c, p.expr, p.hint))
		if len(c.out.lines) > mark && i > 0 do keep_before(c, result[:i], mark)
	}
	for &op, i in result {
		if !seen_as_it_was(c, op, list[i].expr) do op = invalid(c)
	}
	return result
}

// Odin keeps a text, a vector or a struct where it is while it works out what comes next, and may read it only after
// that
seen_as_it_was :: proc(
	c: ^Compiler,
	op: Operand,
	node: ^ast.Node,
	what := "what comes after this changes it",
) -> bool {
	if op.origin == "" || op.type == nil do return true
	#partial switch op.type.kind {
	case .Basic:
		if !is_string(op.type) do return true
	case .Array, .Enum_Array, .Matrix, .Quaternion, .Struct, .Union, .Maybe, .Dynamic, .Map:
	case:
		return true
	}
	for w in c.f.writes[min(op.at, len(c.f.writes)):] {
		moved := false
		for list in op.lists do moved |= replaces(w, list)
		if !moved && !overlap(w, op.origin) do continue
		fail(
			c,
			node,
			fmt.aprintf("%s, and Odin may read it before or after", what),
			"work that out in a statement before",
		)
		return false
	}
	return true
}

// To lower something only to see what comes of it: nothing is said or kept of that
Try :: struct {
	quiet:                           bool,
	lines, temps, writes, log, uses: int,
}

begin_try :: proc(c: ^Compiler) -> Try {
	saved := Try{c.f.env.quiet, len(c.out.lines), c.f.temps, len(c.f.writes), len(c.f.log), len(c.f.uses)}
	c.f.env.quiet = true
	return saved
}

end_try :: proc(c: ^Compiler, saved: Try) {
	c.f.env.quiet, c.f.temps = saved.quiet, saved.temps
	resize(&c.out.lines, saved.lines)
	resize(&c.f.writes, saved.writes)
	resize(&c.f.log, saved.log)
	resize(&c.f.uses, saved.uses)
}

// What type an expression has, with nothing said or done about it
quiet_type :: proc(c: ^Compiler, e: ^ast.Expr) -> ^Type {
	saved := begin_try(c)
	op := deref(lower_expr(c, e, nil))
	end_try(c, saved)
	return op.type if op.mode != .Invalid && op.mode != .Tuple else nil
}

keep_before :: proc(c: ^Compiler, ops: []Operand, mark: int) {
	needed := false
	for op in ops do needed |= !settled(op) && op.type.kind != .Pointer
	if !needed do return
	after := cut(c, mark)
	for &op in ops {
		if !settled(op) && op.type.kind != .Pointer do op = keep(c, op)
	}
	paste(c, after)
}

op_error :: proc(ops: ..Operand) -> bool {
	for o in ops {
		if o.mode == .Invalid do return true
	}
	return false
}

// --------------------------------------------------------------------------------------------------------------- names

entity_at :: proc(c: ^Compiler, file: ^Source_File, offset: int) -> (^Export_Entity, bool) {
	i, ok := file.uses[offset]
	if !ok do i, ok = file.defs[offset]
	if !ok || i >= len(c.export.entities) do return nil, false
	return &c.export.entities[i], true
}

// What `d` is another name for: `throw :: throw_rock`
next_name :: proc(c: ^Compiler, d: ^Decl) -> ^Decl {
	if d.kind != .Constant || d.value == nil do return nil
	next := decl_of(c, d.file, d.value)
	return next if next != d else nil
}

// Odin's checker and this translator have to mean the same thing by a name
agree :: proc(c: ^Compiler, ident: ^ast.Ident, file: ^Source_File, offset: int, decl: ^Decl = nil) {
	if len(c.chosen) > 0 && c.chosen[fmt.tprintf("%s:%d", file.path, offset)] do return
	e, ok := entity_at(c, c.f.env.file, ident.pos.offset)
	if !ok || e.file < 0 || e.kind == "Import" || c.f.env.quiet do return
	if e.offset != offset || !same_path(normal(c.export.files[e.file]), file.path) {
		// Odin names what an alias is of
		if decl != nil {
			for d := next_name(c, decl); d != nil; d = next_name(c, d) {
				if d.kind == .Group ||
				   e.offset == d.ident.pos.offset && same_path(normal(c.export.files[e.file]), d.file.path) {
					return
				}
			}
		}
		line := 1 + strings.count(file.tree.src[:min(offset, len(file.tree.src))], "\n")
		error_at(
			c,
			ident.pos,
			fmt.aprintf(
				"internal: %s is taken for the one at %s(%d), and Odin means another",
				ident.name,
				file.path,
				line,
			),
			"please report this",
		)
	}
}

lower_ident :: proc(c: ^Compiler, x: ^ast.Ident) -> Operand {
	if l := find_local(c, x.name); l != nil {
		if !l.any_offset && !(l.decl != nil && l.decl.kind == .Group) do agree(c, x, l.file, l.offset)
		op := Operand {
			type   = l.type,
			text   = l.text,
			node   = x,
			local  = l,
			reads  = true,
			narrow = l.narrow,
			itself = l.itself,
		}
		if l.raw != "" do l.raw_used = true
		switch l.kind {
		case .Variable:
			op.mode = .Place
			op.reads = !l.steady
		case .Parameter:
			op.mode = .Value
			op.reads = l.live
		case .Pointer:
			if !points_still(c, l, x, c.f.writes[min(l.born, len(c.f.writes)):]) do return invalid(c)
			if len(l.place.lists) > 0 do append(&c.f.uses, Pointer_Use{l, x})
			op = l.place
			op.type = l.type
			op.local = l
			op.node = x
			op.mode = .Place
			op.reads = true
		case .Constant:
			op = l.place
			op.node = x
			op = named_maybe(c, op)
		case .Type:
			op.mode = .Type if !is_invalid(l.type) else .Invalid
		case .Procedure:
			op.mode = .Group if l.decl.kind == .Group else .Proc
			op.decl = l.decl
		case .Query:
			op.mode = .Query
			op.row = l.row
		case .Row:
			op.mode = .Row
			op.row = l.row
			op.split = l.split
		}
		return op
	}
	if t, ok := c.f.env.types[x.name]; ok {
		return {mode = .Type, type = t, node = x} if t.kind != .Number else constant(t.elem, t.value)
	}
	if d := find_decl(c, c.f.env.file, x.name); d != nil {
		if d.kind != .Group do agree(c, x, d.file, d.ident.pos.offset, d) // Of a group, Odin names the one it picked
		return decl_operand(c, d, x)
	}
	switch x.name {
	case "true":
		return constant(c.basic[.Untyped_Bool], true)
	case "false":
		return constant(c.basic[.Untyped_Bool], false)
	case "nil":
		return {mode = .Nil, type = c.basic[.Untyped_Nil], node = x}
	}
	if dir, ok := c.f.env.file.imports[x.name]; ok {
		return {mode = .Package, type = c.basic[.Invalid], text = dir, node = x}
	}
	if t := type_of_expr(c, c.f.env, x); t != nil do return {mode = .Type, type = t, node = x}
	return {mode = .Builtin, type = c.basic[.Invalid], name = x.name, node = x}
}

decl_operand :: proc(c: ^Compiler, d: ^Decl, node: ^ast.Expr) -> Operand {
	switch d.kind {
	case .Type:
		return {mode = .Type, type = type_of_decl(c, d), decl = d, node = node}
	case .Procedure:
		return {mode = .Proc, decl = d, type = c.basic[.Invalid], node = node}
	case .Group:
		return {mode = .Group, decl = d, type = c.basic[.Invalid], node = node}
	case .Variable:
		if !attribute(d, "rodata") {
			return fail(
				c,
				node,
				fmt.aprintf(
					"%s is a variable of the program, and a simulation keeps nothing outside the match",
					d.name,
				),
				"keep it in a @(singleton) struct; a table that never changes is a constant, or @(rodata)",
			)
		}
	case .Constant:
		if d.value != nil {
			inner := Env {
				file  = d.file,
				quiet = true,
			}
			if d.node.type == nil {
				if t := type_of_decl(c, d); t != nil && !is_invalid(t) {
					return {mode = .Type, type = t, decl = d, node = node}
				}
				if other := decl_of(c, d.file, d.value); other != nil && other != d {
					for next := next_name(c, other); next != nil; next = next_name(c, other) do other = next
					if other.kind == .Procedure || other.kind == .Group do return decl_operand(c, other, node)
				}
				#partial switch _ in ast.unparen_expr(d.value).derived_expr {
				case ^ast.Struct_Type, ^ast.Union_Type:
					return {mode = .Type, type = c.basic[.Invalid], decl = d, node = node}
				}
			}
			_ = inner
		}
	}
	return constant_of_decl(c, d, node)
}

// Purr has no constant of a T?, so its value goes in where it's named, by way of a function that says what it is
@(private = "file")
named_maybe :: proc(c: ^Compiler, op: Operand) -> Operand {
	if op.mode != .Value || op.type.kind != .Maybe || c.f == nil || c.f.constant do return op
	result := op
	p := purr_type(c, op.type)
	result.text = fmt.aprintf(
		"%s()",
		helper(c, fmt.aprintf("some_%s", identifier(p)), fmt.aprintf("%s NAME() {{ return %s; }}", p, op.text)),
	)
	return result
}

// A constant of a package. One number or text goes in where it's named; a struct or a table is a `const` of its own in
// Purr.
constant_of_decl :: proc(c: ^Compiler, d: ^Decl, node: ^ast.Expr) -> Operand {
	if known, ok := d.constant.?; ok {
		known.node = node
		return named_maybe(c, known)
	}
	if d.value == nil do return fail(c, node, fmt.aprintf("%s has no value", d.name))
	// The type has these values by itself in Purr
	if attribute(d, "initial") {
		if t := initial_type(c, d); t != nil && !is_record(t) && initial_of(c, t) == d {
			return {
				mode  = .Value,
				type  = t,
				text  = fmt.aprintf("%s {{ }}", purr_type(c, t)),
				owned = true,
				node  = node,
			}
		}
	}
	if d.busy do return fail(c, d.ident, fmt.aprintf("%s is made of itself", d.name))
	d.busy = true
	defer d.busy = false
	env := Env {
		file = d.file,
	}
	want: ^Type
	if d.node.type != nil do want = need_type(c, env, d.node.type)
	op := constant_expr(c, env, d.value, want)
	if op.mode == .Invalid {
		d.constant = op
		return op
	}
	if op.mode == .Constant {
		if want != nil do op = constant_as(c, op, want, d.value)
		d.constant = op
		return named_maybe(c, op)
	}
	if op.mode == .Nil {
		d.constant = op
		return op
	}
	if op.mode != .Value do return fail(c, node, fmt.aprintf("%s can't be used in a simulation", d.name))
	if want != nil do op = constant_as(c, op, want, d.value)
	if op.mode == .Invalid {
		d.constant = op
		return op
	}
	if holds_storage(op.type) {
		return fail(
			c,
			d.value,
			"a constant of a simulation can't hold a list or a map",
			"a slice can be in one: []T{...}",
		)
	}
	if op.effects do return fail(c, d.value, "this has to be known when the game is built")
	if op.type.kind == .Maybe {
		d.constant = op
		return named_maybe(c, op)
	}
	// #load, which has a name of its own
	if is_loaded(op) {
		d.constant = op
		return op
	}
	if op.type.kind == .Slice {
		// A part of another constant
		if c.f != nil && c.f.constant {
			op.node = node
			return op
		}
		result := kept_slice(c, op, global_name(c, d), d.order, d.ident.pos)
		d.constant = result
		result.node = node
		return result
	}
	// Which row it is
	if is_record(op.type) {
		op.owned = false
		d.constant = op
		return op
	}
	if attribute(d, "purr") && d.pkg.api {
		op.text = d.purr
		op.reads = false
		d.constant = op
		return op
	}
	// sim.NONE
	if op.text == "default" {
		d.constant = op
		return op
	}
	name := global_name(c, d)
	saved := c.out
	c.out = new_chunk(c, d.order, "", d.ident.pos)
	emit(c, "const %s %s = %s;", purr_type(c, op.type), name, op.text)
	c.out = saved
	result := Operand {
		mode = .Value,
		type = op.type,
		text = name,
	}
	d.constant = result
	result.node = node
	return result
}

// What #load gives, which has a name of its own
is_loaded :: proc(op: Operand) -> bool {
	return op.mode == .Value && strings.has_prefix(op.text, "odin_file") && strings.last_index_any(op.text, " (+") < 0
}

// A constant slice, as the one row that holds it
kept_slice :: proc(c: ^Compiler, op: Operand, name: string, order: int, pos: Pos) -> Operand {
	holder := fmt.aprintf("odin_list_%s", identifier(purr_type(c, op.type.elem)))
	saved := c.out
	if !c.taken[holder] {
		c.taken[holder] = true
		c.out = new_chunk(c, 1 << 29, holder, pos)
		emit(c, "data %s {{ %s v; }}", holder, purr_type(c, op.type))
	}
	c.out = new_chunk(c, order, "", pos)
	emit(c, "data %s %s {{ v = %s }}", holder, name, op.text)
	c.out = saved
	return {mode = .Value, type = op.type, text = fmt.aprintf("%s.%s.v", holder, name)}
}

constant_as :: proc(c: ^Compiler, op: Operand, want: ^Type, node: ^ast.Node, kept := true) -> Operand {
	saved := c.f
	f := Function {
		env = {file = source_of(c, node.pos)},
		constant = kept,
	}
	c.f = &f
	defer c.f = saved
	return convert(c, op, want, node)
}

// --------------------------------------------------------------------------------------------------------- expressions

// An expression whose type is known from where it goes, converted to it
lower_as :: proc(c: ^Compiler, e: ^ast.Expr, want: ^Type) -> Operand {
	return convert(c, lower_expr(c, e, want), want, e)
}

lower_expr :: proc(c: ^Compiler, e: ^ast.Expr, hint: ^Type) -> Operand {
	op := lower_expr_inner(c, e, hint)
	#partial switch x in e.derived_expr {
	case ^ast.Ternary_When_Expr, ^ast.Paren_Expr:
		// It's the one that was chosen
		if op.node != nil do return op
	}
	op.node = e
	return op
}

@(private = "file")
lower_expr_inner :: proc(c: ^Compiler, e: ^ast.Expr, hint: ^Type) -> Operand {
	#partial switch x in e.derived_expr {
	case ^ast.Paren_Expr:
		return lower_expr(c, x.expr, hint)
	case ^ast.Ident:
		return lower_ident(c, x)
	case ^ast.Poly_Type:
		if t := c.f.env.types[x.type.name]; t != nil && t.kind == .Number do return constant(t.elem, t.value)
	case ^ast.Basic_Lit:
		return lower_literal(c, x)
	case ^ast.Implicit:
		return fail(
			c,
			x,
			fmt.aprintf("a simulation has no %s", x.tok.text),
			"it has no allocators, no logger and no threads: Cheetah keeps its memory",
		)
	case ^ast.Undef:
		return fail(
			c,
			x,
			"a simulation can't leave memory uninitialized",
			"leave out `= ---`: a variable starts as zeros",
		)
	case ^ast.Selector_Expr:
		return lower_selector(c, x)
	case ^ast.Implicit_Selector_Expr:
		of := hint
		if of != nil && of.kind == .Maybe do of = of.elem
		if of != nil && of.kind == .Bit_Set do of = of.elem
		if of == nil || of.kind != .Enum {
			return fail(
				c,
				x,
				fmt.aprintf("which enum .%s is of isn't clear here", x.field.name),
				"write the enum's name before it",
			)
		}
		return enum_member(c, of, x.field)
	case ^ast.Index_Expr:
		return lower_index(c, x)
	case ^ast.Matrix_Index_Expr:
		mark, temps := len(c.out.lines), c.f.temps
		m := deref(lower_expr(c, x.expr, nil))
		if op_error(m) do return m
		m = typed(c, m)
		if is_invalid(m.type) do return invalid(c)
		if m.type.kind != .Matrix do return fail(c, x, "only a matrix is indexed by a row and a column")
		at := [3]Operand {
			0 = m,
		}
		at[0].at = len(c.f.writes)
		start := len(c.out.lines)
		for index, i in ([2]^ast.Expr{x.row_index, x.column_index}) {
			before := len(c.out.lines)
			k := lower_expr(c, index, nil)
			if k.mode == .Tuple do k = convert(c, k, nil, index)
			if k.mode == .Invalid do return k
			if k.effects || c.f.pin > 0 && !settled(k) do k = keep_index(c, k, index)
			at[i + 1] = k
			// What comes before is what it was then: the matrix too, when it's a copy
			if len(c.out.lines) > before do keep_before(c, at[0 if m.mode == .Value else 1:i + 1], before)
		}
		// Which matrix it is as well
		if m.loose && len(c.out.lines) > start && c.f.pin == 0 {
			resize(&c.out.lines, mark)
			c.f.temps = temps
			c.f.pin += 1
			defer c.f.pin -= 1
			return lower_expr_inner(c, e, hint)
		}
		m = at[0]
		row, column := at[1], at[2]
		if m.mode == .Place && moved(c, m, x) do return invalid(c)
		return index_into(c, index_into(c, m, column, x), row, x)
	case ^ast.Slice_Expr:
		return lower_slice(c, x)
	case ^ast.Deref_Expr:
		p := lower_expr(c, x.expr, nil)
		if op_error(p) do return p
		if p.type.kind != .Pointer do return fail(c, x, "only a pointer can be followed")
		p.type = p.type.elem
		return p
	case ^ast.Unary_Expr:
		return lower_unary(c, x, hint)
	case ^ast.Binary_Expr:
		return lower_binary(c, x, hint)
	case ^ast.Ternary_If_Expr:
		return lower_choice(c, x, x.cond, x.x, x.y, hint)
	case ^ast.Ternary_When_Expr:
		if what := by_the_build(c, c.f.env.file, x.cond); what != "" {
			return fail(c, x.cond, fmt.aprintf("%s isn't the same in every build", what), BY_THE_BUILD)
		}
		cond := constant_expr(c, c.f.env, x.cond, nil)
		b, ok := cond.value.(bool)
		if !ok do return fail(c, x.cond, "a `when` condition is known when the game is built")
		return lower_expr(c, x.x if b else x.y, hint)
	case ^ast.Or_Else_Expr:
		return lower_or_else(c, x, hint)
	case ^ast.Or_Return_Expr:
		return lower_or_return(c, x.expr, x, .Return, "")
	case ^ast.Or_Branch_Expr:
		label := ""
		if x.label != nil {
			if id, ok := x.label.derived_expr.(^ast.Ident); ok do label = id.name
		}
		return lower_or_return(c, x.expr, x, .Break if x.token.kind == .Or_Break else .Continue, label)
	case ^ast.Type_Assertion:
		both := lower_multi(c, x)
		if op_error(both) do return both
		result := both.parts[0]
		join(&result, both)
		return result
	case ^ast.Type_Cast:
		t := need_type(c, c.f.env, x.type)
		if x.tok.kind == .Transmute do return lower_transmute(c, x, t)
		return cast_to(c, lower_expr(c, x.expr, t), t, x)
	case ^ast.Auto_Cast:
		return fail(c, x, "a simulation has no auto_cast", "write the type: i32(x)")
	case ^ast.Call_Expr:
		return lower_call(c, x, hint)
	case ^ast.Selector_Call_Expr:
		return fail(c, x, "a simulation has no `->` calls")
	case ^ast.Comp_Lit:
		return lower_compound(c, x, hint)
	case ^ast.Proc_Lit:
		return {mode = .Proc, type = c.basic[.Invalid], decl = proc_literal(c, x), node = x}
	case ^ast.Tag_Expr:
		if !harmless(x.name) do return fail(c, x, fmt.aprintf("a simulation has no #%s", x.name))
		return lower_expr(c, x.expr, hint)
	case ^ast.Basic_Directive:
		return fail(c, x, fmt.aprintf("a simulation has no #%s", x.name))
	}
	if t := type_of_expr(c, c.f.env, e); t != nil do return {mode = .Type, type = t, node = e}
	return fail(c, e, "a simulation can't have this expression")
}

// A `#tag` that changes nothing of what's worked out
harmless :: proc(tag: string) -> bool {
	switch tag {
	case "force_inline",
	     "force_no_inline",
	     "bounds_check",
	     "no_bounds_check",
	     "type_assert",
	     "no_type_assert",
	     "column_major",
	     "type":
		return true
	}
	return false
}

deref :: proc(op: Operand) -> Operand {
	op := op
	if op.type != nil && op.type.kind == .Pointer do op.type = op.type.elem
	return op
}

// `1e3`, with no point and no minus, is a whole number: 1e3/7 is 142
@(private = "file")
whole_power :: proc(text: string) -> (n: i128, ok: bool) {
	at := strings.index_any(text, "eE")
	if at < 0 || strings.contains(text, ".") do return
	power := strconv.parse_int(strings.trim_prefix(text[at + 1:], "+"), 10) or_return
	if power < 0 || strings.has_prefix(text[at + 1:], "-") do return
	n = parse_integer(text[:at]) or_return
	for _ in 0 ..< power {
		if n > max(i128) / 10 do return -1, true
		n *= 10
	}
	return n, true
}

lower_literal :: proc(c: ^Compiler, x: ^ast.Basic_Lit) -> Operand {
	text := x.tok.text
	#partial switch x.tok.kind {
	case .Integer:
		n, ok := parse_integer(text)
		if !ok do return fail(c, x, "this number isn't one a simulation can have")
		return constant(c.basic[.Untyped_Int], n)
	case .Float:
		if strings.has_prefix(text, "0h") {
			digits, _ := strings.remove_all(text[2:], "_")
			bits, ok := strconv.parse_u64_of_base(digits, 16)
			if !ok || len(digits) != 8 && len(digits) != 16 {
				return fail(c, x, "this number isn't one a simulation can have")
			}
			value := f64(transmute(f32)u32(bits)) if len(digits) == 8 else transmute(f64)bits
			if math.is_nan(value) && bits != (0x7fc00000 if len(digits) == 8 else 0x7ff8000000000000) {
				return fail(c, x, "a match has one value that isn't a number", "0h7fc00000 is it")
			}
			return constant(c.basic[.Untyped_Float], untyped_float(value))
		}
		if n, whole := whole_power(text); whole {
			if n < 0 {
				return fail(
					c,
					x,
					"Odin has this as a whole number, and it's bigger than those that can be worked with here",
					"with a point it's the same as a float: 1.0e39",
				)
			}
			return constant(c.basic[.Untyped_Int], n)
		}
		v, ok := exact_parse(text)
		if !ok do return fail(c, x, "this number isn't one a simulation can have")
		return constant(c.basic[.Untyped_Float], v)
	case .Rune:
		s, _, ok := unquote(text)
		if !ok do return fail(c, x, "this isn't a character")
		for r in s do return constant(c.basic[.Untyped_Rune], i128(r))
	case .String:
		s, _, ok := unquote(text)
		if !ok do return fail(c, x, "this text has an escape there is none of")
		return constant(c.basic[.Untyped_String], strings.clone(s))
	}
	return fail(c, x, "a simulation can't have this literal")
}

parse_integer :: proc(text: string) -> (n: i128, ok: bool) {
	s, base := text, i128(10)
	if len(s) > 2 && s[0] == '0' {
		switch s[1] {
		case 'x', 'X':
			base = 16
		case 'b', 'B':
			base = 2
		case 'o', 'O':
			base = 8
		case 'z', 'Z':
			base = 12
		case 'd', 'D':
			base = 10
		case:
			base = 0
		}
		if base == 0 {
			base = 10
		} else {
			s = s[2:]
		}
	}
	for r in s {
		d: i128
		switch r {
		case '_':
			continue
		case '0' ..= '9':
			d = i128(r - '0')
		case 'a' ..= 'f':
			d = i128(r - 'a') + 10
		case 'A' ..= 'F':
			d = i128(r - 'A') + 10
		case:
			return 0, false
		}
		if d >= base || n > 1 << 100 do return 0, false
		n = n * base + d
	}
	return n, true
}

enum_member :: proc(c: ^Compiler, t: ^Type, name: ^ast.Ident) -> Operand {
	for v in t.values {
		if v.name == name.name do return literal(c, v.value, t, name)
	}
	return fail(c, name, fmt.aprintf("%s has no %s", t.odin, name.name))
}

lower_selector :: proc(c: ^Compiler, x: ^ast.Selector_Expr) -> Operand {
	if id, is := x.expr.derived_expr.(^ast.Ident); is {
		if l := find_local(c, id.name); l != nil && l.raw != "" {
			agree(c, id, l.file, l.offset)
			return member(c, {mode = .Value, type = l.type, text = l.raw, local = l}, x.field.name, x)
		}
	}
	of := lower_expr(c, x.expr, nil)
	name := x.field.name
	#partial switch of.mode {
	case .Invalid:
		return of
	case .Package:
		if p, read := c.packages[of.text]; read {
			d, has := p.scope[name]
			if !has do return fail(c, x, fmt.aprintf("%s has no %s", p.name, name))
			same_in_all(c, d)
			if d.kind != .Group do agree(c, x.field, d.file, d.ident.pos.offset, d)
			return decl_operand(c, d, x)
		}
		// core: and vendor: aren't the simulation's. Their constants are numbers all the same
		if e, ok := entity_at(c, c.f.env.file, x.field.pos.offset); ok && e.kind == "Constant" {
			if e.type >= 0 {
				switch c.export.types[e.type] {
				case "untyped integer":
					if n, fine := parse_integer(e.value); fine do return constant(c.basic[.Untyped_Int], n)
				case "untyped float", "f64", "f32":
					b :=
						Basic.Untyped_Float if c.export.types[e.type] == "untyped float" else .F64 if c.export.types[e.type] == "f64" else .F32
					if v, fine := exact_parse(e.value); fine {
						return constant(c.basic[b], v) if b == .Untyped_Float else literal(c, v, c.basic[b], x)
					}
				}
			}
		}
		return fail(
			c,
			x,
			fmt.aprintf(
				"%s.%s can't run in a match",
				x.expr.derived_expr.(^ast.Ident).name if is_ident(x.expr) else of.text,
				name,
			),
			hint_for(of.text, name),
		)
	case .Type:
		if of.type != nil && of.type.kind == .Enum do return enum_member(c, of.type, x.field)
		return fail(c, x, fmt.aprintf("%s has no %s", of.type.odin, name))
	case .Row:
		return row_member(c, of, x)
	case .Nil, .None, .Proc, .Group, .Builtin, .Query:
		return fail(c, x, "this has no fields")
	case .Tuple:
		of = convert(c, of, nil, x.expr)
	}
	of = typed(c, deref(of))
	return part_of(c, of, member(c, of, name, x))
}

is_ident :: proc(e: ^ast.Expr) -> bool {
	_, ok := e.derived_expr.(^ast.Ident)
	return ok
}

hint_for :: proc(pkg, name: string) -> string {
	if strings.has_prefix(pkg, "core:math/rand") {
		return "draw from a sim.Random that the match keeps: sim.next_float(&match.random)"
	}
	if strings.has_prefix(pkg, "core:math") {
		return fmt.aprintf(
			"its result can differ between machines: sim.%s gives every one the same bits",
			"length" if name == "vector_length" || name == "length" else name,
		)
	}
	if strings.has_prefix(pkg, "core:time") {
		return "take a `time: sim.Time` parameter: time.dt, time.t and time.tick are the match's own"
	}
	if strings.has_prefix(pkg, "core:fmt") do return "sim.format makes text, and sim.print writes a line"
	if strings.has_prefix(pkg, "core:strings") {
		return "the sim package has what text needs: contains, index_of, substring, format"
	}
	if strings.has_prefix(pkg, "core:slice") do return "sim.sort sorts a list; a loop does the rest"
	return "only the simulation's own code and the sim package run in one"
}

// `v + V{}`: Purr's `default` takes its type from where it goes, and here it goes nowhere
zeros_literal :: proc(c: ^Compiler, t: ^Type, node: ^ast.Node) -> Operand {
	if !is_vector(t) && t.kind != .Matrix && t.kind != .Quaternion {
		return {mode = .Value, type = t, owned = true, text = zero_text(c, t)}
	}
	return broadcast(c, constant(c.basic[.Untyped_Int], i128(0)), t, node)
}

// The `using` field of a struct that has this part of a vector: `box.x` with `using at: [2]f32`
with_axis :: proc(t: ^Type, name: string) -> string {
	if t.kind != .Struct || len(name) != 1 do return ""
	k := max(strings.index_byte("xyzw", name[0]), strings.index_byte("rgba", name[0]))
	for f in t.fields {
		if f.using_it &&
		   (f.type.kind == .Array && f.type.count <= 4 && k >= 0 && k < f.type.count ||
				   with_axis(f.type, name) != "") {
			return f.name
		}
	}
	return ""
}

member :: proc(c: ^Compiler, of: Operand, name: string, node: ^ast.Node) -> Operand {
	of := of
	// Purr takes `P.T { }.x` for two statements
	if of.mode == .Value && strings.has_suffix(of.text, "}") do of.text = fmt.aprintf("(%s)", of.text)
	result := of
	result.decl, result.itself = nil, false
	#partial switch of.type.kind {
	case .Array:
		at := make([]int, len(name))
		for r, i in name {
			k := strings.index_rune("xyzw", r)
			if k < 0 do k = strings.index_rune("rgba", r)
			if k < 0 || k >= of.type.count || len(name) > 4 {
				return fail(c, node, fmt.aprintf("%s has no %s", of.type.odin, name))
			}
			at[i] = k
		}
		if !is_vector(of.type) {
			if len(at) > 1 do return fail(c, node, "only a vector of 2 to 4 numbers has several of its parts at once")
			result.type = of.type.elem
			result.text = fmt.aprintf("%s[%d]", of.text, at[0])
			result.indexed = true
			return result
		}
		b: strings.Builder
		for k in at do strings.write_rune(&b, AXES[k])
		if of.mode == .Constant do return fail(c, node, "internal: a constant vector")
		result.text = fmt.aprintf("%s.%s", of.text, strings.to_string(b))
		result.type = of.type.elem if len(at) == 1 else array_of(c, len(at), of.type.elem)
		if len(at) > 1 do result.indexed = true // Several parts can be assigned, not passed to change
		return result
	case .Quaternion:
		if len(name) != 1 || strings.index_byte("xyzw", name[0]) < 0 {
			return fail(c, node, fmt.aprintf("a quaternion has x, y, z and w, no %s", name))
		}
		result.type = c.basic[.F32]
		result.text = fmt.aprintf("%s.value.%s", of.text, name)
		return result
	case .Struct:
		if t := purr_type(c, of.type) if is_record(of.type) else "";
		   strings.contains_rune(t, '.') && strings.has_prefix(of.text, fmt.tprintf("%s.", t)) {
			// Purr takes `Animator.Clip.row.rate` for something in a namespace
			result.text = fmt.aprintf(
				"%s(%s)",
				helper(
					c,
					fmt.aprintf("row_of_%s", identifier(t)),
					fmt.aprintf("%s NAME(%s row)\n{{\n    return row;\n}}", t, t),
				),
				of.text,
			)
		}
		path, ok := find_field(of.type, name)
		// Within another row that's the value itself: Cheetah 0.54 reads there only what's of a field declared earlier
		if given, known := c.given[of.text]; known && ok && c.f.constant && is_record(of.type) {
			value, set := given[path[0].purr]
			if !set {
				value = {
					mode = .Value,
					type = path[0].type,
					text = zero_text(c, path[0].type),
				}
			}
			for f in path[1:] do value = part_of(c, value, member(c, value, f.name, node))
			return value
		}
		if field := with_axis(of.type, name); !ok && field != "" {
			inner := member(c, of, field, node)
			return member(c, inner, name, node) if inner.mode != .Invalid else inner
		}
		if !ok do return fail(c, node, fmt.aprintf("%s has no field %s", of.type.odin, name))
		at := of.type
		for f in path {
			// A Ref is its Entity, a Previous its component
			if at.purr != "" && f.using_it {
				result.refers = at if is_entity(at) else nil
				at = f.type
				continue
			}
			if f.type.kind == .Pointer {
				return fail(c, node, "a simulation can't keep pointers in a struct", "keep an Entity or an index")
			}
			if is_entity(at) {
				return fail(
					c,
					node,
					"what an Entity is made of isn't for a simulation to read",
					"compare entities with ==",
				)
			}
			if api_named(at, "Random") do return fail(c, node, "a generator's state is its own")
			result.text = fmt.aprintf("%s.%s", result.text, f.purr)
			at = f.type
		}
		result.type = path[len(path) - 1].type
		// Read by itself it's any entity, with the component or without
		if result.refers != nil && c.f.target != node {
			result.text = fmt.aprintf(
				"%s(%s)",
				helper(c, "any_entity", "Entity NAME(Entity e)\n{\n    return e;\n}"),
				result.text,
			)
			result.reads |= of.mode == .Place
			result.mode, result.refers, result.local = .Value, nil, nil
		}
		if is_record(of.type) {
			result.mode = .Value
			result.owned = false
		}
		return result
	}
	return fail(c, node, fmt.aprintf("a %s has no field %s", of.type.odin, name))
}

// The number a list or an array is read at, as a Purr int
index_text :: proc(c: ^Compiler, op: Operand) -> string {
	if op.mode == .Constant do return integer_text(op.value.(i128) or_else 0, false)
	if op.type.kind == .Enum do return fmt.aprintf("int(%s)", op.text)
	if op.narrow != "" do return op.narrow
	// Beyond an int it's no index, whatever its lower half says
	if in_long(op.type) {
		return fmt.aprintf(
			"%s(%s)",
			helper(c, "index", "int NAME(long i)\n{\n    return i >= 0L && i <= 2147483647L ? int(i) : -1;\n}"),
			op.text,
		)
	}
	if is_basic(op.type, .U8) || is_basic(op.type, .Rune) do return number_cast(c, op.type, c.basic[.I32], op.text)
	return op.text
}

lower_index :: proc(c: ^Compiler, x: ^ast.Index_Expr) -> Operand {
	hint: ^Type
	mark, temps := len(c.out.lines), c.f.temps
	of := deref(lower_expr(c, x.expr, nil))
	if of.mode == .Tuple do of = convert(c, of, nil, x.expr)
	if of.mode == .Invalid do return of
	of.at = len(c.f.writes)
	if of.mode == .Query do return fail(c, x, "a query's rows have no order to index by", "loop over them")
	if of.mode == .Type do return fail(c, x, "this isn't a type a simulation has")
	of = typed(c, of)
	if of.type.kind == .Map || of.type.kind == .Enum_Array do hint = of.type.map_key
	middle := len(c.out.lines)
	i := lower_expr(c, x.index, hint)
	if i.mode == .Invalid do return i
	// `a[i][next(&i)]`: the first index is what it was before
	if of.loose && (i.effects || len(c.out.lines) > middle) {
		resize(&c.out.lines, mark)
		c.f.temps = temps
		c.f.pin += 1
		of = deref(lower_expr(c, x.expr, nil))
		c.f.pin -= 1
		of.at = len(c.f.writes)
		middle = len(c.out.lines)
		i = lower_expr(c, x.index, hint)
		if op_error(of, i) do return invalid(c)
	}
	// Odin has the list by then, and reads or writes in that one even if the index puts another where it was
	if of.mode == .Place {
		base := of
		if of.type.kind == .Dynamic || of.type.kind == .Slice do base.lists = one_more(of.lists, of.text)
		if moved(c, base, x) do return invalid(c)
	}
	key := i.text if of.type.kind == .Map && i.mode == .Place && !settled(i) else ""
	if i.effects || c.f.pin > 0 && !settled(i) do i = keep_index(c, i, x.index)
	if len(c.out.lines) > middle && of.mode == .Value {
		before := [1]Operand{of}
		keep_before(c, before[:], middle)
		of = before[0]
	}
	result := part_of(c, of, index_into(c, of, i, x))
	if elements, known := c.elements[of.text]; known && c.f.constant && i.mode == .Constant && result.mode == .Value {
		n := i.value.(i128) - (of.type.low if of.type.kind == .Enum_Array else 0)
		if n >= 0 && n < i128(len(elements)) do result.text = elements[n]
	}
	if key != "" do result.key = key
	return result
}

// An index in a variable of its own, still an int of Purr's when it was one
@(private = "file")
keep_index :: proc(c: ^Compiler, i: Operand, node: ^ast.Node) -> Operand {
	i := i
	narrow_text := i.narrow
	if narrow_text != "" {
		i.text = narrow_text
		i.type = c.basic[.I32]
	}
	if i.mode == .Tuple do i = convert(c, i, nil, node)
	i = keep(c, i)
	if narrow_text != "" {
		i.narrow = i.text
		i.text = fmt.aprintf("long(%s)", i.text)
		i.type = c.basic[.Int]
	}
	return i
}

index_into :: proc(c: ^Compiler, of, i: Operand, x: ^ast.Node) -> Operand {
	i := i
	result := of
	result.indexed = true
	result.decl = nil
	result.effects |= i.effects
	result.reads |= i.reads
	result.loose |= !settled(i)
	result.type = of.type.elem
	if of.type.kind == .Map || of.type.kind == .Dynamic do result.lists = one_more(of.lists, of.text)
	#partial switch of.type.kind {
	case .Map:
		i = convert(c, i, of.type.map_key, x)
		result.text = fmt.aprintf("%s[%s]", of.text, i.text)
		return result
	case .Enum_Array:
		i = convert(c, i, of.type.map_key, x)
		if i.mode == .Invalid do return i
		if i.mode == .Constant {
			result.text = fmt.aprintf("%s[%d]", of.text, i.value.(i128) - of.type.low)
		} else if of.type.low == 0 {
			result.text = fmt.aprintf("%s[int(%s)]", of.text, i.text)
		} else {
			result.text = fmt.aprintf("%s[int(%s) - %s]", of.text, i.text, integer_text(of.type.low, false))
		}
		return result
	case .Array, .Dynamic, .Slice:
		if i.mode != .Constant || is_untyped(i.type) {
			i = convert(c, i, c.basic[.Int] if is_untyped(i.type) else nil, x)
		}
		if i.mode == .Invalid do return i
		if i.type.kind == .Enum || !is_integer(i.type) do return fail(c, x, "a list is indexed by a whole number")
		if i.mode == .Constant {
			n := i.value.(i128)
			if n < 0 || of.type.kind == .Array && n >= i128(of.type.count) {
				return fail(c, x, fmt.aprintf("there is no element %d", n))
			}
		}
		if is_vector(of.type) {
			in_column := of.column[0] != "" && of.column[1] == of.text
			if in_column {
				result.mode, result.vector = .Place, of.vector
				result.name = fmt.aprintf("%s\x00%s", of.column[0], index_text(c, i))
			}
			if i.mode == .Constant {
				result.text = fmt.aprintf("%s.%c", of.text, AXES[int(i.value.(i128))])
				result.indexed = of.indexed
				return result
			}
			t, n := purr_type(c, of.type), of.type.count
			e := purr_type(c, of.type.elem)
			name := helper(
				c,
				fmt.aprintf("at_%s", t),
				fmt.aprintf(
					"%s NAME(%s v, int i)\n{{\n    if (i == 0) return v.x;\n    if (i == 1) return v.y;%s%s\n    return %s;\n}}",
					e,
					t,
					"\n    if (i == 2) return v.z;" if n > 2 else "",
					"\n    if (i == 3) return v.w;" if n > 3 else "",
					zero_text(c, of.type.elem),
				),
			)
			// What an assignment to it needs
			if !in_column do result.name, result.vector = fmt.aprintf("%s\x00%s", of.text, index_text(c, i)), of.type
			result.text = fmt.aprintf("%s(%s, %s)", name, of.text, index_text(c, i))
			return result
		}
		result.text = fmt.aprintf("%s[%s]", of.text, index_text(c, i))
		return result
	case .Matrix:
		if i.mode != .Constant || is_untyped(i.type) {
			i = convert(c, i, c.basic[.Int] if is_untyped(i.type) else nil, x)
		}
		if i.mode == .Invalid do return i
		if i.type.kind == .Enum || !is_integer(i.type) do return fail(c, x, "a matrix is indexed by whole numbers")
		result.type = array_of(c, of.type.count, of.type.elem)
		result.indexed = of.indexed
		if i.mode == .Constant {
			n := i.value.(i128)
			if n < 0 || n >= i128(of.type.count) do return fail(c, x, fmt.aprintf("there is no column %d", n))
			result.text = fmt.aprintf("%s.c%d", of.text, n)
			// An element of a list is replaced whole
			if of.mode == .Place && of.indexed {
				result.mode = .Value
				result.column, result.vector = {fmt.aprintf("%s\x00%d", of.text, n), result.text}, of.type
			}
			return result
		}
		t, v := purr_type(c, of.type), purr_type(c, result.type)
		b: strings.Builder
		fmt.sbprintf(&b, "%s NAME(%s m, int i)\n{{\n", v, t)
		for k in 0 ..< of.type.count do fmt.sbprintf(&b, "    if (i == %d) return m.c%d;\n", k, k)
		fmt.sbprintf(&b, "    return %s;\n}}", zero_text(c, result.type))
		result.mode = .Value // It's a copy, that can't be written to
		result.text = fmt.aprintf(
			"%s(%s, %s)",
			helper(c, fmt.aprintf("column_of_%s", t), strings.to_string(b)),
			of.text,
			index_text(c, i),
		)
		if of.mode == .Place {
			result.column, result.vector = {fmt.aprintf("%s\x00%s", of.text, index_text(c, i)), result.text}, of.type
		}
		return result
	case .Basic:
		if is_string(of.type) {
			return fail(
				c,
				x,
				"Odin indexes a text by bytes and a match by characters",
				"sim.char_at(text, index) gives a character",
			)
		}
	}
	return fail(c, x, fmt.aprintf("a %s can't be indexed", of.type.odin))
}

lower_slice :: proc(c: ^Compiler, x: ^ast.Slice_Expr) -> Operand {
	c.f.pin += 1
	of := deref(lower_expr(c, x.expr, nil))
	c.f.pin -= 1
	if of.mode == .Tuple do of = convert(c, of, nil, x.expr)
	if of.mode == .Invalid || of.mode == .Query do return of
	if x.low != nil || x.high != nil {
		return fail(c, x, "a simulation passes a list whole", "pass the list and the two ends")
	}
	#partial switch of.type.kind {
	case .Dynamic, .Array, .Slice, .Enum_Array:
		result := of
		result.name = "slice" // Its type stays what it is: a procedure that takes a `[]T` is made for it
		return result
	}
	return fail(c, x, fmt.aprintf("a %s can't be sliced in a simulation", of.type.odin))
}

lower_unary :: proc(c: ^Compiler, x: ^ast.Unary_Expr, hint: ^Type) -> Operand {
	#partial switch x.op.kind {
	case .And:
		// A place, for a `^T` parameter or a local pointer
		c.f.pin += 1 // It's this place whatever its indices are later
		op := lower_expr(c, x.expr, nil)
		c.f.pin -= 1
		if op.mode == .Invalid do return op
		if op.mode != .Place {
			return fail(
				c,
				x,
				"only a variable, a field or an element has a place of its own",
				"give it a variable first",
			)
		}
		if op.type.kind == .Pointer do return op
		op.type = pointer_to(c, op.type)
		return op
	case .Question:
		return fail(c, x, "a simulation can't have this expression")
	}
	op := lower_expr(c, x.expr, hint)
	if op.mode == .Tuple do op = convert(c, op, nil, x.expr)
	if op.mode == .Invalid do return op
	if op.mode == .Constant {
		v := op.value
		#partial switch x.op.kind {
		case .Add:
			// Another is rounded, as all that's worked out is
			if !is_float(op.type) || is_untyped(op.type) do return op
		case .Sub:
			#partial switch n in v {
			case i128:
				v = -n
			case f64:
				v = -n
			case Exact:
				if whole, is := whole_of(n); is && whole == 0 {
					v = transmute(f64)(u64(1) << 63)
				} else {
					v, _ = exact_op(exact_of(i128(0)), n, .Sub)
				}
			}
		case .Not:
			if b, ok := v.(bool); ok do v = !b
		case .Xor:
			if n, ok := v.(i128); ok {
				if op.type.kind == .Bit_Set {
					v = set_mask(op.type) &~ n
				} else {
					v = wrapped(~n, op.type.basic) if !is_untyped(op.type) else ~n
				}
			}
		}
		if is_untyped(op.type) do return constant(op.type, v)
		if x.op.kind == .Sub && is_integer(op.type) do v = wrapped(v.(i128), op.type.basic)
		return literal(c, v, op.type, x)
	}
	result := value_of(op.type, "")
	join(&result, op)
	#partial switch x.op.kind {
	case .Add:
		result.text = op.text
	case .Sub:
		if op.type.kind == .Array && !is_vector(op.type) {
			if op.effects do op = keep(c, op)
			return array_op(c, op, op, "-", x, true)
		}
		if op.type.kind == .Quaternion && op.effects {
			op = keep(c, op)
			result.effects = false
		}
		if op.type.kind == .Quaternion {
			result.text = fmt.aprintf(
				"quaternion(-%s.value.x, -%s.value.y, -%s.value.z, -%s.value.w)",
				op.text,
				op.text,
				op.text,
				op.text,
			)
			return result
		}
		if op.type.kind == .Matrix do return matrix_from_zero(c, op)
		result.text = wrap(op.type, fmt.aprintf("(-%s)", op.text))
	case .Not:
		result.text = fmt.aprintf("(!%s)", op.text)
	case .Xor:
		if op.type.kind == .Bit_Set {
			result.text = fmt.aprintf("(%s & ~%s)", literal(c, set_mask(op.type), op.type, x).text, op.text)
		} else if op.type.kind == .Basic {
			result.text = wrap(op.type, fmt.aprintf("(~%s)", op.text))
		} else {
			return fail(c, x, "this can't be turned around")
		}
	case:
		return fail(c, x, fmt.aprintf("a simulation has no unary %s", x.op.text))
	}
	return result
}

// The bit of one value. One that the set's integer has no bit for, made of a number, is in no set.
set_bit :: proc(t: ^Type, value: i128) -> i128 {
	low, end := set_bits(t)
	return 1 << uint(value) if value >= low && value < end else 0
}

set_bit_text :: proc(c: ^Compiler, t: ^Type, value: string) -> string {
	low, end := set_bits(t)
	p, one, none := "int", "1", "0"
	if wide_set(t) do p, one, none = "long", "1L", "0L"
	return fmt.aprintf(
		"%s(int(%s))",
		helper(
			c,
			fmt.aprintf("bit_%d_%d", low, end),
			fmt.aprintf(
				"%s NAME(int value)\n{{\n    return value >= %d && value < %d ? %s << value : %s;\n}}",
				p,
				low,
				end,
				one,
				none,
			),
		),
		value,
	)
}

set_mask :: proc(t: ^Type) -> (mask: i128) {
	for v in t.elem.values do mask |= 1 << uint(v.value)
	return
}

is_shift :: proc(k: tokenizer.Token_Kind) -> bool {return k == .Shl || k == .Shr}
is_comparison :: proc(k: tokenizer.Token_Kind) -> bool {
	#partial switch k {
	case .Cmp_Eq, .Not_Eq, .Lt, .Gt, .Lt_Eq, .Gt_Eq:
		return true
	}
	return false
}

is_implicit :: proc(e: ^ast.Expr) -> bool {
	#partial switch x in ast.unparen_expr(e).derived_expr {
	case ^ast.Implicit_Selector_Expr:
		return true
	case ^ast.Comp_Lit:
		return x.type == nil
	case ^ast.Ternary_If_Expr:
		return is_implicit(x.x) || is_implicit(x.y)
	case ^ast.Binary_Expr:
		return is_implicit(x.left) && is_implicit(x.right)
	}
	return false
}

// `quaternion(...)`, whose size can be the other side's to say
@(private = "file")
is_quaternion :: proc(e: ^ast.Expr) -> bool {
	call, is := ast.unparen_expr(e).derived_expr.(^ast.Call_Expr)
	if !is do return false
	id, named := call.expr.derived_expr.(^ast.Ident)
	return named && id.name == "quaternion"
}

// A number with no type yet
@(private = "file")
is_bare :: proc(c: ^Compiler, e: ^ast.Expr) -> bool {
	#partial switch x in ast.unparen_expr(e).derived_expr {
	case ^ast.Basic_Lit:
		return x.tok.kind != .String
	case ^ast.Call_Expr:
		id, ok := x.expr.derived_expr.(^ast.Ident)
		if !ok do return false
		if id.name == "quaternion" {
			for a in x.args {
				if fv, named := a.derived_expr.(^ast.Field_Value); !named || !is_bare(c, fv.value) do return false
			}
			return true
		}
		if !is_least(c, x) &&
		   !(id.name == "len" && find_local(c, id.name) == nil && find_decl(c, c.f.env.file, id.name) == nil) {
			return false
		}
	case ^ast.Unary_Expr:
		return is_bare(c, x.expr)
	case ^ast.Binary_Expr:
		return !is_comparison(x.op.kind) && is_bare(c, x.left) && is_bare(c, x.right)
	case ^ast.Ident:
		if l := find_local(c, x.name); l != nil {
			return l.kind == .Constant && is_untyped(l.type) && !is_bool(l.type) && !is_string(l.type)
		}
	case ^ast.Selector_Expr:
		if id, ok := x.expr.derived_expr.(^ast.Ident); !ok || find_local(c, id.name) != nil do return false
	case:
		return false
	}
	was := c.f.env.quiet
	c.f.env.quiet = true
	op := constant_expr(c, c.f.env, e, nil)
	c.f.env.quiet = was
	return op.mode == .Constant && is_untyped(op.type) && !is_bool(op.type) && !is_string(op.type)
}

// min, max, abs and clamp
@(private = "file")
is_least :: proc(c: ^Compiler, x: ^ast.Call_Expr) -> bool {
	id, ok := x.expr.derived_expr.(^ast.Ident)
	if !ok do return false
	switch id.name {
	case "min", "max", "abs", "clamp":
		return find_local(c, id.name) == nil && find_decl(c, c.f.env.file, id.name) == nil
	}
	return false
}

// A shift of a bare number, `1 << n`, somewhere in what bends
bends_by_shift :: proc(c: ^Compiler, e: ^ast.Expr) -> bool {
	#partial switch x in ast.unparen_expr(e).derived_expr {
	case ^ast.Binary_Expr:
		return(
			is_shift(x.op.kind) && bends(c, x) ||
			bends_by_shift(c, x.left) ||
			!is_shift(x.op.kind) && bends_by_shift(c, x.right) \
		)
	case ^ast.Unary_Expr:
		return bends_by_shift(c, x.expr)
	case ^ast.Ternary_If_Expr:
		return bends_by_shift(c, x.x) || bends_by_shift(c, x.y)
	case ^ast.Call_Expr:
		if is_least(c, x) {
			for a in x.args {
				if bends_by_shift(c, a) do return true
			}
		}
	}
	return false
}

// `x << (1 << n)`
shifted_count :: proc(c: ^Compiler, e: ^ast.Expr) -> bool {
	if !bends(c, e) || !bends_by_shift(c, e) do return false
	fail(
		c,
		e,
		"Odin works this count out in the type of what's shifted, where it may not fit",
		"give the number in it a type: uint(1) << n",
	)
	return true
}

// `1 << n` and `1 if ok else 2`: it takes the type of what it meets, and has one of its own only alone
bends :: proc(c: ^Compiler, e: ^ast.Expr) -> bool {
	// Quick, as most have none
	shifts :: proc(e: ^ast.Expr) -> bool {
		#partial switch x in ast.unparen_expr(e).derived_expr {
		case ^ast.Binary_Expr:
			return is_shift(x.op.kind) || !is_comparison(x.op.kind) && (shifts(x.left) || shifts(x.right))
		case ^ast.Unary_Expr:
			return shifts(x.expr)
		case ^ast.Ternary_If_Expr:
			return true
		case ^ast.Call_Expr:
			for a in x.args {
				if shifts(a) do return true
			}
		}
		return false
	}
	if !shifts(e) do return false
	both :: proc(c: ^Compiler, a, b: ^ast.Expr) -> bool {
		left, right := bends(c, a), bends(c, b)
		return left && right || left && is_bare(c, b) || right && is_bare(c, a)
	}
	#partial switch x in ast.unparen_expr(e).derived_expr {
	case ^ast.Binary_Expr:
		if is_shift(x.op.kind) do return bends(c, x.left) || is_bare(c, x.left) && !is_bare(c, x.right)
		return both(c, x.left, x.right)
	case ^ast.Unary_Expr:
		return bends(c, x.expr)
	case ^ast.Ternary_If_Expr:
		return (bends(c, x.x) || is_bare(c, x.x)) && (bends(c, x.y) || is_bare(c, x.y))
	case ^ast.Call_Expr:
		if !is_least(c, x) do return false
		any := false
		for a in x.args {
			bend := bends(c, a)
			if !bend && !is_bare(c, a) do return false
			any |= bend
		}
		return any
	}
	return false
}

// The type of such expressions where nothing around them says one
bent :: proc(c: ^Compiler, of: ..^ast.Expr) -> ^Type {
	type := bent_untyped(c, ..of)
	return default_type(c, type) if type != nil else nil
}

bent_untyped :: proc(c: ^Compiler, of: ..^ast.Expr) -> ^Type {
	untyped :: proc(c: ^Compiler, e: ^ast.Expr) -> ^Type {
		#partial switch x in ast.unparen_expr(e).derived_expr {
		case ^ast.Unary_Expr:
			return untyped(c, x.expr)
		case ^ast.Binary_Expr:
			return(
				untyped(c, x.left) if is_shift(x.op.kind) else wider_untyped(c, untyped(c, x.left), untyped(c, x.right)) \
			)
		case ^ast.Ternary_If_Expr:
			return wider_untyped(c, untyped(c, x.x), untyped(c, x.y))
		case ^ast.Call_Expr:
			if !is_least(c, x) do break
			type := untyped(c, x.args[0])
			for a in x.args[1:] do type = wider_untyped(c, type, untyped(c, a))
			return type
		}
		return quiet_type(c, e)
	}
	loose, type := false, c.basic[.Untyped_Int]
	for e in of {
		bend := bends(c, e)
		if !bend && !is_bare(c, e) do return nil
		loose |= bend
	}
	if !loose do return nil
	for e in of {
		if t := untyped(c, e); t != nil do type = wider_untyped(c, type, t)
	}
	return type
}

lower_binary :: proc(c: ^Compiler, x: ^ast.Binary_Expr, hint: ^Type) -> Operand {
	k := x.op.kind
	if k == .Cmp_And || k == .Cmp_Or do return lower_logic(c, x)
	if k == .In || k == .Not_In {
		// The key first, as Odin does, but which enum `.A` is of is the other side's to say
		mark := len(c.out.lines)
		set := deref(lower_expr(c, x.right, nil))
		if set.mode == .Invalid do return set
		if len(c.out.lines) > mark || set.effects {
			return fail(c, x.right, "this has to be a variable or a constant here")
		}
		set = typed(c, set)
		return lower_in(c, x, set)
	}
	if k == .Ellipsis || k == .Range_Half || k == .Range_Full {
		return fail(c, x, "a range is for loops, cases and literals")
	}
	if is_shift(k) && shifted_count(c, x.right) do return invalid(c)
	sides: [2]Operand
	pair_hint := hint if !is_comparison(k) else nil
	if pair_hint == nil && !is_shift(k) do pair_hint = bent(c, x.left, x.right)
	left_waits, right_waits := is_implicit(x.left), is_implicit(x.right)
	if one, two := is_quaternion(x.left), is_quaternion(x.right); one != two && !left_waits && !right_waits {
		left_waits, right_waits = one, two
	}
	if is_shift(k) {
		left_waits, right_waits = false, false
	} else if !left_waits && !right_waits {
		left_waits, right_waits = bends(c, x.left), bends(c, x.right)
	}
	if left_waits && right_waits && bends(c, x.left) do left_waits, right_waits = false, false
	if left_waits && !right_waits {
		right := lower_expr(c, x.right, pair_hint)
		if right.mode == .Tuple do right = convert(c, right, nil, x.right)
		if right.mode == .Invalid do return right
		mark := len(c.out.lines)
		sides = {lower_expr(c, x.left, pair_hint if is_untyped(right.type) && pair_hint != nil else right.type), right}
		if (len(c.out.lines) > mark || right.effects) && !settled(sides[0]) && sides[0].mode != .Invalid {
			return fail(
				c,
				x.left,
				"write the type here",
				"what this is of is known from the other side, which would have to be worked out first",
			)
		}
	} else if right_waits {
		left := lower_expr(c, x.left, pair_hint)
		if left.mode == .Invalid do return left
		if left.mode == .Tuple do left = convert(c, left, nil, x.left)
		if left.mode == .Invalid do return left
		left = read_from(c, left)
		mark := len(c.out.lines)
		type := deref(left).type
		sides = {left, lower_expr(c, x.right, pair_hint if is_untyped(type) && pair_hint != nil else type)}
		if len(c.out.lines) > mark do keep_before(c, sides[:1], mark)
		if !seen_as_it_was(c, sides[0], x.left) do return invalid(c)
	} else {
		both := lower_list(c, {{x.left, pair_hint, false}, {x.right, pair_hint if !is_shift(k) else nil, false}})
		sides = {both[0], both[1]}
	}
	for &s in sides {
		if s.mode == .Tuple do s = convert(c, s, nil, x)
		if s.mode == .Invalid do return s
	}
	if is_shift(k) && sides[0].type != nil && is_float(sides[0].type) && sides[1].mode != .Constant ||
	   is_shift(k) && sides[1].mode != .Constant && hint != nil && is_float(hint) && is_bare(c, x.left) {
		return fail(c, x.left, "this would be a float here, and one can't be shifted", "give it a type: int(1) << n")
	}
	if is_shift(k) && sides[0].mode == .Constant && is_untyped(sides[0].type) && sides[1].mode != .Constant {
		of := hint
		if of != nil && of.kind == .Maybe do of = of.elem
		if of != nil && of.kind == .Union do of = variant_of(c, sides[0], of)
		sides[0] = convert(c, sides[0], of if of != nil && is_integer(of) && !is_untyped(of) else c.basic[.Int], x)
		if sides[0].mode == .Invalid do return sides[0]
	}
	return binary(c, sides[0], sides[1], k, x)
}

lower_in :: proc(c: ^Compiler, x: ^ast.Binary_Expr, set: Operand) -> Operand {
	not := x.op.kind == .Not_In
	#partial switch set.type.kind {
	case .Bit_Set:
		key := lower_as(c, x.left, set.type.elem)
		if key.mode == .Invalid do return key
		if key.mode == .Constant && set.mode == .Constant {
			has := set.value.(i128) & set_bit(set.type, key.value.(i128)) != 0
			return constant(c.basic[.Untyped_Bool], has != not)
		}
		if key.effects do key = keep(c, key) // The set is read after it
		result := value_of(c.basic[.Untyped_Bool], "")
		join(&result, key, set)
		wide := wide_set(set.type)
		bit :=
			literal(c, set_bit(set.type, key.value.(i128)), set.type, x).text if key.mode == .Constant else set_bit_text(c, set.type, key.text)
		result.text = fmt.aprintf("((%s & %s) %s %s)", set.text, bit, "==" if not else "!=", "0L" if wide else "0")
		return result
	case .Map:
		key := lower_as(c, x.left, set.type.map_key)
		if key.mode == .Invalid do return key
		if key.effects do key = keep(c, key)
		result := value_of(
			c.basic[.Untyped_Bool],
			fmt.aprintf("(%s%s.Has(%s))", "!" if not else "", set.text, key.text),
		)
		join(&result, key, set)
		return result
	}
	return fail(c, x, fmt.aprintf("`in` works on bit sets and maps, not on a %s", set.type.odin))
}

lower_logic :: proc(c: ^Compiler, x: ^ast.Binary_Expr) -> Operand {
	and := x.op.kind == .Cmp_And
	left := lower_expr(c, x.left, nil)
	if left.mode == .Tuple do left = convert(c, left, nil, x.left)
	if left.mode == .Invalid do return left
	mark := len(c.out.lines)
	right := lower_expr(c, x.right, nil)
	if right.mode == .Tuple do right = convert(c, right, nil, x.right)
	if right.mode == .Invalid do return right
	if left.mode == .Constant && right.mode == .Constant {
		a, b := left.value.(bool) or_else false, right.value.(bool) or_else false
		return constant(left.type if !is_untyped(left.type) else right.type, a && b if and else a || b)
	}
	type := left.type if !is_untyped(left.type) else right.type
	if len(c.out.lines) == mark {
		result := value_of(type, fmt.aprintf("(%s %s %s)", text_of(c, left), "&&" if and else "||", text_of(c, right)))
		join(&result, left, right)
		return result
	}
	// The right side needs statements: they run only when it does
	inner := cut(c, mark)
	name := temp_name(c)
	emit(c, "mut bool %s = %s;", name, text_of(c, left))
	emit(c, "if (%s%s)", "" if and else "!", name)
	open(c)
	paste(c, inner, 1)
	emit(c, "%s = %s;", name, text_of(c, right))
	close(c)
	return value_of(type, name)
}

// Its text, with a constant's written now
text_of :: proc(c: ^Compiler, op: Operand) -> string {
	if op.itself && op.type.kind == .Struct do return its_values(c, op).text
	if op.text != "" || op.mode != .Constant do return op.text
	node := op.node
	if node == nil {
		node = &ast.Expr{}
	}
	return literal(c, by_f64(op), default_type(c, op.type), node).text
}

lower_choice :: proc(c: ^Compiler, node: ^ast.Node, cond_e, yes_e, no_e: ^ast.Expr, hint: ^Type) -> Operand {
	cond := lower_expr(c, cond_e, nil)
	if cond.mode == .Tuple do cond = convert(c, cond, nil, cond_e)
	if cond.mode == .Invalid do return cond
	hint := hint if hint != nil else bent(c, yes_e, no_e)
	start, branch, others := len(c.out.lines), len(c.f.writes), len(c.f.aside)
	defer take_back(c, others) // What one side changes isn't changed for the other
	yes, no: Operand
	yes_lines, no_lines: []Line
	if (is_implicit(yes_e) || bends(c, yes_e) && !bends(c, no_e) && !is_bare(c, no_e)) && hint == nil {
		no = lower_expr(c, no_e, nil)
		no_lines = cut(c, start)
		put_aside(c, branch)
		yes = lower_expr(c, yes_e, no.type)
		yes_lines = cut(c, start)
	} else {
		yes = lower_expr(c, yes_e, hint)
		yes_lines = cut(c, start)
		put_aside(c, branch)
		no = lower_expr(c, no_e, hint if hint != nil else yes.type)
		no_lines = cut(c, start)
	}
	if yes.mode == .Tuple do yes = convert(c, yes, nil, yes_e)
	if no.mode == .Tuple do no = convert(c, no, nil, no_e)
	if op_error(yes, no) do return invalid(c)
	// Not a constant, even of constants: Odin works with what comes of it as with a variable. The one that has a type
	// gives it to the other
	type := yes.type
	if is_untyped(type) || yes.mode == .Nil {
		type = no.type if !is_untyped(no.type) else wider_untyped(c, yes.type, no.type)
	}
	if hint != nil && is_untyped(type) do type = hint
	// `P{} if c else {}`: each is made one of these
	if hint != nil && (hint.kind == .Maybe || hint.kind == .Union) && yes.type != no.type do type = hint
	type = default_type(c, type)
	if type.kind == .Pointer {
		return fail(
			c,
			node,
			"a pointer in a simulation names one place, known when the game is built",
			"choose the index or the Entity, and take the pointer after",
		)
	}
	yes, no = convert(c, yes, type, yes_e), convert(c, no, type, no_e)
	if op_error(yes, no) do return invalid(c)
	own := holds_storage(type)
	if own && (!may_copy(c, yes, yes_e) || !may_copy(c, no, no_e)) do return invalid(c)
	// Purr's own `?:` gives no T?
	if len(yes_lines) == 0 && len(no_lines) == 0 && !own && type.kind != .Maybe && !untold(yes, no) {
		result := value_of(type, fmt.aprintf("(%s ? %s : %s)", text_of(c, cond), yes.text, no.text))
		join(&result, cond, yes, no)
		return result
	}
	name := temp_name(c)
	emit(c, "mut %s %s = %s;", purr_type(c, type), name, zero_text(c, type))
	emit(c, "if (%s)", text_of(c, cond))
	open(c)
	paste(c, yes_lines, 1)
	emit(c, "%s = %s;", name, yes.text)
	close(c)
	emit(c, "else")
	open(c)
	paste(c, no_lines, 1)
	emit(c, "%s = %s;", name, no.text)
	close(c)
	result := value_of(type, name)
	result.owned = own
	return result
}

// Two sides of which neither says to Purr what type it is
@(private = "file")
untold :: proc(yes, no: Operand) -> bool {
	return(
		yes.text == "default" && no.text == "default" ||
		strings.has_prefix(yes.text, "[") ||
		strings.has_prefix(no.text, "[") \
	)
}

wider_untyped :: proc(c: ^Compiler, a, b: ^Type) -> ^Type {
	if a.basic == .Untyped_Rune || b.basic == .Untyped_Rune do return c.basic[.Untyped_Rune] // 'a' + 0.0 is one as well
	if a.basic == .Untyped_Float || b.basic == .Untyped_Float do return c.basic[.Untyped_Float]
	return a
}

// ----------------------------------------------------------------------------------------------------------- operators

operator_text :: proc(k: tokenizer.Token_Kind) -> string {
	#partial switch k {
	case .Add:
		return "+"
	case .Sub:
		return "-"
	case .Mul:
		return "*"
	case .Quo:
		return "/"
	case .Mod:
		return "%"
	case .Mod_Mod:
		return "%%"
	case .And:
		return "&"
	case .Or:
		return "|"
	case .Xor:
		return "^"
	case .And_Not:
		return "&~"
	case .Shl:
		return "<<"
	case .Shr:
		return ">>"
	case .Cmp_Eq:
		return "=="
	case .Not_Eq:
		return "!="
	case .Lt:
		return "<"
	case .Gt:
		return ">"
	case .Lt_Eq:
		return "<="
	case .Gt_Eq:
		return ">="
	}
	return ""
}

fold :: proc(c: ^Compiler, a, b: Value, k: tokenizer.Token_Kind, node: ^ast.Node) -> (v: Value, ok: bool) {
	#partial switch x in a {
	case bool:
		y := b.(bool) or_return
		#partial switch k {
		case .Cmp_Eq:
			return x == y, true
		case .Not_Eq:
			return x != y, true
		case .And:
			return x && y, true
		case .Or:
			return x || y, true
		case .Xor:
			return x != y, true
		}
		return
	case string:
		y := b.(string) or_return
		#partial switch k {
		case .Add:
			return strings.concatenate({x, y}), true
		case .Cmp_Eq:
			return x == y, true
		case .Not_Eq:
			return x != y, true
		case .Lt:
			return x < y, true
		case .Gt:
			return x > y, true
		case .Lt_Eq:
			return x <= y, true
		case .Gt_Eq:
			return x >= y, true
		}
		return
	case i128:
		y, both := b.(i128)
		if !both do break
		#partial switch k {
		case .Add, .Sub, .Mul:
			if abs(f64(x)) + abs(f64(y)) > 1e37 || k == .Mul && abs(f64(x) * f64(y)) > 1e37 do return
			return x + y if k == .Add else x - y if k == .Sub else x * y, true
		case .Quo, .Mod, .Mod_Mod:
			if y == 0 {
				fail(c, node, "this divides by zero")
				return
			}
			if k == .Quo do return x / y, true
			if k == .Mod do return x % y, true
			return x %% y, true
		case .And:
			return x & y, true
		case .Or:
			return x | y, true
		case .Xor:
			return x ~ y, true
		case .And_Not:
			return x &~ y, true
		case .Shl:
			if y < 0 || y > 124 || abs(x) >= 1 << uint(125 - y) do return
			return x << uint(y), true
		case .Shr:
			if y < 0 do return
			return x >> uint(min(y, 126)), true
		case .Cmp_Eq:
			return x == y, true
		case .Not_Eq:
			return x != y, true
		case .Lt:
			return x < y, true
		case .Gt:
			return x > y, true
		case .Lt_Eq:
			return x <= y, true
		case .Gt_Eq:
			return x >= y, true
		}
		return
	}
	#partial switch _ in b {
	case i128, f64, Exact:
	case:
		return
	}
	_, exact_a := a.(Exact)
	_, exact_b := b.(Exact)
	// Untyped: exact until it gets a type
	if (exact_a || exact_b) && !((is_special(a) || is_special(b)) && is_comparison(k)) {
		#partial switch k {
		case .Add, .Sub, .Mul:
			return exact_float(a, b, k)
		case .Quo:
			r, fine := exact_float(a, b, k)
			if !fine {
				fail(c, node, "this divides by zero")
				return
			}
			return r, true
		}
		p, q := exact_of(a), exact_of(b)
		n := exact_compare(p, q)
		#partial switch k {
		case .Cmp_Eq:
			return n == 0, true
		case .Not_Eq:
			return n != 0, true
		case .Lt:
			return n < 0, true
		case .Gt:
			return n > 0, true
		case .Lt_Eq:
			return n <= 0, true
		case .Gt_Eq:
			return n >= 0, true
		}
		return
	}
	x, y := to_f64(a), to_f64(b)
	#partial switch k {
	case .Add:
		return x + y, true
	case .Sub:
		return x - y, true
	case .Mul:
		return x * y, true
	case .Quo:
		if y == 0 {
			fail(c, node, "this divides by zero")
			return
		}
		return x / y, true
	case .Cmp_Eq:
		return x == y, true
	case .Not_Eq:
		return x != y, true
	case .Lt:
		return x < y, true
	case .Gt:
		return x > y, true
	case .Lt_Eq:
		return x <= y, true
	case .Gt_Eq:
		return x >= y, true
	}
	return
}

binary :: proc(c: ^Compiler, a, b: Operand, k: tokenizer.Token_Kind, node: ^ast.Node) -> Operand {
	a, b := a, b
	compare := is_comparison(k)
	bool_type := c.basic[.Untyped_Bool]

	if a.mode == .Nil || b.mode == .Nil {
		x := b if a.mode == .Nil else a
		if k != .Cmp_Eq && k != .Not_Eq do return fail(c, node, "nil can only be compared with == and !=")
		result := value_of(bool_type, "")
		join(&result, x)
		#partial switch x.type.kind {
		case .Maybe:
			result.text = fmt.aprintf("(%s %s null)", x.text, operator_text(k))
			return result
		case .Union:
			result.text = fmt.aprintf("(%s.tag %s 0)", x.text, operator_text(k))
			return result
		case .Pointer:
			return fail(
				c,
				node,
				"a pointer in a simulation always points at something",
				"for a component that may not be there, use `if c, ok := sim.edit(world, entity, C); ok`",
			)
		}
		return fail(c, node, fmt.aprintf("a %s is never nil in a match", x.type.odin), "ask for its len()")
	}
	if a.mode == .Type && b.mode == .Type && (k == .Cmp_Eq || k == .Not_Eq) {
		return constant(bool_type, (a.type == b.type) == (k == .Cmp_Eq))
	}
	if a.mode == .Type || b.mode == .Type do return fail(c, node, "types can't be compared this way")

	if is_shift(k) do return shift(c, a, b, k, node)

	if a.mode == .Constant && b.mode == .Constant {
		type := a.type
		if is_untyped(a.type) && is_untyped(b.type) {
			type = wider_untyped(c, a.type, b.type)
		} else if is_untyped(a.type) {
			type = b.type
		}
		if type.kind == .Basic || type.kind == .Enum || type.kind == .Bit_Set {
			av, bv := a.value, b.value
			// 2.0 as an integer
			if type.kind == .Basic && is_integer(type) {
				if n, ok := whole_of(av); ok do av = n
				if n, ok := whole_of(bv); ok do bv = n
			} else if type.kind == .Basic && is_float(type) {
				if is_untyped(type) {
					av, bv = untyped_float(av), untyped_float(bv)
				} else {
					av, bv = rounded(av, type, a.type), rounded(bv, type, b.type)
					_, exact_a := av.(Exact)
					_, exact_b := bv.(Exact)
					if exact_a != exact_b do av, bv = to_f64(av), to_f64(bv)
				}
			}
			kind := k
			if type.kind == .Bit_Set {
				#partial switch k {
				case .Add:
					kind = .Or
				case .Sub:
					kind = .And_Not
				case .Lt_Eq, .Gt_Eq, .Lt, .Gt:
					x, y := av.(i128), bv.(i128)
					if k == .Gt_Eq || k == .Gt do x, y = y, x
					return constant(bool_type, x & y == x && ((k == .Lt_Eq || k == .Gt_Eq) || x != y))
				}
			}
			v, ok := fold(c, av, bv, kind, node)
			if !ok do return fail(c, node, "this can't be worked out")
			if compare do return constant(bool_type, v)
			if is_untyped(type) do return constant(type, v)
			return literal(c, v, type, node)
		}
	}

	a, b = deref_value(a), deref_value(b)
	// Matrices and quaternions times other things
	if k == .Mul &&
	   (a.type.kind == .Matrix || b.type.kind == .Matrix || a.type.kind == .Quaternion || b.type.kind == .Quaternion) {
		return multiply(c, a, b, node)
	}

	// Bring both to one type
	if a.type != b.type {
		switch {
		case is_untyped(a.type) && is_untyped(b.type):
			t :=
				default_type(c, wider_untyped(c, a.type, b.type)) if a.mode == .Constant || b.mode == .Constant else a.type
			a, b = convert(c, a, t, node), convert(c, b, t, node)
		case is_untyped(a.type) || a.type == scalar_of(b.type) && b.type.kind == .Array:
			// Purr has number op vector
			if b.type.kind == .Array && is_vector(b.type) && !compare {
				a = convert(c, a, b.type.elem, node)
			} else {
				a = convert(c, a, b.type, node)
			}
		case is_untyped(b.type) || b.type == scalar_of(a.type) && a.type.kind == .Array:
			if a.type.kind == .Array && is_vector(a.type) && !compare {
				b = convert(c, b, a.type.elem, node)
			} else {
				b = convert(c, b, a.type, node)
			}
		case is_entity(a.type) && is_entity(b.type): // A Ref and an Entity
		case a.type.kind == .Union || a.type.kind == .Maybe || b.type.kind == .Union || b.type.kind == .Maybe:
			return fail(c, node, "take the value out before comparing it", "`v, ok := x.?`")
		case:
			return fail(
				c,
				node,
				fmt.aprintf("internal: %s %s %s", a.type.odin, operator_text(k), b.type.odin),
				"please report this",
			)
		}
		if op_error(a, b) do return invalid(c)
	} else if is_untyped(a.type) && !is_bool(a.type) {
		t := default_type(c, a.type)
		a, b = convert(c, a, t, node), convert(c, b, t, node)
	}
	type := a.type if a.type.kind == .Array || b.type.kind != .Array else b.type
	if compare do return comparison(c, a, b, type, k, node)

	result := value_of(type, "")
	join(&result, a, b)
	at, bt, op := text_of(c, a), text_of(c, b), operator_text(k)
	#partial switch type.kind {
	case .Basic:
		if is_string(type) {
			return fail(c, node, "text can't be added in Odin", "sim.format(\"%s%s\", a, b) joins two")
		}
		if is_bool(type) {
			#partial switch k {
			case .And:
				op = "&&"
			case .Or:
				op = "||"
			case .Xor:
				op = "!="
			case:
				return fail(c, node, "bools can't be calculated with")
			}
			// Both sides are always worked out, as in Odin
			if b.effects {
				kept := keep(c, a)
				at = kept.text
				other := keep(c, b)
				bt = other.text
			}
			result.text = fmt.aprintf("(%s %s %s)", at, op, bt)
			return result
		}
		result.text = integer_or_float(c, type, at, bt, k)
		if result.text == "" do return fail(c, node, fmt.aprintf("%s has no %s in a simulation", type.odin, op))
		return result
	case .Array:
		if !is_vector(type) do return array_op(c, a, b, op, node, false)
		if k == .Mod || k == .Mod_Mod || k == .And || k == .Or || k == .Xor || k == .And_Not {
			return array_op(c, a, b, op, node, false)
		}
		result.text = fmt.aprintf("(%s %s %s)", at, op, bt)
		return result
	case .Bit_Set:
		#partial switch k {
		case .Add, .Or:
			result.text = fmt.aprintf("(%s | %s)", at, bt)
		case .Sub, .And_Not:
			result.text = fmt.aprintf("(%s & ~%s)", at, bt)
		case .And:
			result.text = fmt.aprintf("(%s & %s)", at, bt)
		case .Xor:
			result.text = fmt.aprintf("(%s ^ %s)", at, bt)
		case:
			return fail(c, node, fmt.aprintf("a bit_set has no %s", op))
		}
		return result
	case .Matrix, .Quaternion:
		return componentwise(c, a, b, op, node)
	case .Enum:
		return fail(c, node, "an enum can't be calculated with", "make it a number first: i32(kind)")
	}
	return fail(c, node, fmt.aprintf("a %s can't be calculated with", type.odin))
}

deref_value :: proc(op: Operand) -> Operand {return op}

scalar_of :: proc(t: ^Type) -> ^Type {return t.elem if t.kind == .Array else nil}

integer_or_float :: proc(c: ^Compiler, type: ^Type, a, b: string, k: tokenizer.Token_Kind) -> string {
	op := operator_text(k)
	if is_float(type) {
		#partial switch k {
		case .Add, .Sub, .Mul, .Quo:
			return fmt.aprintf("(%s %s %s)", a, op, b)
		}
		return ""
	}
	// Purr's chars aren't calculated with
	if is_basic(type, .Rune) {
		text := integer_or_float(c, c.basic[.I32], fmt.aprintf("int(%s)", a), fmt.aprintf("int(%s)", b), k)
		return fmt.aprintf("char(%s)", text) if text != "" else ""
	}
	p := purr_type(c, type) if !is_basic(type, .U8) else "int"
	#partial switch k {
	case .Add, .Sub, .Mul:
		return wrap(type, fmt.aprintf("(%s %s %s)", a, op, b))
	case .And, .Or, .Xor:
		text := fmt.aprintf("(%s %s %s)", a, op, b)
		return text if !is_basic(type, .U8) else wrap(type, text)
	case .And_Not:
		text := fmt.aprintf("(%s & ~%s)", a, b)
		return text if !is_basic(type, .U8) else wrap(type, text)
	case .Quo, .Mod:
		// By zero: x / 0 == 0 and x % 0 == x, which the native side is built for too
		if is_unsigned64(type) {
			name := helper(
				c,
				"u64_div",
				"long NAME(long a, long b)\n{\n    if (b == 0L) return 0L;\n    if (b < 0L) return (a ^ (-9223372036854775807L - 1L)) < (b ^ (-9223372036854775807L - 1L)) ? 0L : 1L;\n    if (a >= 0L) return a / b;\n    var q = (((a >> 1) & 9223372036854775807L) / b) << 1;\n    var r = a - q * b;\n    return (r ^ (-9223372036854775807L - 1L)) < (b ^ (-9223372036854775807L - 1L)) ? q : q + 1L;\n}",
			)
			if k == .Quo do return fmt.aprintf("%s(%s, %s)", name, a, b)
			mod := helper(
				c,
				"u64_mod",
				fmt.aprintf("long NAME(long a, long b)\n{{\n    return b == 0L ? a : a - %s(a, b) * b;\n}}", name),
			)
			return fmt.aprintf("%s(%s, %s)", mod, a, b)
		}
		if k == .Mod && !not_zero(b) {
			name := helper(
				c,
				fmt.aprintf("rem_%s", p),
				fmt.aprintf(
					"%s NAME(%s a, %s b)\n{{\n    return b == %s ? a : a %% b;\n}}",
					p,
					p,
					p,
					"0L" if p == "long" else "0",
				),
			)
			return wrap(type, fmt.aprintf("%s(%s, %s)", name, a, b))
		}
		return wrap(type, fmt.aprintf("(%s %s %s)", a, op, b))
	case .Mod_Mod:
		if is_unsigned64(type) || type.basic == .U8 || type.basic == .U16 || type.basic == .U32 {
			return integer_or_float(c, type, a, b, .Mod)
		}
		zero := "0L" if p == "long" else "0"
		name := helper(
			c,
			fmt.aprintf("mod_%s", p),
			fmt.aprintf(
				"%s NAME(%s a, %s b)\n{{\n    if (b == %s) return a;\n    var r = a %% b;\n    return r != %s && (r ^ b) < %s ? r + b : r;\n}}",
				p,
				p,
				p,
				zero,
				zero,
				zero,
			),
		)
		return(
			wrap(type, fmt.aprintf("%s(%s, %s)", name, a, b)) if type.basic != .I32 && !in_long(type) else fmt.aprintf("%s(%s, %s)", name, a, b) \
		)
	}
	return ""
}

// Whether it's a number written out, and not 0
@(private = "file")
not_zero :: proc(text: string) -> bool {
	s := strings.trim_suffix(strings.trim(text, "()-"), "L")
	some := false
	for r in s {
		if r < '0' || r > '9' do return false
		some |= r != '0'
	}
	return some
}

shift :: proc(c: ^Compiler, a, b: Operand, k: tokenizer.Token_Kind, node: ^ast.Node) -> Operand {
	a, b := a, b
	if a.mode == .Constant && b.mode == .Constant {
		v, ok := fold(c, a.value, b.value, k, node)
		if !ok do return fail(c, node, "this can't be worked out")
		if is_untyped(a.type) do return constant(a.type, v)
		if n, whole := v.(i128); whole do v = wrapped(n, a.type.basic)
		return literal(c, v, a.type, node)
	}
	a = convert(c, a, nil, node)
	if op_error(a) do return a
	if !is_integer(a.type) do return fail(c, node, fmt.aprintf("a %s can't be shifted", a.type.odin))
	long := in_long(a.type)
	bits := 64 if long else 32
	logical := is_unsigned64(a.type) && k == .Shr
	result := value_of(a.type, "")
	join(&result, a, b)
	p := "long" if long else "int"
	if logical {
		name := helper(
			c,
			"u64_shr",
			"long NAME(long x, long n)\n{\n    if (n < 0L || n >= 64L) return 0L;\n    return n == 0L ? x : ((x >> 1) & 9223372036854775807L) >> int(n - 1L);\n}",
		)
		count := number_cast(c, default_type(c, b.type), c.basic[.I64], text_of(c, b))
		result.text = fmt.aprintf("%s(%s, %s)", name, a.text, count)
		return result
	}
	if b.mode == .Constant {
		n := b.value.(i128) or_else -1
		if n < 0 do return fail(c, node, "nothing can be shifted by this")
		// Every bit is out: Purr would go round and start again
		if n >= i128(bits) {
			if k == .Shl {
				discard(c, a)
				return literal(c, i128(0), a.type, node)
			}
			n = i128(bits - 1)
		}
		result.text = fmt.aprintf("(%s %s %d)", a.text, operator_text(k), n)
	} else {
		b = convert(c, b, nil, node)
		if op_error(b) do return b
		count := number_cast(c, b.type, c.basic[.I64], b.text)
		zero := "0L" if long else "0"
		name: string
		if k == .Shl {
			name = helper(
				c,
				fmt.aprintf("shl_%s", p),
				fmt.aprintf(
					"%s NAME(%s x, long n)\n{{\n    return n < 0L || n >= %dL ? %s : x << int(n);\n}}",
					p,
					p,
					bits,
					zero,
				),
			)
		} else {
			name = helper(
				c,
				fmt.aprintf("shr_%s", p),
				fmt.aprintf(
					"%s NAME(%s x, long n)\n{{\n    return x >> (n < 0L || n >= %dL ? %d : int(n));\n}}",
					p,
					p,
					bits,
					bits - 1,
				),
			)
		}
		result.text = fmt.aprintf("%s(%s, %s)", name, a.text, count)
	}
	if k == .Shl || is_basic(a.type, .U8) do result.text = wrap(a.type, result.text)
	return result
}

comparison :: proc(c: ^Compiler, a, b: Operand, type: ^Type, k: tokenizer.Token_Kind, node: ^ast.Node) -> Operand {
	a, b := a, b
	if type.kind == .Bit_Set && k != .Cmp_Eq && k != .Not_Eq {
		both := [2]Operand{a, b}
		once(c, both[:])
		a, b = both[0], both[1]
	}
	result := value_of(c.basic[.Untyped_Bool], "")
	join(&result, a, b)
	at, bt, op := text_of(c, a), text_of(c, b), operator_text(k)
	if is_basic(type, .Int) &&
	   type.purr == "" &&
	   (a.narrow != "" || a.mode == .Constant && fits_i32(a)) &&
	   (b.narrow != "" || b.mode == .Constant && fits_i32(b)) {
		at = a.narrow if a.narrow != "" else integer_text(a.value.(i128), false)
		bt = b.narrow if b.narrow != "" else integer_text(b.value.(i128), false)
	}
	equality := k == .Cmp_Eq || k == .Not_Eq
	#partial switch type.kind {
	case .Basic:
		if is_string(type) && !equality {
			result.text = fmt.aprintf("(%s.CompareTo(%s) %s 0)", at, bt, op)
			return result
		}
		if is_unsigned64(type) && !equality {
			result.text = fmt.aprintf(
				"((%s ^ (-9223372036854775807L - 1L)) %s (%s ^ (-9223372036854775807L - 1L)))",
				at,
				op,
				bt,
			)
			return result
		}
		if is_basic(type, .Rune) && !equality {
			result.text = fmt.aprintf("(int(%s) %s int(%s))", at, op, bt)
			return result
		}
		if type.purr != "" && !equality {
			result.text = fmt.aprintf("(int(%s) %s int(%s))", at, op, bt)
			return result
		}
		result.text = fmt.aprintf("(%s %s %s)", at, op, bt)
		return result
	case .Enum:
		result.text =
			fmt.aprintf("(%s %s %s)", at, op, bt) if equality else fmt.aprintf("(int(%s) %s int(%s))", at, op, bt)
		return result
	case .Bit_Set:
		switch op {
		case "==", "!=":
			result.text = fmt.aprintf("(%s %s %s)", at, op, bt)
		case "<=":
			result.text = fmt.aprintf("((%s & %s) == %s)", at, bt, at)
		case ">=":
			result.text = fmt.aprintf("((%s & %s) == %s)", at, bt, bt)
		case "<":
			result.text = fmt.aprintf("((%s & %s) == %s && %s != %s)", at, bt, at, at, bt)
		case ">":
			result.text = fmt.aprintf("((%s & %s) == %s && %s != %s)", at, bt, bt, at, bt)
		}
		return result
	}
	if !equality do return fail(c, node, fmt.aprintf("a %s has no order", type.odin))
	same := equal_text(c, type, at, bt, node)
	if same == "" do return invalid(c)
	result.text = same if k == .Cmp_Eq else fmt.aprintf("(!%s)", same)
	return result
}

// a == b, whatever they are: Purr compares numbers, vectors, texts and ids, and the rest is made of those
equal_text :: proc(c: ^Compiler, t: ^Type, a, b: string, node: ^ast.Node) -> string {
	direct := fmt.aprintf("(%s == %s)", a, b)
	#partial switch t.kind {
	case .Basic, .Enum, .Bit_Set:
		return direct
	case .Array:
		if is_vector(t) do return direct
	case .Struct:
		if t.purr != "" {
			if is_entity(t) ||
			   api_named(t, "Player_Id") ||
			   api_named(t, "Prefab") ||
			   api_named(t, "Audience") ||
			   api_named(t, "Visibility_Group") {
				return direct
			}
			fail(c, node, fmt.aprintf("two %ss can't be compared", t.odin))
			return ""
		}
	case .Quaternion:
		return fmt.aprintf("(%s.value == %s.value)", a, b)
	case .Enum_Array:
	case .Maybe, .Union, .Matrix, .Dynamic, .Map, .Slice, .Pointer, .Proc, .Tuple:
		fail(c, node, fmt.aprintf("two %ss can't be compared in a simulation", t.odin))
		return ""
	}
	p := purr_type(c, t)
	b_: strings.Builder
	fmt.sbprintf(&b_, "bool NAME(%s a, %s b)\n{{\n", p, p)
	if t.kind == .Struct {
		for f in t.fields {
			if f.name == "_" {
				fail(
					c,
					node,
					fmt.aprintf("two %ss can't be compared: Odin compares the field without a name too", t.odin),
					"give it a name",
				)
				return ""
			}
			inner := equal_text(c, f.type, fmt.aprintf("a.%s", f.purr), fmt.aprintf("b.%s", f.purr), node)
			if inner == "" do return ""
			fmt.sbprintf(&b_, "    if (!%s) return false;\n", inner)
		}
	} else {
		inner := equal_text(c, t.elem, "a[i]", "b[i]", node)
		if inner == "" do return ""
		fmt.sbprintf(
			&b_,
			"    for (mut int i = 0; i < %d; i += 1)\n    {{\n        if (!%s) return false;\n    }}\n",
			t.count,
			inner,
		)
	}
	strings.write_string(&b_, "    return true;\n}")
	return fmt.aprintf("%s(%s, %s)", helper(c, fmt.aprintf("same_%s", identifier(p)), strings.to_string(b_)), a, b)
}

// Arrays that aren't vectors, element by element
array_op :: proc(c: ^Compiler, a, b: Operand, op: string, node: ^ast.Node, unary: bool) -> Operand {
	a, b := a, b
	t := a.type if a.type.kind == .Array else b.type
	if t.elem.kind != .Basic {
		return fail(c, node, fmt.aprintf("a %s can't be calculated with in a simulation", t.odin), "write a loop")
	}
	k: tokenizer.Token_Kind
	for kind in ([]tokenizer.Token_Kind{.Add, .Sub, .Mul, .Quo, .Mod, .Mod_Mod, .And, .Or, .Xor, .And_Not}) {
		if operator_text(kind) == op do k = kind
	}
	if !unary {
		a, b =
			convert(c, a, t.elem if a.type.kind != .Array else t, node),
			convert(c, b, t.elem if b.type.kind != .Array else t, node)
		if op_error(a, b) do return invalid(c)
	}
	p, e := purr_type(c, t), purr_type(c, t.elem)
	a_all, b_all := a.type.kind == .Array, b.type.kind == .Array
	source: strings.Builder
	at := proc(t: ^Type, name: string, i: int) -> string {
		return fmt.aprintf("%s.%c", name, AXES[i]) if is_vector(t) else fmt.aprintf("%s[%d]", name, i)
	}
	fmt.sbprintf(
		&source,
		"%s NAME(%s a, %s b)\n{{\n    mut %s r = default;\n",
		p,
		p if a_all else e,
		p if b_all else e,
		p,
	)
	for i in 0 ..< t.count {
		x, y := at(t, "a", i) if a_all else "a", at(t, "b", i) if b_all else "b"
		one := integer_or_float(c, t.elem, x, y, k) if !unary else wrap(t.elem, fmt.aprintf("(-%s)", x))
		if one == "" do return fail(c, node, fmt.aprintf("a %s has no %s", t.odin, op))
		fmt.sbprintf(&source, "    %s = %s;\n", at(t, "r", i), one)
	}
	strings.write_string(&source, "    return r;\n}")
	word: string
	switch op {
	case "+":
		word = "add"
	case "-":
		word = "sub"
	case "*":
		word = "mul"
	case "/":
		word = "div"
	case "%":
		word = "mod"
	case "%%":
		word = "floor_mod"
	case "&":
		word = "and"
	case "|":
		word = "or"
	case "^":
		word = "xor"
	case "&~":
		word = "and_not"
	}
	name := helper(
		c,
		fmt.aprintf(
			"%s_%s_%s%s",
			"neg" if unary else word,
			identifier(fmt.aprintf("%s_%s", p, t.elem.basic)),
			"a" if a_all else "n",
			"a" if b_all else "n",
		),
		strings.to_string(source),
	)
	result := value_of(t, fmt.aprintf("%s(%s, %s)", name, a.text, b.text))
	join(&result, a, b)
	return result
}

multiply :: proc(c: ^Compiler, a, b: Operand, node: ^ast.Node) -> Operand {
	a, b := a, b
	number :: proc(o: Operand) -> bool {return o.type.kind == .Basic}
	if number(a) || number(b) {
		// It's written the other way round
		if number(a) {
			both := [2]Operand{a, b}
			once(c, both[:])
			a, b = both[0], both[1]
		}
		m := b if number(a) else a
		n := a if number(a) else b
		if m.type.kind == .Matrix && n.mode == .Constant && !is_untyped(n.type) {
			return fail(
				c,
				node,
				"Odin gives a matrix with only this number in it here, and none of the other one",
				"write the number itself, 2*m, or put it in a variable",
			)
		}
		if m.type.kind == .Matrix && n.type == m.type.elem {
			result := matrix_scale(c, m, n.text if n.text != "" else text_of(c, n), node)
			join(&result, n)
			return result
		}
		// A number that has no type becomes a matrix with it on the diagonal
		if m.type.kind == .Matrix {
			n = convert(c, n, m.type, node)
			if op_error(n) do return n
			return multiply(c, n, m, node) if number(a) else multiply(c, m, n, node)
		}
		n = convert(c, n, c.basic[.F32], node)
		if op_error(n) do return n
		result := value_of(
			m.type,
			fmt.aprintf(
				"%s(%s, %s)",
				helper(
					c,
					"scale_quaternion",
					"quaternion NAME(quaternion q, float n)\n{\n    return quaternion(q.value.x * n, q.value.y * n, q.value.z * n, q.value.w * n);\n}",
				),
				m.text,
				n.text,
			),
		)
		join(&result, a, b)
		return result
	}
	type := a.type
	if a.type.kind == .Matrix && b.type.kind == .Array {
		type = b.type
	} else if a.type.kind == .Array { 	// A row times each column
		m, v, n := purr_type(c, b.type), purr_type(c, a.type), a.type.count
		text: strings.Builder
		fmt.sbprintf(&text, "%s NAME(%s v, %s m)\n{{\n    return %s(", v, v, m, v)
		// Odin adds four in pairs
		zero := " + 0.0" if starts_at_zero(a.type) else ""
		for column in 0 ..< n {
			strings.write_string(&text, ", " if column > 0 else "")
			if n == 4 do strings.write_byte(&text, '(')
			for row in 0 ..< n {
				fmt.sbprintf(
					&text,
					"%sv.%c * m.c%d.%c",
					"" if row == 0 else ") + (" if n == 4 && row == 2 else " + ",
					AXES[row],
					column,
					AXES[row],
				)
			}
			if n == 4 do strings.write_byte(&text, ')')
			strings.write_string(&text, zero)
		}
		strings.write_string(&text, ");\n}")
		result := value_of(
			a.type,
			fmt.aprintf(
				"%s(%s, %s)",
				helper(c, fmt.aprintf("row_times_%s", m), strings.to_string(text)),
				a.text,
				b.text,
			),
		)
		join(&result, a, b)
		return result
	}
	name := "Math.Mul"
	// Cheetah adds the same products up in another order, which rounds otherwise
	if a.type.kind == .Quaternion {
		name = helper(
			c,
			"mul_quaternion",
			"quaternion NAME(quaternion q, quaternion r)\n{\n    float4 a = q.value;\n    float4 b = r.value;\n    return quaternion(((b.w * a.x + b.x * a.w) - b.y * a.z) + b.z * a.y, ((b.w * a.y + b.x * a.z) + b.y * a.w) - b.z * a.x, ((b.w * a.z - b.x * a.y) + b.y * a.x) + b.z * a.w, ((b.w * a.w - b.x * a.x) - b.y * a.y) - b.z * a.z);\n}",
		)
	}
	// Cheetah's sums are the same but for that
	if a.type.kind == .Matrix && starts_at_zero(a.type) {
		m, r := purr_type(c, a.type), purr_type(c, type)
		text: strings.Builder
		fmt.sbprintf(
			&text,
			"%s NAME(%s a, %s b)\n{{\n    var r = Math.Mul(a, b);\n    return %s(",
			r,
			m,
			purr_type(c, b.type),
			r,
		)
		column := purr_type(c, array_of(c, a.type.count, a.type.elem))
		zero := fmt.aprintf("%s(%s)", column, strings.repeat("0.0, ", a.type.count - 1))
		zero = fmt.aprintf("%s0.0)", zero[:len(zero) - 1])
		if type.kind == .Array {
			fmt.sbprintf(&text, "r + %s", zero)
		} else {
			for i in 0 ..< type.count do fmt.sbprintf(&text, "%sr.c%d + %s", ", " if i > 0 else "", i, zero)
		}
		strings.write_string(&text, ");\n}")
		name = helper(c, fmt.aprintf("%s_times_%s", m, purr_type(c, b.type)), strings.to_string(text))
	}
	result := value_of(type, fmt.aprintf("%s(%s, %s)", name, a.text, b.text))
	join(&result, a, b)
	return result
}

// Whether Odin adds the products to a zero, so that none comes to -0. It doesn't where it has the processor add whole
// columns
@(private = "file")
starts_at_zero :: proc(t: ^Type) -> bool {return t.count == 3 || t.count == 2 && is_basic(t.elem, .F32)}

matrix_scale :: proc(c: ^Compiler, m: Operand, by: string, node: ^ast.Node) -> Operand {
	p, n := purr_type(c, m.type), m.type.count
	b: strings.Builder
	e := purr_type(c, m.type.elem)
	fmt.sbprintf(&b, "%s NAME(%s m, %s n)\n{{\n    return %s(", p, p, e, p)
	for i in 0 ..< n do fmt.sbprintf(&b, "%sm.c%d * n", ", " if i > 0 else "", i)
	strings.write_string(&b, ");\n}")
	result := value_of(
		m.type,
		fmt.aprintf("%s(%s, %s)", helper(c, fmt.aprintf("scale_%s", p), strings.to_string(b)), m.text, by),
	)
	join(&result, m)
	return result
}

// -m: Odin takes it from 0, so that a 0 in it stays one, and doesn't become -0
matrix_from_zero :: proc(c: ^Compiler, m: Operand) -> Operand {
	p, n := purr_type(c, m.type), m.type.count
	column := fmt.aprintf("%s%d", purr_type(c, m.type.elem), n)
	b: strings.Builder
	fmt.sbprintf(&b, "%s NAME(%s m)\n{{\n    return %s(", p, p, p)
	for i in 0 ..< n do fmt.sbprintf(&b, "%s%s(0.0) - m.c%d", ", " if i > 0 else "", column, i)
	strings.write_string(&b, ");\n}")
	result := value_of(
		m.type,
		fmt.aprintf("%s(%s)", helper(c, fmt.aprintf("minus_%s", p), strings.to_string(b)), m.text),
	)
	join(&result, m)
	return result
}

componentwise :: proc(c: ^Compiler, a, b: Operand, op: string, node: ^ast.Node) -> Operand {
	if op != "+" && op != "-" do return fail(c, node, fmt.aprintf("a %s has no %s in a simulation", a.type.odin, op))
	p := purr_type(c, a.type)
	text: strings.Builder
	fmt.sbprintf(&text, "%s NAME(%s a, %s b)\n{{\n    return %s(", p, p, p, p)
	if a.type.kind == .Matrix {
		for i in 0 ..< a.type.count do fmt.sbprintf(&text, "%sa.c%d %s b.c%d", ", " if i > 0 else "", i, op, i)
	} else {
		for r, i in "xyzw" do fmt.sbprintf(&text, "%sa.value.%c %s b.value.%c", ", " if i > 0 else "", r, op, r)
	}
	strings.write_string(&text, ");\n}")
	result := value_of(
		a.type,
		fmt.aprintf(
			"%s(%s, %s)",
			helper(c, fmt.aprintf("%s_%s", "add" if op == "+" else "sub", p), strings.to_string(text)),
			a.text,
			b.text,
		),
	)
	join(&result, a, b)
	return result
}

lower_transmute :: proc(c: ^Compiler, x: ^ast.Type_Cast, t: ^Type) -> Operand {
	op := convert(c, lower_expr(c, x.expr, nil), nil, x.expr)
	if op_error(op) || is_invalid(t) do return invalid(c)
	from := op.type
	result := value_of(t, "")
	join(&result, op)
	b32 :: proc(t: ^Type) -> bool {return is_basic(t, .I32) || is_basic(t, .U32)}
	switch {
	case is_basic(from, .F32) && b32(t):
		result.text = number_cast(c, c.basic[.I32], t, fmt.aprintf("Math.AsInt(%s)", text_of(c, op)))
	case b32(from) && is_basic(t, .F32):
		result.text = fmt.aprintf("Math.AsFloat(%s)", number_cast(c, from, c.basic[.I32], text_of(c, op)))
	case is_integer(from) &&
	     is_integer(t) &&
	     (in_long(from) == in_long(t) || b32(from) && b32(t)) &&
	     !is_basic(from, .U8) &&
	     !is_basic(t, .U8):
		result.text = number_cast(c, from, t, text_of(c, op))
	case (is_basic(from, .U8) && is_basic(t, .I8)) || (is_basic(from, .I8) && is_basic(t, .U8)):
		result.text = number_cast(c, from, t, text_of(c, op))
	case from.kind == .Bit_Set && is_integer(t):
		low, _ := set_bits(from) // Odin has the first value at bit 0
		x := text_of(c, op)
		if low > 0 {
			x =
				fmt.aprintf("(%s >> %d)", x, low) if !wide_set(from) else fmt.aprintf("((%s >> %d) & %s)", x, low, integer_text(i128(max(i64)) >> uint(low - 1), true))
		}
		result.text = number_cast(c, c.basic[.I64 if wide_set(from) else .I32], t, x)
	case is_integer(from) && t.kind == .Bit_Set:
		low, end := set_bits(t)
		x := number_cast(c, from, c.basic[.I64 if wide_set(t) else .I32], text_of(c, op))
		if end - low < 32 || end - low == 32 && wide_set(t) {
			x = fmt.aprintf("(%s & %s)", x, integer_text(1 << uint(end - low) - 1, wide_set(t)))
		}
		if low > 0 do x = fmt.aprintf("(%s << %d)", x, low)
		result.text = x
	case:
		return fail(
			c,
			x,
			fmt.aprintf("a simulation can't read a %s as a %s", from.odin, t.odin),
			"it can between f32 and i32 or u32, integers of one size, and bit sets and integers",
		)
	}
	return result
}

// ------------------------------------------------------------------------------------------------- two results at once

// `v, ok := e` and what's made of it: a call with several results, `x.?`, `u.(T)`, `m[key]`
lower_multi :: proc(c: ^Compiler, e: ^ast.Expr) -> Operand {
	pair :: proc(c: ^Compiler, value, ok: Operand) -> Operand {
		parts := make([]Operand, 2)
		parts[0], parts[1] = value, ok
		result := Operand {
			mode        = .Tuple,
			type        = tuple_of(c, []^Type{value.type, ok.type}),
			parts       = parts,
			optional_ok = true,
		}
		return result
	}
	bool_of :: proc(c: ^Compiler, text: string) -> Operand {
		return {mode = .Value, type = c.basic[.Bool], text = text, reads = true}
	}
	#partial switch x in ast.unparen_expr(e).derived_expr {
	case ^ast.Type_Assertion:
		of := deref(lower_expr(c, x.expr, nil))
		if of.mode == .Tuple do of = convert(c, of, nil, x.expr)
		if of.mode == .Invalid do return of
		// It's asked twice
		if of.effects || of.mode == .Value && strings.contains_rune(of.text, '(') do of = keep(c, of)
		want: ^Type
		if u, is := x.type.derived_expr.(^ast.Unary_Expr); is && u.op.kind == .Question {
			want = nil
		} else {
			want = need_type(c, c.f.env, x.type)
		}
		if want != nil && is_invalid(want) do return invalid(c)
		#partial switch of.type.kind {
		case .Maybe:
			if want != nil && want != of.type.elem {
				return fail(c, x, fmt.aprintf("a %s never holds a %s", of.type.odin, want.odin))
			}
			value := of
			value.mode = .Value
			value.type = of.type.elem
			value.text = fmt.aprintf("%s!", of.text)
			// Its own `default` isn't zeros
			if starts_set(c, value.type) {
				value.text = fmt.aprintf("(%s != null ? %s : %s)", of.text, value.text, zero_text(c, value.type))
			}
			return pair(c, value, bool_of(c, fmt.aprintf("(%s != null)", of.text)))
		case .Union:
			for v, i in of.type.results {
				if v == want || want == nil && len(of.type.results) == 1 {
					value := of
					value.mode = .Value
					value.type = v
					value.text = fmt.aprintf("%s.v%d", of.text, i + 1)
					return pair(c, value, bool_of(c, fmt.aprintf("(%s.tag == %d)", of.text, i + 1)))
				}
			}
		}
		return fail(c, x, "this isn't a union that can hold it")
	case ^ast.Index_Expr:
		mark, temps := len(c.out.lines), c.f.temps
		of := deref(lower_expr(c, x.expr, nil))
		if of.mode == .Invalid do return of
		of = typed(c, of)
		if of.type.kind != .Map {
			return fail(c, x, "only a map says whether it has the element", "compare the index with len()")
		}
		if of.mode == .Value && !settled(of) do of = keep(c, of) // It's asked twice
		of.at = len(c.f.writes)
		middle := len(c.out.lines)
		key := lower_as(c, x.index, of.type.map_key)
		if key.mode == .Invalid do return key
		// `a[i][next(&i)]`: the map is the one it was before
		if of.loose && (key.effects || len(c.out.lines) > middle) {
			resize(&c.out.lines, mark)
			c.f.temps = temps
			c.f.pin += 1
			of = deref(lower_expr(c, x.expr, nil))
			c.f.pin -= 1
			of.at = len(c.f.writes)
			key = lower_as(c, x.index, of.type.map_key)
			if op_error(of, key) do return invalid(c)
		}
		if of.mode == .Place && moved(c, of, x) do return invalid(c)
		loose := !settled(key)
		if key.effects || c.f.pin > 0 && loose do key = keep(c, key)
		return pair(c, index_into(c, of, key, x), bool_of(c, fmt.aprintf("(%s.Has(%s))", of.text, key.text)))
	case ^ast.Unary_Expr:
		// `p, ok := &m[key]`
		if x.op.kind == .And {
			c.f.pin += 1
			both := lower_multi(c, x.expr)
			c.f.pin -= 1
			if op_error(both) do return both
			if both.mode == .Tuple && both.parts[0].mode == .Place {
				both.parts[0].type = pointer_to(c, both.parts[0].type)
				return both
			}
		}
	}
	return lower_expr(c, e, nil)
}

lower_or_else :: proc(c: ^Compiler, x: ^ast.Or_Else_Expr, hint: ^Type) -> Operand {
	both := lower_multi(c, x.x)
	if op_error(both) do return both
	if both.mode != .Tuple || len(both.parts) != 2 do return fail(c, x, "or_else needs a value and whether it's there")
	value, ok := both.parts[0], both.parts[1]
	mark := len(c.out.lines)
	other := lower_expr(c, x.y, value.type)
	if ce, is := ast.unparen_expr(x.y).derived_expr.(^ast.Call_Expr); is && other.mode == .None {
		_ = ce
	} else {
		other = convert(c, other, value.type, x.y)
	}
	if op_error(other) do return other
	if strings.has_prefix(other.text, "[") do other = typed(c, other)
	result := value_of(value.type, "")
	join(&result, both, value, other)
	own :: proc(op: Operand) -> bool {return op.owned || op.mode == .Constant || op.text == "default"}
	result.owned = own(value) && own(other)
	if len(c.out.lines) == mark {
		// `x! ` of what isn't there is zero, so the test alone chooses
		result.text = fmt.aprintf("(%s ? %s : %s)", ok.text, value.text, other.text)
		return result
	}
	inner := cut(c, mark)
	name := temp_name(c)
	emit(c, "mut %s %s = %s;", local_type(c, value.type), name, value.text)
	emit(c, "if (!%s)", ok.text)
	open(c)
	paste(c, inner, 1)
	emit(c, "%s = %s;", name, other.text)
	close(c)
	result.text = name
	return result
}

lower_or_return :: proc(c: ^Compiler, e: ^ast.Expr, node: ^ast.Node, jump: Jump, label: string) -> Operand {
	op := lower_multi(c, e)
	if op.mode == .Invalid do return op
	parts := op.parts
	if op.mode != .Tuple {
		op = convert(c, op, nil, e)
		if op_error(op) do return op
		one := make([]Operand, 1)
		one[0] = keep(c, op) if op.effects || op.reads else op
		parts = one
	} else {
		for &p in parts {
			if p.effects || p.type.kind == .Basic && strings.contains_any(p.text, "[(") do p = keep(c, p)
		}
	}
	last := parts[len(parts) - 1]
	bad: string
	#partial switch last.type.kind {
	case .Basic:
		if is_bool(last.type) do bad = fmt.aprintf("!%s", last.text)
	case .Enum:
		bad = fmt.aprintf("%s != %s", last.text, enum_text(c, last.type, 0))
	case .Maybe:
		bad = fmt.aprintf("%s != null", last.text)
	case .Union:
		bad = fmt.aprintf("%s.tag != 0", last.text)
	}
	if bad == "" do return fail(c, node, fmt.aprintf("a %s doesn't say whether it went wrong", last.type.odin))
	emit(c, "if (%s)", bad)
	open(c)
	writes := len(c.f.writes)
	defer resize(&c.f.writes, min(writes, len(c.f.writes))) // What's done on the way out isn't seen by what comes after
	switch jump {
	case .Return:
		n := len(c.f.results)
		if n > 0 {
			error := convert(c, last, c.f.results[n - 1], node)
			if op_error(error) do return error
			if len(c.f.named) > 0 {
				emit(c, "%s = %s;", c.f.named[n - 1].text, error.text)
				emit_return(c, nil, node)
			} else {
				if n > 1 do return fail(c, node, "or_return needs this procedure's results to have names")
				values := make([]Operand, 1)
				values[0] = error
				emit_return(c, values, node)
			}
		} else {
			emit_return(c, nil, node)
		}
	case .Break, .Continue:
		emit_jump(c, jump, label, node)
	}
	close(c)
	if len(parts) == 1 do return {mode = .None, type = c.basic[.None]}
	if len(parts) == 2 {
		result := parts[0]
		return result
	}
	rest := parts[:len(parts) - 1]
	types := make([]^Type, len(rest))
	for p, i in rest do types[i] = p.type
	return {mode = .Tuple, type = tuple_of(c, types), parts = rest}
}

// ------------------------------------------------------------------------------------------------------------ literals

lower_compound :: proc(c: ^Compiler, x: ^ast.Comp_Lit, hint: ^Type) -> Operand {
	t := hint
	if x.type != nil do t = need_type(c, c.f.env, x.type)
	if t != nil && t.kind == .Maybe && x.type == nil {
		if len(x.elems) == 0 do return value_of(t, "null") // `v = {}` is none, and `v = T{}` one that's there
		t = t.elem
	}
	if t == nil do return fail(c, x, "what this is of isn't clear here", "write the type before it")
	if is_invalid(t) do return invalid(c)
	#partial switch t.kind {
	case .Struct:
		return struct_literal(c, x, t)
	case .Array, .Enum_Array:
		return array_literal(c, x, t)
	case .Dynamic, .Slice:
		pending := make([]Pending, len(x.elems))
		for e, i in x.elems {
			if _, named := e.derived_expr.(^ast.Field_Value); named {
				return fail(c, e, "a list's elements are written in order")
			}
			pending[i] = {e, t.elem, false}
		}
		ops := lower_list(c, pending)
		elements := make([]string, len(ops))
		result := Operand {
			mode  = .Value,
			type  = t,
			owned = true,
		}
		for op, i in ops {
			one := convert(c, op, t.elem, x.elems[i])
			if one.mode == .Invalid do return one
			if !may_copy(c, one, x.elems[i]) do return invalid(c)
			elements[i] = one.text
			join(&result, one)
		}
		result.text = fmt.aprintf("[%s]", strings.join(elements, ", "))
		if c.f.constant do c.elements[result.text] = elements
		return result
	case .Map:
		result := Operand {
			mode  = .Value,
			type  = t,
			owned = true,
		}
		pending: [dynamic]Pending
		for e in x.elems {
			fv, named := e.derived_expr.(^ast.Field_Value)
			if !named do return fail(c, e, "a map's elements are written key = value")
			append(&pending, Pending{fv.field, t.map_key, false}, Pending{fv.value, t.elem, false})
		}
		ops := lower_list(c, pending[:])
		b: strings.Builder
		strings.write_byte(&b, '[')
		for i := 0; i < len(ops); i += 2 {
			if ops[i].mode == .Place && ops[i].key == "" do ops[i].key = ops[i].text
			if key_changes(c, ops[i], x.elems[i / 2]) do return invalid(c)
			key, value :=
				convert(c, ops[i], t.map_key, pending[i].expr), convert(c, ops[i + 1], t.elem, pending[i + 1].expr)
			if op_error(key, value) do return invalid(c)
			if !may_copy(c, value, pending[i + 1].expr) do return invalid(c)
			fmt.sbprintf(&b, "%s%s: %s", ", " if i > 0 else "", key.text, value.text)
			join(&result, key, value)
		}
		strings.write_byte(&b, ']')
		result.text = strings.to_string(b)
		return result
	case .Bit_Set:
		mask: i128
		result := value_of(t, "")
		b: strings.Builder
		pending := make([]Pending, len(x.elems))
		for e, i in x.elems do pending[i] = {e, t.elem, false}
		for op, i in lower_list(c, pending) {
			one := convert(c, op, t.elem, x.elems[i])
			if one.mode == .Invalid do return one
			if one.mode == .Constant {
				mask |= set_bit(t, one.value.(i128))
				continue
			}
			fmt.sbprintf(&b, " | %s", set_bit_text(c, t, one.text))
			join(&result, one)
		}
		whole := literal(c, mask, t, x)
		if len(strings.to_string(b)) == 0 do return whole
		result.text = fmt.aprintf("(%s%s)", whole.text, strings.to_string(b))
		return result
	case .Matrix:
		n := t.count
		if len(x.elems) == 0 do return zeros_literal(c, t, x)
		if len(x.elems) != n * n do return fail(c, x, fmt.aprintf("this matrix has %d numbers", n * n))
		pending := make([]Pending, n * n)
		for e, i in x.elems do pending[i] = {e, t.elem, false}
		ops := lower_list(c, pending)
		result := value_of(t, "")
		for &op, i in ops {
			op = convert(c, op, t.elem, x.elems[i])
			if op.mode == .Invalid do return op
			if op.effects {
				return fail(
					c,
					x.elems[i],
					"work this out before the literal",
					"a literal is written by rows and kept by columns",
				)
			}
			join(&result, op)
		}
		b: strings.Builder
		fmt.sbprintf(&b, "%s(", purr_type(c, t))
		for column in 0 ..< n {
			fmt.sbprintf(&b, "%s%s%d(", ", " if column > 0 else "", purr_type(c, t.elem), n)
			for row in 0 ..< n do fmt.sbprintf(&b, "%s%s", ", " if row > 0 else "", ops[row * n + column].text)
			strings.write_byte(&b, ')')
		}
		strings.write_byte(&b, ')')
		result.text = strings.to_string(b)
		return result
	case .Union, .Maybe:
		if len(x.elems) == 0 do return value_of(t, zero_text(c, t))
	case .Basic, .Enum:
		if len(x.elems) == 0 do return value_of(t, zero_text(c, t))
	case .Quaternion:
		if len(x.elems) == 0 do return zeros_literal(c, t, x)
	}
	return fail(c, x, fmt.aprintf("a simulation can't write a %s this way", t.odin))
}

struct_literal :: proc(c: ^Compiler, x: ^ast.Comp_Lit, t: ^Type) -> Operand {
	if is_row_struct(t) do return fail(c, x, "a query's row can't be made", "only a query has rows")
	result := Operand {
		mode  = .Value,
		type  = t,
		owned = true,
	}
	if len(x.elems) == 0 && c.f.filled == x {
		result.name = "fields"
		return result
	}
	if len(x.elems) == 0 {
		result.text = zero_text(c, t)
		// No row, which reads as zeros
		if is_record(t) {
			result.text = "default"
			result.owned = false
			return result
		}
		if result.text == "default" && t.purr == "" do result.text = fmt.aprintf("%s {{ }}", purr_type(c, t))
		return result
	}
	if api_named(t, "Entity") || api_named(t, "Random") {
		return fail(c, x, fmt.aprintf("a %s can't be made of its parts", t.odin))
	}
	filled := c.f.filled == x // Before what's in it is looked at
	pending := make([]Pending, len(x.elems))
	fields := make([]Field, len(x.elems))
	set: map[string]bool
	for e, i in x.elems {
		if fv, named := e.derived_expr.(^ast.Field_Value); named {
			ident, ok := fv.field.derived_expr.(^ast.Ident)
			if !ok do return fail(c, fv.field, "a field's name goes here")
			path, found := find_field(t, ident.name)
			if field := with_axis(t, ident.name); !found && field != "" {
				return fail(
					c,
					fv.field,
					fmt.aprintf("%s is a part of %s", ident.name, field),
					fmt.aprintf("write %s = {{...}}", field),
				)
			}
			if !found do return fail(c, fv.field, fmt.aprintf("%s has no field %s", t.odin, ident.name))
			if len(path) > 1 {
				return fail(
					c,
					fv.field,
					fmt.aprintf("%s is a field of %s", ident.name, path[0].name),
					fmt.aprintf("write %s = {{%s = ...}}", path[0].name, ident.name),
				)
			}
			fields[i] = path[0]
			pending[i] = {fv.value, path[0].type, true}
		} else {
			if i >= len(t.fields) do return fail(c, e, fmt.aprintf("%s has %d fields", t.odin, len(t.fields)))
			fields[i] = t.fields[i]
			if fields[i].name == "_" {
				return fail(c, e, "this is the value of a field without a name", "write the others by their names")
			}
			pending[i] = {e, fields[i].type, true}
		}
		set[fields[i].name] = true
	}
	ops := lower_list(c, pending)
	// A Ref of the entity in it
	if is_entity(t) {
		op := convert(c, ops[0], fields[0].type, pending[0].expr)
		if op.mode == .Invalid do return op
		join(&result, op)
		result.text = fmt.aprintf("%s(%s)", purr_type(c, t), op.text) if op.text != "default" else "default"
		return result
	}
	b: strings.Builder
	// Made by position
	if api_named(t, "Color") || api_named(t, "Rect") {
		places := make([]string, len(t.fields))
		for &p in places do p = "0.0"
		for &op, i in ops {
			op = convert(c, op, fields[i].type, pending[i].expr)
			if op.mode == .Invalid do return op
		}
		once(c, ops)
		for one, i in ops {
			for f, k in t.fields {
				if f.name == fields[i].name do places[k] = one.text
			}
			join(&result, one)
		}
		result.text = fmt.aprintf("%s(%s)", purr_type(c, t), strings.join(places, ", "))
		return result
	}
	if filled {
		result.parts = make([]Operand, len(ops))
		for op, i in ops {
			one := convert(c, op, fields[i].type, pending[i].expr)
			if one.mode == .Invalid do return one
			if !may_copy(c, one, pending[i].expr) do return invalid(c)
			join(&result, one)
			result.parts[i] = one
			result.parts[i].name = fields[i].purr
		}
		result.name = "fields"
		return result
	}
	fmt.sbprintf(&b, "%s {{ ", purr_type(c, t))
	n := 0
	given: map[string]Operand // A row's
	for op, i in ops {
		one := convert(c, op, fields[i].type, pending[i].expr)
		if one.mode == .Invalid do return one
		if !may_copy(c, one, pending[i].expr) do return invalid(c)
		join(&result, one)
		if is_record(t) do given[fields[i].purr] = one
		// It's none without that, and Cheetah takes no `null` within an initial value
		if one.text == "null" && !starts_set(c, t) do continue
		fmt.sbprintf(&b, "%s%s = %s", ", " if n > 0 else "", fields[i].purr, one.text)
		n += 1
	}
	// A row of its own
	if is_record(t) {
		if !c.f.constant {
			return fail(
				c,
				x,
				fmt.aprintf("a %s has slices in it, and only a constant can be one", t.odin),
				"write it as a constant of the package, or in a @(rodata) table",
			)
		}
		if starts_set(c, t) {
			for f in t.fields {
				if !set[f.name] && f.name != "_" do fmt.sbprintf(&b, ", %s = %s", f.purr, zero_text(c, f.type))
			}
		}
		c.rows_made += 1
		row := fmt.aprintf("odin_row%d", c.rows_made)
		type := purr_type(c, t)
		saved := c.out
		c.out = new_chunk(c, 1 << 29, fmt.aprintf("row%08d", c.rows_made), x.pos)
		text := strings.to_string(b)
		emit(c, "data %s %s {{ %s }}", type, row, text[len(type) + 3:])
		c.out = saved
		result.text = fmt.aprintf("%s.%s", type, row)
		c.given[result.text] = given
		result.owned = false
		result.reads = false
		return result
	}
	// Odin's zeros, not the type's initial values
	if starts_set(c, t) {
		for f in t.fields {
			if !set[f.name] && f.name != "_" do fmt.sbprintf(&b, ", %s = %s", f.purr, zero_text(c, f.type))
		}
	}
	strings.write_string(&b, " }")
	result.text = strings.to_string(b)
	return result
}

array_literal :: proc(c: ^Compiler, x: ^ast.Comp_Lit, t: ^Type) -> Operand {
	t := t
	if t.count < 0 {
		// [?]T: as many as its elements reach
		n := 0
		at := 0
		for e in x.elems {
			if fv, named := e.derived_expr.(^ast.Field_Value); named {
				if r, is := fv.field.derived_expr.(^ast.Binary_Expr); is {
					high := constant_int(c, c.f.env, r.right)
					if high == nil do return invalid(c)
					at = int(high.?) + (0 if r.op.kind == .Range_Half else 1)
				} else {
					i := constant_int(c, c.f.env, fv.field)
					if i == nil do return invalid(c)
					at = int(i.?) + 1
				}
			} else {
				at += 1
			}
			n = max(n, at)
		}
		if n == 0 do return fail(c, x, "an array has at least one element")
		t = array_of(c, n, t.elem)
	}
	result := Operand {
		mode  = .Value,
		type  = t,
		owned = true,
	}
	if len(x.elems) == 0 do return zeros_literal(c, t, x)
	slots := make([]string, t.count)
	pending: [dynamic]Pending
	spans: [dynamic][2]int
	at := 0
	for e in x.elems {
		if fv, named := e.derived_expr.(^ast.Field_Value); named {
			first, last: i128
			if r, is := fv.field.derived_expr.(^ast.Binary_Expr);
			   is && (r.op.kind == .Range_Half || r.op.kind == .Range_Full || r.op.kind == .Ellipsis) {
				low, high := index_constant(c, t, r.left), index_constant(c, t, r.right)
				if low == nil || high == nil do return invalid(c)
				first, last = low.?, high.? - (1 if r.op.kind == .Range_Half else 0)
			} else {
				i := index_constant(c, t, fv.field)
				if i == nil do return invalid(c)
				first, last = i.?, i.?
			}
			if first < 0 || last >= i128(t.count) do return fail(c, fv.field, "this is outside the array")
			append(&pending, Pending{fv.value, t.elem, false})
			append(&spans, [2]int{int(first), int(last)})
		} else {
			if at >= t.count do return fail(c, e, fmt.aprintf("this array has %d elements", t.count))
			append(&pending, Pending{e, t.elem, false})
			append(&spans, [2]int{at, at})
			at += 1
		}
	}
	ops := lower_list(c, pending[:])
	in_order := true
	for &op, i in ops {
		op = convert(c, op, t.elem, pending[i].expr)
		if op.mode == .Invalid do return op
		if !may_copy(c, op, pending[i].expr) do return invalid(c)
		if spans[i][0] < spans[i][1] && holds_storage(t.elem) && !is_empty_literal(pending[i].expr) {
			return fail(c, pending[i].expr, "these elements would share one list's memory", "write each of them out")
		}
		in_order &= spans[i][0] == spans[i][1] && (i == 0 || spans[i][0] > spans[i - 1][0])
	}
	if !in_order do once(c, ops)
	for one, i in ops {
		for k in spans[i][0] ..= spans[i][1] do slots[k] = one.text
		join(&result, one)
	}
	for &s in slots {
		if s == "" do s = zero_text(c, t.elem)
	}
	if is_vector(t) {
		result.text = fmt.aprintf("%s(%s)", purr_type(c, t), strings.join(slots, ", "))
	} else {
		result.text = fmt.aprintf("[%s]", strings.join(slots, ", "))
		if c.f.constant do c.elements[result.text] = slots
	}
	return result
}

@(private = "file")
is_empty_literal :: proc(e: ^ast.Expr) -> bool {
	lit, is := ast.unparen_expr(e).derived_expr.(^ast.Comp_Lit)
	return is && len(lit.elems) == 0
}

index_constant :: proc(c: ^Compiler, t: ^Type, e: ^ast.Expr) -> Maybe(i128) {
	if t.kind == .Enum_Array {
		op := constant_expr(c, c.f.env, e, t.map_key)
		if n, ok := op.value.(i128); ok do return n - t.low
		return nil
	}
	return constant_int(c, c.f.env, e)
}

// In Odin a list or a map that's copied shares its memory with the first. A match has nothing to share, so such a copy
// has no meaning there that is the same: it has to be written out.
may_copy :: proc(c: ^Compiler, op: Operand, node: ^ast.Node) -> bool {
	if op.owned || op.mode == .Constant || op.mode == .Nil || op.text == "default" || !holds_storage(op.type) {
		return true
	}
	what :=
		"list" if op.type.kind == .Dynamic else "map" if op.type.kind == .Map else fmt.aprintf("%s, which holds a list or a map,", op.type.odin)
	how := "sim.clone(x) makes one of its own; a pointer, `p := &x`, names the same one"
	if op.type.kind != .Dynamic && op.type.kind != .Map {
		how = "write its fields out, with sim.clone(x.list) for each list and map; a pointer, `p := &x`, names the same one"
	}
	fail(c, node, fmt.aprintf("this %s would share its memory with the one it's copied from", what), how)
	return false
}

// ---------------------------------------------------------------------------------------------- what changes, and when

// Says that the place `text` is changed here, or could be
wrote :: proc(c: ^Compiler, text: string) {
	append(&c.f.writes, text)
	append(&c.f.log, text)
}

read_from :: proc(c: ^Compiler, op: Operand) -> Operand {
	op := op
	op.at = len(c.f.writes)
	if op.mode == .Place || op.type != nil && (op.type.kind == .Pointer || op.type.kind == .Slice) {
		op.origin = op.text
	}
	return op
}

one_more :: proc(list: []string, text: string) -> []string {
	result := make([]string, len(list) + 1)
	copy(result, list)
	result[len(list)] = text
	return result
}

// Whether changing `written` can put another list where `list` is, or move what's in it: it's the list, or it's around
// it
replaces :: proc(written, list: string) -> bool {
	depth :: proc(s: string) -> (n: int) {
		nested := 0
		for r in s {
			switch r {
			case '(', '[':
				if nested == 0 && r == '[' do n += 1
				nested += 1
			case ')', ']':
				nested -= 1
			case '.':
				if nested == 0 do n += 1
			}
		}
		return
	}
	return depth(written) <= depth(list) && overlap(written, list)
}

// Whether a pointer still names in a match what it points at in Odin: there it keeps to the memory it was made from,
// and here to its place in the list
points_still :: proc(c: ^Compiler, l: ^Local, node: ^ast.Node, writes: []string) -> bool {
	for list in l.place.lists {
		for w in writes {
			if replaces(w, list) {
				fail(
					c,
					node,
					fmt.aprintf(
						"%s points into %s, which may be another one or somewhere else by now",
						l.name,
						readable(list),
					),
					"take the pointer anew after what changes the list, or keep an index",
				)
				return false
			}
		}
	}
	return true
}

// A loop's body runs again after what's at its end: a pointer from before it can't be used in it if anything there
// moves what it points at
check_loop :: proc(c: ^Compiler, writes, uses, made: int) {
	defer {
		append(&c.f.writes, ..c.f.late[:])
		c.f.late = {}
	}
	if writes >= len(c.f.writes) do return
	for u in c.f.uses[min(uses, len(c.f.uses)):] {
		if u.local.made <= made {
			if !points_still(c, u.local, u.node, c.f.writes[writes:]) do return
		}
	}
}

// A name for an error: helpers' names and temporaries mean nothing to who wrote the Odin
readable :: proc(text: string) -> string {return "this list" if strings.contains(text, "odin_") else text}

// Odin reads a map's key once more when the element is put there, if it's a variable: `m[i] = next(&i)` goes to the new
// i, and `m[i + 0] = next(&i)` to the old one. Nobody means either.
key_changes :: proc(c: ^Compiler, place: Operand, node: ^ast.Node) -> bool {
	if moved(c, place, node) do return true
	if place.key == "" do return false
	for w in c.f.writes[min(place.at, len(c.f.writes)):] {
		if names(place.key, root_of(w)) {
			fail(
				c,
				node,
				"the key could be changed before the element is put there",
				"work the value out in a statement before",
			)
			return true
		}
	}
	return false
}

// Odin works out where a place is before what goes there. When that puts another list where the place's was, Odin
// writes to the old one, which nobody sees again
moved :: proc(c: ^Compiler, place: Operand, node: ^ast.Node) -> bool {
	for w in c.f.writes[min(place.at, len(c.f.writes)):] {
		for list in place.lists {
			if replaces(w, list) {
				fail(
					c,
					node,
					fmt.aprintf(
						"this changes %s before the element's place in it is used, and Odin would still use the old one",
						readable(list),
					),
					"work the value out in a statement before",
				)
				return true
			}
		}
	}
	return false
}

root_of :: proc(text: string) -> string {
	for r, i in text {
		if r == '.' || r == '[' || r == '(' do return text[:i]
	}
	return text
}

// Whether a text has this name in it
names :: proc(text, name: string) -> bool {
	part :: proc(b: u8) -> bool {
		return b == '_' || b >= '0' && b <= '9' || b >= 'a' && b <= 'z' || b >= 'A' && b <= 'Z'
	}
	for from := 0; from < len(text); {
		at := strings.index(text[from:], name)
		if at < 0 do return false
		at += from
		if (at == 0 || !part(text[at - 1]) && text[at - 1] != '.') &&
		   (at + len(name) == len(text) || !part(text[at + len(name)])) {
			return true
		}
		from = at + len(name)
	}
	return false
}
