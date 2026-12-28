// Types as they're written in Odin.
package compiler

import "core:fmt"
import "core:odin/ast"
import "core:strings"

// Where a type or a constant expression is read: its file, and what a generic's names stand for there.
Env :: struct {
	file:  ^Source_File,
	types: map[string]^Type,
	quiet: bool, // Give Invalid without saying why
}

type_error :: proc(c: ^Compiler, env: Env, node: ^ast.Node, text: string, note := "") -> ^Type {
	if !env.quiet do error_at(c, node.pos, text, note)
	return c.basic[.Invalid]
}

basic_named :: proc(name: string) -> (Basic, bool) {
	switch name {
	case "byte":
		return .U8, true
	case "typeid":
		return .Typeid, true
	case "any":
		return .Any, true
	}
	for n, b in BASIC_NAMES {
		if b >= .Bool && b <= .String && n == name do return b, true
	}
	return .Invalid, false
}

// The type an expression names, or nil when it names none.
type_of_expr :: proc(c: ^Compiler, env: Env, e: ^ast.Expr) -> ^Type {
	if e == nil do return nil
	#partial switch x in e.derived_expr {
	case ^ast.Paren_Expr:
		return type_of_expr(c, env, x.expr)
	case ^ast.Helper_Type:
		return type_of_expr(c, env, x.type)
	case ^ast.Tag_Expr:
		t := type_of_expr(c, env, x.expr)
		return(
			t if t == nil || harmless(x.name) else type_error(c, env, x, fmt.aprintf("a simulation has no #%s", x.name)) \
		)
	case ^ast.Poly_Type:
		t := env.types[x.type.name]
		return t if t == nil || t.kind != .Number else nil
	case ^ast.Typeid_Type:
		return c.basic[.Typeid]
	case ^ast.Ident:
		if t, ok := env.types[x.name]; ok do return t if t.kind != .Number else nil
		if d := find_decl(c, env.file, x.name); d != nil do return type_of_decl(c, d)
		if b, ok := basic_named(x.name); ok {
			// Only cheetah:sim's own procedures take one
			if b == .Any && env.file != nil && !env.file.pkg.api {
				return type_error(c, env, x, "a simulation has no type any", "a union says what it can hold")
			}
			return c.basic[b]
		}
		switch x.name {
		case "quaternion128":
			return intern(c, {kind = .Quaternion, key = "quaternion128", odin = "quaternion128"})
		case "f16",
		     "quaternion64",
		     "quaternion256",
		     "complex32",
		     "complex64",
		     "complex128",
		     "i128",
		     "u128",
		     "uintptr",
		     "rawptr",
		     "cstring",
		     "b8",
		     "b16",
		     "b32",
		     "b64",
		     "i16le",
		     "i32le",
		     "i64le",
		     "u16le",
		     "u32le",
		     "u64le",
		     "i16be",
		     "i32be",
		     "i64be",
		     "u16be",
		     "u32be",
		     "u64be",
		     "f32le",
		     "f64le",
		     "f32be",
		     "f64be":
			return type_error(
				c,
				env,
				x,
				fmt.aprintf("a simulation has no type %s", x.name),
				"it has bool, the integers i8 to i64 and u8 to u64, f32, f64, rune and string",
			)
		}
		return nil
	case ^ast.Selector_Expr:
		if d := decl_of(c, env.file, x); d != nil do return type_of_decl(c, d)
		return nil
	case ^ast.Pointer_Type:
		elem := need_type(c, env, x.elem)
		return elem if is_invalid(elem) else pointer_to(c, elem)
	case ^ast.Distinct_Type:
		return need_type(c, env, x.type) // type_of_decl makes it one of its own
	case ^ast.Dynamic_Array_Type:
		if x.tag != nil do return type_error(c, env, x, "a simulation has no #soa lists")
		elem := need_type(c, env, x.elem)
		return elem if is_invalid(elem) else dynamic_of(c, elem)
	case ^ast.Array_Type:
		sparse := ""
		if x.tag != nil {
			tag, is := x.tag.derived_expr.(^ast.Basic_Directive)
			if !is || tag.name != "sparse" do return type_error(c, env, x, "a simulation has no #soa or #simd arrays")
			sparse = "#sparse "
		}
		if x.len == nil do c.in_slice += 1
		elem := need_type(c, env, x.elem)
		if x.len == nil do c.in_slice -= 1
		if is_invalid(elem) do return elem
		if x.len == nil do return slice_of(c, elem)
		// [?]T: its literal says
		if u, inferred := x.len.derived_expr.(^ast.Unary_Expr); inferred && u.expr == nil {
			return array_of(c, -1, elem)
		}
		if by := type_of_expr(c, {env.file, env.types, true}, x.len); by != nil && by.kind == .Enum {
			low, high := enum_range(by)
			if high - low >= 4096 {
				return type_error(
					c,
					env,
					x.len,
					"an array in a simulation has 1 to 4096 elements",
					"use a map for an enum with gaps as wide as these",
				)
			}
			return intern(c, {
				kind    = .Enum_Array,
				elem    = elem,
				map_key = by,
				low     = low,
				count   = int(high - low + 1),
				key     = fmt.aprintf("%s[%s]%s", sparse, by.key, elem.key),
				odin    = fmt.aprintf("%s[%s]%s", sparse, by.odin, elem.odin),
			})
		}
		n := constant_int(c, env, x.len)
		if n == nil do return c.basic[.Invalid]
		if n.? < 1 || n.? > 4096 {
			return type_error(
				c,
				env,
				x.len,
				"an array in a simulation has 1 to 4096 elements",
				"use a [dynamic] list for more",
			)
		}
		return array_of(c, int(n.?), elem)
	case ^ast.Map_Type:
		key, value := need_type(c, env, x.key), need_type(c, env, x.value)
		if is_invalid(key) || is_invalid(value) do return c.basic[.Invalid]
		return intern(c, {
			kind    = .Map,
			map_key = key,
			elem    = value,
			key     = fmt.aprintf("map[%s]%s", key.key, value.key),
			odin    = fmt.aprintf("map[%s]%s", key.odin, value.odin),
		})
	case ^ast.Matrix_Type:
		elem := need_type(c, env, x.elem)
		rows, columns := constant_int(c, env, x.row_count), constant_int(c, env, x.column_count)
		if is_invalid(elem) || rows == nil || columns == nil do return c.basic[.Invalid]
		if rows.? != columns.? || rows.? < 2 || rows.? > 4 || !(is_basic(elem, .F32) || is_basic(elem, .F64)) {
			return type_error(c, env, x, "a matrix in a simulation is 2 by 2, 3 by 3 or 4 by 4, of f32 or f64")
		}
		return intern(c, {
			kind    = .Matrix,
			elem    = elem,
			count   = int(rows.?),
			columns = int(columns.?),
			key     = fmt.aprintf("matrix[%d,%d]%s", rows.?, columns.?, elem.key),
			odin    = fmt.aprintf("matrix[%d, %d]%s", rows.?, columns.?, elem.odin),
		})
	case ^ast.Bit_Set_Type:
		return bit_set_type(c, env, x)
	case ^ast.Struct_Type:
		return struct_type(c, env, x, nil, nil)
	case ^ast.Enum_Type:
		return enum_type(c, env, x, nil)
	case ^ast.Union_Type:
		return union_type(c, env, x, nil)
	case ^ast.Proc_Type:
		params, results: [dynamic]^Type
		if x.params != nil {
			for f in x.params.list {
				t := need_type(c, env, f.type)
				for _ in 0 ..< max(1, len(f.names)) do append(&params, t)
			}
		}
		if x.results != nil {
			for f in x.results.list {
				t := need_type(c, env, f.type)
				for _ in 0 ..< max(1, len(f.names)) do append(&results, t)
			}
		}
		a, b := tuple_of(c, params[:]), tuple_of(c, results[:])
		return intern(c, {
			kind    = .Proc,
			params  = params[:],
			results = results[:],
			key     = fmt.aprintf("proc%s->%s", a.key, b.key),
			odin    = "proc",
		})
	case ^ast.Call_Expr:
		// A generic type's instance
		d := decl_of(c, env.file, x.expr)
		if d == nil {
			if name, ok := x.expr.derived_expr.(^ast.Ident); ok && name.name == "Maybe" && len(x.args) == 1 {
				elem := need_type(c, env, x.args[0])
				return elem if is_invalid(elem) else maybe_of(c, elem)
			}
			return nil
		}
		if d.value == nil do return nil
		return instance_of(c, env, d, x)
	case ^ast.Multi_Pointer_Type, ^ast.Fixed_Capacity_Dynamic_Array_Type, ^ast.Bit_Field_Type, ^ast.Relative_Type:
		return type_error(c, env, e, fmt.aprintf("a simulation has no type %s", source_text(c, e)))
	}
	return nil
}

