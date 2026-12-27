// Writes frontend/cheetah/sim/math_generated.odin and frontend/native/math_generated.c: Cheetah's math under Odin names. And
// tests/games/maths/sim/generated.odin, which calls each of them.
//
// A match runs these as Cheetah's own functions. Native Odin (a view, a test, a tool) calls the very same C, compiled from
// the installed SDK's headers into native/, so a helper that both sides use gives the same bits on both.
//
//	odin run frontend/tools/gen_math -- .
package gen_math

import "core:fmt"
import "core:os"
import "core:strings"

Func :: struct {
	odin, purr, c, params: string, // `params`: the names, "a b"
	kinds: string, // Which versions: f = f32 and its vectors, d = f64 and its vectors, i, l
	doc:   string,
}

COMPONENTWISE := []Func{
	{"abs", "Abs", "abs", "x", "fdil", "The size of a number."},
	{"sign", "Sign", "sign", "x", "fdil", "-1, 0 or 1."},
	{"min", "Min", "min", "a b", "fdil", "The smaller. If one is NaN, the other."},
	{"max", "Max", "max", "a b", "fdil", "The larger. If one is NaN, the other."},
	{"clamp", "Clamp", "clamp", "x low high", "fdil", "`x` kept between `low` and `high`. NaN gives `low`."},
	{"floor", "Floor", "floor", "x", "fd", ""},
	{"ceil", "Ceil", "ceil", "x", "fd", ""},
	{"round", "Round", "round", "x", "fd", "To the nearest whole number, halves to the even one."},
	{"trunc", "Trunc", "trunc", "x", "fd", ""},
	{"frac", "Frac", "frac", "x", "fd", "x - floor(x)"},
	{"sqrt", "Sqrt", "sqrt", "x", "fd", ""},
	{"rsqrt", "Rsqrt", "rsqrt", "x", "fd", "1 / sqrt(x)"},
	{"saturate", "Saturate", "saturate", "x", "fd", "`x` kept between 0 and 1."},
	{"radians", "Radians", "radians", "x", "fd", "Degrees to radians."},
	{"degrees", "Degrees", "degrees", "x", "fd", "Radians to degrees."},
	{"sin", "Sin", "sin", "x", "fd", ""},
	{"cos", "Cos", "cos", "x", "fd", ""},
	{"tan", "Tan", "tan", "x", "fd", ""},
	{"asin", "Asin", "asin", "x", "fd", ""},
	{"acos", "Acos", "acos", "x", "fd", ""},
	{"atan", "Atan", "atan", "x", "fd", ""},
	{"atan2", "Atan2", "atan2", "y x", "fd", "The angle of the point (x, y). `y` comes first."},
	{"exp", "Exp", "exp", "x", "fd", ""},
	{"exp2", "Exp2", "exp2", "x", "fd", ""},
	{"log", "Log", "log", "x", "fd", "The natural logarithm."},
	{"log2", "Log2", "log2", "x", "fd", ""},
	{"log10", "Log10", "log10", "x", "fd", ""},
	{"pow", "Pow", "pow", "x y", "fd", ""},
	{"step", "Step", "step", "edge x", "fd", "1 where x >= edge, else 0."},
	{"lerp", "Lerp", "lerp", "a b t", "fd", "a + (b - a) * t"},
	{"unlerp", "Unlerp", "unlerp", "a b x", "fd", "The t for which lerp(a, b, t) gives x."},
	{"smooth_step", "SmoothStep", "smoothstep", "a b x", "fd", ""},
}

// Of vectors. The kinds are the results': s one number, v the same vector
VECTOR := []Func{
	{"dot", "Dot", "dot", "a b", "s", ""},
	{"length", "Length", "length", "v", "s", ""},
	{"length_sq", "LengthSq", "lengthsq", "v", "s", "The length squared, which is cheaper to compare."},
	{"distance", "Distance", "distance", "a b", "s", ""},
	{"distance_sq", "DistanceSq", "distancesq", "a b", "s", ""},
	{"normalize", "Normalize", "normalize", "v", "v", "The same direction at length 1. Zero when it is too short to have one."},
	{"reflect", "Reflect", "reflect", "direction normal", "v", ""},
	{"csum", "Csum", "csum", "v", "s", "All its numbers added."},
	{"cmin", "Cmin", "cmin", "v", "s", "The smallest of its numbers."},
	{"cmax", "Cmax", "cmax", "v", "s", "The largest of its numbers."},
}

