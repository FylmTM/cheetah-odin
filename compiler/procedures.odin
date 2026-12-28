// Procedures as Purr functions. A generic one is written once for every set of types and procedures it's called with:
// an instance.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:path/filepath"
import "core:slice"
import "core:strings"

// A procedure as it's called somewhere: with these types for its generic ones, these procedures for the ones it's
// given, and what its slices are of. Each becomes a Purr function of its own
Instance :: struct {
	decl:    ^Decl,
	key:     string,
	name:    string,
	types:   map[string]^Type,
	params:  []Param,
	results: []^Type,
	names:   []string, // Of the results
	result:  ^Type, // nil: none. A tuple's struct for several
	lit:     ^ast.Proc_Lit,
	file:    ^Source_File,
	effects: bool,
	waits:   bool,
	calls:   [dynamic]^Instance,
	reaches: [dynamic]Reach, // The components it gets from the World
}

Reach :: struct {
	type:    ^Type,
	changes: bool,
}

Param :: struct {
	name:     string,
	ident:    ^ast.Ident,
	node:     ^ast.Expr, // Its type as written
	type:     ^Type,
	default:  ^ast.Expr,
	proc_:    ^Decl, // What a parameter of a procedure type stands for in this instance
	row:      ^Row,
	of:       ^Type, // What a slice is a slice of: a list or an array
	changes:  bool, // It writes through it
	typeid_:  bool, // `$T: typeid` or `$N: int`: it's a part of the instance, and the Purr function doesn't take it
	number:   bool, // The second
	variadic: bool,
	no_name:  bool,
	itself:   bool, // The match's singleton is what it was given
	any_int:  bool, // `#any_int`: takes whichever integer
}

proc_literal :: proc(c: ^Compiler, x: ^ast.Proc_Lit) -> ^Decl {
	// A procedure written where it's passed: it's made a declaration of its own
	// Each instance's own: its types and constants differ
	key := fmt.aprintf("%s:%d:%p", x.pos.file, x.pos.offset, c.f.instance)
	if d, ok := c.names[key]; ok do return d
	d := new(Decl)
	d.kind = .Procedure
	d.name = fmt.aprintf("%s_%d", c.f.instance.decl.name if c.f.instance != nil else "proc", x.pos.line)
	d.file = c.f.env.file
	d.pkg = d.file.pkg
	d.value = x
	d.order = c.f.instance.decl.order if c.f.instance != nil else 1 << 30
	d.ident = new(ast.Ident)
	d.ident.pos = x.pos
	d.ident.name = d.name
	d.local = true
	d.parent = c.f.decl
	d.outer = visible_constants(c)
	d.outer_types = c.f.env.types
	c.names[key] = d
	return d
}

proc_lit_of :: proc(d: ^Decl) -> ^ast.Proc_Lit {
	if d.value == nil do return nil
	lit, _ := ast.unparen_expr(d.value).derived_expr.(^ast.Proc_Lit)
	if lit != nil && lit.type.results != nil && len(lit.type.results.list) == 0 do lit.type.results = nil // `-> ()`
	return lit
}

// The parameters as written, with the types that are known already
params_of :: proc(c: ^Compiler, d: ^Decl, bound: map[string]^Type) -> []Param {
	lit := proc_lit_of(d)
	if lit == nil || lit.type.params == nil do return nil
	result: [dynamic]Param
	for f in lit.type.params.list {
		names := f.names
		node := f.type
		variadic := false
		if node != nil {
			if e, is := node.derived_expr.(^ast.Ellipsis); is {
				variadic = true
				node = e.expr
			}
		}
		is_typeid := false
		if node != nil do _, is_typeid = node.derived_expr.(^ast.Typeid_Type)
		if len(names) == 0 do append(&result, Param{node = node, no_name = true, variadic = variadic})
		for n in names {
			p := Param {
				node     = node,
				default  = f.default_value,
				variadic = variadic,
				any_int  = .Any_Int in f.flags,
			}
			#partial switch x in n.derived_expr {
			case ^ast.Ident:
				p.name = x.name
				p.ident = x
			case ^ast.Poly_Type:
				p.name = x.type.name
				p.ident = x.type
				_, procedure := node.derived_expr.(^ast.Proc_Type)
				p.number = !is_typeid && !procedure
				p.typeid_ = is_typeid || p.number
			}
			append(&result, p)
		}
	}
	return result[:]
}

