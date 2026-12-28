#+feature dynamic-literals
// Three hundred small cases that a review made: order, places, switches, results, copies and arithmetic of narrow
// numbers
package language
import "cheetah:sim"

rv_pack :: proc(a: i32, b: i32 = 6, c: i32 = 8) -> i32 {return 100 * a + 10 * b + c}
rv_inc :: proc(p: ^i32) -> i32 {
	p^ += 1
	return 3
}

rv_change :: proc(p: ^i32) -> i32 {
	p^ = 8
	return 3
}

rv_next :: proc(p: ^i32) -> i32 {
	p^ += 1
	return p^ - 1
}

rv_float :: proc(p: ^f32) -> f32 {
	p^ = 8
	return 3
}

rv_set :: proc(p: ^i32, x: i32) -> i32 {
	p^ = x
	return x
}

rv_pair :: proc(p: ^i32) -> (i32, i32) {return p^, rv_inc(p)}
rv_m :: proc(p: ^i32) -> matrix[2, 2]f32 {
	p^ += 1
	return {1, 2, 3, 4}
}

RvBox :: struct {
	a, b: i32,
}

RvUnion :: union {
	i32,
	RvBox,
	[2]f32,
}

rv_make :: proc(n: i32) -> RvUnion {
	if n == 0 do return nil
	if n == 1 do return n
	if n == 2 do return RvBox{2, 4}
	return [2]f32{5, 6}
}

rv_maybe :: proc(n: i32) -> Maybe(RvBox) {
	if n == 0 do return nil
	return RvBox{n, n + 2}
}

rv_defer :: proc(x: i32, log: ^i32) -> (a, b: i32) {
	a, b = x, x + 1
	defer log^ = log^ * 10 + a * 10 + b
	defer log^ += a * 100 + b * 10
	if x == 0 do return
	if x == 1 do return b, a
	if x == 2 do return a, rv_inc(&a)
	if x == 3 do return rv_pair(&a)
	if x == 4 {
		defer log^ += 10
		return a + 2, b - 2
	}
	if x == 5 {
		defer log^ += 11
		b = 8
	}
	return b + a, a - b
}

rv_single :: proc(n: i32, log: ^i32) -> (r: i32) {
	r = n
	defer log^ += r * 2 + 1
	if n == 0 do return
	if n == 1 do return r + 4
	if n == 2 {
		defer log^ += n
		return 7
	}
	return rv_inc(&r)
}

RvBag :: struct {
	nums: [dynamic]i32,
	tag:  i32,
}

rv_bag :: proc(n: i32) -> RvBag {return RvBag{{n, n + 1}, n + 2}}
rv_copy :: proc(x: RvBag) -> RvBag {return RvBag{sim.clone(x.nums), x.tag}}
rv_modify :: proc(p: ^RvBag) {
	p.nums[0] += 7
	p.tag += 1
	append(&p.nums, 42)
}

rv_read :: proc(x: RvBag) -> i32 {return x.tag * 1000 + i32(len(x.nums)) * 100 + x.nums[0] * 10 + x.nums[1]}
rv_pass :: proc(x: RvBag) -> i32 {return rv_read(x)}
rv_values :: proc(x: RvBag) -> (RvBag, RvBag) {return rv_copy(x), rv_copy(x)}