need_type :: proc(c: ^Compiler, env: Env, e: ^ast.Expr) -> ^Type {
	t := type_of_expr(c, env, e)
	if t == nil do return type_error(c, env, e, fmt.aprintf("%s isn't a type a simulation can use", source_text(c, e)))
	return t
}

enum_range :: proc(t: ^Type) -> (low, high: i128) {
	for v, i in t.values {
		if i == 0 || v.value < low do low = v.value
		if i == 0 || v.value > high do high = v.value
	}
	return
}

type_of_decl :: proc(c: ^Compiler, d: ^Decl) -> ^Type {
	if d.type != nil do return d.type
	if d.value == nil || d.kind == .Variable || d.kind == .Procedure || d.kind == .Group do return nil
	env := Env {
		file  = d.file,
		types = d.outer_types,
	}
	if d.busy {
		// A record of records of its own kind
		if c.in_slice > 0 {
			if found, made := c.types[fmt.tprintf("%s#%s", d.pkg.dir if !d.of_file else d.file.path, d.name)]; made {
				return found
			}
		}
		error_at(c, d.ident.pos, fmt.aprintf("%s holds itself", d.name), "keep an Entity or an index to it instead")
		return c.basic[.Invalid]
	}
	d.busy = true
	defer d.busy = false
	value := ast.unparen_expr(d.value)
	#partial switch v in value.derived_expr {
	case ^ast.Struct_Type:
		if v.poly_params != nil do return nil // Only an instance is a type
		d.type = struct_type(c, env, v, d, nil)
	case ^ast.Enum_Type:
		d.type = enum_type(c, env, v, d)
	case ^ast.Union_Type:
		if v.poly_params != nil do return nil
		d.type = union_type(c, env, v, d)
	case ^ast.Distinct_Type, ^ast.Bit_Set_Type:
		base := need_type(c, env, value)
		if is_invalid(base) do return base
		if _, alias := value.derived_expr.(^ast.Bit_Set_Type); alias {
			d.type = base
			break
		}
		t := base^
		t.key, t.odin = named_as(d, nil, nil)
		t.decl = d
		t.purr = d.purr if d.purr != "" else base.purr
		d.type = intern(c, t)
	case ^ast.Ident,
	     ^ast.Selector_Expr,
	     ^ast.Call_Expr,
	     ^ast.Array_Type,
	     ^ast.Dynamic_Array_Type,
	     ^ast.Map_Type,
	     ^ast.Matrix_Type,
	     ^ast.Pointer_Type,
	     ^ast.Proc_Type,
	     ^ast.Helper_Type,
	     ^ast.Tag_Expr:
		env.quiet = true
		d.type = type_of_expr(c, env, value) // An alias; nil for a constant
		if is_invalid(d.type) && d.type != nil {
			env.quiet = false
			d.type = type_of_expr(c, env, value)
		}
	}
	return d.type
}

