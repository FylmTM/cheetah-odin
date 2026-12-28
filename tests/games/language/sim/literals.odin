// Literals, and constants that get their type late.
package language

// What a `$F: f32` stands for is the number as it was written, a fraction. Two of those give an exact result, that's
// rounded once; one beside a number that has been rounded counts as an f64; and one that's used as it is comes by way
// of an f64 too.

literals :: proc(out: ^Out) {
	of_f64(out, 1.0000000000000001, 1.0)
	of_f32(out, 1.0000000596046448)
	written(out)
	say(out, "49ths", of_f64s(1.0 / 49))
	say(out, "49ths", of_f32s(1.0 / 49))
	say(out, "49ths", of_when(1.0 / 49))
	say(out, "product", times_49(1.0 / 49))
	say(out, "small", less_one(1.0000000000000001))
	for f in ([]f64{0, 1e-100, 2e-100, -1.5e300, 5e-324, 0.1}) do say(out, "told apart", f)
}

of_f64s :: proc($F: f64) -> bool {return F * 49.0 == 1.0}
of_f32s :: proc($F: f32) -> bool {return F * 49 == 1.0}
of_when :: proc($F: f64) -> i32 {
	K :: F * 49.0
	when K == 1.0 {
		return 1
	} else when F * 49 < 1 {
		return 2
	}
	return 3
}

times_49 :: proc($F: f64) -> f64 {return F * 49.0}
less_one :: proc($F: f32) -> f32 {return F - 1.0}

of_f64 :: proc(out: ^Out, $F, $G: f64) {
	say(out, "eq", F == G)
	say(out, "gt", F > G)
	say(out, "f1", F == 1)
	say(out, "g1", G == 1)
	say(out, "1f", 1 == F)
	when F == G do say(out, "w", "==")
	when F > G do say(out, "w", ">")
	say(out, "F*G", F * G)
	say(out, "F-G", F - G)
	say(out, "F/G-1", F / G - 1)
	say(out, "-F--G", (-F) - (-G))
	say(out, "(-F)*F", (-F) * F)
	say(out, "+F*F", (+F) * F)
	say(out, "(F)*F", (F) * (F))
	product_of(out, F, F)
	product_of(out, -F, F)
	say(out, "f64(F)*F", f64(F) * F)
	H :: f64(F)
	say(out, "H*F", H * F)
	say(out, "H*H", H * H)
	I: f64 : F
	say(out, "I*F", I * F)
	say(out, "cond", (F if true else F) * F)
	say(out, "min", min(F, G) - G)
	say(out, "max", max(F, G) * F)
	say(out, "abs", abs(F) * F)
	say(out, "lit", F * F * F)
	say(out, "(F*F)-F", F * F - F)
	a := [2]f64{F, G}
	say(out, "a0*a0", a[0] * a[0])
	v := F * F
	say(out, "v", v)
	say(out, "F-1", F - 1)
	say(out, "F+B", F + 1.0000000000000001)
	say(out, "-F+1", -F + 1)
	say(out, "F+F+F", F + F + F)
	say(out, "FF1", F * F == 1)
	say(out, "FFF", F == F * F)
	say(out, "F/F", F / F == 1)
}

product_of :: proc(out: ^Out, $P, $Q: f64) {
	say(out, "k", P * Q)
	say(out, "keq", P == Q)
}

of_f32 :: proc(out: ^Out, $F: f32) {
	say(out, "F", F)
	say(out, "F*F", F * F)
	say(out, "F*2", F * 2)
	say(out, "F-1", F - 1)
	from_f32(out, f64(F))
	G :: f32(F)
	say(out, "G+G", G + G)
	say(out, "F+G", F + G)
	x := f32(0)
	x += F
	say(out, "x", x)
	y: f64 = f64(F)
	say(out, "y", y)
	say(out, "y2", f64(F + F))
	say(out, "i", i32(F * 16777216))
	say(out, "cmp", F > 1)
	say(out, "mix", x * F)
	say(out, "c1", F if true else F)
	say(out, "c2", (F if true else F) * F)
	say(out, "mx", max(F, F))
	say(out, "mm", max(F, 1))
	K: f32 : F
	say(out, "K", K)
	say(out, "K+K", K + K)
	ar := [2]f32{F, K}
	say(out, "ar", ar[1])
	st := Holds_One{F}
	say(out, "st", st.a)
	say(out, "in", as_it_is(F))
	say(out, "neg", -F)
	say(out, "par", (F))
	say(out, "xx", x == F)
	say(out, "fm", x - F)
	say(out, "mb", maybe_of(F))
}

Holds_One :: struct {
	a: f32,
}

as_it_is :: proc(x: f32) -> f32 {return x}
maybe_of :: proc(x: Maybe(f32)) -> f32 {return x.?}
from_f32 :: proc(out: ^Out, $F: f64) {
	say(out, "jF", F)
	say(out, "j+", F + F)
	say(out, "j*", F * F)
}

written :: proc(out: ^Out) {
	x: f32 = 1.0000000596046448
	say(out, "x", x)
	y := f32(1.0000000596046448)
	say(out, "y", y)
	Z :: f32(1.0000000596046448)
	say(out, "Z", Z)
	say(out, "Z+0", Z + 0)
	x = x * 1.0000000596046448
	say(out, "x*lit", x)
	W: f32 : 1.0000000596046448
	say(out, "W", W)
	say(out, "W+0", W + 0)
	a := [1]f32{1.0000000596046448}
	say(out, "a", a[0])
	say(out, "f64(Z)", f64(Z))
	say(out, "b1", Z == 1)
	say(out, "b2", x == 1.0000000596046448)
	say(out, "b3", W == 1)
	say(out, "b4", Z == 1.0000000596046448)}