// Written out one by one: "c_name|odin_group|purr|result|name:type, ..."
FIXED := []string{
	"cross_f3|cross|Math.Cross|[3]f32|a:[3]f32,b:[3]f32", "cross_d3|cross|Math.Cross|[3]f64|a:[3]f64,b:[3]f64",
	"asint_f|as_int|Math.AsInt|i32|x:f32", "asint_f2|as_int|Math.AsInt|[2]i32|x:[2]f32", "asint_f3|as_int|Math.AsInt|[3]i32|x:[3]f32", "asint_f4|as_int|Math.AsInt|[4]i32|x:[4]f32",
	"asfloat_i|as_float|Math.AsFloat|f32|x:i32", "asfloat_i2|as_float|Math.AsFloat|[2]f32|x:[2]i32", "asfloat_i3|as_float|Math.AsFloat|[3]f32|x:[3]i32", "asfloat_i4|as_float|Math.AsFloat|[4]f32|x:[4]i32",
	"hash_i|hash|Math.Hash|i32|x:i32", "hash_i2|hash|Math.Hash|i32|x:[2]i32", "hash_i3|hash|Math.Hash|i32|x:[3]i32", "hash_i4|hash|Math.Hash|i32|x:[4]i32",
	"hash_l|hash|Math.Hash|i32|x:i64",
	"hash_f|hash|Math.Hash|i32|x:f32", "hash_f2|hash|Math.Hash|i32|x:[2]f32", "hash_f3|hash|Math.Hash|i32|x:[3]f32", "hash_f4|hash|Math.Hash|i32|x:[4]f32",
	"hash_d|hash|Math.Hash|i32|x:f64", "hash_d2|hash|Math.Hash|i32|x:[2]f64", "hash_d3|hash|Math.Hash|i32|x:[3]f64", "hash_d4|hash|Math.Hash|i32|x:[4]f64",
	"perlin_f2|perlin|Math.Perlin|f32|at:[2]f32,seed:i32=0", "perlin_f3|perlin|Math.Perlin|f32|at:[3]f32,seed:i32=0",
	"simplex_f2|simplex|Math.Simplex|f32|at:[2]f32,seed:i32=0", "simplex_f3|simplex|Math.Simplex|f32|at:[3]f32,seed:i32=0",
	"cellular_f2|cellular|Math.Cellular|[2]f32|at:[2]f32,seed:i32=0", "cellular_f3|cellular|Math.Cellular|[2]f32|at:[3]f32,seed:i32=0",
	"ease_in_f|ease_in|Math.EaseIn|f32|t:f32", "ease_out_f|ease_out|Math.EaseOut|f32|t:f32", "ease_in_out_f|ease_in_out|Math.EaseInOut|f32|t:f32",
	"ease_in_back_f|ease_in_back|Math.EaseInBack|f32|t:f32", "ease_out_back_f|ease_out_back|Math.EaseOutBack|f32|t:f32",
	"movetowards_f|move_towards|Math.MoveTowards|f32|current:f32,target:f32,step:f32", "movetowards_f2|move_towards|Math.MoveTowards|[2]f32|current:[2]f32,target:[2]f32,step:f32", "movetowards_f3|move_towards|Math.MoveTowards|[3]f32|current:[3]f32,target:[3]f32,step:f32",
	"damp_f|damp|Math.Damp|f32|current:f32,target:f32,rate:f32,dt:f32", "damp_f2|damp|Math.Damp|[2]f32|current:[2]f32,target:[2]f32,rate:f32,dt:f32", "damp_f3|damp|Math.Damp|[3]f32|current:[3]f32,target:[3]f32,rate:f32,dt:f32",
	"deltaangle_f|delta_angle|Math.DeltaAngle|f32|from:f32,to:f32", "wrapangle_f|wrap_angle|Math.WrapAngle|f32|angle:f32",
	"movetowardsangle_f|move_towards_angle|Math.MoveTowardsAngle|f32|current:f32,target:f32,step:f32",
	"dot_q|dot|Math.Dot|f32|a:quaternion128,b:quaternion128", "normalize_q|normalize|Math.Normalize|quaternion128|q:quaternion128",
	"mul_q|mul|Math.Mul|quaternion128|a:quaternion128,b:quaternion128", "rotate_q|rotate|Math.Rotate|[3]f32|rotation:quaternion128,v:[3]f32",
	"inverse_q|inverse|Math.Inverse|quaternion128|q:quaternion128", "conjugate_q|conjugate|Math.Conjugate|quaternion128|q:quaternion128",
	"slerp_q|slerp|Math.Slerp|quaternion128|a:quaternion128,b:quaternion128,t:f32", "nlerp_q|nlerp|Math.Nlerp|quaternion128|a:quaternion128,b:quaternion128,t:f32",
	"forward_q|forward|Math.Forward|[3]f32|q:quaternion128", "up_q|up|Math.Up|[3]f32|q:quaternion128", "right_q|right|Math.Right|[3]f32|q:quaternion128",
	"angle_q|angle|Math.Angle|f32|a:quaternion128,b:quaternion128",
	"axisangle_q|axis_angle|quaternion.AxisAngle|quaternion128|axis:[3]f32,angle:f32", "euler_q|euler|quaternion.Euler|quaternion128|radians:[3]f32",
	"lookrotation_q|look_rotation|quaternion.LookRotation|quaternion128|forward:[3]f32,up:[3]f32", "fromto_q|from_to_rotation|quaternion.FromToRotation|quaternion128|from:[3]f32,to:[3]f32",
	"mul_f2x2|mul|Math.Mul|matrix[2,2]f32|a:matrix[2,2]f32,b:matrix[2,2]f32", "mul_f3x3|mul|Math.Mul|matrix[3,3]f32|a:matrix[3,3]f32,b:matrix[3,3]f32", "mul_f4x4|mul|Math.Mul|matrix[4,4]f32|a:matrix[4,4]f32,b:matrix[4,4]f32",
	"mul_f2x2_f2|mul|Math.Mul|[2]f32|m:matrix[2,2]f32,v:[2]f32", "mul_f3x3_f3|mul|Math.Mul|[3]f32|m:matrix[3,3]f32,v:[3]f32", "mul_f4x4_f4|mul|Math.Mul|[4]f32|m:matrix[4,4]f32,v:[4]f32",
	"transpose_f2x2|transpose|Math.Transpose|matrix[2,2]f32|m:matrix[2,2]f32", "transpose_f3x3|transpose|Math.Transpose|matrix[3,3]f32|m:matrix[3,3]f32", "transpose_f4x4|transpose|Math.Transpose|matrix[4,4]f32|m:matrix[4,4]f32",
	"inverse_f2x2|inverse|Math.Inverse|matrix[2,2]f32|m:matrix[2,2]f32", "inverse_f3x3|inverse|Math.Inverse|matrix[3,3]f32|m:matrix[3,3]f32", "inverse_f4x4|inverse|Math.Inverse|matrix[4,4]f32|m:matrix[4,4]f32",
	"determinant_f2x2|determinant|Math.Determinant|f32|m:matrix[2,2]f32", "determinant_f3x3|determinant|Math.Determinant|f32|m:matrix[3,3]f32", "determinant_f4x4|determinant|Math.Determinant|f32|m:matrix[4,4]f32",
	"transform_f4x4|transform_point|Math.Transform|[3]f32|m:matrix[4,4]f32,point:[3]f32", "rotate_f4x4|rotate|Math.Rotate|[3]f32|m:matrix[4,4]f32,v:[3]f32",
	"trs_f4x4|trs|float4x4.TRS|matrix[4,4]f32|translation:[3]f32,rotation:quaternion128,scale:[3]f32", "translate_f4x4|translate|float4x4.Translate|matrix[4,4]f32|translation:[3]f32", "scaling_f4x4|scaling|float4x4.Scale|matrix[4,4]f32|scale:[3]f32",
	"perspectivefov_f4x4|perspective_fov|float4x4.PerspectiveFov|matrix[4,4]f32|vertical_fov:f32,aspect:f32,near:f32,far:f32", "ortho_f4x4|ortho|float4x4.Ortho|matrix[4,4]f32|width:f32,height:f32,near:f32,far:f32",
	"mul_d2x2|mul|Math.Mul|matrix[2,2]f64|a:matrix[2,2]f64,b:matrix[2,2]f64", "mul_d3x3|mul|Math.Mul|matrix[3,3]f64|a:matrix[3,3]f64,b:matrix[3,3]f64", "mul_d4x4|mul|Math.Mul|matrix[4,4]f64|a:matrix[4,4]f64,b:matrix[4,4]f64",
	"mul_d2x2_d2|mul|Math.Mul|[2]f64|m:matrix[2,2]f64,v:[2]f64", "mul_d3x3_d3|mul|Math.Mul|[3]f64|m:matrix[3,3]f64,v:[3]f64", "mul_d4x4_d4|mul|Math.Mul|[4]f64|m:matrix[4,4]f64,v:[4]f64",
	"transpose_d4x4|transpose|Math.Transpose|matrix[4,4]f64|m:matrix[4,4]f64", "inverse_d4x4|inverse|Math.Inverse|matrix[4,4]f64|m:matrix[4,4]f64", "determinant_d4x4|determinant|Math.Determinant|f64|m:matrix[4,4]f64",
}