instance_of :: proc(c: ^Compiler, env: Env, d: ^Decl, call: ^ast.Call_Expr) -> ^Type {
	params: ^ast.Field_List
	#partial switch v in ast.unparen_expr(d.value).derived_expr {
	case ^ast.Struct_Type:
		params = v.poly_params
	case ^ast.Union_Type:
		params = v.poly_params
	}
	if params == nil do return nil
	names: [dynamic]string
	wants: [dynamic]^ast.Expr
	for f in params.list {
		for n in f.names {
			#partial switch p in n.derived_expr {
			case ^ast.Poly_Type:
				append(&names, p.type.name)
				append(&wants, f.type)
			case ^ast.Ident:
				append(&names, p.name)
				append(&wants, f.type)
			}
		}
	}
	if len(names) != len(call.args) {
		return type_error(
			c,
			env,
			call,
			fmt.aprintf("%s takes %d types and constants", d.name, len(names)),
			"write all of them",
		)
	}
	args := make([]^Type, len(names))
	bound: map[string]^Type
	for a, k in call.args {
		value, i := a, k
		if fv, named := a.derived_expr.(^ast.Field_Value); named {
			value = fv.value
			if id, is := fv.field.derived_expr.(^ast.Ident); is {
				for n, at in names {
					if n == id.name do i = at
				}
			}
		}
		args[i] = type_of_expr(c, env, value)
		if args[i] == nil && wants[i] != nil {
			if _, takes := wants[i].derived_expr.(^ast.Typeid_Type); !takes {
				want := need_type(c, {d.file, bound, env.quiet}, wants[i])
				if is_invalid(want) do return want
				args[i] = number_type(c, constant_expr(c, env, value, want), want)
				if n := args[i]; n != nil {
					#partial switch _ in n.value {
					case f64, Exact, string:
						return type_error(
							c,
							env,
							a,
							"a generic type in a simulation takes types, whole numbers, bools and an enum's values",
						)
					}
				}
			}
		}
		if args[i] == nil do return type_error(c, env, a, "this has to be a type or a constant")
		if is_invalid(args[i]) do return args[i]
		bound[names[i]] = args[i]
	}
	return instance_with(c, d, names[:], args, bound)
}

