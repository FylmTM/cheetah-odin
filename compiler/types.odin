// What the translator knows of a type. Equal types are one `^Type`, so that they can be compared.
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

// A struct without a name, as Odin writes it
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

// What a name at the top of a file's package is, for code that works with it: an error where that isn't the same in
// every build
find_decl :: proc(c: ^Compiler, file: ^Source_File, name: string) -> ^Decl {
	d := known_decl(file, name)
	same_in_all(c, d)
	return d
}

// The same, for what only asks which one it is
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