groups: map[string][dynamic]string
order: [dynamic]string
docs: map[string]string
odin, c, tests: strings.Builder

ctype :: proc(t: string) -> string {
	switch t {
	case "f32": return "float"
	case "f64": return "double"
	case "i32": return "int32_t"
	case "i64": return "int64_t"
	case "quaternion128": return "purr_quaternion"
	}
	base := "float" if strings.has_suffix(t, "f32") else "double" if strings.has_suffix(t, "f64") else "int"
	if t[0] == '[' do return fmt.tprintf("purr_%s%c", base, t[1])
	return fmt.tprintf("purr_%s%cx%c", base, t[7], t[9]) // matrix[4,4]f32
}

add :: proc(c_name, group, purr, result: string, names, types: []string, defaults: []string = nil, doc := "") {
	name := fmt.tprintf("%s_%s", group, c_name[strings.last_index_byte(c_name, '_') + 1:])
	// Two of one group can end alike (mul_f4x4_f4 and mul_f4x4): the whole of what follows the function's own name
	if strings.has_prefix(c_name, "mul_") do name = fmt.tprintf("mul_%s", c_name[4:])
	if group not_in groups {
		groups[strings.clone(group)] = {}
		append(&order, strings.clone(group))
		docs[strings.clone(group)] = doc
	}
	append(&groups[group], strings.clone(name))

	fmt.sbprintf(&odin, "@(purr=\"%s(", purr)
	for _, i in names do fmt.sbprintf(&odin, "%s{{%d}}", ", " if i > 0 else "", i)
	fmt.sbprintf(&odin, ")\")\n%s :: proc \"contextless\" (", name)
	for n, i in names do fmt.sbprintf(&odin, "%s%s: %s%s", ", " if i > 0 else "", n, types[i], fmt.tprintf(" = %s", defaults[i]) if defaults != nil && defaults[i] != "" else "")
	fmt.sbprintf(&odin, ") -> (result: %s) {{ ", result)
	for n in names do fmt.sbprintf(&odin, "%s := %s; ", n, n)
	fmt.sbprintf(&odin, "cheetah_%s(", c_name)
	for n in names do fmt.sbprintf(&odin, "&%s, ", n)
	fmt.sbprintf(&odin, "&result); return }\n")

	fmt.sbprintf(&tests, "\tcase %d: say(out, \"%s\"); for i in i32(0) ..< TIMES {{ r := sim.%s(", tested, name, group)
	for _, i in names do fmt.sbprintf(&tests, "%s%s(i, %d)", ", " if i > 0 else "", value_of(types[i]), i)
	fmt.sbprintf(&tests, "); fold(out, r) }\n")
	tested += 1

	fmt.sbprintf(&c, "void cheetah_%s(", c_name)
	for n, i in names do fmt.sbprintf(&c, "const %s *%s_, ", ctype(types[i]), n)
	fmt.sbprintf(&c, "%s *result_) {{ *result_ = purr_%s(", ctype(result), c_name)
	for n, i in names do fmt.sbprintf(&c, "%s*%s_", ", " if i > 0 else "", n)
	fmt.sbprintf(&c, "); }\n")
	append(&foreigns, fmt.aprintf("\tcheetah_%s :: proc(%s, result: rawptr) ---", c_name, strings.join(names, ", ")))
}
foreigns: [dynamic]string
tested: int

