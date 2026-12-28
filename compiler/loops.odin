// Loops: `for` with a condition, through numbers, lists, maps, sets, text, an enum's values and a query's rows.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:slice"
import "core:strings"

lower_for :: proc(c: ^Compiler, x: ^ast.For_Stmt) {
	push_scope(c)
	defer pop_scope(c)
	lower_init(c, x.init)
	writes, uses, made := len(c.f.writes), len(c.f.uses), c.f.made
	defer check_loop(c, writes, uses, made)
	mark := len(c.out.lines)
	cond, ok := "", true
	if x.cond != nil do cond, ok = lower_condition(c, x.cond)
	if !ok do return
	before := cut(c, mark)
	post: []Line
	if x.post != nil {
		lower_stmt(c, x.post)
		post = cut(c, mark)
	}
	simple := len(post) == 0 || len(post) == 1 && strings.has_suffix(post[0].text, ";")
	if len(before) == 0 && simple {
		switch {
		case len(post) == 1:
			emit(c, "for (; %s; %s)", bare(cond) if cond != "" else "true", strings.trim_suffix(post[0].text, ";"))
		case:
			emit(c, "while (%s)", bare(cond) if cond != "" else "true")
		}
		open(c)
	} else {
		again := ""
		if len(post) > 0 {
			again = temp_name(c)
			emit(c, "mut bool %s = false;", again)
		}
		emit(c, "while (true)")
		open(c)
		if len(post) > 0 {
			emit(c, "if (%s)", again)
			open(c)
			paste(c, post, 2)
			close(c)
			emit(c, "%s = true;", again)
		}
		paste(c, before, 1)
		if cond != "" do emit(c, "if (!%s) break;", cond)
	}
	lower_body(c, x.label, x.body)
}

@(private = "file")
loop_variable :: proc(c: ^Compiler, e: ^ast.Expr, type: ^Type, text: string, narrow_text := "") {
	ident, ok := e.derived_expr.(^ast.Ident)
	if !ok {
		fail(c, e, "a name goes here")
		return
	}
	if ident.name == "_" do return
	cross_check(c, ident, type)
	declare(c, {
		name   = ident.name,
		kind   = .Parameter,
		type   = type,
		text   = text,
		narrow = narrow_text,
		offset = ident.pos.offset,
		file   = c.f.env.file,
	})
}

// A loop through something, `for x, i in list`, while it's lowered
@(private = "file")
Loop :: struct {
	node:               ^ast.Node,
	label:              ^ast.Expr,
	body:               ^ast.Stmt,
	over:               ^ast.Expr, // What it goes through
	first, second:      ^ast.Expr, // Its variables; nil for none, or `_`
	by_place:           bool, // `&x`: the first one is the element itself
	reverse:            bool,
	// How much had been changed when it began: what's in the lists from there on, its body does
	writes, uses, made: int,
	log, whole:         int,
}

// `&x`: the element itself by a name
@(private = "file")
loop_place :: proc(c: ^Compiler, e: ^ast.Expr, place: Operand) {
	id := e.derived_expr.(^ast.Ident)
	declare(c, {
		name   = id.name,
		kind   = .Pointer,
		type   = place.type,
		place  = place,
		offset = id.pos.offset,
		file   = c.f.env.file,
	})
}

