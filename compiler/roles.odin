// The procedures that Cheetah runs by itself: systems, handlers of events, commands and what prepares a scene.
//
// Each parameter asks for something, and Purr asks for the same things in its own way, in the declaration's head. A
// parameter that would mean nothing in a match is an error here.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

// What comes together for a declaration's head while its parameters are gone through, one by one
@(private = "file")
Role_Head :: struct {
	decl:         ^Decl,
	role:         string, // "system", "handler", "command" or "prepare"
	what:         string, // The same for an error
	params:       []Param,
	asks:         [dynamic]string, // What Cheetah finds for it: `mut Player player`
	carries:      [dynamic]string, // What a command is sent with
	sent:         [dynamic]Command_Param, // The same, for the package `commands`
	seen:         map[^Type]bool,
	queries:      [dynamic]Asked_Query,
	inputs:       [dynamic]^Local,
	event:        string, // A handler's
	scene:        ^Type, // What a @(prepare) procedure is for
	scene_name:   string, // What it calls it, if anything
	errors:       int, // How many there were before it
	by_entity:    bool, // It runs for each entity with the components it asks for
	knows_sender: bool,
}

@(private = "file")
Asked_Query :: struct {
	part: int, // Which of `asks` it is
	row:  ^Row,
	used: []bool, // Which of the row's fields the body has to do with
	name: string,
}

// How a parameter went
@(private = "file")
Asked :: enum {
	Fine,
	With_Default, // Fine, and its default is what it's sent with
	Refused,
	Stop, // Refused, and nothing after it would make sense
}

lower_role :: proc(c: ^Compiler, d: ^Decl, role: string) {
	lit := proc_lit_of(d)
	h := Role_Head {
		decl   = d,
		role   = role,
		errors = len(c.errors),
		what   = "@(prepare) procedure" if role == "prepare" else role,
	}
	if lit == nil || lit.body == nil {
		error_at(c, d.ident.pos, fmt.aprintf("a %s is a procedure", h.what))
		return
	}
	if lit.type.results != nil && len(lit.type.results.list) > 0 {
		error_at(c, lit.pos, fmt.aprintf("a %s gives nothing back", h.what))
		return
	}
	c.out = new_chunk(c, d.order, "", d.ident.pos)
	begin_function(c, new_clone(Function{system = d.name}), d, nil)
	defer c.f = nil
	h.params = params_of(c, d, nil)
	for p, i in h.params {
		result := role_parameter(c, &h, p, i)
		if result == .Stop do return
		// One that was refused still has its name: what's said of its uses would only repeat it
		if !is_unnamed(p) && find_local(c, p.name) == nil {
			offset := p.ident.pos.offset if p.ident != nil else -1
			declare(c, {name = p.name, offset = offset, file = d.file, kind = .Type, type = c.basic[.Invalid]})
		}
		if p.default != nil && result != .With_Default {
			error_at(
				c,
				p.default.pos,
				"nothing calls this without a value here",
				"a value that a command is sent with can have a default" if role == "command" else "",
			)
		}
	}
	c.out.pos = d.ident.pos
	if !role_attributes(c, &h) do return
	head := len(c.out.lines)
	emit(c, "") // Which parts of its rows it uses is known after the body
	function_body(c, lit)
	for q in h.queries do h.asks[q.part] = query_text(c, q)
	c.out.lines[head].text = head_text(c, &h)
	first_lines := first_lines_of(c, &h)
	for text, i in first_lines do inject_at(&c.out.lines, head + 2 + i, Line{text, d.ident.pos, 1})
	if role == "prepare" {
		c.prepared[h.scene] = {d, c.out.lines}
		c.out.lines = nil // It goes inside the scene's declaration
	}
}

// ------------------------------------------------------------------------------------------------------ its parameters

@(private = "file")
is_unnamed :: proc(p: Param) -> bool {return p.name == "" || p.name == "_"}

// Whether a parameter's type is written as this name of the sim package: an alias has no type of its own to know it by
@(private = "file")
written_as :: proc(c: ^Compiler, file: ^Source_File, node: ^ast.Expr, name: string) -> bool {
	d := decl_of(c, file, node) if node != nil else nil
	return d != nil && d.pkg == c.sim && d.name == name
}