// Whether a parameter's type is generic: `$T`, `[$N]T`; and whether it says of what kind, `$T/[]$E`
generics_of :: proc(node: ^ast.Expr) -> (generic, special: bool) {
	v := ast.Visitor {
		data = &generic,
		visit = proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
			if node == nil do return nil
			if _, poly := node.derived.(^ast.Poly_Type); poly do (^bool)(v.data)^ = true
			return v
		},
	}
	ast.walk(&v, node)
	if p, is := node.derived_expr.(^ast.Poly_Type); is do special = p.specialization != nil
	return
}

// What its own parameters make generic: `$T`, `$N: int`, `[$N]T`
generic_names :: proc(params: []Param) -> map[string]bool {
	result: map[string]bool
	v := ast.Visitor {
		data = &result,
		visit = proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
			if node == nil do return nil
			if p, is := node.derived.(^ast.Poly_Type); is do (^map[string]bool)(v.data)[p.type.name] = true
			return v
		},
	}
	for p in params {
		if p.typeid_ do result[p.name] = true
		if p.node != nil do ast.walk(&v, p.node)
	}
	return result
}

// The types a procedure sees from the one it's in, but for those it has names of its own for
types_around :: proc(d: ^Decl, params: []Param) -> map[string]^Type {
	result: map[string]^Type
	own := generic_names(params)
	for name, t in d.outer_types {
		if !own[name] do result[name] = t
	}
	return result
}

takes_slice :: proc(p: Param) -> bool {
	if p.node == nil do return false
	array, is := p.node.derived_expr.(^ast.Array_Type)
	return is && array.len == nil
}

// The procedures that go in a procedure's parameters, by the parameters' names
Given_Procs :: map[string]^Decl

given_procs :: proc(params: []Param, given: [][dynamic]Argument) -> Given_Procs {
	result: Given_Procs
	for p, i in params {
		if len(given[i]) == 1 && given[i][0].op.mode == .Proc do result[p.name] = given[i][0].op.decl
	}
	return result
}

