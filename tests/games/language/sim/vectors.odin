// Vectors, matrices and quaternions.
package language

import "cheetah:sim"

ORIGIN :: [2]f32{3, 4}
CORNERS := [?][2]f32{{0, 0}, {1, 0}, {1, 1}, {0, 1}}
@(rodata)
TABLE := [5]i32{5, 4, 3, 2, 1}
Color :: [4]f32

vectors :: proc(out: ^Out) {
	a, b := [2]f32{f32(n32(1)), 2}, ORIGIN
	say(out, "add", a + b)
	say(out, "scale", a * 2.5)
	say(out, "scale left", 0.1 * b)
	say(out, "div", b / a)
	say(out, "mul", a * b)
	say(out, "neg", -a)
	say(out, "sub", 1 - b)
	say(out, "eq", a == b)
	say(out, "ne", a != b)
	say(out, "yx", b.yx)
	say(out, "xx", b.xx)
	say(out, "dot", sim.dot(a, b))
	say(out, "length", sim.length(b))
	say(out, "normal", sim.normalize(b))
	a.x += 5
	a.y *= 3
	say(out, "part", a)
	a += b
	a *= 0.5
	a -= {1, 1}
	say(out, "op", a)
	i := n32(1)
	a[i] = 9
	a[0] += 1
	a[i] -= 0.5
	say(out, "index", a)
	say(out, "read", a[i])
	say(out, "read 2", b[1 - i])
	v := [3]f32{1, 2, 3}
	v.xy = b
	say(out, "xy =", v)
	v.zx = v.xz
	say(out, "zx =", v)
	say(out, "cross", sim.cross(v, [3]f32{0, 1, 0}))
	say(out, "v.zy", v.zy)
	c := Color{0.1, 0.2, 0.3, 1}
	c.a = 0.5
	c.rgb *= 2
	say(out, "rgb", c.rgb)
	say(out, "a", c.a)
	say(out, "swizzle", swizzle(c, 2, 0))
	g := [2]i32{7, -7}
	g /= 2
	say(out, "ints", g.x * 100 + g.y)
	g = g * 3 + {1, 2}
	say(out, "ints 2", g.x * 100 + g.y)
	say(out, "ints %", (g % 3).y)
	f := [2]f32{f32(g.x), f32(g.y)}
	say(out, "to floats", f)
	d := [3]f64{0.1, 0.2, 0.3} * 3
	say(out, "doubles", d.x + d.y)
	big := [6]i32{1, 2, 3, 4, 5, 6}
	big[n32(4)] = 50
	big[0] += 7
	say(out, "array", big[:])
	copy_ := big
	copy_[1] = 99
	say(out, "copied", big[1])
	say(out, "same", big == copy_)
	other := big + copy_
	say(out, "array add", other[:])
	other = other * 2
	say(out, "array scale", other[:])
	other -= big
	say(out, "array -=", other[:])
	sum: i32
	for t, k in TABLE do sum += t * i32(k + 1)
	say(out, "table", sum)
	say(out, "corner", CORNERS_AT(2))
	grid: [3][4]i32
	for &row, y in grid {
		for &cell, x in row do cell = i32(y * 10 + x)

	}
	say(out, "grid", grid[1][:])
	say(out, "grid 2", grid[2][n32(3)])
	filled := [8]f32 {
		0 ..< 4  = 1.5,
		5 = 2,
		6 ..= 7  = f32(n32(4)),
	}
	total: f32
	for x in filled do total += x
	say(out, "filled", total)
	e := [Suit]i32 {
		.Clubs    = 1,
		.Hearts   = 2,
		.Spades   = 3,
		.Diamonds = 4,
	}
	e[.Hearts] += 10
	key := Suit.Spades
	e[key] *= 2
	w: i32
	for x, s in e do w = w * 7 + x * (i32(s) + 1)
	say(out, "enum array", w)
	say(out, "enum length", len(e))
	m := matrix[2, 2]f32{
		1, 2,
		3, 4,
	}
	say(out, "matrix", m * [2]f32{1, 10})
	say(out, "matrix at", m[0, 1])
	mm := m * m
	say(out, "matrix mul", mm[1, 0])
	m[0, 0] = 7
	say(out, "matrix set", m * [2]f32{1, 0})
	turn := sim.axis_angle([3]f32{0, 0, 1}, f32(n32(1)))
	say(out, "rotate", sim.rotate(turn, [3]f32{1, 0, 0}))
	say(out, "rotate twice", sim.rotate(turn * turn, [3]f32{1, 0, 0}))
}

CORNERS_AT :: proc(i: i32) -> [2]f32 {
	corners := [?][2]f32{{0, 0}, {1, 0}, {1, 1}, {0, 1}}
	return corners[i]
}

Suit :: enum {
	Clubs,
	Diamonds,
	Hearts,
	Spades,
}