@(private = "file")
position_of :: proc(p: Param) -> Pos {return p.ident.pos if p.ident != nil else p.node.pos}

// What the body has by the parameter's name
@(private = "file")
declare_asked :: proc(c: ^Compiler, h: ^Role_Head, p: Param, l: Local) -> ^Local {
	if is_unnamed(p) do return nil
	l := l
	l.name, l.file = p.name, h.decl.file
	l.offset = p.ident.pos.offset if p.ident != nil else -1
	return declare(c, l)
}

@(private = "file")
role_parameter :: proc(c: ^Compiler, h: ^Role_Head, p: Param, i: int) -> Asked {
	env := c.f.env
	at := position_of(p)
	if p.typeid_ || p.variadic {
		error_at(c, at, fmt.aprintf("a %s can't take this", h.what))
		return .Refused
	}
	if written_as(c, env.file, p.node, "Self") {
		declare_asked(c, h, p, {kind = .Parameter, type = type_of_expr(c, env, p.node), text = "this"})
		return .Fine
	}
	if h.role == "command" && written_as(c, env.file, p.node, "Sender") {
		name := fresh_name(c, "sender" if is_unnamed(p) else p.name)
		append(&h.asks, fmt.aprintf("PlayerID %s", name))
		h.knows_sender = true
		declare_asked(c, h, p, {kind = .Parameter, type = type_of_expr(c, env, p.node), text = name})
		return .Fine
	}
	if p.node == nil && h.role != "command" do return .Refused // `n := 3`
	t := need_type(c, env, p.node) if p.node != nil else default_type(c, constant_expr(c, env, p.default, nil).type)
	if t == nil || is_invalid(t) do return .With_Default // It's said why
	of := t.elem if t.kind == .Pointer else t
	if i == 0 {
		switch h.role {
		case "prepare":
			return scene_parameter(c, h, p, t, of)
		case "handler":
			return event_parameter(c, h, p, t, of)
		}
	}
	if filter, component, ok := filter_of(t); ok do return filter_parameter(c, h, p, t, filter, component)
	if t.kind == .Slice do return query_parameter(c, h, p, t)
	kind := role_of(of)
	if kind == "scene" do kind = "component" // The scene that's loaded is an entity's component
	switch kind {
	case "component", "singleton", "input":
		return found_parameter(c, h, p, t, of, kind)
	}
	for name in ([]string{"World", "Time", "Time_Scale", "View_Time"}) {
		if api_named(of, name) do return found_parameter(c, h, p, t, of, kind)
	}
	if h.role == "command" do return carried_parameter(c, h, p, t)
	error_at(
		c,
		at,
		fmt.aprintf("a %s can't ask for %s", h.what, t.odin),
		"it can ask for components, singletons, an input, sim.Time, sim.World, sim.Self, which is the entity it runs for, and queries `rows: []Row`",
	)
	return .Refused
}

@(private = "file")
scene_parameter :: proc(c: ^Compiler, h: ^Role_Head, p: Param, t, of: ^Type) -> Asked {
	at := position_of(p)
	if role_of(of) != "scene" {
		error_at(c, at, "the first parameter of a @(prepare) procedure is the scene", PREPARES)
		return .Stop
	}
	if t.kind == .Pointer {
		error_at(
			c,
			at,
			"what the scene was loaded with is there already: take it without the ^",
			"sim.edit(world, self, it) changes it",
		)
		return .Stop
	}
	if other, twice := c.prepared[of]; twice {
		error_at(c, at, fmt.aprintf("%s has its @(prepare) procedure already: %s", of.odin, other.decl.name))
		return .Stop
	}
	h.scene = of
	purr_type(c, of)
	for field in of.fields do c.f.names[field.purr] = true // There they're its own names
	if !is_unnamed(p) {
		h.scene_name = fresh_name(c, p.name)
		declare_asked(c, h, p, {kind = .Parameter, type = of, text = h.scene_name})
	}
	return .Fine
}