rvorder :: proc(out: ^Out) {
	{
		x := n32(2)
		y := x + rv_change(&x)
		say(out, "001 x + rv_change(&x)", y * 100 + x)
	}
	{
		x := n32(2)
		y := rv_change(&x) - x
		say(out, "002 rv_change(&x) - x", y * 100 + x)
	}
	{
		x := n32(2)
		y := x * (rv_inc(&x) + x)
		say(out, "003 x * (rv_inc(&x)+x)", y * 100 + x)
	}
	{
		x := n32(2)
		y := x + rv_inc(&x) * x + rv_change(&x)
		say(out, "004 x + rv_inc(&x) * x + rv_change(&x)", y * 100 + x)
	}
	{
		x := n32(2)
		y := rv_pack(x, rv_change(&x), x)
		say(out, "005 rv_pack(x,rv_change(&x),x)", y * 100 + x)
	}
	{
		x := n32(2)
		y := rv_pack(c = x, b = rv_change(&x), a = x)
		say(out, "006 rv_pack(c=x,b=rv_change(&x),a=x)", y * 100 + x)
	}
	{
		x := n32(2)
		y := rv_pack(a = x, c = rv_inc(&x))
		say(out, "007 rv_pack(a=x,c=rv_inc(&x))", y * 100 + x)
	}
	{
		x := n32(2)
		y := rv_pack(c = rv_inc(&x), a = x)
		say(out, "008 rv_pack(c=rv_inc(&x),a=x)", y * 100 + x)
	}
	{
		x := n32(2)
		y := rv_pack(rv_change(&x), c = x)
		say(out, "009 rv_pack(rv_change(&x),c=x)", y * 100 + x)
	}
	{
		x := n32(2)
		y := rv_pack(x, rv_pack(x, rv_inc(&x)), x)
		say(out, "010 rv_pack(x,rv_pack(x,rv_inc(&x)),x)", y * 100 + x)
	}
	{
		x := n32(2)
		y := rv_pack(c = rv_inc(&x), b = rv_change(&x), a = rv_inc(&x))
		say(out, "011 rv_pack(c=rv_inc(&x),b=rv_change(&x),a=rv_inc(&x))", y * 100 + x)
	}
	{
		x := n32(2)
		y := x if rv_inc(&x) > 0 else rv_change(&x)
		say(out, "012 x if rv_inc(&x)>0 else rv_change(&x)", y * 100 + x)
	}
	{
		x := n32(2)
		y := rv_inc(&x) if x > 0 else rv_change(&x)
		say(out, "013 rv_inc(&x) if x>0 else rv_change(&x)", y * 100 + x)
	}
	{
		x := n32(2)
		y := x + (rv_change(&x) if x > 0 else x)
		say(out, "014 x + (rv_change(&x) if x>0 else x)", y * 100 + x)
	}
	{
		x := n32(2)
		y := rv_set(&x, x + rv_inc(&x))
		say(out, "015 rv_set(&x,x+rv_inc(&x))", y * 100 + x)
	}
	{
		a := [2]i32{2, 5}
		i := n32(0)
		a[i] += rv_change(&a[0])
		say(out, "016 [2]i32 a[i] += rv_change(&a[0])", 100 * a[0] + 10 * a[1] + i)
	}
	{
		a := [2]i32{2, 5}
		i := n32(0)
		a[i] *= rv_inc(&i)
		say(out, "017 [2]i32 a[i] *= rv_inc(&i)", 100 * a[0] + 10 * a[1] + i)
	}
	{
		a := [2]i32{2, 5}
		i := n32(0)
		a[i] = rv_inc(&i) + a[i]
		say(out, "018 [2]i32 a[i] = rv_inc(&i) + a[i]", 100 * a[0] + 10 * a[1] + i)
	}
	{
		a := [2]i32{2, 5}
		i := n32(0)
		y := a[i] + rv_change(&a[0])
		say(out, "019 [2]i32 y:=a[i] + rv_change(&a[0])", 1000 * y + 100 * a[0] + 10 * a[1] + i)
	}
	{
		a := [2]i32{2, 5}
		i := n32(0)
		rv_set(&a[0], rv_inc(&i))
		say(out, "020 [2]i32 rv_set(&a[0],rv_inc(&i))", 100 * a[0] + 10 * a[1] + i)
	}
	{
		a := [5]i32{2, 5, 0, 0, 0}
		i := n32(0)
		a[i] += rv_change(&a[i])
		say(out, "021 [5]i32 a[i] += rv_change(&a[i])", 100 * a[0] + 10 * a[1] + i)
	}
	{
		a := [5]i32{2, 5, 0, 0, 0}
		i := n32(0)
		a[i] *= rv_inc(&i)
		say(out, "022 [5]i32 a[i] *= rv_inc(&i)", 100 * a[0] + 10 * a[1] + i)
	}
	{
		a := [5]i32{2, 5, 0, 0, 0}
		i := n32(0)
		a[i] = rv_inc(&i) + a[i]
		say(out, "023 [5]i32 a[i] = rv_inc(&i) + a[i]", 100 * a[0] + 10 * a[1] + i)
	}
	{
		a := [5]i32{2, 5, 0, 0, 0}
		i := n32(0)
		y := a[i] + rv_change(&a[i])
		say(out, "024 [5]i32 y:=a[i] + rv_change(&a[i])", 1000 * y + 100 * a[0] + 10 * a[1] + i)
	}
	{
		a := [5]i32{2, 5, 0, 0, 0}
		i := n32(0)
		rv_set(&a[i], rv_inc(&i))
		say(out, "025 [5]i32 rv_set(&a[i],rv_inc(&i))", 100 * a[0] + 10 * a[1] + i)
	}
	{
		a := [dynamic]i32{2, 5}
		i := n32(0)
		a[i] += rv_change(&a[i])
		say(out, "026 [dynamic]i32 a[i] += rv_change(&a[i])", 100 * a[0] + 10 * a[1] + i)
	}
	{
		a := [dynamic]i32{2, 5}
		i := n32(0)
		a[i] *= rv_inc(&i)
		say(out, "027 [dynamic]i32 a[i] *= rv_inc(&i)", 100 * a[0] + 10 * a[1] + i)
	}
	{
		a := [dynamic]i32{2, 5}
		i := n32(0)
		a[i] = rv_inc(&i) + a[i]
		say(out, "028 [dynamic]i32 a[i] = rv_inc(&i) + a[i]", 100 * a[0] + 10 * a[1] + i)
	}
	{
		a := [dynamic]i32{2, 5}
		i := n32(0)
		y := a[i] + rv_change(&a[i])
		say(out, "029 [dynamic]i32 y:=a[i] + rv_change(&a[i])", 1000 * y + 100 * a[0] + 10 * a[1] + i)
	}
	{
		a := [dynamic]i32{2, 5}
		i := n32(0)
		rv_set(&a[i], rv_inc(&i))
		say(out, "030 [dynamic]i32 rv_set(&a[i],rv_inc(&i))", 100 * a[0] + 10 * a[1] + i)
	}
	{
		a := [2][2]i32{{2, 3}, {4, 5}}
		i := n32(0)
		a[i][i] += rv_change(&a[0][0])
		say(out, "031 [2][2]i32 a[i][i] += rv_change(&a[0][0])", 100 * a[0][0] + 10 * a[1][1] + i)
	}
	{
		a := [2][2]i32{{2, 3}, {4, 5}}
		i := n32(0)
		a[i][i] *= rv_inc(&i)
		say(out, "032 [2][2]i32 a[i][i] *= rv_inc(&i)", 100 * a[0][0] + 10 * a[1][1] + i)
	}
	{
		a := [2][2]i32{{2, 3}, {4, 5}}
		i := n32(0)
		a[i][i] = rv_inc(&i) + a[i][i]
		say(out, "033 [2][2]i32 a[i][i] = rv_inc(&i) + a[i][i]", 100 * a[0][0] + 10 * a[1][1] + i)
	}
	{
		a := [2][2]i32{{2, 3}, {4, 5}}
		i := n32(0)
		y := a[i][i] + rv_change(&a[0][0])
		say(out, "034 [2][2]i32 y:=a[i][i] + rv_change(&a[0][0])", 1000 * y + 100 * a[0][0] + 10 * a[1][1] + i)
	}
	{
		a := [2][2]i32{{2, 3}, {4, 5}}
		i := n32(0)
		rv_set(&a[0][0], rv_inc(&i))
		say(out, "035 [2][2]i32 rv_set(&a[0][0],rv_inc(&i))", 100 * a[0][0] + 10 * a[1][1] + i)
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i := n32(0)
		y := m[i, rv_next(&i)]
		say(out, "036 i,rv_next(&i) read", i32(y) * 100 + i)
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i := n32(0)
		m[i, rv_next(&i)] = 7
		say(out, "037 i,rv_next(&i) write", i32(m[0, 0] + 10 * m[0, 1] + 100 * m[1, 0] + 1000 * m[1, 1]) + i * 10000)
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i := n32(0)
		m[i, rv_next(&i)] += 7
		say(out, "038 i,rv_next(&i) add", i32(m[0, 0] + 10 * m[0, 1] + 100 * m[1, 0] + 1000 * m[1, 1]) + i * 10000)
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i := n32(0)
		y := m[rv_next(&i), i]
		say(out, "039 rv_next(&i),i read", i32(y) * 100 + i)
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i := n32(0)
		m[rv_next(&i), i] = 7
		say(out, "040 rv_next(&i),i write", i32(m[0, 0] + 10 * m[0, 1] + 100 * m[1, 0] + 1000 * m[1, 1]) + i * 10000)
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i := n32(0)
		m[rv_next(&i), i] += 7
		say(out, "041 rv_next(&i),i add", i32(m[0, 0] + 10 * m[0, 1] + 100 * m[1, 0] + 1000 * m[1, 1]) + i * 10000)
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i := n32(0)
		y := m[rv_next(&i), rv_next(&i)]
		say(out, "042 rv_next(&i),rv_next(&i) read", i32(y) * 100 + i)
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i := n32(0)
		m[rv_next(&i), rv_next(&i)] = 7
		say(
			out,
			"043 rv_next(&i),rv_next(&i) write",
			i32(m[0, 0] + 10 * m[0, 1] + 100 * m[1, 0] + 1000 * m[1, 1]) + i * 10000,
		)
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i := n32(0)
		m[rv_next(&i), rv_next(&i)] += 7
		say(
			out,
			"044 rv_next(&i),rv_next(&i) add",
			i32(m[0, 0] + 10 * m[0, 1] + 100 * m[1, 0] + 1000 * m[1, 1]) + i * 10000,
		)
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i := n32(0)
		y := m[1 - i, rv_next(&i)]
		say(out, "045 1-i,rv_next(&i) read", i32(y) * 100 + i)
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i := n32(0)
		m[1 - i, rv_next(&i)] = 7
		say(out, "046 1-i,rv_next(&i) write", i32(m[0, 0] + 10 * m[0, 1] + 100 * m[1, 0] + 1000 * m[1, 1]) + i * 10000)
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i := n32(0)
		m[1 - i, rv_next(&i)] += 7
		say(out, "047 1-i,rv_next(&i) add", i32(m[0, 0] + 10 * m[0, 1] + 100 * m[1, 0] + 1000 * m[1, 1]) + i * 10000)
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i := n32(0)
		y := m[rv_next(&i), 1 - i]
		say(out, "048 rv_next(&i),1-i read", i32(y) * 100 + i)
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i := n32(0)
		m[rv_next(&i), 1 - i] = 7
		say(out, "049 rv_next(&i),1-i write", i32(m[0, 0] + 10 * m[0, 1] + 100 * m[1, 0] + 1000 * m[1, 1]) + i * 10000)
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i := n32(0)
		m[rv_next(&i), 1 - i] += 7
		say(out, "050 rv_next(&i),1-i add", i32(m[0, 0] + 10 * m[0, 1] + 100 * m[1, 0] + 1000 * m[1, 1]) + i * 10000)
	}
	{
		i := n32(-1)
		y := rv_m(&i)[rv_next(&i), i]
		say(out, "051 base call", i32(y) * 100 + i)
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i := n32(0)
		m[i, i] += rv_float(&m[0, 0])
		say(out, "052 matrix aliased", i32(m[0, 0] + 10 * m[0, 1] + 100 * m[1, 0] + 1000 * m[1, 1]) + i * 10000)
	}
	{
		x := i32(2)
		y := min(x, rv_change(&x), 9)
		say(out, "057 check min(x,rv_change(&x),9)", y)
	}
	{
		x := i32(2)
		y := max(1, x, rv_change(&x))
		say(out, "058 check max(1,x,rv_change(&x))", y)
	}
	{
		x := i32(2)
		y := min(x, rv_inc(&x), rv_change(&x))
		say(out, "061 check min(x,rv_inc(&x),rv_change(&x))", y)
	}
	{
		x := i32(0)
		_ = max(digit(&x, 1), digit(&x, 2), digit(&x, 3), digit(&x, 4))
		say(out, "066 four calls", x)
	}
}