lower_range :: proc(
	c: ^Compiler,
	x: ^ast.Node,
	label: ^ast.Expr,
	vals: []^ast.Expr,
	looped: ^ast.Expr,
	body: ^ast.Stmt,
	reverse: bool,
	init: ^ast.Stmt,
) {
	push_scope(c)
	defer pop_scope(c)
	lower_init(c, init)
	l := Loop {
		node    = x,
		label   = label,
		body    = body,
		over    = ast.unparen_expr(looped),
		reverse = reverse,
		writes  = len(c.f.writes),
		uses    = len(c.f.uses),
		made    = c.f.made,
		log     = len(c.f.log),
		whole   = len(c.f.whole),
	}
	defer check_loop(c, l.writes, l.uses, l.made)
	if len(vals) > 2 {
		fail(c, vals[2], "a loop has two variables at most")
		return
	}
	if len(vals) > 0 do l.first = vals[0]
	if len(vals) > 1 do l.second = vals[1]
	if l.first != nil {
		if u, ref := l.first.derived_expr.(^ast.Unary_Expr); ref {
			l.by_place = true
			l.first = u.expr
		}
	}
	if l.first != nil && is_blank(l.first) do l.first = nil
	if l.second != nil && is_blank(l.second) do l.second = nil

	if r, is := l.over.derived_expr.(^ast.Binary_Expr); is {
		if r.op.kind == .Range_Half || r.op.kind == .Range_Full || r.op.kind == .Ellipsis {
			loop_through_numbers(c, &l, r)
			return
		}
	}
	word, source := "foreach", l.over
	if call, is := l.over.derived_expr.(^ast.Call_Expr); is {
		if d := decl_of(c, c.f.env.file, call.expr); d != nil && d.pkg.api {
			switch d.purr {
			case "parallel_places":
				loop_through_places(c, &l, call, d)
				return
			case "parallel":
				word, source = "parallel", call.args[0]
			case "indexed":
				word, source = "indexed foreach", call.args[0]
			}
		}
	}
	mark := len(c.out.lines)
	c.f.pin += 1
	of := deref(lower_expr(c, source, nil))
	c.f.pin -= 1
	if of.mode == .Invalid do return
	if of.mode == .Query {
		loop_through_rows(c, &l, of, word)
		return
	}
	if word != "foreach" {
		fail(c, x, "only a query's rows can be looped over this way")
		return
	}
	#partial switch of.mode {
	case .Tuple:
		resize(&c.out.lines, mark) // Again for each turn: what it lowered to was only to know its type
		loop_through_calls(c, &l, of)
		return
	case .Type:
		loop_through_enum(c, &l, of.type)
		return
	case .Place:
	case:
		of = convert(c, of, nil, l.over)
		if of.mode == .Invalid do return
	}
	if of.mode == .Value && !settled(of) && of.type.kind != .Slice {
		of = keep(c, of, true)
	} else {
		of = typed(c, of)
	}
	if l.by_place && of.mode != .Place {
		fail(c, x, "this can't be changed here")
		return
	}
	#partial switch of.type.kind {
	case .Array, .Enum_Array, .Dynamic, .Slice:
		loop_through_list(c, &l, of)
	case .Map:
		loop_through_map(c, &l, of)
	case .Bit_Set:
		loop_through_set(c, &l, of)
	case .Basic:
		loop_through_text(c, &l, of)
	case:
		fail(c, l.over, fmt.aprintf("a %s can't be looped over", of.type.odin))
	}
}

@(private = "file")
name_for :: proc(c: ^Compiler, variable: ^ast.Expr, other: string) -> string {
	if variable != nil {
		if id, ok := variable.derived_expr.(^ast.Ident); ok do return fresh_name(c, id.name)
	}
	return fresh_name(c, other)
}

// The body, with its brace open already
@(private = "file")
lower_body :: proc(c: ^Compiler, label: ^ast.Expr, body: ^ast.Stmt) {
	begin_target(c, label, true)
	lower_scope(c, stmts_of(body))
	close(c)
	end_target(c)
}

// `for i in sim.parallel_places(list)`
@(private = "file")
loop_through_places :: proc(c: ^Compiler, l: ^Loop, call: ^ast.Call_Expr, d: ^Decl) {
	if l.by_place || l.reverse || l.second != nil {
		fail(
			c,
			l.node,
			fmt.aprintf("sim.%s gives places, in no order", d.name),
			fmt.aprintf("`for i in sim.%s(list)`", d.name),
		)
		return
	}
	places := lower_places(c, call, d)
	if places.mode == .Invalid do return
	name := name_for(c, l.first, "i")
	emit(c, "parallel (var %s in %s)", name, places.text)
	open(c)
	if l.first != nil do loop_variable(c, l.first, places.type.elem, name)
	lower_body(c, l.label, l.body)
}

// `for row in rows`, and in sim.parallel(rows) or sim.indexed(rows)
@(private = "file")
loop_through_rows :: proc(c: ^Compiler, l: ^Loop, of: Operand, word: string) {
	if l.second != nil {
		fail(c, l.second, "a query's rows have no numbers")
		return
	}
	if l.reverse {
		fail(c, l.node, "a query has no last row to begin with")
		return
	}
	if l.by_place {
		fail(
			c,
			l.node,
			"a query's row is no variable of its own",
			"a component it can change is a pointer in the row's struct",
		)
		return
	}
	name := name_for(c, l.first, "row")
	emit(c, "%s (var %s in %s)", word, name, of.text)
	if l.first != nil {
		id := l.first.derived_expr.(^ast.Ident)
		declare(c, {
			name   = id.name,
			kind   = .Row,
			type   = of.row.type,
			text   = name,
			row    = of.row,
			asked  = of.local.asked if of.local != nil else nil,
			offset = id.pos.offset,
			file   = c.f.env.file,
		})
	}
	open(c)
	lower_body(c, l.label, l.body)
}