@(private = "file")
event_parameter :: proc(c: ^Compiler, h: ^Role_Head, p: Param, t, of: ^Type) -> Asked {
	at := position_of(p)
	if role_of(of) != "event" {
		error_at(
			c,
			at,
			"the first parameter of an @(on) procedure is the event",
			"`@(on) heal :: proc(hit: Hit, player: ^Player)`",
		)
		return .Refused
	}
	name := "" if is_unnamed(p) else fresh_name(c, p.name)
	if api_named(of, "Changed") {
		h.event = changed_text(c, h.decl, of)
	} else {
		h.event = purr_type(c, of)
		if attribute(h.decl, "field") {
			error_at(c, h.decl.ident.pos, "`field` goes with sim.Changed", "`change: sim.Changed(Player, i32)`")
		}
	}
	if t.kind == .Pointer {
		error_at(c, at, "an event never changes: take it without the ^")
		return .Refused
	}
	if name != "" {
		h.event = fmt.aprintf("%s %s", h.event, name)
		declare_asked(c, h, p, {kind = .Parameter, type = of, text = name})
	}
	return .Fine
}

// `_: sim.With(Shield)`, `was: sim.Previous(Position)`
@(private = "file")
filter_parameter :: proc(
	c: ^Compiler,
	h: ^Role_Head,
	p: Param,
	t: ^Type,
	filter: Row_Field_Kind,
	component: ^Type,
) -> Asked {
	at := position_of(p)
	name := "" if is_unnamed(p) else fresh_name(c, p.name)
	if filter != .Previous && name != "" {
		error_at(c, at, "this only says which entities it runs for: call it _")
		return .Refused
	}
	if filter == .Owned && h.role != "command" {
		error_at(c, at, "only a command knows who sent it")
		return .Refused
	}
	append(&h.asks, filter_text(c, filter, component, name, at))
	h.by_entity = true
	h.knows_sender |= filter == .Owned || filter == .Not_Owned
	if name != "" do declare_asked(c, h, p, {kind = .Parameter, type = t, text = name, live = true})
	return .Fine
}

@(private = "file")
query_parameter :: proc(c: ^Compiler, h: ^Role_Head, p: Param, t: ^Type) -> Asked {
	at := position_of(p)
	if !is_row_struct(t.elem) {
		if h.role == "command" {
			error_at(c, at, "a command carries lists, not slices", "[dynamic]T")
		} else {
			error_at(c, at, fmt.aprintf("a %s isn't a query's row", t.elem.odin), "mark its struct @(row)")
		}
		return .Refused
	}
	row := row_of(c, t.elem)
	q := Asked_Query {
		len(h.asks),
		row,
		make([]bool, len(row.fields)),
		fresh_name(c, "unused" if is_unnamed(p) else p.name),
	}
	append(&h.asks, fmt.aprintf("%s %s", row.text, q.name))
	append(&h.queries, q)
	declare_asked(c, h, p, {kind = .Query, type = t, row = row, text = q.name, asked = q.used, live = true})
	return .Fine
}

// What a command is sent with
@(private = "file")
carried_parameter :: proc(c: ^Compiler, h: ^Role_Head, p: Param, t: ^Type) -> Asked {
	if t.kind == .Pointer {
		error_at(c, position_of(p), "a command carries values, not pointers")
		return .Refused
	}
	default: Default
	if p.default != nil {
		// Worked out where it's sent
		op := constant_as(c, constant_expr(c, c.f.env, p.default, t), t, p.default, false)
		if op.mode != .Invalid do default = default_of(c, c.f.env, op, t, p.default)
	}
	base := p.name
	if is_unnamed(p) {
		// One that has the name for itself keeps it
		base = "unused"
		for named := true; named; {
			named = false
			for other in h.params {
				if other.name == base {
					base = fmt.aprintf("%s_", base)
					named = true
				}
			}
		}
	}
	name := fresh_name(c, base)
	append(&h.carries, fmt.aprintf("%s %s", purr_type(c, t), name))
	append(&h.sent, Command_Param{name if is_unnamed(p) else p.name, name, t, default})
	declare_asked(c, h, p, {kind = .Parameter, type = t, text = name})
	return .With_Default
}

