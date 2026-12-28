// Numbers of each width: how they wrap, shift, divide and convert.
package language

import "cheetah:sim"
import "core:math"

BIG :: 1 << 40
RATIO :: 1.0 / 3
MASK: u32 : 0xffff_0000
Celsius :: distinct f32

// Not a constant to either compiler
n32 :: proc(x: i32) -> i32 {return x}

numbers :: proc(out: ^Out) {
	a, b := n32(-7), n32(2)
	say(out, "div", a / b)
	say(out, "mod", a % b)
	say(out, "floor mod", a %% b)
	say(out, "floor mod 2", a %% -3)
	say(out, "mod neg", 7 % n32(-3))
	most := n32(max(i32))
	say(out, "wrap", most + 1)
	say(out, "wrap mul", most * most)
	say(out, "neg", -n32(min(i32)))
	say(out, "shl", n32(1) << 31)
	say(out, "shl far", n32(1) << u32(n32(40)))
	say(out, "shr far", a >> u32(n32(40)))
	say(out, "shr", a >> 1)
	say(out, "xor", a ~ b)
	say(out, "and not", a &~ b)
	say(out, "not", ~a)
	say(out, "or", a | 8)

	u := u8(n32(200))
	say(out, "u8 add", u + 100)
	say(out, "u8 mul", u * u)
	say(out, "u8 sub", u - 201)
	say(out, "u8 shl", u << 1)
	say(out, "u8 not", ~u)
	say(out, "u8 cast", u8(n32(300)))
	say(out, "u8 neg", u8(a))
	u += 60
	say(out, "u8 +=", u)
	s := i8(n32(127))
	s += 1
	say(out, "i8 wrap", s)
	say(out, "i8 neg", -s)
	say(out, "i8 cast", i8(n32(200)))
	say(out, "i8 shift", s >> 2)
	sh := i16(n32(32767))
	sh += 1
	say(out, "i16 wrap", sh)
	say(out, "i16 mul", i16(n32(300)) * 300)
	us := u16(n32(65535))
	us += 2
	say(out, "u16 wrap", us)
	say(out, "u16 sub", us - 5)
	w := u32(n32(-1))
	say(out, "u32", w)
	say(out, "u32 add", w + 2)
	say(out, "u32 div", w / 7)
	say(out, "u32 mod", w % 1000)
	say(out, "u32 mul", w * w)
	say(out, "u32 shr", w >> 4)
	say(out, "u32 less", w < 5)
	say(out, "u32 mask", w & MASK)
	say(out, "u32 to i32", i32(w))
	say(out, "u32 to f32", f32(w))
	say(out, "u32 not", ~w)
	say(out, "u32 -", u32(3) - u32(n32(5)))
	q := u64(w) * u64(w)
	say(out, "u64", q)
	say(out, "u64 div", max(u64) / u64(n32(10)))
	say(out, "u64 mod", (max(u64) - 3) % u64(n32(1000)))
	say(out, "u64 shr", (max(u64) - 5) >> u32(n32(3)))
	say(out, "u64 less", max(u64) < q)
	say(out, "u64 to f64", f64(max(u64) - u64(n32(5))))
	say(out, "u64 of f64", u64(f64(n32(3)) * 4e18))
	say(out, "u64 big div", (max(u64) - 1) / (max(u64) - u64(n32(7))))
	l := i64(n32(1)) << 62
	say(out, "i64 wrap", l + l)
	say(out, "i64 mul", l * 5)
	say(out, "i64 div", (l + l) / 3)
	say(out, "i64 %%", (l + l) %% 7)
	say(out, "i64 to i32", i32(l + 77))
	say(out, "i64 to f32", f32(l + 77))
	n := 5
	n -= 8
	say(out, "int", n)
	say(out, "int %%", n %% 5)
	say(out, "int cast", int(a) * BIG)
	say(out, "min max", min(n, 3, int(a)) + max(1, n) + clamp(n, 0, 9))
	say(out, "abs", abs(n))
	say(out, "min i64", min(i64))
	say(out, "max u8", max(u8))
	say(out, "size", i32(len("héllo")))

	f := f32(n32(1)) / 3
	say(out, "f32", f)
	say(out, "f32 mul", f * 3.3)
	say(out, "ratio", f32(RATIO))
	say(out, "f32 to int", i32(f * -100))
	say(out, "f32 trunc", i32(f32(a) / 2))
	say(out, "f32 less", f < RATIO)
	d := f64(f) * 10
	say(out, "f64", d)
	say(out, "f64 third", 1.0 / f64(n32(3)))
	say(out, "f64 to f32", f32(d / 7))
	say(out, "f64 to i64", i64(d * 1e12))
	say(out, "f32 is f64", f64(f) == d / 10)
	say(out, "constant", f32(0.1) + 0.2)
	say(out, "constant f64", 0.1 + f64(n32(0)) + 0.2)
	say(out, "exact sum", f64(n32(1)) * (0.1 + 0.2))
	say(out, "exact third", f64(n32(1)) * (1.0 / 49 * 49))
	say(out, "typed sum", f64(n32(1)) * (f64(0.1) + 0.2))
	say(out, "exact", f32(16777217.0) + f32(n32(0)))
	say(out, "pi", f32(math.PI) * f32(n32(2)))
	say(out, "tau", math.TAU / f64(n32(7)))
	say(out, "tiny", f32(1e-40) * f32(n32(1)))
	say(out, "hex float", f32(0h3f800001) * f32(n32(1)))
	c := Celsius(36.6) * 2
	say(out, "distinct", f32(c))
	say(out, "inf", 1 / (f32(n32(0))))
	say(out, "nan", f32(n32(0)) / f32(n32(0)) != f32(n32(1)))
	t := true
	t &= a > 0
	say(out, "bool &=", t)
	t |= true
	say(out, "bool |=", t)
	say(out, "bool ==", t == (a < 0))
	say(out, "bool xor", t ~ true)
	say(out, "bits", transmute(u32)f32(n32(-2)))
	say(out, "signed bits", transmute(u32)n32(-1))
	say(out, "signed bits back", transmute(i32)(u32(0xFFFF_FFF0) + u32(n32(3))))
	say(out, "narrow bits", transmute(u16)i16(n32(-2)))
	say(out, "bits back", transmute(f32)(u32(0x40490fdb) + u32(n32(0))))
	say(out, "u8 is i8", transmute(i8)u)
	r := 'a' + rune(n32(2))
	say(out, "rune", r)
	say(out, "rune number", i32(r))
	say(out, "rune less", r > 'b')
	x: i32 = 10
	x -= 3
	x *= 4
	x /= 3
	x %= 5
	x <<= 3
	x |= 1
	x ~= 7
	x &= 0xfe
	x &~= 2
	x >>= 1
	x %%= 7
	say(out, "assigns", x)
	say(out, "nested", (a + b * 3 - (a - b)) * -(a / 3))
	say(out, "precedence", 1 + n32(2) << 3 & 12 | 1)
	say(out, "ternary", a if a > b else b if b > 1 else 0)
	say(out, "shift const", i32(1 << 10))
	y := n32(6)
	y <<= u32(n32(33))
	say(out, "shift by 33", y)
	say(out, "u8 shr", (u + 5) >> 2)
	say(out, "auto", i32(transmute(i32)sim.min(f32(1), f32(n32(2)))))
}