rvplaces :: proc(out: ^Out) {
	{
		a: [1][2]int
		j := 1
		a[0][j] = 7
		say(out, "001 small int", a[0][j])
	}
	{
		a: [2][1]int
		i := 1
		a[i][0] = 7
		say(out, "002 small int outer", a[i][0])
	}
	{
		a: [1][2]u8
		j := 1
		a[0][j] = 7
		say(out, "003 small u8", a[0][j])
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i, j := n32(0), n32(0)
		x := m[i, j]
		m[i, j] *= 2
		m[i, j] += 1
		m[1 - i, 1 - j] = x * 3
		say(out, "004 matrix 2x2 at 00", i32(x * 10000 + m[0, 0] * 100 + m[1, 1]))
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i, j := n32(1), n32(1)
		x := m[i, j]
		m[i, j] *= 2
		m[i, j] += 1
		m[1 - i, 1 - j] = x * 3
		say(out, "005 matrix 2x2 at 11", i32(x * 10000 + m[1, 1] * 100 + m[0, 0]))
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i, j := n32(0), n32(1)
		x := m[i, j]
		m[i, j] *= 2
		m[i, j] += 1
		m[1 - i, 1 - j] = x * 3
		say(out, "006 matrix 2x2 at 01", i32(x * 10000 + m[0, 1] * 100 + m[1, 0]))
	}
	{
		m := matrix[2, 2]f32{
			1, 2,
			3, 4,
		}
		i, j := n32(1), n32(0)
		x := m[i, j]
		m[i, j] *= 2
		m[i, j] += 1
		m[1 - i, 1 - j] = x * 3
		say(out, "007 matrix 2x2 at 10", i32(x * 10000 + m[1, 0] * 100 + m[0, 1]))
	}
	{
		m := matrix[3, 3]f32{
			1, 2, 3,
			4, 5, 6,
			7, 8, 9,
		}
		i, j := n32(0), n32(0)
		x := m[i, j]
		m[i, j] *= 2
		m[i, j] += 1
		m[2 - i, 2 - j] = x * 3
		say(out, "008 matrix 3x3 at 00", i32(x * 10000 + m[0, 0] * 100 + m[2, 2]))
	}
	{
		m := matrix[3, 3]f32{
			1, 2, 3,
			4, 5, 6,
			7, 8, 9,
		}
		i, j := n32(2), n32(2)
		x := m[i, j]
		m[i, j] *= 2
		m[i, j] += 1
		m[2 - i, 2 - j] = x * 3
		say(out, "009 matrix 3x3 at 22", i32(x * 10000 + m[2, 2] * 100 + m[0, 0]))
	}
	{
		m := matrix[3, 3]f32{
			1, 2, 3,
			4, 5, 6,
			7, 8, 9,
		}
		i, j := n32(0), n32(2)
		x := m[i, j]
		m[i, j] *= 2
		m[i, j] += 1
		m[2 - i, 2 - j] = x * 3
		say(out, "010 matrix 3x3 at 02", i32(x * 10000 + m[0, 2] * 100 + m[2, 0]))
	}
	{
		m := matrix[3, 3]f32{
			1, 2, 3,
			4, 5, 6,
			7, 8, 9,
		}
		i, j := n32(2), n32(0)
		x := m[i, j]
		m[i, j] *= 2
		m[i, j] += 1
		m[2 - i, 2 - j] = x * 3
		say(out, "011 matrix 3x3 at 20", i32(x * 10000 + m[2, 0] * 100 + m[0, 2]))
	}
	{
		m := matrix[4, 4]f32{
			1, 2, 3, 4,
			5, 6, 7, 8,
			9, 10, 11, 12,
			13, 14, 15, 16,
		}
		i, j := n32(0), n32(0)
		x := m[i, j]
		m[i, j] *= 2
		m[i, j] += 1
		m[3 - i, 3 - j] = x * 3
		say(out, "012 matrix 4x4 at 00", i32(x * 10000 + m[0, 0] * 100 + m[3, 3]))
	}
	{
		m := matrix[4, 4]f32{
			1, 2, 3, 4,
			5, 6, 7, 8,
			9, 10, 11, 12,
			13, 14, 15, 16,
		}
		i, j := n32(3), n32(3)
		x := m[i, j]
		m[i, j] *= 2
		m[i, j] += 1
		m[3 - i, 3 - j] = x * 3
		say(out, "013 matrix 4x4 at 33", i32(x * 10000 + m[3, 3] * 100 + m[0, 0]))
	}
	{
		m := matrix[4, 4]f32{
			1, 2, 3, 4,
			5, 6, 7, 8,
			9, 10, 11, 12,
			13, 14, 15, 16,
		}
		i, j := n32(0), n32(3)
		x := m[i, j]
		m[i, j] *= 2
		m[i, j] += 1
		m[3 - i, 3 - j] = x * 3
		say(out, "014 matrix 4x4 at 03", i32(x * 10000 + m[0, 3] * 100 + m[3, 0]))
	}
	{
		m := matrix[4, 4]f32{
			1, 2, 3, 4,
			5, 6, 7, 8,
			9, 10, 11, 12,
			13, 14, 15, 16,
		}
		i, j := n32(3), n32(0)
		x := m[i, j]
		m[i, j] *= 2
		m[i, j] += 1
		m[3 - i, 3 - j] = x * 3
		say(out, "015 matrix 4x4 at 30", i32(x * 10000 + m[3, 0] * 100 + m[0, 3]))
	}
	{
		a := [2]f32{1, 2}
		i := n32(0)
		j := n32(1)
		a[i], a[j] = a[j], a[i]
		a[i] *= 3
		p := &a[j]
		j = i
		p^ += 5
		say(out, "016 array 2 at 0", i32(a[0] * 100 + a[1]))
	}
	{
		a := [2]f32{1, 2}
		i := n32(1)
		j := n32(0)
		a[i], a[j] = a[j], a[i]
		a[i] *= 3
		p := &a[j]
		j = i
		p^ += 5
		say(out, "017 array 2 at 1", i32(a[1] * 100 + a[0]))
	}
	{
		a := [3]f32{1, 2, 3}
		i := n32(0)
		j := n32(1)
		a[i], a[j] = a[j], a[i]
		a[i] *= 3
		p := &a[j]
		j = i
		p^ += 5
		say(out, "018 array 3 at 0", i32(a[0] * 100 + a[1]))
	}
	{
		a := [3]f32{1, 2, 3}
		i := n32(1)
		j := n32(2)
		a[i], a[j] = a[j], a[i]
		a[i] *= 3
		p := &a[j]
		j = i
		p^ += 5
		say(out, "019 array 3 at 1", i32(a[1] * 100 + a[2]))
	}
	{
		a := [3]f32{1, 2, 3}
		i := n32(2)
		j := n32(0)
		a[i], a[j] = a[j], a[i]
		a[i] *= 3
		p := &a[j]
		j = i
		p^ += 5
		say(out, "020 array 3 at 2", i32(a[2] * 100 + a[0]))
	}
	{
		a := [4]f32{1, 2, 3, 4}
		i := n32(0)
		j := n32(1)
		a[i], a[j] = a[j], a[i]
		a[i] *= 3
		p := &a[j]
		j = i
		p^ += 5
		say(out, "021 array 4 at 0", i32(a[0] * 100 + a[1]))
	}
	{
		a := [4]f32{1, 2, 3, 4}
		i := n32(1)
		j := n32(2)
		a[i], a[j] = a[j], a[i]
		a[i] *= 3
		p := &a[j]
		j = i
		p^ += 5
		say(out, "022 array 4 at 1", i32(a[1] * 100 + a[2]))
	}
	{
		a := [4]f32{1, 2, 3, 4}
		i := n32(2)
		j := n32(3)
		a[i], a[j] = a[j], a[i]
		a[i] *= 3
		p := &a[j]
		j = i
		p^ += 5
		say(out, "023 array 4 at 2", i32(a[2] * 100 + a[3]))
	}
	{
		a := [4]f32{1, 2, 3, 4}
		i := n32(3)
		j := n32(0)
		a[i], a[j] = a[j], a[i]
		a[i] *= 3
		p := &a[j]
		j = i
		p^ += 5
		say(out, "024 array 4 at 3", i32(a[3] * 100 + a[0]))
	}
	{
		a := [5]f32{1, 2, 3, 4, 5}
		i := n32(0)
		j := n32(1)
		a[i], a[j] = a[j], a[i]
		a[i] *= 3
		p := &a[j]
		j = i
		p^ += 5
		say(out, "025 array 5 at 0", i32(a[0] * 100 + a[1]))
	}
	{
		a := [5]f32{1, 2, 3, 4, 5}
		i := n32(1)
		j := n32(2)
		a[i], a[j] = a[j], a[i]
		a[i] *= 3
		p := &a[j]
		j = i
		p^ += 5
		say(out, "026 array 5 at 1", i32(a[1] * 100 + a[2]))
	}
	{
		a := [5]f32{1, 2, 3, 4, 5}
		i := n32(2)
		j := n32(3)
		a[i], a[j] = a[j], a[i]
		a[i] *= 3
		p := &a[j]
		j = i
		p^ += 5
		say(out, "027 array 5 at 2", i32(a[2] * 100 + a[3]))
	}
	{
		a := [5]f32{1, 2, 3, 4, 5}
		i := n32(3)
		j := n32(4)
		a[i], a[j] = a[j], a[i]
		a[i] *= 3
		p := &a[j]
		j = i
		p^ += 5
		say(out, "028 array 5 at 3", i32(a[3] * 100 + a[4]))
	}
	{
		a := [5]f32{1, 2, 3, 4, 5}
		i := n32(4)
		j := n32(0)
		a[i], a[j] = a[j], a[i]
		a[i] *= 3
		p := &a[j]
		j = i
		p^ += 5
		say(out, "029 array 5 at 4", i32(a[4] * 100 + a[0]))
	}
	{
		a := [dynamic][3][2]i32{{{1, 2}, {3, 4}, {5, 6}}, {{7, 8}, {9, 10}, {11, 12}}}
		i, j := n32(0), n32(0)
		a[i][j][1 - i] += a[1 - i][2 - j][i]
		p := &a[i][j][i]
		i = 1 - i
		p^ *= 3
		say(out, "030 [dynamic][3][2]i32 00", i32(a[0][0][0] * 100 + a[0][0][1]))
	}
	{
		a := [dynamic][3][2]i32{{{1, 2}, {3, 4}, {5, 6}}, {{7, 8}, {9, 10}, {11, 12}}}
		i, j := n32(0), n32(1)
		a[i][j][1 - i] += a[1 - i][2 - j][i]
		p := &a[i][j][i]
		i = 1 - i
		p^ *= 3
		say(out, "031 [dynamic][3][2]i32 01", i32(a[0][1][0] * 100 + a[0][1][1]))
	}
	{
		a := [dynamic][3][2]i32{{{1, 2}, {3, 4}, {5, 6}}, {{7, 8}, {9, 10}, {11, 12}}}
		i, j := n32(0), n32(2)
		a[i][j][1 - i] += a[1 - i][2 - j][i]
		p := &a[i][j][i]
		i = 1 - i
		p^ *= 3
		say(out, "032 [dynamic][3][2]i32 02", i32(a[0][2][0] * 100 + a[0][2][1]))
	}
	{
		a := [dynamic][3][2]i32{{{1, 2}, {3, 4}, {5, 6}}, {{7, 8}, {9, 10}, {11, 12}}}
		i, j := n32(1), n32(0)
		a[i][j][1 - i] += a[1 - i][2 - j][i]
		p := &a[i][j][i]
		i = 1 - i
		p^ *= 3
		say(out, "033 [dynamic][3][2]i32 10", i32(a[1][0][1] * 100 + a[1][0][0]))
	}
	{
		a := [dynamic][3][2]i32{{{1, 2}, {3, 4}, {5, 6}}, {{7, 8}, {9, 10}, {11, 12}}}
		i, j := n32(1), n32(1)
		a[i][j][1 - i] += a[1 - i][2 - j][i]
		p := &a[i][j][i]
		i = 1 - i
		p^ *= 3
		say(out, "034 [dynamic][3][2]i32 11", i32(a[1][1][1] * 100 + a[1][1][0]))
	}
	{
		a := [dynamic][3][2]i32{{{1, 2}, {3, 4}, {5, 6}}, {{7, 8}, {9, 10}, {11, 12}}}
		i, j := n32(1), n32(2)
		a[i][j][1 - i] += a[1 - i][2 - j][i]
		p := &a[i][j][i]
		i = 1 - i
		p^ *= 3
		say(out, "035 [dynamic][3][2]i32 12", i32(a[1][2][1] * 100 + a[1][2][0]))
	}
	{
		a: [2][3][2]i32
		i, j := n32(0), n32(0)
		a[i][j][0] = 7
		a[i][j][1] += a[i][j][0] + 2
		say(out, "036 [2][3][2]i32 00", i32(a[i][j][0] * 10 + a[i][j][1]))
	}
	{
		a: [2][3][2]i32
		i, j := n32(1), n32(1)
		a[i][j][0] = 7
		a[i][j][1] += a[i][j][0] + 2
		say(out, "037 [2][3][2]i32 11", i32(a[i][j][0] * 10 + a[i][j][1]))
	}
	{
		a: [2][3][2]i32
		i, j := n32(1), n32(2)
		a[i][j][0] = 7
		a[i][j][1] += a[i][j][0] + 2
		say(out, "038 [2][3][2]i32 12", i32(a[i][j][0] * 10 + a[i][j][1]))
	}
	{
		a: [2][3][2]f32
		i, j := n32(0), n32(0)
		a[i][j][0] = 7
		a[i][j][1] += a[i][j][0] + 2
		say(out, "039 [2][3][2]f32 00", i32(a[i][j][0] * 10 + a[i][j][1]))
	}
	{
		a: [2][3][2]f32
		i, j := n32(1), n32(1)
		a[i][j][0] = 7
		a[i][j][1] += a[i][j][0] + 2
		say(out, "040 [2][3][2]f32 11", i32(a[i][j][0] * 10 + a[i][j][1]))
	}
	{
		a: [2][3][2]f32
		i, j := n32(1), n32(2)
		a[i][j][0] = 7
		a[i][j][1] += a[i][j][0] + 2
		say(out, "041 [2][3][2]f32 12", i32(a[i][j][0] * 10 + a[i][j][1]))
	}
	{
		a: [3][2][2]i32
		i, j := n32(0), n32(0)
		a[i][j][0] = 7
		a[i][j][1] += a[i][j][0] + 2
		say(out, "042 [3][2][2]i32 00", i32(a[i][j][0] * 10 + a[i][j][1]))
	}
	{
		a: [3][2][2]i32
		i, j := n32(1), n32(1)
		a[i][j][0] = 7
		a[i][j][1] += a[i][j][0] + 2
		say(out, "043 [3][2][2]i32 11", i32(a[i][j][0] * 10 + a[i][j][1]))
	}
	{
		a: [3][2][2]i32
		i, j := n32(2), n32(1)
		a[i][j][0] = 7
		a[i][j][1] += a[i][j][0] + 2
		say(out, "044 [3][2][2]i32 21", i32(a[i][j][0] * 10 + a[i][j][1]))
	}
	{
		a: [3][3][2]i32
		i, j := n32(0), n32(0)
		a[i][j][0] = 7
		a[i][j][1] += a[i][j][0] + 2
		say(out, "045 [3][3][2]i32 00", i32(a[i][j][0] * 10 + a[i][j][1]))
	}
	{
		a: [3][3][2]i32
		i, j := n32(1), n32(1)
		a[i][j][0] = 7
		a[i][j][1] += a[i][j][0] + 2
		say(out, "046 [3][3][2]i32 11", i32(a[i][j][0] * 10 + a[i][j][1]))
	}
	{
		a: [3][3][2]i32
		i, j := n32(1), n32(2)
		a[i][j][0] = 7
		a[i][j][1] += a[i][j][0] + 2
		say(out, "047 [3][3][2]i32 12", i32(a[i][j][0] * 10 + a[i][j][1]))
	}
}

