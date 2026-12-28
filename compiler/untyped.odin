// Constants without a type yet, and which one they take from what's beside them.
package compiler

import "core:odin/ast"
import "core:odin/tokenizer"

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
is_quaternion :: proc(e: ^ast.Expr) -> bool {
	call, is := ast.unparen_expr(e).derived_expr.(^ast.Call_Expr)
	if !is do return false
	id, named := call.expr.derived_expr.(^ast.Ident)
	return named && id.name == "quaternion"
}

// A number with no type yet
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
		if !is_min_max(c, x) &&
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

// A shift of a bare number, `1 << n`, somewhere in what takes its type from beside it
takes_type_by_shift :: proc(c: ^Compiler, e: ^ast.Expr) -> bool {
	#partial switch x in ast.unparen_expr(e).derived_expr {
	case ^ast.Binary_Expr:
		return(
			is_shift(x.op.kind) && takes_type(c, x) ||
			takes_type_by_shift(c, x.left) ||
			!is_shift(x.op.kind) && takes_type_by_shift(c, x.right) \
		)
	case ^ast.Unary_Expr:
		return takes_type_by_shift(c, x.expr)
	case ^ast.Ternary_If_Expr:
		return takes_type_by_shift(c, x.x) || takes_type_by_shift(c, x.y)
	case ^ast.Call_Expr:
		if is_min_max(c, x) {
			for a in x.args {
				if takes_type_by_shift(c, a) do return true
			}
		}
	}
	return false
}

// `x << (1 << n)`
refuse_loose_count :: proc(c: ^Compiler, e: ^ast.Expr) -> bool {
	if !takes_type(c, e) || !takes_type_by_shift(c, e) do return false
	fail(
		c,
		e,
		"Odin works this count out in the type of what's shifted, where it may not fit",
		"give the number in it a type: uint(1) << n",
	)
	return true
}

// `1 << n` and `1 if ok else 2`: it takes the type of what it meets, and has one of its own only alone
takes_type :: proc(c: ^Compiler, e: ^ast.Expr) -> bool {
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
		left, right := takes_type(c, a), takes_type(c, b)
		return left && right || left && is_bare(c, b) || right && is_bare(c, a)
	}
	#partial switch x in ast.unparen_expr(e).derived_expr {
	case ^ast.Binary_Expr:
		if is_shift(x.op.kind) do return takes_type(c, x.left) || is_bare(c, x.left) && !is_bare(c, x.right)
		return both(c, x.left, x.right)
	case ^ast.Unary_Expr:
		return takes_type(c, x.expr)
	case ^ast.Ternary_If_Expr:
		return (takes_type(c, x.x) || is_bare(c, x.x)) && (takes_type(c, x.y) || is_bare(c, x.y))
	case ^ast.Call_Expr:
		if !is_min_max(c, x) do return false
		any := false
		for a in x.args {
			bend := takes_type(c, a)
			if !bend && !is_bare(c, a) do return false
			any |= bend
		}
		return any
	}
	return false
}

// The type of such expressions where nothing around them says one
type_alone :: proc(c: ^Compiler, of: ..^ast.Expr) -> ^Type {
	type := untyped_alone(c, ..of)
	return default_type(c, type) if type != nil else nil
}

untyped_alone :: proc(c: ^Compiler, of: ..^ast.Expr) -> ^Type {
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
			if !is_min_max(c, x) do break
			type := untyped(c, x.args[0])
			for a in x.args[1:] do type = wider_untyped(c, type, untyped(c, a))
			return type
		}
		return quiet_type(c, e)
	}
	loose, type := false, c.basic[.Untyped_Int]
	for e in of {
		bend := takes_type(c, e)
		if !bend && !is_bare(c, e) do return nil
		loose |= bend
	}
	if !loose do return nil
	for e in of {
		if t := untyped(c, e); t != nil do type = wider_untyped(c, type, t)
	}
	return type
}

wider_untyped :: proc(c: ^Compiler, a, b: ^Type) -> ^Type {
	if a.basic == .Untyped_Rune || b.basic == .Untyped_Rune do return c.basic[.Untyped_Rune] // 'a' + 0.0 is one as well
	if a.basic == .Untyped_Float || b.basic == .Untyped_Float do return c.basic[.Untyped_Float]
	return a
}