// A component of the entity it runs for, or something that the match has one of
@(private = "file")
found_parameter :: proc(c: ^Compiler, h: ^Role_Head, p: Param, t, of: ^Type, kind: string) -> Asked {
	at := position_of(p)
	if h.seen[of] {
		error_at(c, at, fmt.aprintf("it asks for %s already", of.odin))
		return .Refused
	}
	h.seen[of] = true
	if t.kind == .Pointer && (kind == "input" || api_named(of, "Time") || api_named(of, "View_Time")) {
		error_at(c, at, fmt.aprintf("a %s can only read this: take it without the ^", h.what))
		return .Refused
	}
	type := input_name(c, of) if kind == "input" else param_type(c, of, true)
	if kind == "component" do h.by_entity = true
	if is_unnamed(p) {
		if kind != "component" {
			error_at(c, at, "what isn't used isn't asked for")
			return .Refused
		}
		append(&h.asks, fmt.aprintf("with %s", type))
		return .Fine
	}
	name := fresh_name(c, p.name)
	append(&h.asks, fmt.aprintf("%s%s %s", "mut " if t.kind == .Pointer else "", type, name))
	itself := own_singleton(of)
	if t.kind == .Pointer {
		place := Operand {
			mode   = .Place,
			type   = t,
			text   = name,
			reads  = true,
			itself = itself,
		}
		declare_asked(c, h, p, {kind = .Pointer, type = t, place = place, itself = itself, live = true})
	} else if kind == "input" {
		// A whole one is a struct of its values; its fields are read where they are
		values := fresh_name(c, fmt.aprintf("%s_values", name))
		append(&h.inputs, declare_asked(c, h, p, {kind = .Parameter, type = t, raw = name, text = values}))
	} else {
		declare_asked(c, h, p, {kind = .Parameter, type = t, text = name, itself = itself, live = true})
	}
	return .Fine
}

// What's there as it is now each time a task goes on
outlasts_wait :: proc(t: ^Type) -> bool {
	role := role_of(t)
	return role == "component" || role == "singleton" || api_named(t, "World")
}

// A parameter's type. `itself`: it's the match's own singleton, where it is one
param_type :: proc(c: ^Compiler, t: ^Type, itself: bool) -> string {
	of := t.elem if t.kind == .Pointer else t
	return declared_type(c, of, true) if itself && own_singleton(of) else purr_type(c, t)
}

@(private = "file")
changed_text :: proc(c: ^Compiler, d: ^Decl, t: ^Type) -> string {
	name := string_literal(d.attributes["field"])
	if name == "" {
		error_at(c, d.ident.pos, "which field's change this is for isn't said", "`@(on, field=\"health\")`")
		return "Changed"
	}
	path, ok := find_field(t.args[0], name)
	if !ok || len(path) != 1 {
		error_at(c, d.ident.pos, fmt.aprintf("%s has no field %s", t.args[0].odin, name))
		return "Changed"
	}
	if path[0].type != t.args[1] {
		error_at(
			c,
			d.ident.pos,
			fmt.aprintf("%s.%s is a %s, not a %s", t.args[0].odin, name, path[0].type.odin, t.args[1].odin),
		)
	}
	return fmt.aprintf("Changed<%s.%s>", param_type(c, t.args[0], true), path[0].purr)
}

// ------------------------------------------------------------------------------------------------------ the head itself

// What goes above the head, and what can be said only of all the parameters together. False when there's no head to
// write
@(private = "file")
role_attributes :: proc(c: ^Compiler, h: ^Role_Head) -> bool {
	d := h.decl
	switch h.role {
	case "system":
		role_order(c, d)
	case "handler":
		if h.event == "" {
			if len(c.errors) == h.errors {
				error_at(c, d.ident.pos, "an @(on) procedure's first parameter is the event it's for")
			}
			return false
		}
		if attribute(d, "each") do emit(c, "[Each]")
		if attribute(d, "after") || attribute(d, "before") || attribute(d, "stage") do role_order(c, d)
	case "prepare":
		if h.scene == nil {
			error_at(c, d.ident.pos, "the first parameter of a @(prepare) procedure is the scene", PREPARES)
			return false
		}
	case "command":
		if v, ok := d.attributes["channel"]; ok {
			op := constant_expr(c, c.f.env, v, nil)
			if op.mode != .Invalid {
				if op.type.kind != .Enum {
					error_at(
						c,
						v.pos,
						"a channel is a value of an enum",
						"`Channels :: enum {Game, Chat}` and `channel=Channels.Chat`",
					)
				} else {
					emit(c, "[Channel(%s)]", enum_text(c, op.type, op.value.(i128)))
				}
			}
		}
		if attribute(d, "unordered") && attribute(d, "channel") {
			error_at(
				c,
				d.ident.pos,
				fmt.aprintf("%s is unordered, so no channel puts it in an order", d.name),
				"leave one of the two out",
			)
		}
		if attribute(d, "unordered") do emit(c, "[Unordered]")
		if attribute(d, "secret") do emit(c, "[Secret]")
		if !h.knows_sender {
			error_at(
				c,
				d.ident.pos,
				fmt.aprintf("%s doesn't ask who sent it, and anyone in the match can", d.name),
				"take a `sender: sim.Sender` and check what they may do, or `_: sim.Owned` for the sender's own entities alone. `_: sim.Sender` says that anyone may",
			)
		}
		append(&c.commands, Command{d, global_name(c, d), h.sent[:], h.by_entity})
	}
	return true
}