// `for x, i in next(&it)`: until its last result is false
@(private = "file")
loop_through_calls :: proc(c: ^Compiler, l: ^Loop, of: Operand) {
	if l.by_place || l.reverse {
		fail(c, l.node, "what a procedure gives is a value of its own")
		return
	}
	last := len(of.parts) - 1
	if last < 1 || !is_bool(of.parts[last].type) {
		fail(c, l.over, "a loop over a procedure needs it to say whether there is more")
		return
	}
	emit(c, "while (true)")
	open(c)
	turn := lower_expr(c, l.over, nil)
	if turn.mode == .Invalid do return
	emit(c, "if (!%s) break;", turn.parts[last].text)
	if l.first != nil do loop_variable(c, l.first, turn.parts[0].type, turn.parts[0].text)
	if l.second != nil do loop_variable(c, l.second, turn.parts[1].type, turn.parts[1].text)
	lower_body(c, l.label, l.body)
}

// `for direction, i in Direction`
@(private = "file")
loop_through_enum :: proc(c: ^Compiler, l: ^Loop, type: ^Type) {
	if type.kind != .Enum {
		fail(c, l.over, "only an enum's values can be looped over")
		return
	}
	values := type.values
	if len(values) == 0 do return
	i := fresh_name(c, "i")
	if l.reverse {
		emit(c, "for (mut int %s = %d; %s >= 0; %s -= 1)", i, len(values) - 1, i, i)
	} else {
		emit(c, "for (mut int %s = 0; %s < %d; %s += 1)", i, i, len(values), i)
	}
	open(c)
	p := purr_type(c, type)
	contiguous := true
	for v, k in values do contiguous &= v.value == values[0].value + i128(k)
	number := i
	if !contiguous {
		b: strings.Builder
		fmt.sbprintf(&b, "int NAME(int i)\n{{\n")
		for v, k in values do fmt.sbprintf(&b, "    if (i == %d) return %s;\n", k, integer_text(v.value, false))
		strings.write_string(&b, "    return 0;\n}")
		number = fmt.aprintf("%s(%s)", helper(c, fmt.aprintf("nth_%s", identifier(p)), strings.to_string(b)), i)
	} else if values[0].value != 0 {
		number = fmt.aprintf("(%s + %s)", i, integer_text(values[0].value, false))
	}
	if l.first != nil {
		kept := name_for(c, l.first, "value")
		emit(c, "%s %s = %s(%s);", p, kept, p, number)
		loop_variable(c, l.first, type, kept)
	}
	if l.second != nil do loop_variable(c, l.second, c.basic[.Int], fmt.aprintf("long(%s)", i), i)
	lower_body(c, l.label, l.body)
}