rvswitch :: proc(out: ^Out) {
	{
		u := rv_make(0)
		y: i32
		switch v in u {
		case nil:
			y = 7
		case i32:
			y = v + 10
		case RvBox:
			y = v.a + 10 * v.b
		case [2]f32:
			y = i32(v.x * 10 + v.y)
		}
		say(out, "001 value 0", y)
	}
	{
		u := rv_make(0)
		y: i32
		switch v in u {
		case nil:
			u = rv_make(1)
			y = 7
		case i32:
			u = rv_make(1)
			y = v + 10
		case RvBox:
			u = rv_make(1)
			y = v.a + 10 * v.b
		case [2]f32:
			u = rv_make(1)
			y = i32(v.x * 10 + v.y)
		}
		say(out, "002 change source 0", y)
	}
	{
		u := rv_make(0)
		y: i32
		switch &v in u {
		case nil:
			u = rv_make(2)
		case i32:
			v += 5
		case RvBox:
			v.a, v.b = v.b, v.a
		case [2]f32:
			v.y += 3
		}
		switch v in u {
		case nil:
			y = 7
		case i32:
			y = v + 10
		case RvBox:
			y = v.a + 10 * v.b
		case [2]f32:
			y = i32(v.x * 10 + v.y)
		}
		say(out, "003 ref 0", y)
	}
	{
		u := rv_make(0)
		y: i32
		#partial switch v in u {
		case i32, RvBox:
			y = 11
		case:
			y = 22
		}
		say(out, "004 group 0", y)
	}
	{
		m := rv_maybe(0)
		y: i32
		switch v in m {
		case nil:
			y = 7
		case RvBox:
			m = nil
			y = v.a + 10 * v.b
		}
		say(out, "005 maybe 0", y)
	}
	{
		y: i32
		#partial switch v in rv_maybe(0) {
		case RvBox:
			y = v.a
		case:
			y = 8
		}
		say(out, "006 maybe temporary 0", y)
	}
	{
		a := [2]RvUnion{rv_make(0), rv_make(2)}
		i := n32(0)
		y: i32
		#partial switch &v in a[i] {
		case RvBox:
			i = 1
			v.a = 9
		case i32:
			i = 1
			v = 7
		}
		switch v in a[0] {
		case nil:
			y = 7
		case i32:
			y = v + 10
		case RvBox:
			y = v.a + 10 * v.b
		case [2]f32:
			y = i32(v.x * 10 + v.y)
		}
		say(out, "007 array ref 0", y)
	}
	{
		u := rv_make(1)
		y: i32
		switch v in u {
		case nil:
			y = 7
		case i32:
			y = v + 10
		case RvBox:
			y = v.a + 10 * v.b
		case [2]f32:
			y = i32(v.x * 10 + v.y)
		}
		say(out, "008 value 1", y)
	}
	{
		u := rv_make(1)
		y: i32
		switch v in u {
		case nil:
			u = rv_make(1)
			y = 7
		case i32:
			u = rv_make(1)
			y = v + 10
		case RvBox:
			u = rv_make(1)
			y = v.a + 10 * v.b
		case [2]f32:
			u = rv_make(1)
			y = i32(v.x * 10 + v.y)
		}
		say(out, "009 change source 1", y)
	}
	{
		u := rv_make(1)
		y: i32
		switch &v in u {
		case nil:
			u = rv_make(2)
		case i32:
			v += 5
		case RvBox:
			v.a, v.b = v.b, v.a
		case [2]f32:
			v.y += 3
		}
		switch v in u {
		case nil:
			y = 7
		case i32:
			y = v + 10
		case RvBox:
			y = v.a + 10 * v.b
		case [2]f32:
			y = i32(v.x * 10 + v.y)
		}
		say(out, "010 ref 1", y)
	}
	{
		u := rv_make(1)
		y: i32
		#partial switch v in u {
		case i32, RvBox:
			y = 11
		case:
			y = 22
		}
		say(out, "011 group 1", y)
	}
	{
		m := rv_maybe(1)
		y: i32
		switch v in m {
		case nil:
			y = 7
		case RvBox:
			m = nil
			y = v.a + 10 * v.b
		}
		say(out, "012 maybe 1", y)
	}
	{
		y: i32
		#partial switch v in rv_maybe(1) {
		case RvBox:
			y = v.a
		case:
			y = 8
		}
		say(out, "013 maybe temporary 1", y)
	}
	{
		a := [2]RvUnion{rv_make(1), rv_make(2)}
		i := n32(0)
		y: i32
		#partial switch &v in a[i] {
		case RvBox:
			i = 1
			v.a = 9
		case i32:
			i = 1
			v = 7
		}
		switch v in a[0] {
		case nil:
			y = 7
		case i32:
			y = v + 10
		case RvBox:
			y = v.a + 10 * v.b
		case [2]f32:
			y = i32(v.x * 10 + v.y)
		}
		say(out, "014 array ref 1", y)
	}
	{
		u := rv_make(2)
		y: i32
		switch v in u {
		case nil:
			y = 7
		case i32:
			y = v + 10
		case RvBox:
			y = v.a + 10 * v.b
		case [2]f32:
			y = i32(v.x * 10 + v.y)
		}
		say(out, "015 value 2", y)
	}
	{
		u := rv_make(2)
		y: i32
		switch v in u {
		case nil:
			u = rv_make(1)
			y = 7
		case i32:
			u = rv_make(1)
			y = v + 10
		case RvBox:
			u = rv_make(1)
			y = v.a + 10 * v.b
		case [2]f32:
			u = rv_make(1)
			y = i32(v.x * 10 + v.y)
		}
		say(out, "016 change source 2", y)
	}
	{
		u := rv_make(2)
		y: i32
		switch &v in u {
		case nil:
			u = rv_make(2)
		case i32:
			v += 5
		case RvBox:
			v.a, v.b = v.b, v.a
		case [2]f32:
			v.y += 3
		}
		switch v in u {
		case nil:
			y = 7
		case i32:
			y = v + 10
		case RvBox:
			y = v.a + 10 * v.b
		case [2]f32:
			y = i32(v.x * 10 + v.y)
		}
		say(out, "017 ref 2", y)
	}
	{
		u := rv_make(2)
		y: i32
		#partial switch v in u {
		case i32, RvBox:
			y = 11
		case:
			y = 22
		}
		say(out, "018 group 2", y)
	}
	{
		m := rv_maybe(2)
		y: i32
		switch v in m {
		case nil:
			y = 7
		case RvBox:
			m = nil
			y = v.a + 10 * v.b
		}
		say(out, "019 maybe 2", y)
	}
	{
		y: i32
		#partial switch v in rv_maybe(2) {
		case RvBox:
			y = v.a
		case:
			y = 8
		}
		say(out, "020 maybe temporary 2", y)
	}
	{
		a := [2]RvUnion{rv_make(2), rv_make(2)}
		i := n32(0)
		y: i32
		#partial switch &v in a[i] {
		case RvBox:
			i = 1
			v.a = 9
		case i32:
			i = 1
			v = 7
		}
		switch v in a[0] {
		case nil:
			y = 7
		case i32:
			y = v + 10
		case RvBox:
			y = v.a + 10 * v.b
		case [2]f32:
			y = i32(v.x * 10 + v.y)
		}
		say(out, "021 array ref 2", y)
	}
	{
		u := rv_make(3)
		y: i32
		switch v in u {
		case nil:
			y = 7
		case i32:
			y = v + 10
		case RvBox:
			y = v.a + 10 * v.b
		case [2]f32:
			y = i32(v.x * 10 + v.y)
		}
		say(out, "022 value 3", y)
	}
	{
		u := rv_make(3)
		y: i32
		switch v in u {
		case nil:
			u = rv_make(1)
			y = 7
		case i32:
			u = rv_make(1)
			y = v + 10
		case RvBox:
			u = rv_make(1)
			y = v.a + 10 * v.b
		case [2]f32:
			u = rv_make(1)
			y = i32(v.x * 10 + v.y)
		}
		say(out, "023 change source 3", y)
	}
	{
		u := rv_make(3)
		y: i32
		switch &v in u {
		case nil:
			u = rv_make(2)
		case i32:
			v += 5
		case RvBox:
			v.a, v.b = v.b, v.a
		case [2]f32:
			v.y += 3
		}
		switch v in u {
		case nil:
			y = 7
		case i32:
			y = v + 10
		case RvBox:
			y = v.a + 10 * v.b
		case [2]f32:
			y = i32(v.x * 10 + v.y)
		}
		say(out, "024 ref 3", y)
	}
	{
		u := rv_make(3)
		y: i32
		#partial switch v in u {
		case i32, RvBox:
			y = 11
		case:
			y = 22
		}
		say(out, "025 group 3", y)
	}
	{
		m := rv_maybe(3)
		y: i32
		switch v in m {
		case nil:
			y = 7
		case RvBox:
			m = nil
			y = v.a + 10 * v.b
		}
		say(out, "026 maybe 3", y)
	}
	{
		y: i32
		#partial switch v in rv_maybe(3) {
		case RvBox:
			y = v.a
		case:
			y = 8
		}
		say(out, "027 maybe temporary 3", y)
	}
	{
		a := [2]RvUnion{rv_make(3), rv_make(2)}
		i := n32(0)
		y: i32
		#partial switch &v in a[i] {
		case RvBox:
			i = 1
			v.a = 9
		case i32:
			i = 1
			v = 7
		}
		switch v in a[0] {
		case nil:
			y = 7
		case i32:
			y = v + 10
		case RvBox:
			y = v.a + 10 * v.b
		case [2]f32:
			y = i32(v.x * 10 + v.y)
		}
		say(out, "028 array ref 3", y)
	}
}

