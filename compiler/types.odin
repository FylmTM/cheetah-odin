package compiler

import "core:fmt"
import "core:odin/ast"
import "core:slice"
import "core:strings"

Basic :: enum {
	Invalid,
	None,
	Bool,
	I8,
	I16,
	I32,
	I64,
	Int,
	U8,
	U16,
	U32,
	U64,
	Uint,
	F32,
	F64,
	Rune,
	String,
	Untyped_Bool,
	Untyped_Int,
	Untyped_Float,
	Untyped_Rune,
	Untyped_String,
	Untyped_Nil,
	Typeid,
	Any,
}

Type_Kind :: enum {
	Basic,
	Struct,
	Enum,
	Union,
	Maybe,
	Bit_Set,
	Array,
	Enum_Array,
	Dynamic,
	Slice,
	Map,
	Matrix,
	Quaternion,
	Pointer,
	Proc,
	Tuple,
	Number, // What a constant of a generic is given: `$N: int`
}

Field :: struct {
	name:      string,
	purr:      string,
	type:      ^Type,
	using_it:  bool,
	tag:       string,
	default:   ^ast.Expr,
	pos:       Pos,
	type_node: ^ast.Expr,
}

Enum_Value :: struct {
	name:  string,
	value: i128,
	purr:  string,
}

Type :: struct {
	kind:      Type_Kind,
	basic:     Basic,
	key:       string, // What tells it from every other
	odin:      string, // As Odin's checker writes it
	decl:      ^Decl, // Of a named one
	args:      []^Type, // Of a generic one's instance
	value:     Value, // A Number's, and `elem` is the constant's type
	purr:      string, // An API type's name in Purr
	elem:      ^Type,
	map_key:   ^Type,
	count:     int, // Of an array; a matrix's rows
	columns:   int,
	low:       i128, // An enumerated array's or a bit_set's first
	fields:    []Field,
	values:    []Enum_Value,
	results:   []^Type, // Of a procedure or a tuple
	params:    []^Type,
	base:      ^Type, // An enum's own integer
	name:      string, // Purr's, once it was declared there
	node:      ^ast.Expr,
	from:      ^Source_File,
	anonymous: int,
}

BASIC_NAMES := [Basic]string {
	.Invalid        = "invalid type",
	.None           = "",
	.Bool           = "bool",
	.I8             = "i8",
	.I16            = "i16",
	.I32            = "i32",
	.I64            = "i64",
	.Int            = "int",
	.U8             = "u8",
	.U16            = "u16",
	.U32            = "u32",
	.U64            = "u64",
	.Uint           = "uint",
	.F32            = "f32",
	.F64            = "f64",
	.Rune           = "rune",
	.String         = "string",
	.Untyped_Bool   = "untyped bool",
	.Untyped_Int    = "untyped integer",
	.Untyped_Float  = "untyped float",
	.Untyped_Rune   = "untyped rune",
	.Untyped_String = "untyped string",
	.Untyped_Nil    = "untyped nil",
	.Typeid         = "typeid",
	.Any            = "any",
}

init_types :: proc(c: ^Compiler) {
	for name, b in BASIC_NAMES {
		t := new(Type)
		t^ = {
			kind  = .Basic,
			basic = b,
			key   = name,
			odin  = name,
		}
		c.basic[b] = t
	}
}

is_basic :: proc(t: ^Type, b: Basic) -> bool {return t != nil && t.kind == .Basic && t.basic == b}
is_invalid :: proc(t: ^Type) -> bool {return t == nil || is_basic(t, .Invalid)}
is_untyped :: proc(t: ^Type) -> bool {return t.kind == .Basic && t.basic >= .Untyped_Bool && t.basic <= .Untyped_Nil}
is_integer :: proc(t: ^Type) -> bool {
	return t.kind == .Basic && (t.basic >= .I8 && t.basic <= .Uint || t.basic == .Untyped_Int)
}

is_float :: proc(t: ^Type) -> bool {
	return t.kind == .Basic && (t.basic == .F32 || t.basic == .F64 || t.basic == .Untyped_Float)
}

