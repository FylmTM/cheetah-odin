// Whole numbers and fractions as Odin's constants have them: exact, however large, until they get a type.
package compiler

import "core:fmt"
import "core:math"
import "core:math/big"
import "core:odin/tokenizer"
import "core:strings"

// Odin works out untyped constants exactly, as fractions, and rounds them once where they get a type: 0.1 + 0.2 is 0.3
// there, and 1.0 / 49 * 49 is 1. So does this.

Exact :: ^big.Rat

exact_of :: proc(v: Value) -> Exact {
	r := new(big.Rat)
	#partial switch x in v {
	case Exact:
		return x
	case i128:
		exact_integer(&r.a, fmt.tprint(x))
		big.int_set_from_integer(&r.b, 1)
	case f64:
		big.rat_set_f64(r, x)
	}
	return r
}

@(private = "file")
exact_integer :: proc(into: ^big.Int, digits: string) -> bool {
	text := digits
	negative := strings.has_prefix(text, "-")
	if negative do text = text[1:]
	if big.string_to_int(into, text) != nil do return false
	if negative do big.int_neg(into, into)
	return true
}

// 12, 1.5e-3, 0x10, or a fraction as Odin's export has one: 19634954084936207740.0/625
exact_parse :: proc(text: string) -> (v: Exact, ok: bool) {
	clean, _ := strings.remove_all(text, "_")
	if slash := strings.index_byte(clean, '/'); slash > 0 {
		a := exact_parse(clean[:slash]) or_return
		b := exact_parse(clean[slash + 1:]) or_return
		return exact_op(a, b, .Quo)
	}
	negative := strings.has_prefix(clean, "-")
	if negative || strings.has_prefix(clean, "+") do clean = clean[1:]
	digits: strings.Builder
	exponent, seen_dot, any := 0, false, false
	for i := 0; i < len(clean); i += 1 {
		switch clean[i] {
		case '0' ..= '9':
			strings.write_byte(&digits, clean[i])
			any = true
			if seen_dot do exponent -= 1
		case '.':
			if seen_dot do return
			seen_dot = true
		case 'e', 'E':
			sign, power := 1, 0
			i += 1
			if i < len(clean) && (clean[i] == '-' || clean[i] == '+') {
				if clean[i] == '-' do sign = -1
				i += 1
			}
			if i >= len(clean) do return
			for ; i < len(clean); i += 1 {
				if clean[i] < '0' || clean[i] > '9' || power > 100000 do return
				power = power * 10 + int(clean[i] - '0')
			}
			exponent += sign * power
		case:
			return
		}
	}
	if !any do return
	v = new(big.Rat)
	exact_integer(&v.a, strings.to_string(digits)) or_return
	big.int_set_from_integer(&v.b, 1)
	if exponent != 0 {
		ten, power: big.Int
		big.int_set_from_integer(&ten, 10)
		if big.internal_int_pow(&power, &ten, abs(exponent)) != nil do return
		scale := new(big.Rat)
		big.rat_set_int(scale, &power)
		v = exact_op(v, scale, .Mul if exponent > 0 else .Quo) or_return
	}
	if negative do big.rat_neg(v, v)
	return v, true
}

exact_op :: proc(a, b: Exact, k: tokenizer.Token_Kind) -> (v: Exact, ok: bool) {
	r := new(big.Rat)
	err: big.Error
	#partial switch k {
	case .Add:
		err = big.rat_add_rat(r, a, b)
	case .Sub:
		err = big.rat_sub_rat(r, a, b)
	case .Mul:
		err = big.rat_mul_rat(r, a, b)
	case .Quo:
		if big.rat_is_zero(b) do return
		err = big.rat_div_rat(r, a, b)
	case:
		return
	}
	return r, err == nil
}

// What no fraction can be: an infinity, what isn't a number, and the 0 that is less than none
is_special :: proc(v: Value) -> bool {
	x, is := v.(f64)
	return is && (math.is_nan(x) || math.is_inf(x) || x == 0 && math.sign_bit(x))
}

// An untyped number to calculate with
untyped_float :: proc(v: Value) -> Value {return v if is_special(v) else exact_of(v)}

// One of `+ - * /`: Odin's exact numbers have a 0 of either sign and infinities, as an f64 does
exact_float :: proc(a, b: Value, k: tokenizer.Token_Kind) -> (v: Value, ok: bool) {
	p, q := exact_of(a), exact_of(b)
	special := is_special(a) || is_special(b)
	if !special {
		r := exact_op(p, q, k) or_return
		if !big.rat_is_zero(r) do return r, true
	}
	if k == .Quo && big.rat_is_zero(q) && !math.is_nan(to_f64(b)) && !math.is_inf(to_f64(b)) do return
	x, y := to_f64(a), to_f64(b)
	r: f64
	#partial switch k {
	case .Add:
		r = x + y
	case .Sub:
		r = x - y
	case .Mul:
		r = x * y
	case .Quo:
		r = x / y
	case:
		return
	}
	if is_special(r) do return r, true
	if r == 0 do return exact_of(i128(0)), true
	return exact_op(p, q, k)
}

exact_compare :: proc(a, b: Exact) -> int {
	n, _ := big.rat_compare(a, b)
	return n
}

exact_f64 :: proc(v: Exact) -> f64 {
	f, _, _ := big.rat_to_f64(v)
	return f
}

exact_f32 :: proc(v: Exact) -> f32 {
	f, _, _ := big.rat_to_f32(v)
	return f
}

// One side of an operation of two numbers of a type. What a `$F: f32` stands for is still the number as it was written
// there: two of those give an exact result, that's then rounded, and one beside a number that is rounded counts as an
// f64.
rounded :: proc(v: Value, type, from: ^Type) -> Value {
	if exact, is := v.(Exact); is {
		if from == type do return v
		return f64(exact_f32(exact)) if type.basic == .F32 else exact_f64(exact)
	}
	if from == type do return v // It's rounded as far as Odin has rounded it
	return f64(f32(to_f64(v))) if type.basic == .F32 else to_f64(v)
}

// A constant's text to tell it from others by
exact_text :: proc(v: Exact) -> string {
	a, _ := big.int_itoa_string(&v.a)
	b, _ := big.int_itoa_string(&v.b)
	return fmt.aprintf("%s/%s", a, b)
}

// The whole number that it is, if it's one
whole_of :: proc(v: Value) -> (n: i128, ok: bool) {
	#partial switch x in v {
	case i128:
		return x, true
	case f64:
		if abs(x) < 1e37 && x == math.trunc(x) do return i128(x), true
	case Exact:
		if !big.rat_is_int(x) do return
		text, err := big.int_itoa_string(&x.a)
		if err != nil do return
		return parse_integer_signed(text)
	}
	return
}

parse_integer_signed :: proc(text: string) -> (n: i128, ok: bool) {
	negative := strings.has_prefix(text, "-")
	n = parse_integer(text[1:] if negative else text) or_return
	return -n if negative else n, true
}