rvresults :: proc(out: ^Out) {
	{
		log: i32
		x, y := rv_defer(0, &log)
		say(out, "001 pair 0", (x * 100 + y) * 100000 + log)
	}
	{
		log: i32
		r := rv_single(0, &log)
		say(out, "002 single 0", r * 100 + log)
	}
	{
		log: i32
		x, y := rv_defer(1, &log)
		say(out, "003 pair 1", (x * 100 + y) * 100000 + log)
	}
	{
		log: i32
		r := rv_single(1, &log)
		say(out, "004 single 1", r * 100 + log)
	}
	{
		log: i32
		x, y := rv_defer(2, &log)
		say(out, "005 pair 2", (x * 100 + y) * 100000 + log)
	}
	{
		log: i32
		r := rv_single(2, &log)
		say(out, "006 single 2", r * 100 + log)
	}
	{
		log: i32
		x, y := rv_defer(3, &log)
		say(out, "007 pair 3", (x * 100 + y) * 100000 + log)
	}
	{
		log: i32
		r := rv_single(3, &log)
		say(out, "008 single 3", r * 100 + log)
	}
	{
		log: i32
		x, y := rv_defer(4, &log)
		say(out, "009 pair 4", (x * 100 + y) * 100000 + log)
	}
	{
		log: i32
		r := rv_single(4, &log)
		say(out, "010 single 4", r * 100 + log)
	}
	{
		log: i32
		x, y := rv_defer(5, &log)
		say(out, "011 pair 5", (x * 100 + y) * 100000 + log)
	}
	{
		log: i32
		r := rv_single(5, &log)
		say(out, "012 single 5", r * 100 + log)
	}
	{
		log: i32
		x, y := rv_defer(6, &log)
		say(out, "013 pair 6", (x * 100 + y) * 100000 + log)
	}
	{
		log: i32
		r := rv_single(6, &log)
		say(out, "014 single 6", r * 100 + log)
	}
	{
		log: i32
		x, y := rv_defer(7, &log)
		say(out, "015 pair 7", (x * 100 + y) * 100000 + log)
	}
	{
		log: i32
		r := rv_single(7, &log)
		say(out, "016 single 7", r * 100 + log)
	}
	{
		a := [2]i32{1, 4}
		i := n32(0)
		a[i], i = i, a[i]
		say(out, "017 [2]i32 a[i],i=i,a[i]", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a := [2]i32{1, 4}
		i := n32(0)
		i, a[i] = a[i], i
		say(out, "018 [2]i32 i,a[i]=a[i],i", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a := [2]i32{1, 4}
		i := n32(0)
		a[i], a[1 - i] = a[1 - i], a[i]
		say(out, "019 [2]i32 a[i],a[1-i]=a[1-i],a[i]", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a := [2]i32{1, 4}
		i := n32(0)
		i, a[i] = rv_pair(&i)
		say(out, "020 [2]i32 i,a[i]=rv_pair(&i)", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a := [2]i32{1, 4}
		i := n32(0)
		a[i], a[1 - i] = rv_inc(&i), i
		say(out, "021 [2]i32 a[i],a[1-i]=rv_inc(&i),i", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a := [2]i32{1, 4}
		i := n32(0)
		a[i], a[i] = a[1 - i], a[i] + 5
		say(out, "022 [2]i32 a[i],a[i]=a[1-i],a[i]+5", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a := [dynamic]i32{1, 4}
		i := n32(0)
		a[i], i = i, a[i]
		say(out, "023 [dynamic]i32 a[i],i=i,a[i]", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a := [dynamic]i32{1, 4}
		i := n32(0)
		i, a[i] = a[i], i
		say(out, "024 [dynamic]i32 i,a[i]=a[i],i", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a := [dynamic]i32{1, 4}
		i := n32(0)
		a[i], a[1 - i] = a[1 - i], a[i]
		say(out, "025 [dynamic]i32 a[i],a[1-i]=a[1-i],a[i]", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a := [dynamic]i32{1, 4}
		i := n32(0)
		i, a[i] = rv_pair(&i)
		say(out, "026 [dynamic]i32 i,a[i]=rv_pair(&i)", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a := [dynamic]i32{1, 4}
		i := n32(0)
		a[i], a[1 - i] = rv_inc(&i), i
		say(out, "027 [dynamic]i32 a[i],a[1-i]=rv_inc(&i),i", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a := [dynamic]i32{1, 4}
		i := n32(0)
		a[i], a[i] = a[1 - i], a[i] + 5
		say(out, "028 [dynamic]i32 a[i],a[i]=a[1-i],a[i]+5", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a := [5]i32{1, 4, 0, 0, 0}
		i := n32(0)
		a[i], i = i, a[i]
		say(out, "029 [5]i32 a[i],i=i,a[i]", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a := [5]i32{1, 4, 0, 0, 0}
		i := n32(0)
		i, a[i] = a[i], i
		say(out, "030 [5]i32 i,a[i]=a[i],i", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a := [5]i32{1, 4, 0, 0, 0}
		i := n32(0)
		a[i], a[1 - i] = a[1 - i], a[i]
		say(out, "031 [5]i32 a[i],a[1-i]=a[1-i],a[i]", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a := [5]i32{1, 4, 0, 0, 0}
		i := n32(0)
		i, a[i] = rv_pair(&i)
		say(out, "032 [5]i32 i,a[i]=rv_pair(&i)", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a := [5]i32{1, 4, 0, 0, 0}
		i := n32(0)
		a[i], a[1 - i] = rv_inc(&i), i
		say(out, "033 [5]i32 a[i],a[1-i]=rv_inc(&i),i", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a := [5]i32{1, 4, 0, 0, 0}
		i := n32(0)
		a[i], a[i] = a[1 - i], a[i] + 5
		say(out, "034 [5]i32 a[i],a[i]=a[1-i],a[i]+5", a[0] * 100 + a[1] * 10 + i)
	}
	{
		a, b := n32(2), n32(5)
		a, b = b, a
		say(out, "035 swap", a * 10 + b)
	}
	{
		a, b, c := n32(2), n32(5), n32(8)
		a, b, c = b, c, a
		say(out, "036 rotate", a * 100 + b * 10 + c)
	}
}

rvcopies :: proc(out: ^Out) {
	{
		a := rv_bag(1)
		b := rv_copy(a)
		rv_modify(&a)
		say(out, "001 record change a", rv_pass(a) * 10000 + rv_pass(b))
	}
	{
		a := rv_bag(1)
		b := rv_copy(a)
		rv_modify(&b)
		say(out, "002 record change b", rv_pass(a) * 10000 + rv_pass(b))
	}
	{
		a := rv_bag(1)
		b: RvBag
		b = rv_copy(a)
		rv_modify(&a)
		say(out, "003 assign change a", rv_pass(a) * 10000 + rv_pass(b))
	}
	{
		a := rv_bag(1)
		b: RvBag
		b = rv_copy(a)
		rv_modify(&b)
		say(out, "004 assign change b", rv_pass(a) * 10000 + rv_pass(b))
	}
	{
		a := rv_bag(1)
		b := rv_bag(a.tag)
		rv_modify(&a)
		say(out, "005 new change a", rv_pass(a) * 10000 + rv_pass(b))
	}
	{
		a := rv_bag(1)
		b := rv_bag(a.tag)
		rv_modify(&b)
		say(out, "006 new change b", rv_pass(a) * 10000 + rv_pass(b))
	}
	{
		a := rv_bag(1)
		b := RvBag{sim.clone(a.nums), a.tag}
		rv_modify(&a)
		say(out, "007 clone change a", rv_pass(a) * 10000 + rv_pass(b))
	}
	{
		a := rv_bag(1)
		b := RvBag{sim.clone(a.nums), a.tag}
		rv_modify(&b)
		say(out, "008 clone change b", rv_pass(a) * 10000 + rv_pass(b))
	}
	{
		a := rv_bag(1)
		b, c := rv_values(a)
		rv_modify(&c)
		rv_modify(&a)
		say(out, "009 two change a", rv_pass(a) * 10000 + rv_pass(b))
	}
	{
		a := rv_bag(1)
		b, c := rv_values(a)
		rv_modify(&c)
		rv_modify(&b)
		say(out, "010 two change b", rv_pass(a) * 10000 + rv_pass(b))
	}
	{
		a := rv_bag(1)
		b := rv_bag(5)
		b.nums = sim.clone(a.nums)
		rv_modify(&a)
		say(out, "011 field change a", rv_pass(a) * 10000 + rv_pass(b))
	}
	{
		a := rv_bag(1)
		b := rv_bag(5)
		b.nums = sim.clone(a.nums)
		rv_modify(&b)
		say(out, "012 field change b", rv_pass(a) * 10000 + rv_pass(b))
	}
	{
		a := rv_bag(1)
		b := rv_copy(rv_copy(a))
		rv_modify(&a)
		say(out, "013 nested change a", rv_pass(a) * 10000 + rv_pass(b))
	}
	{
		a := rv_bag(1)
		b := rv_copy(rv_copy(a))
		rv_modify(&b)
		say(out, "014 nested change b", rv_pass(a) * 10000 + rv_pass(b))
	}
	{
		a := rv_bag(1)
		b := rv_copy(a) if a.tag > 0 else rv_bag(4)
		rv_modify(&a)
		say(out, "015 choice change a", rv_pass(a) * 10000 + rv_pass(b))
	}
	{
		a := rv_bag(1)
		b := rv_copy(a) if a.tag > 0 else rv_bag(4)
		rv_modify(&b)
		say(out, "016 choice change b", rv_pass(a) * 10000 + rv_pass(b))
	}
}

rvmath :: proc(out: ^Out) {
	{
		a, b := i8(80), i8(100)
		say(out, "001 i8 floor mod", a %% b)
	}
	{
		a, b := i16(-29000), i16(-31000)
		say(out, "002 i16 floor mod", a %% b)
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "003 i8 (x*y+z)/y", (x * y + z) / y)
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "004 i8 (x*y-z)%y", (x * y - z) % y)
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "005 i8 (x+y*z)%%y", (x + y * z) %% y)
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "006 i8 (x<<u8(z))>>u8(z-1)", (x << u8(z)) >> u8(z - 1))
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "007 i8 (~x+y)*z", (~x + y) * z)
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "008 i8 (x*x+y)/(z+1)", (x * x + y) / (z + 1))
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "009 i8 (x*y+z)&~(y-z)", (x * y + z) &~ (y - z))
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "010 i8 (x-y*z)~(x*z+y)", (x - y * z) ~ (x * z + y))
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "011 i8 (x*y+z)>>u8(y-z)", (x * y + z) >> u8(y - z))
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "012 i8 (x*y+z) < (x*z-y)", (x * y + z) < (x * z - y))
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "013 i8 max(x*y+z,x*z-y)", max(x * y + z, x * z - y))
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "014 i8 min(x*x+y,x*y+z)", min(x * x + y, x * y + z))
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "015 i8 (x<<u8(y))+(x>>u8(z))", (x << u8(y)) + (x >> u8(z)))
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "016 i8 (x+y*z)*(x-y*z)", (x + y * z) * (x - y * z))
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "017 i8 (x*y+z)%(x-z)", (x * y + z) % (x - z))
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "018 i8 ((x*x*x)~y)%z", ((x * x * x) ~ y) % z)
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "019 i8 to i8", i8(x * y + z) * i8(y) + i8(x - z))
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "020 i8 to i16", i16(x * y + z) * i16(y) + i16(x - z))
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "021 i8 to u8", u8(x * y + z) * u8(y) + u8(x - z))
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "022 i8 to u16", u16(x * y + z) * u16(y) + u16(x - z))
	}
	{
		x := i8(n32(-105))
		y := i8(n32(7))
		z := i8(n32(3))
		say(out, "023 i8 to u32", u32(x * y + z) * u32(y) + u32(x - z))
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "024 i16 (x*y+z)/y", (x * y + z) / y)
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "025 i16 (x*y-z)%y", (x * y - z) % y)
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "026 i16 (x+y*z)%%y", (x + y * z) %% y)
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "027 i16 (x<<u8(z))>>u8(z-1)", (x << u8(z)) >> u8(z - 1))
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "028 i16 (~x+y)*z", (~x + y) * z)
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "029 i16 (x*x+y)/(z+1)", (x * x + y) / (z + 1))
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "030 i16 (x*y+z)&~(y-z)", (x * y + z) &~ (y - z))
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "031 i16 (x-y*z)~(x*z+y)", (x - y * z) ~ (x * z + y))
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "032 i16 (x*y+z)>>u8(y-z)", (x * y + z) >> u8(y - z))
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "033 i16 (x*y+z) < (x*z-y)", (x * y + z) < (x * z - y))
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "034 i16 max(x*y+z,x*z-y)", max(x * y + z, x * z - y))
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "035 i16 min(x*x+y,x*y+z)", min(x * x + y, x * y + z))
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "036 i16 (x<<u8(y))+(x>>u8(z))", (x << u8(y)) + (x >> u8(z)))
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "037 i16 (x+y*z)*(x-y*z)", (x + y * z) * (x - y * z))
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "038 i16 (x*y+z)%(x-z)", (x * y + z) % (x - z))
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "039 i16 ((x*x*x)~y)%z", ((x * x * x) ~ y) % z)
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "040 i16 to i8", i8(x * y + z) * i8(y) + i8(x - z))
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "041 i16 to i16", i16(x * y + z) * i16(y) + i16(x - z))
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "042 i16 to u8", u8(x * y + z) * u8(y) + u8(x - z))
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "043 i16 to u16", u16(x * y + z) * u16(y) + u16(x - z))
	}
	{
		x := i16(n32(-31867))
		y := i16(n32(7))
		z := i16(n32(3))
		say(out, "044 i16 to u32", u32(x * y + z) * u32(y) + u32(x - z))
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "045 u8 (x*y+z)/y", (x * y + z) / y)
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "046 u8 (x*y-z)%y", (x * y - z) % y)
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "047 u8 (x+y*z)%%y", (x + y * z) %% y)
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "048 u8 (x<<u8(z))>>u8(z-1)", (x << u8(z)) >> u8(z - 1))
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "049 u8 (~x+y)*z", (~x + y) * z)
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "050 u8 (x*x+y)/(z+1)", (x * x + y) / (z + 1))
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "051 u8 (x*y+z)&~(y-z)", (x * y + z) &~ (y - z))
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "052 u8 (x-y*z)~(x*z+y)", (x - y * z) ~ (x * z + y))
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "053 u8 (x*y+z)>>u8(y-z)", (x * y + z) >> u8(y - z))
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "054 u8 (x*y+z) < (x*z-y)", (x * y + z) < (x * z - y))
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "055 u8 max(x*y+z,x*z-y)", max(x * y + z, x * z - y))
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "056 u8 min(x*x+y,x*y+z)", min(x * x + y, x * y + z))
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "057 u8 (x<<u8(y))+(x>>u8(z))", (x << u8(y)) + (x >> u8(z)))
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "058 u8 (x+y*z)*(x-y*z)", (x + y * z) * (x - y * z))
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "059 u8 (x*y+z)%(x-z)", (x * y + z) % (x - z))
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "060 u8 ((x*x*x)~y)%z", ((x * x * x) ~ y) % z)
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "061 u8 to i8", i8(x * y + z) * i8(y) + i8(x - z))
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "062 u8 to i16", i16(x * y + z) * i16(y) + i16(x - z))
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "063 u8 to u8", u8(x * y + z) * u8(y) + u8(x - z))
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "064 u8 to u16", u16(x * y + z) * u16(y) + u16(x - z))
	}
	{
		x := u8(n32(221))
		y := u8(n32(7))
		z := u8(n32(3))
		say(out, "065 u8 to u32", u32(x * y + z) * u32(y) + u32(x - z))
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "066 u16 (x*y+z)/y", (x * y + z) / y)
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "067 u16 (x*y-z)%y", (x * y - z) % y)
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "068 u16 (x+y*z)%%y", (x + y * z) %% y)
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "069 u16 (x<<u8(z))>>u8(z-1)", (x << u8(z)) >> u8(z - 1))
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "070 u16 (~x+y)*z", (~x + y) * z)
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "071 u16 (x*x+y)/(z+1)", (x * x + y) / (z + 1))
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "072 u16 (x*y+z)&~(y-z)", (x * y + z) &~ (y - z))
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "073 u16 (x-y*z)~(x*z+y)", (x - y * z) ~ (x * z + y))
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "074 u16 (x*y+z)>>u8(y-z)", (x * y + z) >> u8(y - z))
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "075 u16 (x*y+z) < (x*z-y)", (x * y + z) < (x * z - y))
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "076 u16 max(x*y+z,x*z-y)", max(x * y + z, x * z - y))
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "077 u16 min(x*x+y,x*y+z)", min(x * x + y, x * y + z))
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "078 u16 (x<<u8(y))+(x>>u8(z))", (x << u8(y)) + (x >> u8(z)))
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "079 u16 (x+y*z)*(x-y*z)", (x + y * z) * (x - y * z))
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "080 u16 (x*y+z)%(x-z)", (x * y + z) % (x - z))
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "081 u16 ((x*x*x)~y)%z", ((x * x * x) ~ y) % z)
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "082 u16 to i8", i8(x * y + z) * i8(y) + i8(x - z))
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "083 u16 to i16", i16(x * y + z) * i16(y) + i16(x - z))
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "084 u16 to u8", u8(x * y + z) * u8(y) + u8(x - z))
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "085 u16 to u16", u16(x * y + z) * u16(y) + u16(x - z))
	}
	{
		x := u16(n32(63897))
		y := u16(n32(7))
		z := u16(n32(3))
		say(out, "086 u16 to u32", u32(x * y + z) * u32(y) + u32(x - z))
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "087 u32 (x*y+z)/y", (x * y + z) / y)
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "088 u32 (x*y-z)%y", (x * y - z) % y)
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "089 u32 (x+y*z)%%y", (x + y * z) %% y)
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "090 u32 (x<<u8(z))>>u8(z-1)", (x << u8(z)) >> u8(z - 1))
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "091 u32 (~x+y)*z", (~x + y) * z)
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "092 u32 (x*x+y)/(z+1)", (x * x + y) / (z + 1))
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "093 u32 (x*y+z)&~(y-z)", (x * y + z) &~ (y - z))
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "094 u32 (x-y*z)~(x*z+y)", (x - y * z) ~ (x * z + y))
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "095 u32 (x*y+z)>>u8(y-z)", (x * y + z) >> u8(y - z))
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "096 u32 (x*y+z) < (x*z-y)", (x * y + z) < (x * z - y))
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "097 u32 max(x*y+z,x*z-y)", max(x * y + z, x * z - y))
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "098 u32 min(x*x+y,x*y+z)", min(x * x + y, x * y + z))
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "099 u32 (x<<u8(y))+(x>>u8(z))", (x << u8(y)) + (x >> u8(z)))
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "100 u32 (x+y*z)*(x-y*z)", (x + y * z) * (x - y * z))
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "101 u32 (x*y+z)%(x-z)", (x * y + z) % (x - z))
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "102 u32 ((x*x*x)~y)%z", ((x * x * x) ~ y) % z)
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "103 u32 to i8", i8(x * y + z) * i8(y) + i8(x - z))
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "104 u32 to i16", i16(x * y + z) * i16(y) + i16(x - z))
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "105 u32 to u8", u8(x * y + z) * u8(y) + u8(x - z))
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "106 u32 to u16", u16(x * y + z) * u16(y) + u16(x - z))
	}
	{
		x := u32(n32(-15873))
		y := u32(n32(7))
		z := u32(n32(3))
		say(out, "107 u32 to u32", u32(x * y + z) * u32(y) + u32(x - z))
	}
}