is_number :: proc(t: ^Type) -> bool {
	return is_integer(t) || is_float(t) || is_basic(t, .Rune) || is_basic(t, .Untyped_Rune)
}

is_bool :: proc(t: ^Type) -> bool {return is_basic(t, .Bool) || is_basic(t, .Untyped_Bool)}
is_string :: proc(t: ^Type) -> bool {return is_basic(t, .String) || is_basic(t, .Untyped_String)}

// Kept in a Purr long, where the rest are in an int or a byte
in_long :: proc(t: ^Type) -> bool {
	if t.kind != .Basic do return false
	#partial switch t.basic {
	case .I64, .Int, .U32, .U64, .Uint:
		return true
	}
	return false
}

is_unsigned64 :: proc(t: ^Type) -> bool {return is_basic(t, .U64) || is_basic(t, .Uint)}

// float2 and the like: arrays of 2 to 4 numbers of these kinds are vectors in Purr, with operators and swizzles
is_vector :: proc(t: ^Type) -> bool {
	return(
		t.kind == .Array &&
		t.count >= 2 &&
		t.count <= 4 &&
		t.elem.kind == .Basic &&
		t.elem.purr == "" &&
		(t.elem.basic == .F32 || t.elem.basic == .F64 || t.elem.basic == .I32) \
	)
}

intern :: proc(c: ^Compiler, t: Type) -> ^Type {
	if found, ok := c.types[t.key]; ok do return found
	result := new(Type)
	result^ = t
	c.types[t.key] = result
	return result
}

pointer_to :: proc(c: ^Compiler, t: ^Type) -> ^Type {
	return intern(c, {kind = .Pointer, elem = t, key = fmt.aprintf("^%s", t.key), odin = fmt.aprintf("^%s", t.odin)})
}

dynamic_of :: proc(c: ^Compiler, t: ^Type) -> ^Type {
	return intern(c, {
		kind = .Dynamic,
		elem = t,
		key  = fmt.aprintf("[dynamic]%s", t.key),
		odin = fmt.aprintf("[dynamic]%s", t.odin),
	})
}

slice_of :: proc(c: ^Compiler, t: ^Type) -> ^Type {
	return intern(c, {kind = .Slice, elem = t, key = fmt.aprintf("[]%s", t.key), odin = fmt.aprintf("[]%s", t.odin)})
}

array_of :: proc(c: ^Compiler, n: int, t: ^Type) -> ^Type {
	return intern(c, {
		kind  = .Array,
		elem  = t,
		count = n,
		key   = fmt.aprintf("[%d]%s", n, t.key),
		odin  = fmt.aprintf("[%d]%s", n, t.odin),
	})
}

maybe_of :: proc(c: ^Compiler, t: ^Type) -> ^Type {
	return intern(
		c,
		{kind = .Maybe, elem = t, key = fmt.aprintf("Maybe(%s)", t.key), odin = fmt.aprintf("Maybe($T=%s)", t.odin)},
	)
}

tuple_of :: proc(c: ^Compiler, types: []^Type) -> ^Type {
	keys := make([]string, len(types))
	names := make([]string, len(types))
	for t, i in types {
		keys[i] = t.key
		names[i] = t.odin
	}
	return intern(c, {
		kind    = .Tuple,
		results = slice.clone(types),
		key     = fmt.aprintf("(%s)", strings.join(keys, ",")),
		odin    = fmt.aprintf("(%s)", strings.join(names, ", ")),
	})
}

// Whether the fields of the struct are what Odin calls anonymous
struct_text :: proc(t: ^Type) -> string {
	b: strings.Builder
	strings.write_string(&b, "struct {")
	for f, i in t.fields do fmt.sbprintf(&b, "%s%s: %s", ", " if i > 0 else "", f.name, f.type.odin)
	strings.write_string(&b, "}")
	return strings.to_string(b)
}