// What a generic's constant stands for, to be told from others as a type is. nil when it isn't one
number_type :: proc(c: ^Compiler, op: Operand, want: ^Type) -> ^Type {
	op := op
	if op.mode != .Constant do return nil
	value := op.value
	if want != nil && op.type != want {
		from := op.type
		op = convert(c, op, want, op.node)
		if op.mode != .Constant do return nil
		// Odin keeps the number as it's written, whatever the type, and rounds what comes of it
		_, whole := value.(i128) // Written as 3, and not as 3.0, it's an f64 already
		value =
			to_f64(value) if whole && is_float(want) else exact_of(value) if is_float(want) && is_untyped(from) && !is_special(value) else op.value
	}
	text: string
	switch v in value {
	case i128:
		text = fmt.aprintf("%d", v)
	case f64:
		text = fmt.aprintf("%016x", transmute(u64)v)
	case bool:
		text = "true" if v else "false"
	case string:
		text = fmt.aprintf("%q", v)
	case Exact:
		text = exact_text(v)
	}
	return intern(
		c,
		{kind = .Number, elem = op.type, value = value, key = fmt.aprintf("=%s:%s", op.type.key, text), odin = text},
	)
}

instance_with :: proc(c: ^Compiler, d: ^Decl, names: []string, args: []^Type, bound: map[string]^Type) -> ^Type {
	inner := Env {
		file  = d.file,
		types = bound,
	}
	#partial switch v in ast.unparen_expr(d.value).derived_expr {
	case ^ast.Struct_Type:
		return struct_type(c, inner, v, d, args, names)
	case ^ast.Union_Type:
		return union_type(c, inner, v, d, args, names)
	}
	return nil
}

named_as :: proc(d: ^Decl, args: []^Type, names: []string) -> (key, odin: string) {
	key =
		fmt.aprintf("%s#%s", d.pkg.dir if !d.of_file else d.file.path, d.name) if !d.local else fmt.aprintf("%s#%s:%d", d.file.path, d.name, d.ident.pos.offset)
	if d.within != "" do key = fmt.aprintf("%s|%s", key, d.within)
	odin = d.name
	if len(args) == 0 do return
	keys := make([]string, len(args))
	shown := make([]string, len(args))
	for a, i in args {
		keys[i] = a.key
		shown[i] = fmt.aprintf("$%s=%s", names[i], a.odin)
	}
	return fmt.aprintf("%s(%s)", key, strings.join(keys, ",")), fmt.aprintf("%s(%s)", odin, strings.join(shown, ", "))
}