// Arrays in arrays with sides of different lengths, by constants, by variables, in lists and by an enum
Side :: enum {
	Left,
	Right,
	Top,
}

Boards :: struct {
	board:  [2][3]i32,
	deep:   [2][3][4]u8,
	named:  [Side][2]i32,
	points: [4][3][2]f32,
	rows:   [dynamic][3][2]i32,
}

@(rodata)
SHAPE := [2][3]i32{{1, 2, 3}, {4, 5, 6}}
uneven :: proc(out: ^Out) {
	b: Boards
	for i in 0 ..< 2 {
		for j in 0 ..< 3 {
			b.board[i][j] = i32(i * 10 + j)
			for k in 0 ..< 4 do b.deep[i][j][k] = u8(i * 100 + j * 10 + k)
		}
	}
	for &pair, side in b.named {
		for &n, i in pair do n = i32(int(side) * 10 + i)
	}
	for &row, i in b.points {
		for &p, j in row do p = {f32(i), f32(j)}
	}
	append(&b.rows, [3][2]i32{{1, 2}, {3, 4}, {5, 6}})
	b.rows[0][2][1] += b.board[1][2]
	sum := i32(0)
	for row, i in b.board {
		for n, j in row do sum = sum * 3 + n * i32(i + 1) + i32(j) + SHAPE[i][j]
	}
	say(out, "board", sum)
	for row in b.deep {
		for col in row {
			for n in col do sum = sum * 3 + i32(n)
		}
	}
	say(out, "deep", sum)
	for pair in b.named {
		for n in pair do sum = sum * 3 + n
	}
	say(out, "named", sum + b.named[.Top][1])
	say(out, "points", b.points[3][2].x * 10 + b.points[3][2].y)
	say(out, "rows", b.rows[0][2][1] * 10 + b.rows[0][1][0])
	c := b.board
	c[1] = b.board[0]
	c[0][2] = 77
	say(out, "copied", c[1][2] * 1000 + c[0][2] + b.board[0][2])
	say(out, "counts", i32(len(b.deep) * 100 + len(b.deep[0]) * 10 + len(b.deep[0][0])))
	k := i32(1)
	d := [1][2]i32{{3, 7}}
	say(out, "literal", d[0][k] * 10 + d[k - 1][0])
}