// What makes a value of the type in the test: `a_f32`, `a_f32_3`, `a_f32_4x4`
value_of :: proc(t: string) -> string {
	if t[0] == '[' do return fmt.tprintf("a_%s_%c", t[3:], t[1])
	if strings.has_prefix(t, "matrix") do return fmt.tprintf("a_%s_%cx%c", t[len(t) - 3:], t[7], t[9])
	return fmt.tprintf("a_%s", t)
}

main :: proc() {
	root := os.args[1] if len(os.args) > 1 else "."
	fmt.sbprint(&c, "// Generated by tools/gen_math. Cheetah's math for native Odin.\n#include \"purr/math.h\"\n\n")
	Shape :: struct { suffix, type: string }
	for f in COMPONENTWISE {
		names := strings.fields(f.params)
		for k in f.kinds {
			shapes: []Shape
			switch k {
			case 'f': shapes = {{"f", "f32"}, {"f2", "[2]f32"}, {"f3", "[3]f32"}, {"f4", "[4]f32"}}
			case 'd': shapes = {{"d", "f64"}, {"d2", "[2]f64"}, {"d3", "[3]f64"}, {"d4", "[4]f64"}}
			case 'i': shapes = {{"i", "i32"}, {"i2", "[2]i32"}, {"i3", "[3]i32"}, {"i4", "[4]i32"}}
			case 'l': shapes = {{"l", "i64"}}
			}
			for s in shapes {
				types := make([]string, len(names))
				for &t in types do t = s.type
				add(fmt.tprintf("%s_%s", f.c, s.suffix), f.odin, fmt.tprintf("Math.%s", f.purr), s.type, names, types, doc = f.doc)
			}
		}
	}
	for f in VECTOR {
		names := strings.fields(f.params)
		for base in ([]string{"f32", "f64"}) do for n in '2' ..= '4' {
			t := fmt.tprintf("[%c]%s", n, base)
			types := make([]string, len(names))
			for &x in types do x = t
			add(fmt.tprintf("%s_%c%c", f.c, base[0] if base == "f32" else 'd', n), f.odin, fmt.tprintf("Math.%s", f.purr), t if f.kinds == "v" else base, names, types, doc = f.doc)
		}
	}
	for line in FIXED {
		part := strings.split(line, "|")
		names, types, defaults: [dynamic]string
		// Matrices have commas of their own
		rest := part[4]
		for rest != "" {
			depth, end := 0, len(rest)
			for r, i in rest {
				if r == '[' do depth += 1
				if r == ']' do depth -= 1
				if r == ',' && depth == 0 { end = i; break }
			}
			one := rest[:end]
			rest = rest[min(end + 1, len(rest)):]
			colon := strings.index_byte(one, ':')
			equals := strings.index_byte(one, '=')
			append(&names, one[:colon])
			append(&types, one[colon + 1:equals if equals >= 0 else len(one)])
			append(&defaults, one[equals + 1:] if equals >= 0 else "")
		}
		add(part[0], part[1], part[2], part[3], names[:], types[:], defaults[:])
	}

	out: strings.Builder
	fmt.sbprint(&out, "// Generated by tools/gen_math from Cheetah's own signatures. Edit that instead.\npackage sim\n\n")
	objects := []string{"cheetah_native", "__cos", "__rem_pio2", "__rem_pio2_large", "__sin", "__tan", "acos", "asin", "atan", "atan2", "cos", "exp", "exp2", "log", "log10", "log2", "pow", "scalbn", "sin", "tan"}
	fmt.sbprint(&out, "foreign import native {")
	for o, k in objects do fmt.sbprintf(&out, "%s\"../../../.build/native/%s.o\"", ", " if k > 0 else "", o)
	fmt.sbprint(&out, "}\n\n")
	fmt.sbprint(&out, "@(private, default_calling_convention=\"c\")\nforeign native {\n")
	for f in foreigns do fmt.sbprintln(&out, f)
	fmt.sbprint(&out, "}\n\n")
	for g in order {
		if docs[g] != "" do fmt.sbprintf(&out, "// %s\n", docs[g])
		fmt.sbprintf(&out, "%s :: proc{{%s}}\n", g, strings.join(groups[g][:], ", "))
	}
	fmt.sbprint(&out, "\n", strings.to_string(odin))
	_ = os.write_entire_file(fmt.tprintf("%s/frontend/cheetah/sim/math_generated.odin", root), transmute([]byte)strings.to_string(out))
	_ = os.write_entire_file(fmt.tprintf("%s/frontend/native/math_generated.c", root), transmute([]byte)strings.to_string(c))
	_ = os.write_entire_file(fmt.tprintf("%s/tests/games/maths/sim/generated.odin", root), transmute([]byte)fmt.tprintf("// Generated by tools/gen_math. Each of Cheetah's functions with a value of each of its types; main.odin says which.\npackage maths\n\nimport \"cheetah:sim\"\n\nCASES :: %d\n\none :: proc(out: ^Out, number: i32) {{\n\tswitch number {{\n%s\t}}\n}}\n", tested, strings.to_string(tests)))
	fmt.println(len(foreigns), "functions in", len(order), "groups")
}