struct_type :: proc(
	c: ^Compiler,
	env: Env,
	node: ^ast.Struct_Type,
	d: ^Decl,
	args: []^Type,
	names: []string = nil,
) -> ^Type {
	t := new(Type)
	t.kind = .Struct
	t.node = node
	t.from = env.file
	t.decl = d
	t.args = args
	if d != nil {
		t.key, t.odin = named_as(d, args, names)
		if found, ok := c.types[t.key]; ok do return found
		if d.purr != "" do t.purr = type_template(c, d.purr, args, names)
	} else {
		t.key = fmt.aprintf("struct@%s:%d", env.file.path, node.pos.offset)
		if len(env.types) > 0 {
			b: strings.Builder
			for f in node.fields.list {
				if x := type_of_expr(c, {env.file, env.types, true}, f.type); x != nil do fmt.sbprintf(&b, ",%s", x.key)
			}
			t.key = fmt.aprintf("%s%s", t.key, strings.to_string(b))
		}
		if found, ok := c.types[t.key]; ok do return found
	}
	if node.is_raw_union || node.is_packed {
		return type_error(c, env, node, "a struct of a simulation can't be #raw_union or #packed")
	}
	c.types[t.key] = t // Before its fields, which can hold lists of it
	fields: [dynamic]Field
	for f in node.fields.list {
		type := need_type(c, env, f.type)
		if len(f.names) == 0 {
			append(
				&fields,
				Field{name = "_", type = type, using_it = .Using in f.flags, pos = f.pos, type_node = f.type},
			)
		}
		for n in f.names {
			ident, ok := n.derived_expr.(^ast.Ident)
			if !ok do continue
			field := Field {
				name      = ident.name,
				type      = type,
				using_it  = .Using in f.flags,
				pos       = n.pos,
				type_node = f.type,
			}
			if f.tag.text != "" {
				tag, _ := unquote(f.tag.text)
				field.tag = tag
			}
			field.purr = purr_field(ident.name, field.tag, d != nil && d.purr != "")
			append(&fields, field)
		}
	}
	// `out` is out_ in Purr, which can be another's own name
	for &f in fields {
		for taken := f.purr != f.name; taken; {
			taken = false
			for &other in fields {
				if &other != &f && other.purr == f.purr {
					f.purr = fmt.aprintf("%s_", f.purr)
					taken = true
				}
			}
		}
	}
	t.fields = fields[:]
	if d == nil do t.odin = struct_text(t)
	return t
}

// What a tag says of `key`: `purr:"clamp=-1..1"`
tag_value :: proc(tag, key: string) -> (value: string, ok: bool) {
	rest := tag
	// `json:"name" purr:"position"`
	for {
		rest = strings.trim_left_space(rest)
		colon := strings.index(rest, ":\"")
		if colon < 0 do return
		end := strings.index_byte(rest[colon + 2:], '"')
		if end < 0 do return
		if rest[:colon] == key do return rest[colon + 2:][:end], true
		rest = rest[colon + 2 + end + 1:]
	}
}

purr_field :: proc(name, tag: string, api: bool) -> string {
	if api {
		if own, ok := tag_value(tag, "purr"); ok do return strings.clone(own)
		return camel(name)
	}
	return safe_name(name)
}

// up_arrow -> upArrow, as Cheetah names its own
camel :: proc(name: string) -> string {
	b: strings.Builder
	up := false
	for r, i in name {
		if r == '_' && i > 0 {
			up = true
			continue
		}
		strings.write_rune(&b, r - 32 if up && r >= 'a' && r <= 'z' else r)
		up = false
	}
	return strings.to_string(b)
}

// "List<{T}>" with a generic's own types in it. An API type's name in Purr is needed as text here, before anything is
// lowered.
type_template :: proc(c: ^Compiler, template: string, args: []^Type, names: []string) -> string {
	if len(args) == 0 do return template
	result := template
	for n, i in names do result, _ = strings.replace_all(result, fmt.tprintf("{{%s}}", n), fmt.tprintf("{{%d}}", i))
	return strings.clone(result)
}