// An enum with gaps has places for what's between, too
Gapped :: enum {
	Low  = -2,
	Mid  = 1,
	High = 4,
}

gapped :: proc(out: ^Out) {
	a: #sparse[Gapped]i32
	a[.Low], a[.High] = 5, 9
	a[Gapped(0)] += 3
	at := Gapped(i32(out.lines[0] != "") * 4)
	a[at] *= 2
	n := i32(0)
	for v, g in a do n = n * 7 + v + i32(g)
	say(out, "all", n)
	say(out, "len", i32(len(a)))
	b := #sparse[Gapped]i32 {
		.Low  = 1,
		.Mid  = 2,
		.High = 3,
	}
	c := #sparse[Gapped][2]i32 {
		.Low  = {1, 2},
		.Mid  = {3, 4},
		.High = {5, 6},
	}
	d := b
	d[.Mid] += c[at][1]
	say(out, "literal", b[.Low] * 100 + b[.Mid] * 10 + d[.Mid] + c[.Low][0])
	for &v, g in d {
		if g == .High do v = 50
	}
	say(out, "changed", d[.High] + i32(b == d))
}

// A vector by way of a `using` field, and zeros where nothing else says what they're of
Two_Ints :: [2]i32
Boxed :: struct {
	using at: Two_Ints,
	z:        i32,
}