// A type with memory of its own that an assignment would share in Odin
holds_storage :: proc(t: ^Type) -> bool {
	switch t.kind {
	case .Dynamic, .Map:
		return true
	case .Struct:
		if t.purr != "" && (strings.has_prefix(t.purr, "Set<") || strings.has_prefix(t.purr, "Grid")) do return true
		if t.purr != "" do return false
		for f in t.fields {
			if holds_storage(f.type) do return true
		}
	case .Array, .Enum_Array, .Maybe:
		return holds_storage(t.elem)
	case .Union:
		for v in t.results {
			if holds_storage(v) do return true
		}
	case .Basic, .Enum, .Bit_Set, .Slice, .Matrix, .Quaternion, .Pointer, .Proc, .Tuple, .Number:
	}
	return false
}

// ------------------------------------------------------------------------------------- types as the source writes them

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

find_decl :: proc(c: ^Compiler, file: ^Source_File, name: string) -> ^Decl {
	d := known_decl(file, name)
	same_in_all(c, d)
	return d
}

known_decl :: proc(file: ^Source_File, name: string) -> ^Decl {
	if d, ok := file.private[name]; ok do return d
	return file.pkg.scope[name]
}

// The declaration that a name or `package.name` stands for, or nil
decl_of :: proc(c: ^Compiler, file: ^Source_File, e: ^ast.Expr) -> ^Decl {
	#partial switch x in ast.unparen_expr(e).derived_expr {
	case ^ast.Ident:
		return find_decl(c, file, x.name)
	case ^ast.Selector_Expr:
		if of, ok := x.expr.derived_expr.(^ast.Ident); ok {
			if dir, imported := file.imports[of.name]; imported {
				if p, read := c.packages[dir]; read {
					d := p.scope[x.field.name]
					same_in_all(c, d)
					return d
				}
			}
		}
	}
	return nil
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
		if b, ok := basic_named(x.name); ok do return c.basic[b]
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
				tag, _, _ := unquote(f.tag.text)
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

bit_set_type :: proc(c: ^Compiler, env: Env, node: ^ast.Bit_Set_Type) -> ^Type {
	elem := type_of_expr(c, {env.file, env.types, true}, node.elem)
	if elem == nil || elem.kind != .Enum do return type_error(c, env, node, "a bit_set of a simulation is of an enum")
	low, high := enum_range(elem)
	if low < 0 || high > 63 do return type_error(c, env, node, "a bit_set of a simulation holds values from 0 to 63")
	if node.underlying == nil && low + set_size(int(high - low) + 1) > 64 {
		return type_error(
			c,
			env,
			node,
			"a bit_set of a simulation has its bits from 0 to 63",
			"say what it's in: bit_set[E; u64]",
		)
	}
	base: ^Type
	if node.underlying != nil {
		base = need_type(c, env, node.underlying)
		if is_invalid(base) do return base
	}
	return intern(c, {
		kind  = .Bit_Set,
		elem  = elem,
		base  = base,
		low   = 0,
		count = int(high) + 1,
		key   = fmt.aprintf("bit_set[%s;%s]", elem.key, base.key if base != nil else ""),
		odin  = fmt.aprintf(
			"bit_set[%s%s%s]",
			elem.odin,
			"; " if base != nil else "",
			base.odin if base != nil else "",
		),
	})
}

// Whether a bit_set's bits are in a Purr long
wide_set :: proc(t: ^Type) -> bool {
	_, end := set_bits(t)
	return end > 32
}

// The bits it has in Odin, as many as its integer: the values from `low` until `end`. A match keeps each at its value's
// place; Odin puts the first value at bit 0 when the set doesn't say what integer it's in.
set_bits :: proc(t: ^Type) -> (low, end: i128) {
	if t.base != nil {
		#partial switch t.base.basic {
		case .I8, .U8:
			return 0, 8
		case .I16, .U16:
			return 0, 16
		case .I32, .U32:
			return 0, 32
		}
		return 0, 64
	}
	first, last := enum_range(t.elem)
	return first, first + set_size(int(last - first) + 1)
}

@(private = "file")
set_size :: proc(n: int) -> i128 {return 8 if n <= 8 else 16 if n <= 16 else 32 if n <= 32 else 64}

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