instance :: proc(c: ^Compiler, d: ^Decl, params: []Param, bound: map[string]^Type, at: Pos) -> ^Instance {
	key, sub, rounded_key: strings.Builder
	floats := false
	fmt.sbprintf(&key, "%s#%s:%d", d.file.path, d.name, d.ident.pos.offset)
	// One for each of the procedure's it's in: that one's types are its own too
	if d.local do fmt.sbprintf(&key, "|%p", d)
	for p, i in params {
		if p.typeid_ {
			fmt.sbprintf(&key, "|%s", bound[p.name].key)
			write_rounded(&rounded_key, bound[p.name], &floats)
			fmt.sbprintf(&sub, "_%s", identifier(short_type(c, bound[p.name])))
			continue
		}
		if p.itself do fmt.sbprintf(&key, "|itself%d", i)
		if p.proc_ != nil {
			fmt.sbprintf(&key, "|%p", p.proc_)
			fmt.sbprintf(&rounded_key, "|%p", p.proc_)
			fmt.sbprintf(&sub, "_%s", p.proc_.name)
		}
		if p.of != nil && !(p.type.kind == .Slice && p.of.kind != .Array && p.of.kind != .Enum_Array) {
			fmt.sbprintf(&key, "|%s", p.of.key)
			fmt.sbprintf(&rounded_key, "|%s", p.of.key)
			fmt.sbprintf(&sub, "_%s", identifier(short_type(c, p.of)))
		}
	}
	names: [dynamic]string
	for n in bound do append(&names, n)
	slice.sort(names[:])
	for n in names {
		typeid_param := false
		for p in params {
			if p.typeid_ && p.name == n do typeid_param = true
		}
		if typeid_param || d.outer_types[n] == bound[n] do continue // What it's in is a part of the key already
		fmt.sbprintf(&key, "|%s=%s", n, bound[n].key)
		fmt.sbprintf(&rounded_key, "|%s", n)
		write_rounded(&rounded_key, bound[n], &floats)
		fmt.sbprintf(&sub, "_%s", identifier(short_type(c, bound[n])))
	}
	// Odin takes two floats for the same constant when they're the same as f64s: it calls the one it made first for
	// both
	if floats && !c.f.env.quiet {
		fmt.sbprintf(&rounded_key, "|%s:%d|%p", d.file.path, d.ident.pos.offset, d if d.local else nil)
		rounded_key := strings.to_string(rounded_key)
		if other, ok := c.by_rounding[rounded_key]; ok && other.key != strings.to_string(key) {
			error_at(
				c,
				at,
				fmt.aprintf(
					"Odin doesn't tell this constant from the one %s is called with at %s:%d, though what comes of the two isn't always the same",
					d.name,
					filepath.base(other.pos.file),
					other.pos.line,
				),
				"write it the same way in both places (3 and 3.0 are two), or make it a parameter without the $",
			)
			return nil
		} else if !ok {
			c.by_rounding[rounded_key] = {strings.clone(strings.to_string(key)), at}
		}
	}
	if found, ok := c.instances[strings.to_string(key)]; ok do return found
	inst := new(Instance)
	inst.decl = d
	inst.key = strings.to_string(key)
	inst.lit = proc_lit_of(d)
	inst.file = d.file
	inst.types = bound
	inst.params = params
	inst.waits = attribute(d, "task")
	env := Env {
		file  = d.file,
		types = bound,
	}
	if inst.lit.type.results != nil {
		types: [dynamic]^Type
		result_names: [dynamic]string
		for f in inst.lit.type.results.list {
			t := need_type(c, env, f.type)
			if is_invalid(t) do return nil
			if t.kind == .Pointer {
				error_at(c, f.pos, "a simulation's procedure can't return a pointer", "return an index or an Entity")
				return nil
			}
			if t.kind == .Slice {
				error_at(c, f.pos, "a simulation's procedure can't return a slice", "return a [dynamic] list")
				return nil
			}
			if len(f.names) == 0 {
				append(&types, t)
				append(&result_names, "")
			}
			for n in f.names {
				append(&types, t)
				id, _ := n.derived_expr.(^ast.Ident)
				append(&result_names, id.name if id != nil && id.name != "_" else "")
			}
		}
		if len(f_names(inst)) == 0 && len(types) == 1 do result_names[0] = ""
		inst.results = types[:]
		inst.names = result_names[:]
		inst.result = types[0] if len(types) == 1 else tuple_of(c, types[:])
	}
	for p in params {
		if p.type != nil && p.type.kind == .Pointer || p.changes || p.proc_ != nil && calls_the_match(c, p.proc_) {
			inst.effects = true
		}
	}
	inst.effects |= calls_the_match(c, d)
	name := global_name(c, d)
	if s := strings.to_string(sub); s != "" {
		name = unique(c, fmt.aprintf("%s%s", name, s))
	}
	inst.name = name
	c.instances[inst.key] = inst
	append(&c.queue, inst)
	return inst
}

@(private = "file")
f_names :: proc(inst: ^Instance) -> []^ast.Expr {return inst.lit.type.results.list[0].names}

short_type :: proc(c: ^Compiler, t: ^Type) -> string {
	if t.decl != nil && len(t.args) == 0 do return t.decl.name
	return purr_type(c, t)
}