Outer_Box :: struct {
	using box: Boxed,
	k:         i32,
}

raise_pair :: proc(p: ^Two_Ints) -> i32 {
	p[0] += 5
	return p[0]
}

of_pair :: proc(p: Two_Ints) -> i32 {return p.x * 10 + p.y}
pair_or_number :: proc {
	of_pair,
	of_number,
}

of_number :: proc(n: i32) -> i32 {return -1}
zeros :: proc(out: ^Out) {
	b := Boxed{{1, 2}, 3}
	say(out, "raised", raise_pair(&b))
	say(out, "by value", of_pair(b))
	say(out, "part", b.x)
	say(out, "of a group", pair_or_number(b))
	o := Outer_Box {
		box = b,
	}
	say(out, "deeper", raise_pair(&o) * 1000 + of_pair(o))
	o.y = 7
	say(out, "set", o.y * 10 + o.box.at.y)
	v := Two_Ints{3, 4}
	w := v + Two_Ints{}
	say(out, "add", w.y)
	w = Two_Ints{} - v
	say(out, "sub", w.y)
	w = v * {}
	say(out, "times", w.y)
	w = -Two_Ints{}
	say(out, "neg", w.y)
	say(out, "at", Two_Ints{}[1] + Two_Ints{}.x)
	say(out, "same", v == Two_Ints{})
	f := -[2]f32{}
	say(out, "below zero", 1 / f.x < 0)
	say(out, "three", [3]f32{1, 2, 3} - [3]f32{})
	m: matrix[2, 2]f32 = 1
	m += matrix[2, 2]f32{}
	say(out, "matrix", m[0, 0])
	m = m * matrix[2, 2]f32{}
	say(out, "matrix times", m[0, 0])
	q: quaternion128 = 1
	q += quaternion128{}
	say(out, "quaternion", q.w)
	q = -quaternion128{}
	say(out, "quaternion neg", 1 / q.w < 0)
	say(out, "quaternion same", q == quaternion128{})
	long := [6]i32{0 = 4} + [6]i32{}
	say(out, "array", long[:])
	say(out, "declared pointer", through(&b))
	say(out, "in a group", grouped(Boxed{}))
	place: ^Two_Ints = &o
	place[1] = 8
	say(out, "through it", o.y * 10 + pair_or_place(place))
	// What only looks changes nothing
	name := "a"
	switch name {
	case peek(&name):
		say(out, "looked", 1)
	case:
		say(out, "looked", 0)
	}
	say(out, "looked at", v == peek_at(&v))
	say(out, "looked at both", peek_at(&v) + v == v + peek_at(&v))
	// None, and a zero that's there
	some: Maybe(i32) = i32(5)
	some = {}
	say(out, "emptied", some == nil)
	some = i32{}
	say(out, "zero", some != nil)
	some = Maybe(i32){}
	say(out, "emptied again", some == nil)
	where_: Maybe([2]f32) = [2]f32{}
	say(out, "at zero", where_ != nil)
	where_ = {}
	say(out, "nowhere", where_ == nil)
	say(out, "given", there(nil) * 1000 + there({}) * 100 + there(Boxed{}) * 10 + there())
	say(out, "arrays", there_too([2]u8{}) * 100 + there_too({}) * 10 + there_too())
	say(out, "entities", who_is(sim.Entity{}) * 100 + who_is({}) * 10 + who_is())
	in_it := With_Maybe {
		a = {},
		b = Boxed{},
	}
	say(out, "in a struct", in_it.a == nil && in_it.b != nil)
	in_it = {
		b = {},
	}
	say(out, "in a struct again", in_it.b == nil)
	number := 5
	// A number is what it was
	switch number {
	case raise_number(&number):
		say(out, "switch", 1)
	case:
		say(out, "switch", 0)
	}
	switch v {
	case {3, 4}:
		v.x = 9
		say(out, "changed inside", v.x)
	case:
		say(out, "changed inside", 0)
	}
}

on_pair :: proc(p: ^Two_Ints) -> i32 {return 1}
on_box :: proc(p: ^Boxed) -> i32 {return 2}
pair_or_place :: proc {
	on_pair,
	on_box,
}

through :: proc(b: ^$T) -> i32 {
	p: ^Two_Ints = b
	return pair_or_place(p) * 10 + pair_or_place(b)
}

near :: proc(p: Two_Ints, n: i32) -> i32 {return 1}
far_off :: proc(p: Boxed, n: Two_Ints) -> i32 {return 2}
near_or_far :: proc {
	near,
	far_off,
}

grouped :: proc(b: $T) -> i32 {return near_or_far(b, 3)}
peek :: proc(v: ^string) -> string {return v^}
peek_at :: proc(v: ^Two_Ints) -> Two_Ints {return {v.x, v[1]}}
With_Maybe :: struct {
	a, b: Maybe(Boxed),
}

there :: proc(v: Maybe(Boxed) = {}) -> i32 {return 1 if v != nil else 2}
there_too :: proc(v: Maybe([2]u8) = [2]u8{}) -> i32 {return 1 if v != nil else 2}
who_is :: proc(v: Maybe(sim.Entity) = sim.Entity{}) -> i32 {return 1 if v != nil else 2}
raise_number :: proc(n: ^int) -> int {
	n^ += 1
	return n^
}