@(private = "file")
loop_through_list :: proc(c: ^Compiler, l: ^Loop, of: Operand) {
	by_enum := of.type.kind == .Enum_Array
	i := name_for(c, l.second if !by_enum else nil, "i")
	fixed := by_enum || of.type.kind == .Array
	count := fmt.aprintf("%d", of.type.count) if fixed else fmt.aprintf("%s.count", of.text)
	if l.reverse {
		emit(c, "for (mut int %s = %s - 1; %s >= 0; %s -= 1)", i, count, i, i)
	} else {
		emit(c, "for (mut int %s = 0; %s < %s; %s += 1)", i, i, count, i)
	}
	open(c)
	check := hold_place(c) if l.reverse && of.type.kind == .Dynamic else 0
	if l.first != nil {
		text := element_text(c, of, i)
		if l.by_place {
			element := of
			element.mode = .Place
			element.type = of.type.elem
			element.text = text
			element.indexed, element.reads = true, true
			element.sliced = false
			element.lane = {type = of.type, whole = of.text, index = i} if is_vector(of.type) else {}
			if of.type.kind == .Dynamic do element.lists = with_one_more(of.lists, of.text)
			cross_check(c, l.first.derived_expr.(^ast.Ident), element.type)
			loop_place(c, l.first, element)
		} else {
			kept := name_for(c, l.first, "value")
			emit(c, "%s %s = %s;", declares(c, of.type.elem), kept, text)
			loop_variable(c, l.first, of.type.elem, kept)
		}
	}
	if l.second != nil {
		if by_enum {
			number := i if of.type.low == 0 else fmt.aprintf("%s + %s", i, integer_text(of.type.low, false))
			key := of.type.map_key
			loop_variable(c, l.second, key, fmt.aprintf("%s(%s)", purr_type(c, key), number))
		} else {
			loop_variable(c, l.second, c.basic[.Int], fmt.aprintf("long(%s)", i), i)
		}
	}
	lower_body(c, l.label, l.body)
	if of.mode == .Place do check_still_there(c, l, of)
	// With more than one taken out in a turn, Odin goes on with what's left in the memory behind the list's end
	if check > 0 {
		for w in c.f.log[l.log:] {
			if replaces(w, of.text) {
				fill_place(
					c,
					check,
					fmt.aprintf(
						`Debug.Assert(%s < %s, "a #reverse loop came to an element that isn't there any more: a turn took more than one out");`,
						i,
						count,
					),
				)
				break
			}
		}
	}
	if !l.by_place && l.first != nil do check_shared(c, l, of, l.first)
}

@(private = "file")
loop_through_map :: proc(c: ^Compiler, l: ^Loop, of: Operand) {
	if l.reverse {
		fail(c, l.node, "a map has no order to go back by")
		return
	}
	key_type, elem := of.type.map_key, of.type.elem
	pair := fresh_name(c, "pair")
	key := fmt.aprintf("%s.key", pair)
	seen_before := hold_place(c)
	emit(c, "foreach (var %s in %s)", pair, of.text)
	open(c)
	check := hold_place(c)
	if l.first != nil do loop_variable(c, l.first, key_type, key)
	value_by_place := false
	if l.second != nil {
		u: ^ast.Unary_Expr
		u, value_by_place = l.second.derived_expr.(^ast.Unary_Expr)
		if value_by_place {
			place := of
			place.type, place.text, place.indexed = elem, fmt.aprintf("%s[%s]", of.text, key), true
			place.lists = with_one_more(of.lists, of.text)
			loop_place(c, u.expr, place)
		} else {
			loop_variable(c, l.second, elem, fmt.aprintf("%s.value", pair))
		}
	}
	lower_body(c, l.label, l.body)
	// An element that's taken out and put back may come again or not: whether that happens is looked at while it runs
	taken, put := false, false
	for w in c.f.log[l.log:] {
		at_key, inside := element_of(w, of.text)
		put |= inside && at_key == key
		taken |= !inside && replaces(w, of.text)
	}
	if taken && put {
		seen := intern(c, {
			kind    = .Map,
			map_key = key_type,
			elem    = c.basic[.Bool],
			key     = fmt.aprintf("map[%s]bool", key_type.key),
			odin    = fmt.aprintf("map[%s]bool", key_type.odin),
		})
		name := fresh_name(c, "seen")
		fill_place(c, seen_before, fmt.aprintf("mut %s %s = %s;", purr_type(c, seen), name, zero_text(c, seen)))
		fill_place(
			c,
			check,
			fmt.aprintf(
				`Debug.Assert(!%s.Has(%s), "a loop over a map came to a key again that it had taken out and put there anew"); %s[%s] = true;`,
				name,
				key,
				name,
				key,
			),
		)
	}
	if of.mode == .Place do check_still_there(c, l, of)
	check_nothing_new(c, l, of, key)
	if l.second != nil && !value_by_place do check_shared(c, l, of, l.second)
}

@(private = "file")
loop_through_set :: proc(c: ^Compiler, l: ^Loop, of: Operand) {
	if l.by_place || l.second != nil || l.reverse {
		fail(c, l.node, "a bit_set gives its values one after another, and no more")
		return
	}
	of := of
	name := name_for(c, l.first, "value")
	if !settled(of) do of = keep(c, of) // As it was when the loop began
	emit(c, "for (mut int %s = 0; %s < %d; %s += 1)", name, name, of.type.count, name)
	open(c)
	// A bit that's no value of the enum is passed over
	if mask := set_mask(of.type); mask != 1 << uint(of.type.count) - 1 {
		of.text = fmt.aprintf("(%s & %s)", of.text, literal(c, mask, of.type, l.over).text)
	}
	one, none := "1", "0"
	if wide_set(of.type) do one, none = "1L", "0L"
	emit(c, "if ((%s & (%s << %s)) == %s) continue;", of.text, one, name, none)
	if l.first != nil {
		loop_variable(c, l.first, of.type.elem, fmt.aprintf("%s(%s)", purr_type(c, of.type.elem), name))
	}
	lower_body(c, l.label, l.body)
}