@(private = "file")
write_rounded :: proc(b: ^strings.Builder, t: ^Type, floats: ^bool) {
	value: Value
	if t.kind == .Number do value = t.value
	#partial switch v in value {
	case f64:
		fmt.sbprintf(b, "|%x", transmute(u64)v)
		floats^ = true
	case Exact:
		fmt.sbprintf(b, "|%x", transmute(u64)exact_f64(v))
		floats^ = true
	case:
		fmt.sbprintf(b, "|%s", t.key)
	}
}

// -------------------------------------------------------------------------------------------------------- their bodies

group_members :: proc(c: ^Compiler, group: ^Decl, into: ^[dynamic]^Decl) {
	list, ok := ast.unparen_expr(group.value).derived_expr.(^ast.Proc_Group)
	if !ok do return
	for a in list.args {
		if d := member_of(c, group, a); d != nil {
			if d.kind == .Group {
				group_members(c, d, into)
			} else {
				append(into, d)
			}
		}
	}
}

// Of a group in a procedure, one that's there too
@(private = "file")
member_of :: proc(c: ^Compiler, group: ^Decl, a: ^ast.Expr) -> ^Decl {
	if id, is := ast.unparen_expr(a).derived_expr.(^ast.Ident); is {
		#reverse for l in group.outer {
			if l.name == id.name && l.kind == .Procedure do return l.decl
		}
	}
	return proc_named(c, group.parent, a, nil) if group.parent != nil else decl_of(c, group.file, a)
}

// Where the procedure declares a name, last before `offset`: for what Odin's export doesn't say
declared_name :: proc(d: ^Decl, name: string, offset: int) -> (int, bool) {
	Look :: struct {
		name:       string,
		before, at: int,
	}
	look := Look{name, offset, -1}
	v := ast.Visitor {
		data = &look,
		visit = proc(v: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
			if node == nil do return nil
			look := (^Look)(v.data)
			note :: proc(look: ^Look, e: ^ast.Expr) {
				id, ok := e.derived_expr.(^ast.Ident)
				if ok && id.name == look.name && id.pos.offset < look.before && id.pos.offset > look.at {
					look.at = id.pos.offset
				}
			}
			#partial switch x in node.derived {
			case ^ast.Value_Decl:
				for n in x.names do note(look, n)
			case ^ast.Field:
				for n in x.names do note(look, n)
			case ^ast.Range_Stmt:
				for n in x.vals do note(look, n)
			}
			return v
		},
	}
	ast.walk(&v, d.value)
	return look.at, look.at >= 0
}

begin_function :: proc(c: ^Compiler, f: ^Function, d: ^Decl, types: map[string]^Type) {
	f.env = {
		file  = d.file,
		types = types,
	}
	f.decl = d
	f.generic = len(types) > 0 || len(d.outer_types) > 0
	f.assigned = assigned_in(c, d)
	c.f = f
	push_scope(c)
	own := generic_names(params_of(c, d, nil))
	for l in d.outer {
		if !own[l.name] do declare(c, l^)
	}
	if d.outer_types != nil && len(d.outer_types) > 0 {
		all: map[string]^Type
		for k, v in d.outer_types do all[k] = v
		for k, v in types do all[k] = v
		f.env.types = all
	}
	push_scope(c)
}