enum_type :: proc(c: ^Compiler, env: Env, node: ^ast.Enum_Type, d: ^Decl) -> ^Type {
	t := new(Type)
	t.kind = .Enum
	t.node = node
	t.from = env.file
	t.decl = d
	if d != nil {
		t.key, t.odin = named_as(d, nil, nil)
		t.purr = d.purr
	} else {
		t.key = fmt.aprintf("enum@%s:%d", env.file.path, node.pos.offset)
		t.odin = "enum"
	}
	apart := d == nil && len(env.types) > 0 // Each instance of what it's in has one of its own
	if !apart {
		if found, ok := c.types[t.key]; ok do return found
		c.types[t.key] = t
	}
	t.base = c.basic[.Int]
	if node.base_type != nil do t.base = need_type(c, env, node.base_type)
	values: [dynamic]Enum_Value
	next: i128
	for f in node.fields {
		name := f
		if fv, has := f.derived_expr.(^ast.Field_Value); has {
			name = fv.field
			inner := env
			inner.types = env.types
			// A value can name those before it
			t.values = values[:]
			v := constant_in_enum(c, inner, fv.value, t)
			if v == nil do return c.basic[.Invalid]
			next = v.?
		}
		ident, ok := name.derived_expr.(^ast.Ident)
		if !ok do continue
		if next < i128(min(i32)) || next > i128(max(i32)) {
			return type_error(c, env, name, "an enum's values in a simulation fit an i32")
		}
		// Cheetah's own is called as it is there
		append(&values, Enum_Value{ident.name, next, ident.name if t.purr != "" else safe_name(ident.name)})
		next += 1
	}
	for &v in values {
		for taken := v.purr != v.name; taken; {
			taken = false
			for &other in values {
				if &other != &v && other.purr == v.purr {
					v.purr = fmt.aprintf("%s_", v.purr)
					taken = true
				}
			}
		}
	}
	t.values = values[:]
	if apart {
		for v in values do t.key = fmt.aprintf("%s,%s=%d", t.key, v.name, v.value)
		if found, ok := c.types[t.key]; ok do return found
		c.types[t.key] = t
	}
	return t
}

union_type :: proc(
	c: ^Compiler,
	env: Env,
	node: ^ast.Union_Type,
	d: ^Decl,
	args: []^Type = nil,
	names: []string = nil,
) -> ^Type {
	t := new(Type)
	t.kind = .Union
	t.node = node
	t.from = env.file
	t.decl = d
	t.args = args
	if d != nil {
		t.key, t.odin = named_as(d, args, names)
	} else {
		t.key = fmt.aprintf("union@%s:%d", env.file.path, node.pos.offset)
		if len(env.types) > 0 {
			for v in node.variants {
				if x := type_of_expr(c, {env.file, env.types, true}, v); x != nil {
					t.key = fmt.aprintf("%s,%s", t.key, x.key)
				}
			}
		}
		t.odin = "union"
	}
	if found, ok := c.types[t.key]; ok do return found
	if node.kind != .Normal {
		return type_error(c, env, node, "a union of a simulation can't be #no_nil or #shared_nil")
	}
	c.types[t.key] = t
	variants: [dynamic]^Type
	for v in node.variants {
		x := need_type(c, env, v)
		if is_invalid(x) do return x
		if x.kind == .Pointer do return type_error(c, env, v, "a union of a simulation can't hold a pointer")
		append(&variants, x)
	}
	t.results = variants[:]
	return t
}

// `using` fields that lead from a struct to what's in it, a struct or a vector, as Odin follows them by itself
embeds :: proc(from, to: ^Type) -> []Field {
	if from == nil || to == nil || from.kind != .Struct do return nil
	for f in from.fields {
		if f.using_it && f.type == to {
			one := make([]Field, 1)
			one[0] = f
			return one
		}
	}
	for f in from.fields {
		if f.using_it {
			if rest := embeds(f.type, to); rest != nil {
				all := make([]Field, len(rest) + 1)
				all[0] = f
				copy(all[1:], rest)
				return all
			}
		}
	}
	return nil
}