@(private = "file")
loop_through_text :: proc(c: ^Compiler, l: ^Loop, of: Operand) {
	if !is_string(of.type) {
		fail(c, l.over, fmt.aprintf("a %s can't be looped over", of.type.odin))
		return
	}
	if l.second != nil {
		fail(c, l.second, "Odin counts a text's bytes here, and a match counts characters", "count them yourself")
		return
	}
	if l.reverse {
		fail(c, l.node, "a simulation reads text from its start")
		return
	}
	name := name_for(c, l.first, "letter")
	emit(c, "foreach (var %s in %s)", name, of.text)
	open(c)
	if l.first != nil do loop_variable(c, l.first, c.basic[.Rune], name)
	lower_body(c, l.label, l.body)
}

// ----------------------------------------------------------------------------- what a loop's body does to what it's over

// The loop goes on with the memory it began with, wherever the body puts another list
@(private = "file")
check_still_there :: proc(c: ^Compiler, l: ^Loop, of: Operand) {
	lists := of.lists
	if of.sliced && of.type.kind != .Array && of.type.kind != .Enum_Array do lists = with_one_more(lists, of.text)
	for w in c.f.writes[min(l.writes, len(c.f.writes)):] {
		for list in lists {
			if replaces(w, list) {
				fail(
					c,
					l.over,
					fmt.aprintf(
						"the loop changes %s, and Odin goes on with what was there when it began",
						readable(list),
					),
					"loop over the list itself, `for x in list`, or over a sim.clone of it",
				)
				return
			}
		}
	}
}

// Taking a map's elements out is the same in both. One more is met by the loop or not, by where Odin puts it
@(private = "file")
check_nothing_new :: proc(c: ^Compiler, l: ^Loop, of: Operand, key: string) {
	for w in c.f.writes[min(l.writes, len(c.f.writes)):] {
		if !slice.contains(c.f.whole[l.whole:], w) do continue
		at_key, inside := element_of(w, of.text)
		if !replaces(w, of.text) && (!inside || at_key == key) do continue
		note := "collect what's new in a list, and put it there after the loop"
		if l.first != nil {
			name := l.first.derived_expr.(^ast.Ident).name
			note = fmt.aprintf("%s; `for %s, &value in` changes what's there", note, name)
		}
		fail(
			c,
			l.over,
			fmt.aprintf("the loop puts something in %s, which it may come to or not", readable(of.text)),
			note,
		)
		return
	}
}

// `for x in list`: x has the memory of the element's own lists, so a change to those is seen in it
@(private = "file")
check_shared :: proc(c: ^Compiler, l: ^Loop, of: Operand, variable: ^ast.Node) {
	if of.type.elem == nil || !holds_storage(of.type.elem) do return
	for w in c.f.log[l.log:] {
		if overlap(w, of.text) {
			fail(
				c,
				variable,
				fmt.aprintf("this has the memory of %s's own lists, which the loop changes", readable(of.text)),
				"loop over the elements themselves, `for &x in list`",
			)
			return
		}
	}
}

// ----------------------------------------------------------------------------------------------- from a number to another

// `for i in low ..< high`
@(private = "file")
loop_through_numbers :: proc(c: ^Compiler, l: ^Loop, r: ^ast.Binary_Expr) {
	low := lower_expr(c, r.left, nil)
	mark := len(c.out.lines)
	high := lower_expr(c, r.right, nil)
	if len(c.out.lines) > mark && !l.reverse && high.mode != .Invalid {
		fail(c, r.right, "Odin works this out again before every turn: put it in a variable first")
		return
	}
	if low.mode == .Tuple do low = convert(c, low, nil, r.left)
	if high.mode == .Tuple do high = convert(c, high, nil, r.right)
	if op_error(low, high) do return
	type := default_type(c, low.type if !is_untyped(low.type) else high.type)
	low, high = convert(c, low, type, r.left), convert(c, high, type, r.right)
	if op_error(low, high) do return
	if type.kind != .Enum && !is_integer(type) {
		fail(c, r, "a range counts whole numbers")
		return
	}
	if is_unsigned64(type) {
		fail(c, r, "a simulation counts no loop in u64", "count in an int")
		return
	}
	if l.second != nil {
		fail(c, l.second, "count in one variable", "a second one is `i - first`")
		return
	}
	full := r.op.kind != .Range_Half
	if type.kind == .Enum {
		count_enum(c, l, type, low, high, full)
	} else {
		count_numbers(c, l, type, low, high, full)
	}
	lower_body(c, l.label, l.body)
}