@(private = "file")
head_text :: proc(c: ^Compiler, h: ^Role_Head) -> string {
	name := global_name(c, h.decl)
	asks := strings.join(h.asks[:], ", ")
	dev := "dev " if attribute(h.decl, "dev") else ""
	switch h.role {
	case "system":
		return fmt.aprintf("%ssystem %s(%s)", dev, name, asks)
	case "handler":
		return fmt.aprintf("%sevent(%s) %s(%s)", dev, h.event, name, asks)
	case "command":
		return fmt.aprintf("%scommand(%s) %s(%s)", dev, strings.join(h.carries[:], ", "), name, asks)
	}
	return fmt.aprintf("prepare(%s)", asks)
}

// Rows can hold more than this one uses. It asks only that the entities have the rest, so other systems needn't wait
// for it
@(private = "file")
query_text :: proc(c: ^Compiler, q: Asked_Query) -> string {
	fields: [dynamic]string
	for f, i in q.row.fields {
		#partial switch f.kind {
		case .Entity:
		case .Component:
			component := purr_type(c, f.component)
			append(
				&fields,
				fmt.aprintf("%s %s", component, f.field.purr) if q.used[i] else fmt.aprintf("with %s", component),
			)
		case:
			append(&fields, filter_text(c, f.kind, f.component, f.field.purr, f.field.pos))
		}
	}
	return fmt.aprintf("query (%s) %s", strings.join(fields[:], ", "), q.name)
}

// What the body begins with: the scene and the inputs as values, where they're needed whole, and a command's checks
@(private = "file")
first_lines_of :: proc(c: ^Compiler, h: ^Role_Head) -> []string {
	lines: [dynamic]string
	if h.scene_name != "" do append(&lines, fmt.aprintf("var %s = %s;", h.scene_name, struct_from(c, h.scene, "")))
	// Cheetah has an i8 as an int, and whoever sends it may be anyone
	#reverse for p in h.sent {
		checks: [dynamic]string
		range_checks(p.type, p.purr, 0, &checks)
		for check in checks do append(&lines, fmt.aprintf("%s return;", check))
	}
	for l in h.inputs {
		if l.raw_used do append(&lines, fmt.aprintf("var %s = %s;", l.text, struct_from(c, l.type, l.raw)))
	}
	return lines[:]
}

@(private = "file")
role_order :: proc(c: ^Compiler, d: ^Decl) {
	if attribute(d, "fixed") do emit(c, "[FixedStep]")
	if v, ok := d.attributes["stage"]; ok {
		op := constant_expr(c, {file = d.file}, v, nil)
		if op.mode != .Invalid {
			if op.type.kind != .Enum {
				error_at(
					c,
					v.pos,
					"a stage is a value of an enum",
					"`Stage :: enum {Early, Late}` and `stage=Stage.Late`",
				)
			} else {
				emit(c, "[Stage(%s)]", op.text)
			}
		}
	}
	for word in ([]string{"after", "before"}) {
		v, ok := d.attributes[word]
		if !ok do continue
		if v == nil {
			error_at(c, d.ident.pos, fmt.aprintf("%s which system?", word))
			continue
		}
		names: [dynamic]^ast.Expr
		if lit, many := v.derived_expr.(^ast.Comp_Lit); many {
			append(&names, ..lit.elems)
		} else {
			append(&names, v)
		}
		for n in names {
			other := decl_of(c, d.file, n)
			if text := string_literal(n); text != "" do other = find_decl(c, d.file, text)
			// A stage: one of a package's, or of the game's own
			if other == nil || other.kind != .Procedure {
				if text := string_literal(n); text == "" {
					if op := constant_expr(c, {file = d.file}, n, nil); op.mode == .Constant && op.type.kind == .Enum {
						emit(c, "[%s(%s)]", "After" if word == "after" else "Before", op.text)
						continue
					} else if op.mode == .Invalid {
						continue
					}
				}
			}
			if other == nil || !attribute(other, "system") && !attribute(other, "on") {
				error_at(c, n.pos, fmt.aprintf("%s isn't a system", source_text(c, n)))
				continue
			}
			if other == d {
				error_at(c, n.pos, "a system can't run after itself")
				continue
			}
			emit(c, "[%s(%s)]", "After" if word == "after" else "Before", global_name(c, other))
		}
	}
}

