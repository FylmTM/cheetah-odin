// Purr doesn't always evaluate in Odin's order, and can copy where Odin doesn't. This keeps values in variables of
// their own where that would show.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

// A new struct of what the fields of another hold: `Cave { depth = cave.depth, seed = cave.seed }`. With no `from` each
// field is a name of its own: `Cave { depth = depth, seed = seed }`
struct_from :: proc(c: ^Compiler, t: ^Type, from: string) -> string {
	fields: [dynamic]string
	for f in t.fields {
		if f.name == "_" do continue
		append(&fields, fmt.aprintf("%s = %s%s%s", f.purr, from, "." if from != "" else "", f.purr))
	}
	return fmt.aprintf("%s {{ %s }}", purr_type(c, t), strings.join(fields[:], ", "))
}

// The match's singleton as a value: a struct of what its fields are now
its_values :: proc(c: ^Compiler, op: Operand) -> Operand {
	if !op.itself || op.type.kind != .Struct do return op
	op := op
	op.mode, op.itself, op.text = .Value, false, struct_from(c, op.type, op.text)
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
keep_in_order :: proc(c: ^Compiler, ops: []Operand) {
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

// One expression of a list. `copied`: its value goes into something else, as a field's does
Pending :: struct {
	expr:   ^ast.Expr,
	hint:   ^Type,
	copied: bool,
}

// Lowers several expressions in order. When a later one needs statements of its own first, what the earlier ones give
// is kept from before those, so that everything still happens left to right.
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
	lines, temps, uses:              int,
	writes, aside, whole, late, log: int,
}

begin_try :: proc(c: ^Compiler) -> Try {
	saved := Try {
		quiet  = c.f.env.quiet,
		lines  = len(c.out.lines),
		temps  = c.f.temps,
		uses   = len(c.f.uses),
		writes = len(c.f.writes),
		aside  = len(c.f.aside),
		whole  = len(c.f.whole),
		late   = len(c.f.late),
		log    = len(c.f.log),
	}
	c.f.env.quiet = true
	return saved
}

end_try :: proc(c: ^Compiler, saved: Try) {
	c.f.env.quiet, c.f.temps = saved.quiet, saved.temps
	resize(&c.out.lines, saved.lines)
	resize(&c.f.uses, saved.uses)
	resize(&c.f.writes, saved.writes)
	resize(&c.f.aside, saved.aside)
	resize(&c.f.whole, saved.whole)
	resize(&c.f.late, saved.late)
	resize(&c.f.log, saved.log)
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