function_body :: proc(c: ^Compiler, lit: ^ast.Proc_Lit) {
	open(c)
	b := lit.body.derived_stmt.(^ast.Block_Stmt)
	c.out.pos = lit.body.pos
	for r, i in c.f.instance.results if c.f.instance != nil else nil {
		n := c.f.instance.names[i]
		if n == "" do continue
		name := fresh_name(c, n)
		emit(c, "mut %s %s = %s;", purr_type(c, r), name, zero_text(c, r))
		append(&c.f.named, declare(c, {
				name   = n,
				kind   = .Variable,
				type   = r,
				text   = name,
				offset = result_offset(lit, n),
				file   = c.f.env.file,
			}))
	}
	if len(c.f.named) > 0 && len(c.f.named) < len(c.f.results) {
		fail(c, lit, "name all of the results or none")
		return
	}
	lower_scope(c, b.stmts)
	// Odin knows that this is never reached
	if len(c.f.results) > 0 && (len(b.stmts) == 0 || !returns(b.stmts[len(b.stmts) - 1])) do emit(c, "return default;")
	close(c)
	fill_places(c)
	result_offset :: proc(lit: ^ast.Proc_Lit, name: string) -> int {
		for f in lit.type.results.list {
			for n in f.names {
				if id, ok := n.derived_expr.(^ast.Ident); ok && id.name == name do return id.pos.offset
			}
		}
		return -1
	}
	returns :: proc(s: ^ast.Stmt) -> bool {
		_, ok := s.derived_stmt.(^ast.Return_Stmt)
		return ok
	}
}

lower_instance :: proc(c: ^Compiler, inst: ^Instance) {
	d := inst.decl
	c.out = new_chunk(c, d.order, inst.name, d.ident.pos)
	f := new_clone(Function{instance = inst, results = inst.results, waits = inst.waits, effects = inst.effects})
	begin_function(c, f, d, inst.types)
	parts: [dynamic]string
	for p in inst.params {
		if p.typeid_ do continue
		local := Local {
			name   = p.name,
			offset = p.ident.pos.offset if p.ident != nil else -1,
			file   = d.file,
			type   = p.type,
		}
		if p.proc_ != nil {
			local.kind, local.decl, local.type = .Procedure, p.proc_, c.basic[.Invalid]
			declare(c, local)
			continue
		}
		name := fresh_name(c, p.name if p.name != "" && p.name != "_" else "unused")
		if p.row != nil && p.type.kind == .Struct {
			local.kind, local.row, local.text = .Row, p.row, name
			local.split = make([]string, len(p.row.fields))
			for f, i in p.row.fields {
				type := row_part(c, f)
				if type == "" do continue
				local.split[i] = fresh_name(c, fmt.aprintf("%s_%s", name, f.field.purr))
				append(&parts, fmt.aprintf("%s %s", type, local.split[i]))
			}
			declare(c, local)
			continue
		}
		if p.row != nil {
			local.kind, local.row, local.text = .Query, p.row, name
			append(&parts, fmt.aprintf("%s %s", p.row.text, name))
			declare(c, local)
			continue
		}
		mutable := p.type.kind == .Pointer || p.changes
		type := p.of if p.type.kind == .Slice else p.type
		append(&parts, fmt.aprintf("%s%s %s", "mut " if mutable else "", param_type(c, type, p.itself), name))
		local.itself = p.itself
		local.type = type
		if mutable {
			local.kind = .Pointer
			local.place = {
				mode   = .Place,
				type   = type,
				text   = name,
				reads  = true,
				itself = p.itself,
			}
		} else {
			local.kind = .Parameter
			local.text = name
			local.live = inst.waits && outlasts_wait(p.type) // Another one after a wait
		}
		if p.name != "" && p.name != "_" do declare(c, local)
	}
	if inst.waits {
		if inst.result != nil {
			fail(c, inst.lit, "a task gives no result", "keep it in a component")
			return
		}
		for p in inst.params {
			if p.type != nil &&
			   (p.type.kind == .Pointer && !outlasts_wait(p.type.elem) || p.type.kind == .Slice && p.row == nil) {
				fail(
					c,
					p.ident if p.ident != nil else inst.lit,
					"what a task is given has to last while it waits",
					"a component, a singleton, the World and a query of rows do",
				)
			}
		}
	}
	c.out.pos = d.ident.pos
	gives := "void"
	if inst.result != nil {
		t, _ := given_type(c, inst.result)
		gives = purr_type(c, t)
	}
	emit(c, "%s%s %s(%s)", "async " if inst.waits else "", gives, inst.name, strings.join(parts[:], ", "))
	function_body(c, inst.lit)
	c.f = nil
}