// What says of a command's value that it's none that Odin's type can have
@(private = "file")
range_checks :: proc(t: ^Type, text: string, depth: int, checks: ^[dynamic]string) {
	#partial switch t.kind {
	case .Basic, .Enum:
		low, high := 0, 0
		#partial switch t.basic if t.kind == .Basic else t.base.basic if t.base != nil else .I32 {
		case .I8:
			low, high = -128, 127
		case .I16:
			low, high = -32768, 32767
		case .U16:
			high = 65535
		case .U8:
			high = 255
			if t.kind == .Basic do return
		case .U32:
			if t.kind == .Basic {
				append(checks, fmt.aprintf("if (%s < 0L || %s > 4294967295L)", text, text))
				return
			}
			return
		case:
			return
		}
		of := fmt.aprintf("int(%s)", text) if t.kind == .Enum else text
		append(checks, fmt.aprintf("if (%s < %d || %s > %d)", of, low, of, high))
	case .Maybe:
		inner: [dynamic]string
		range_checks(t.elem, fmt.aprintf("%s!", text), depth, &inner)
		for check in inner do append(checks, fmt.aprintf("if (%s != null) %s", text, check))
	case .Union:
		append(checks, fmt.aprintf("if (%s.tag < 0 || %s.tag > %d)", text, text, len(t.results)))
		for v, n in t.results {
			inner: [dynamic]string
			range_checks(v, fmt.aprintf("%s.v%d", text, n + 1), depth, &inner)
			for check in inner do append(checks, fmt.aprintf("if (%s.tag == %d) %s", text, n + 1, check))
		}
	case .Struct:
		// Cheetah takes no map or set in a command
		if t.decl == nil || !t.decl.pkg.api {
			for f in t.fields {
				if f.name != "_" do range_checks(f.type, fmt.aprintf("%s.%s", text, f.purr), depth, checks)
			}
		}
	case .Array, .Enum_Array, .Dynamic:
		i := fmt.aprintf("odin_i%d", depth)
		inner: [dynamic]string
		if is_vector(t) {
			for k in 0 ..< t.count do range_checks(t.elem, fmt.aprintf("%s.%c", text, AXES[k]), depth, checks)
			return
		}
		range_checks(t.elem, fmt.aprintf("%s[%s]", text, i), depth + 1, &inner)
		count := fmt.aprintf("%d", t.count) if t.kind != .Dynamic else fmt.aprintf("%s.count", text)
		for check in inner {
			append(checks, fmt.aprintf("for (mut int %s = 0; %s < %s; %s += 1) %s", i, i, count, i, check))
		}
	}
}

// -------------------------------------------------------------------------------------------- scenes that are prepared

Prepared :: struct {
	decl:  ^Decl,
	lines: [dynamic]Line,
}

PREPARES :: "`@(prepare) make_cave :: proc(cave: Cave, places: ^Places)`"

// What prepares a scene is written inside its declaration
place_prepared :: proc(c: ^Compiler) {
	for scene, p in c.prepared {
		for chunk in c.chunks {
			if chunk.sub == scene.name && chunk.order == scene.decl.order {
				for l in p.lines {
					l := l
					l.indent += 1
					inject_at(&chunk.lines, len(chunk.lines) - 1, l)
				}
			}
		}
	}
}