// The declaration's role in a match: "component", "singleton", "event", "input", "scene", "prefab", or ""
role_of :: proc(t: ^Type) -> string {
	return role_of_decl(t.decl) if t != nil && t.decl != nil && t.kind == .Struct else ""
}

role_of_decl :: proc(d: ^Decl) -> string {
	for r in ([]string{"component", "singleton", "event", "input", "scene", "prefab"}) {
		if attribute(d, r) do return r
	}
	return ""
}

api_named :: proc(t: ^Type, name: string) -> bool {
	return t != nil && t.decl != nil && t.decl.pkg.api && t.decl.name == name
}

// A record: a struct with slices in it, which only a constant can be. Purr's `data`, where a value says which row it
// is.
is_record :: proc(t: ^Type) -> bool {
	if t == nil || t.kind != .Struct || is_row_struct(t) do return false
	// Cheetah's own ones say so; its others can keep one
	if t.decl != nil && (attribute(t.decl, "data") || t.decl.pkg.api) do return attribute(t.decl, "data")
	for f in t.fields {
		if f.type != t && has_slices(f.type) do return true
	}
	return false
}

has_slices :: proc(t: ^Type) -> bool {
	#partial switch t.kind {
	case .Slice:
		return true
	case .Array, .Enum_Array, .Maybe:
		return has_slices(t.elem)
	case .Struct:
		return is_record(t)
	}
	return false
}

// Purr has these as parameters and values, but no variable can name them
is_device :: proc(t: ^Type) -> bool {
	for name in ([]string{"Button", "Keyboard", "Mouse", "Dpad", "Gamepad", "Touch", "Touchscreen", "Pointer"}) {
		if api_named(t, name) do return true
	}
	return false
}

local_type :: proc(c: ^Compiler, t: ^Type) -> string {return "var" if is_device(t) else purr_type(c, t)}
// What a variable's declaration begins with. Cheetah takes `List<int[2]> x` for a comparison, and not with `mut` before
// it
declares :: proc(c: ^Compiler, t: ^Type, mutable := false) -> string {
	text := local_type(c, t)
	// `int?[2] a` begins as `b ? c : d` does
	return(
		fmt.aprintf("mut %s", text) if mutable || lists_arrays(text) || strings.contains(text, "?[") || strings.contains(text, "]?") else text \
	)
}

@(private = "file")
lists_arrays :: proc(text: string) -> bool {
	at := strings.index_byte(text, '<')
	return at >= 0 && strings.contains_rune(text[at:], '[')
}

// The type a Purr function gives. Cheetah doesn't know one for that when it begins with `List<int[2]>`, so it's put in
// a struct
given_type :: proc(c: ^Compiler, t: ^Type) -> (given: ^Type, wrapped: bool) {
	if t.kind == .Tuple || !lists_arrays(purr_type(c, t)) do return t, false
	return tuple_of(c, []^Type{t}), true
}

// A singleton of the game's own, which Purr has no values of. A package's has a type of its own there
own_singleton :: proc(t: ^Type) -> bool {return role_of(t) == "singleton" && t.purr == ""}
is_grid :: proc(t: ^Type) -> bool {return api_named(t, "Grid2") || api_named(t, "Grid3")}
has_grid :: proc(t: ^Type) -> bool {
	for f in t.fields {
		if is_grid(f.type) do return true

	}
	return false
}

is_entity :: proc(t: ^Type) -> bool {return api_named(t, "Entity") || api_named(t, "Ref")}

find_field :: proc(t: ^Type, name: string) -> (path: []Field, ok: bool) {
	if t.kind != .Struct do return
	for f in t.fields {
		if f.name == name {
			one := make([]Field, 1)
			one[0] = f
			return one, true
		}
	}
	for f in t.fields {
		if f.using_it {
			of := f.type.elem if f.type.kind == .Pointer else f.type
			if inner, found := find_field(of, name); found {
				all := make([]Field, len(inner) + 1)
				all[0] = f
				copy(all[1:], inner)
				return all, true
			}
		}
	}
	return
}