// Counts the numbers of an enum's values
@(private = "file")
count_enum :: proc(c: ^Compiler, l: ^Loop, type: ^Type, low, high: Operand, full: bool) {
	i := fresh_name(c, "i")
	low := low
	if low.mode != .Constant && !settled(low) do low = keep(c, low)
	if l.reverse {
		from := fmt.aprintf("int(%s)%s", high.text, "" if full else " - 1")
		emit(c, "for (mut int %s = %s; %s >= int(%s); %s -= 1)", i, from, i, low.text, i)
	} else if full {
		emit(
			c,
			"for (mut int %s = int(%s); %s <= int(%s) && %s >= int(%s); %s += 1)",
			i,
			low.text,
			i,
			high.text,
			i,
			low.text,
			i,
		)
	} else {
		emit(c, "for (mut int %s = int(%s); %s < int(%s); %s += 1)", i, low.text, i, high.text, i)
	}
	open(c)
	if l.first != nil do loop_variable(c, l.first, type, fmt.aprintf("%s(%s)", purr_type(c, type), i))
}

@(private = "file")
count_numbers :: proc(c: ^Compiler, l: ^Loop, type: ^Type, low, high: Operand, full: bool) {
	name := name_for(c, l.first, "i")
	from, to := low.text, high.text
	counts_in := purr_type(c, type)
	in_int := type.basic == .Int && type.purr == "" && fits_int(low) && fits_int(high)
	if is_basic(type, .U8) {
		counts_in = "int" // A byte would begin anew after 255
		from, to = fmt.aprintf("int(%s)", from), fmt.aprintf("int(%s)", to)
	} else if in_int {
		counts_in = "int"
		from = low.narrow if low.narrow != "" else integer_text(low.value.(i128), false)
		to = high.narrow if high.narrow != "" else integer_text(high.value.(i128), false)
	}
	long := counts_in == "long"
	one := "1L" if long else "1"
	keep_from :: proc(c: ^Compiler, low: Operand, text: string, in_int: bool) -> string {
		kept := low
		kept.text = text
		if in_int do kept.type = c.basic[.I32]
		return keep(c, kept).text
	}
	if l.reverse {
		if !settled(low) do from = keep_from(c, low, from, in_int)
		if !full do to = fmt.aprintf("%s - %s", to, one)
		emit(c, "for (mut %s %s = %s; %s >= %s; %s -= %s)", counts_in, name, to, name, from, name, one)
	} else {
		// To the last number there is, one more is the first there is: the loop ends there as Odin's does
		guard := ""
		most := i128(max(i64)) if long else i128(max(i32))
		end, _ := high.value.(i128)
		if full &&
		   (type.basic == .Int || type.basic == .I32 || type.basic == .I64) &&
		   !(high.mode == .Constant && end < most) {
			if low.mode != .Constant do from = keep_from(c, low, from, in_int)
			guard = fmt.aprintf(" && %s >= %s", name, from)
		}
		// Odin works the end out again before each turn, and so does this
		until := "<=" if full else "<"
		emit(c, "for (mut %s %s = %s; %s %s %s%s; %s += %s)", counts_in, name, from, name, until, to, guard, name, one)
	}
	open(c)
	if l.first == nil do return
	if in_int {
		loop_variable(c, l.first, type, fmt.aprintf("long(%s)", name), name)
	} else {
		loop_variable(c, l.first, type, name if !is_basic(type, .U8) else fmt.aprintf("byte(%s)", name))
	}
}

// Whether it always fits Purr's int
@(private = "file")
fits_int :: proc(op: Operand) -> bool {return op.narrow != "" || op.mode == .Constant && fits_i32(op)}
