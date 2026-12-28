// Cheetah's math: the same bits in a match, in native Odin and on every machine. The attribute says what a match calls.
// Native Odin calls the same C, which native.odin has.
package sim

// The size of a number.
abs :: proc {
	abs_f,
	abs_f2,
	abs_f3,
	abs_f4,
	abs_d,
	abs_d2,
	abs_d3,
	abs_d4,
	abs_i,
	abs_i2,
	abs_i3,
	abs_i4,
	abs_l,
}

// -1, 0 or 1.
sign :: proc {
	sign_f,
	sign_f2,
	sign_f3,
	sign_f4,
	sign_d,
	sign_d2,
	sign_d3,
	sign_d4,
	sign_i,
	sign_i2,
	sign_i3,
	sign_i4,
	sign_l,
}

// The smaller. If one is NaN, the other.
min :: proc {
	min_f,
	min_f2,
	min_f3,
	min_f4,
	min_d,
	min_d2,
	min_d3,
	min_d4,
	min_i,
	min_i2,
	min_i3,
	min_i4,
	min_l,
}

// The larger. If one is NaN, the other.
max :: proc {
	max_f,
	max_f2,
	max_f3,
	max_f4,
	max_d,
	max_d2,
	max_d3,
	max_d4,
	max_i,
	max_i2,
	max_i3,
	max_i4,
	max_l,
}

// `x` kept between `low` and `high`. NaN gives `low`.
clamp :: proc {
	clamp_f,
	clamp_f2,
	clamp_f3,
	clamp_f4,
	clamp_d,
	clamp_d2,
	clamp_d3,
	clamp_d4,
	clamp_i,
	clamp_i2,
	clamp_i3,
	clamp_i4,
	clamp_l,
}

floor :: proc {
	floor_f,
	floor_f2,
	floor_f3,
	floor_f4,
	floor_d,
	floor_d2,
	floor_d3,
	floor_d4,
}

ceil :: proc {
	ceil_f,
	ceil_f2,
	ceil_f3,
	ceil_f4,
	ceil_d,
	ceil_d2,
	ceil_d3,
	ceil_d4,
}

// To the nearest whole number, halves to the even one.
round :: proc {
	round_f,
	round_f2,
	round_f3,
	round_f4,
	round_d,
	round_d2,
	round_d3,
	round_d4,
}

trunc :: proc {
	trunc_f,
	trunc_f2,
	trunc_f3,
	trunc_f4,
	trunc_d,
	trunc_d2,
	trunc_d3,
	trunc_d4,
}

// x - floor(x)
frac :: proc {
	frac_f,
	frac_f2,
	frac_f3,
	frac_f4,
	frac_d,
	frac_d2,
	frac_d3,
	frac_d4,
}

sqrt :: proc {
	sqrt_f,
	sqrt_f2,
	sqrt_f3,
	sqrt_f4,
	sqrt_d,
	sqrt_d2,
	sqrt_d3,
	sqrt_d4,
}

// 1 / sqrt(x)
rsqrt :: proc {
	rsqrt_f,
	rsqrt_f2,
	rsqrt_f3,
	rsqrt_f4,
	rsqrt_d,
	rsqrt_d2,
	rsqrt_d3,
	rsqrt_d4,
}

// `x` kept between 0 and 1.
saturate :: proc {
	saturate_f,
	saturate_f2,
	saturate_f3,
	saturate_f4,
	saturate_d,
	saturate_d2,
	saturate_d3,
	saturate_d4,
}

// Degrees to radians.
radians :: proc {
	radians_f,
	radians_f2,
	radians_f3,
	radians_f4,
	radians_d,
	radians_d2,
	radians_d3,
	radians_d4,
}

// Radians to degrees.
degrees :: proc {
	degrees_f,
	degrees_f2,
	degrees_f3,
	degrees_f4,
	degrees_d,
	degrees_d2,
	degrees_d3,
	degrees_d4,
}

sin :: proc {
	sin_f,
	sin_f2,
	sin_f3,
	sin_f4,
	sin_d,
	sin_d2,
	sin_d3,
	sin_d4,
}

cos :: proc {
	cos_f,
	cos_f2,
	cos_f3,
	cos_f4,
	cos_d,
	cos_d2,
	cos_d3,
	cos_d4,
}

tan :: proc {
	tan_f,
	tan_f2,
	tan_f3,
	tan_f4,
	tan_d,
	tan_d2,
	tan_d3,
	tan_d4,
}

asin :: proc {
	asin_f,
	asin_f2,
	asin_f3,
	asin_f4,
	asin_d,
	asin_d2,
	asin_d3,
	asin_d4,
}

acos :: proc {
	acos_f,
	acos_f2,
	acos_f3,
	acos_f4,
	acos_d,
	acos_d2,
	acos_d3,
	acos_d4,
}

atan :: proc {
	atan_f,
	atan_f2,
	atan_f3,
	atan_f4,
	atan_d,
	atan_d2,
	atan_d3,
	atan_d4,
}

// The angle of the point (x, y). `y` comes first.
atan2 :: proc {
	atan2_f,
	atan2_f2,
	atan2_f3,
	atan2_f4,
	atan2_d,
	atan2_d2,
	atan2_d3,
	atan2_d4,
}

exp :: proc {
	exp_f,
	exp_f2,
	exp_f3,
	exp_f4,
	exp_d,
	exp_d2,
	exp_d3,
	exp_d4,
}

exp2 :: proc {
	exp2_f,
	exp2_f2,
	exp2_f3,
	exp2_f4,
	exp2_d,
	exp2_d2,
	exp2_d3,
	exp2_d4,
}

// The natural logarithm.
log :: proc {
	log_f,
	log_f2,
	log_f3,
	log_f4,
	log_d,
	log_d2,
	log_d3,
	log_d4,
}

log2 :: proc {
	log2_f,
	log2_f2,
	log2_f3,
	log2_f4,
	log2_d,
	log2_d2,
	log2_d3,
	log2_d4,
}

log10 :: proc {
	log10_f,
	log10_f2,
	log10_f3,
	log10_f4,
	log10_d,
	log10_d2,
	log10_d3,
	log10_d4,
}

pow :: proc {
	pow_f,
	pow_f2,
	pow_f3,
	pow_f4,
	pow_d,
	pow_d2,
	pow_d3,
	pow_d4,
}

// 1 where x >= edge, else 0.
step :: proc {
	step_f,
	step_f2,
	step_f3,
	step_f4,
	step_d,
	step_d2,
	step_d3,
	step_d4,
}

// a + (b - a) * t
lerp :: proc {
	lerp_f,
	lerp_f2,
	lerp_f3,
	lerp_f4,
	lerp_d,
	lerp_d2,
	lerp_d3,
	lerp_d4,
}

// The t for which lerp(a, b, t) gives x.
unlerp :: proc {
	unlerp_f,
	unlerp_f2,
	unlerp_f3,
	unlerp_f4,
	unlerp_d,
	unlerp_d2,
	unlerp_d3,
	unlerp_d4,
}

smooth_step :: proc {
	smooth_step_f,
	smooth_step_f2,
	smooth_step_f3,
	smooth_step_f4,
	smooth_step_d,
	smooth_step_d2,
	smooth_step_d3,
	smooth_step_d4,
}

dot :: proc {
	dot_f2,
	dot_f3,
	dot_f4,
	dot_d2,
	dot_d3,
	dot_d4,
	dot_q,
}

length :: proc {
	length_f2,
	length_f3,
	length_f4,
	length_d2,
	length_d3,
	length_d4,
}

// The length squared, which is cheaper to compare.
length_sq :: proc {
	length_sq_f2,
	length_sq_f3,
	length_sq_f4,
	length_sq_d2,
	length_sq_d3,
	length_sq_d4,
}

distance :: proc {
	distance_f2,
	distance_f3,
	distance_f4,
	distance_d2,
	distance_d3,
	distance_d4,
}

distance_sq :: proc {
	distance_sq_f2,
	distance_sq_f3,
	distance_sq_f4,
	distance_sq_d2,
	distance_sq_d3,
	distance_sq_d4,
}

// The same direction at length 1. Zero when it is too short to have one.
normalize :: proc {
	normalize_f2,
	normalize_f3,
	normalize_f4,
	normalize_d2,
	normalize_d3,
	normalize_d4,
	normalize_q,
}

reflect :: proc {
	reflect_f2,
	reflect_f3,
	reflect_f4,
	reflect_d2,
	reflect_d3,
	reflect_d4,
}

// All its numbers added.
csum :: proc {
	csum_f2,
	csum_f3,
	csum_f4,
	csum_d2,
	csum_d3,
	csum_d4,
}

// The smallest of its numbers.
cmin :: proc {
	cmin_f2,
	cmin_f3,
	cmin_f4,
	cmin_d2,
	cmin_d3,
	cmin_d4,
}

// The largest of its numbers.
cmax :: proc {
	cmax_f2,
	cmax_f3,
	cmax_f4,
	cmax_d2,
	cmax_d3,
	cmax_d4,
}

cross :: proc {
	cross_f3,
	cross_d3,
}

as_int :: proc {
	as_int_f,
	as_int_f2,
	as_int_f3,
	as_int_f4,
}

as_float :: proc {
	as_float_i,
	as_float_i2,
	as_float_i3,
	as_float_i4,
}

hash :: proc {
	hash_i,
	hash_i2,
	hash_i3,
	hash_i4,
	hash_l,
	hash_f,
	hash_f2,
	hash_f3,
	hash_f4,
	hash_d,
	hash_d2,
	hash_d3,
	hash_d4,
}

perlin :: proc {
	perlin_f2,
	perlin_f3,
}

simplex :: proc {
	simplex_f2,
	simplex_f3,
}

cellular :: proc {
	cellular_f2,
	cellular_f3,
}

ease_in :: proc {
	ease_in_f,
}

ease_out :: proc {
	ease_out_f,
}

ease_in_out :: proc {
	ease_in_out_f,
}

ease_in_back :: proc {
	ease_in_back_f,
}

ease_out_back :: proc {
	ease_out_back_f,
}

move_towards :: proc {
	move_towards_f,
	move_towards_f2,
	move_towards_f3,
}

damp :: proc {
	damp_f,
	damp_f2,
	damp_f3,
}

delta_angle :: proc {
	delta_angle_f,
}

wrap_angle :: proc {
	wrap_angle_f,
}

move_towards_angle :: proc {
	move_towards_angle_f,
}

mul :: proc {
	mul_q,
	mul_f2x2,
	mul_f3x3,
	mul_f4x4,
	mul_f2x2_f2,
	mul_f3x3_f3,
	mul_f4x4_f4,
	mul_d2x2,
	mul_d3x3,
	mul_d4x4,
	mul_d2x2_d2,
	mul_d3x3_d3,
	mul_d4x4_d4,
}

rotate :: proc {
	rotate_q,
	rotate_f4x4,
}

inverse :: proc {
	inverse_q,
	inverse_f2x2,
	inverse_f3x3,
	inverse_f4x4,
	inverse_d4x4,
}

conjugate :: proc {
	conjugate_q,
}

slerp :: proc {
	slerp_q,
}

nlerp :: proc {
	nlerp_q,
}

forward :: proc {
	forward_q,
}

up :: proc {
	up_q,
}

right :: proc {
	right_q,
}

angle :: proc {
	angle_q,
}

axis_angle :: proc {
	axis_angle_q,
}

euler :: proc {
	euler_q,
}

look_rotation :: proc {
	look_rotation_q,
}

from_to_rotation :: proc {
	from_to_rotation_q,
}

transpose :: proc {
	transpose_f2x2,
	transpose_f3x3,
	transpose_f4x4,
	transpose_d4x4,
}

determinant :: proc {
	determinant_f2x2,
	determinant_f3x3,
	determinant_f4x4,
	determinant_d4x4,
}

transform_point :: proc {
	transform_point_f4x4,
}

trs :: proc {
	trs_f4x4,
}

translate :: proc {
	translate_f4x4,
}

scaling :: proc {
	scaling_f4x4,
}

perspective_fov :: proc {
	perspective_fov_f4x4,
}

ortho :: proc {
	ortho_f4x4,
}

@(purr = "Math.Abs({0})")
abs_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_abs_f(&x, &result)
	return
}

@(purr = "Math.Abs({0})")
abs_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_abs_f2(&x, &result)
	return
}

@(purr = "Math.Abs({0})")
abs_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_abs_f3(&x, &result)
	return
}

@(purr = "Math.Abs({0})")
abs_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_abs_f4(&x, &result)
	return
}

@(purr = "Math.Abs({0})")
abs_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_abs_d(&x, &result)
	return
}

@(purr = "Math.Abs({0})")
abs_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_abs_d2(&x, &result)
	return
}

@(purr = "Math.Abs({0})")
abs_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_abs_d3(&x, &result)
	return
}

@(purr = "Math.Abs({0})")
abs_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_abs_d4(&x, &result)
	return
}

@(purr = "Math.Abs({0})")
abs_i :: proc "contextless" (x: i32) -> (result: i32) {
	x := x
	cheetah_abs_i(&x, &result)
	return
}

@(purr = "Math.Abs({0})")
abs_i2 :: proc "contextless" (x: [2]i32) -> (result: [2]i32) {
	x := x
	cheetah_abs_i2(&x, &result)
	return
}

@(purr = "Math.Abs({0})")
abs_i3 :: proc "contextless" (x: [3]i32) -> (result: [3]i32) {
	x := x
	cheetah_abs_i3(&x, &result)
	return
}

@(purr = "Math.Abs({0})")
abs_i4 :: proc "contextless" (x: [4]i32) -> (result: [4]i32) {
	x := x
	cheetah_abs_i4(&x, &result)
	return
}

@(purr = "Math.Abs({0})")
abs_l :: proc "contextless" (x: i64) -> (result: i64) {
	x := x
	cheetah_abs_l(&x, &result)
	return
}

@(purr = "Math.Sign({0})")
sign_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_sign_f(&x, &result)
	return
}

@(purr = "Math.Sign({0})")
sign_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_sign_f2(&x, &result)
	return
}

@(purr = "Math.Sign({0})")
sign_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_sign_f3(&x, &result)
	return
}

@(purr = "Math.Sign({0})")
sign_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_sign_f4(&x, &result)
	return
}

@(purr = "Math.Sign({0})")
sign_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_sign_d(&x, &result)
	return
}

@(purr = "Math.Sign({0})")
sign_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_sign_d2(&x, &result)
	return
}

@(purr = "Math.Sign({0})")
sign_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_sign_d3(&x, &result)
	return
}

@(purr = "Math.Sign({0})")
sign_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_sign_d4(&x, &result)
	return
}

@(purr = "Math.Sign({0})")
sign_i :: proc "contextless" (x: i32) -> (result: i32) {
	x := x
	cheetah_sign_i(&x, &result)
	return
}

@(purr = "Math.Sign({0})")
sign_i2 :: proc "contextless" (x: [2]i32) -> (result: [2]i32) {
	x := x
	cheetah_sign_i2(&x, &result)
	return
}

@(purr = "Math.Sign({0})")
sign_i3 :: proc "contextless" (x: [3]i32) -> (result: [3]i32) {
	x := x
	cheetah_sign_i3(&x, &result)
	return
}

@(purr = "Math.Sign({0})")
sign_i4 :: proc "contextless" (x: [4]i32) -> (result: [4]i32) {
	x := x
	cheetah_sign_i4(&x, &result)
	return
}

@(purr = "Math.Sign({0})")
sign_l :: proc "contextless" (x: i64) -> (result: i64) {
	x := x
	cheetah_sign_l(&x, &result)
	return
}

@(purr = "Math.Min({0}, {1})")
min_f :: proc "contextless" (a: f32, b: f32) -> (result: f32) {
	a := a
	b := b
	cheetah_min_f(&a, &b, &result)
	return
}

@(purr = "Math.Min({0}, {1})")
min_f2 :: proc "contextless" (a: [2]f32, b: [2]f32) -> (result: [2]f32) {
	a := a
	b := b
	cheetah_min_f2(&a, &b, &result)
	return
}

@(purr = "Math.Min({0}, {1})")
min_f3 :: proc "contextless" (a: [3]f32, b: [3]f32) -> (result: [3]f32) {
	a := a
	b := b
	cheetah_min_f3(&a, &b, &result)
	return
}

@(purr = "Math.Min({0}, {1})")
min_f4 :: proc "contextless" (a: [4]f32, b: [4]f32) -> (result: [4]f32) {
	a := a
	b := b
	cheetah_min_f4(&a, &b, &result)
	return
}

@(purr = "Math.Min({0}, {1})")
min_d :: proc "contextless" (a: f64, b: f64) -> (result: f64) {
	a := a
	b := b
	cheetah_min_d(&a, &b, &result)
	return
}

@(purr = "Math.Min({0}, {1})")
min_d2 :: proc "contextless" (a: [2]f64, b: [2]f64) -> (result: [2]f64) {
	a := a
	b := b
	cheetah_min_d2(&a, &b, &result)
	return
}

@(purr = "Math.Min({0}, {1})")
min_d3 :: proc "contextless" (a: [3]f64, b: [3]f64) -> (result: [3]f64) {
	a := a
	b := b
	cheetah_min_d3(&a, &b, &result)
	return
}

@(purr = "Math.Min({0}, {1})")
min_d4 :: proc "contextless" (a: [4]f64, b: [4]f64) -> (result: [4]f64) {
	a := a
	b := b
	cheetah_min_d4(&a, &b, &result)
	return
}

@(purr = "Math.Min({0}, {1})")
min_i :: proc "contextless" (a: i32, b: i32) -> (result: i32) {
	a := a
	b := b
	cheetah_min_i(&a, &b, &result)
	return
}

@(purr = "Math.Min({0}, {1})")
min_i2 :: proc "contextless" (a: [2]i32, b: [2]i32) -> (result: [2]i32) {
	a := a
	b := b
	cheetah_min_i2(&a, &b, &result)
	return
}

@(purr = "Math.Min({0}, {1})")
min_i3 :: proc "contextless" (a: [3]i32, b: [3]i32) -> (result: [3]i32) {
	a := a
	b := b
	cheetah_min_i3(&a, &b, &result)
	return
}

@(purr = "Math.Min({0}, {1})")
min_i4 :: proc "contextless" (a: [4]i32, b: [4]i32) -> (result: [4]i32) {
	a := a
	b := b
	cheetah_min_i4(&a, &b, &result)
	return
}

@(purr = "Math.Min({0}, {1})")
min_l :: proc "contextless" (a: i64, b: i64) -> (result: i64) {
	a := a
	b := b
	cheetah_min_l(&a, &b, &result)
	return
}

@(purr = "Math.Max({0}, {1})")
max_f :: proc "contextless" (a: f32, b: f32) -> (result: f32) {
	a := a
	b := b
	cheetah_max_f(&a, &b, &result)
	return
}

@(purr = "Math.Max({0}, {1})")
max_f2 :: proc "contextless" (a: [2]f32, b: [2]f32) -> (result: [2]f32) {
	a := a
	b := b
	cheetah_max_f2(&a, &b, &result)
	return
}

@(purr = "Math.Max({0}, {1})")
max_f3 :: proc "contextless" (a: [3]f32, b: [3]f32) -> (result: [3]f32) {
	a := a
	b := b
	cheetah_max_f3(&a, &b, &result)
	return
}

@(purr = "Math.Max({0}, {1})")
max_f4 :: proc "contextless" (a: [4]f32, b: [4]f32) -> (result: [4]f32) {
	a := a
	b := b
	cheetah_max_f4(&a, &b, &result)
	return
}

@(purr = "Math.Max({0}, {1})")
max_d :: proc "contextless" (a: f64, b: f64) -> (result: f64) {
	a := a
	b := b
	cheetah_max_d(&a, &b, &result)
	return
}

@(purr = "Math.Max({0}, {1})")
max_d2 :: proc "contextless" (a: [2]f64, b: [2]f64) -> (result: [2]f64) {
	a := a
	b := b
	cheetah_max_d2(&a, &b, &result)
	return
}

@(purr = "Math.Max({0}, {1})")
max_d3 :: proc "contextless" (a: [3]f64, b: [3]f64) -> (result: [3]f64) {
	a := a
	b := b
	cheetah_max_d3(&a, &b, &result)
	return
}

@(purr = "Math.Max({0}, {1})")
max_d4 :: proc "contextless" (a: [4]f64, b: [4]f64) -> (result: [4]f64) {
	a := a
	b := b
	cheetah_max_d4(&a, &b, &result)
	return
}

@(purr = "Math.Max({0}, {1})")
max_i :: proc "contextless" (a: i32, b: i32) -> (result: i32) {
	a := a
	b := b
	cheetah_max_i(&a, &b, &result)
	return
}

@(purr = "Math.Max({0}, {1})")
max_i2 :: proc "contextless" (a: [2]i32, b: [2]i32) -> (result: [2]i32) {
	a := a
	b := b
	cheetah_max_i2(&a, &b, &result)
	return
}

@(purr = "Math.Max({0}, {1})")
max_i3 :: proc "contextless" (a: [3]i32, b: [3]i32) -> (result: [3]i32) {
	a := a
	b := b
	cheetah_max_i3(&a, &b, &result)
	return
}

@(purr = "Math.Max({0}, {1})")
max_i4 :: proc "contextless" (a: [4]i32, b: [4]i32) -> (result: [4]i32) {
	a := a
	b := b
	cheetah_max_i4(&a, &b, &result)
	return
}

@(purr = "Math.Max({0}, {1})")
max_l :: proc "contextless" (a: i64, b: i64) -> (result: i64) {
	a := a
	b := b
	cheetah_max_l(&a, &b, &result)
	return
}

@(purr = "Math.Clamp({0}, {1}, {2})")
clamp_f :: proc "contextless" (x: f32, low: f32, high: f32) -> (result: f32) {
	x := x
	low := low
	high := high
	cheetah_clamp_f(&x, &low, &high, &result)
	return
}

@(purr = "Math.Clamp({0}, {1}, {2})")
clamp_f2 :: proc "contextless" (x: [2]f32, low: [2]f32, high: [2]f32) -> (result: [2]f32) {
	x := x
	low := low
	high := high
	cheetah_clamp_f2(&x, &low, &high, &result)
	return
}

@(purr = "Math.Clamp({0}, {1}, {2})")
clamp_f3 :: proc "contextless" (x: [3]f32, low: [3]f32, high: [3]f32) -> (result: [3]f32) {
	x := x
	low := low
	high := high
	cheetah_clamp_f3(&x, &low, &high, &result)
	return
}

@(purr = "Math.Clamp({0}, {1}, {2})")
clamp_f4 :: proc "contextless" (x: [4]f32, low: [4]f32, high: [4]f32) -> (result: [4]f32) {
	x := x
	low := low
	high := high
	cheetah_clamp_f4(&x, &low, &high, &result)
	return
}

@(purr = "Math.Clamp({0}, {1}, {2})")
clamp_d :: proc "contextless" (x: f64, low: f64, high: f64) -> (result: f64) {
	x := x
	low := low
	high := high
	cheetah_clamp_d(&x, &low, &high, &result)
	return
}

@(purr = "Math.Clamp({0}, {1}, {2})")
clamp_d2 :: proc "contextless" (x: [2]f64, low: [2]f64, high: [2]f64) -> (result: [2]f64) {
	x := x
	low := low
	high := high
	cheetah_clamp_d2(&x, &low, &high, &result)
	return
}

@(purr = "Math.Clamp({0}, {1}, {2})")
clamp_d3 :: proc "contextless" (x: [3]f64, low: [3]f64, high: [3]f64) -> (result: [3]f64) {
	x := x
	low := low
	high := high
	cheetah_clamp_d3(&x, &low, &high, &result)
	return
}

@(purr = "Math.Clamp({0}, {1}, {2})")
clamp_d4 :: proc "contextless" (x: [4]f64, low: [4]f64, high: [4]f64) -> (result: [4]f64) {
	x := x
	low := low
	high := high
	cheetah_clamp_d4(&x, &low, &high, &result)
	return
}

@(purr = "Math.Clamp({0}, {1}, {2})")
clamp_i :: proc "contextless" (x: i32, low: i32, high: i32) -> (result: i32) {
	x := x
	low := low
	high := high
	cheetah_clamp_i(&x, &low, &high, &result)
	return
}

@(purr = "Math.Clamp({0}, {1}, {2})")
clamp_i2 :: proc "contextless" (x: [2]i32, low: [2]i32, high: [2]i32) -> (result: [2]i32) {
	x := x
	low := low
	high := high
	cheetah_clamp_i2(&x, &low, &high, &result)
	return
}

@(purr = "Math.Clamp({0}, {1}, {2})")
clamp_i3 :: proc "contextless" (x: [3]i32, low: [3]i32, high: [3]i32) -> (result: [3]i32) {
	x := x
	low := low
	high := high
	cheetah_clamp_i3(&x, &low, &high, &result)
	return
}

@(purr = "Math.Clamp({0}, {1}, {2})")
clamp_i4 :: proc "contextless" (x: [4]i32, low: [4]i32, high: [4]i32) -> (result: [4]i32) {
	x := x
	low := low
	high := high
	cheetah_clamp_i4(&x, &low, &high, &result)
	return
}

@(purr = "Math.Clamp({0}, {1}, {2})")
clamp_l :: proc "contextless" (x: i64, low: i64, high: i64) -> (result: i64) {
	x := x
	low := low
	high := high
	cheetah_clamp_l(&x, &low, &high, &result)
	return
}

@(purr = "Math.Floor({0})")
floor_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_floor_f(&x, &result)
	return
}

@(purr = "Math.Floor({0})")
floor_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_floor_f2(&x, &result)
	return
}

@(purr = "Math.Floor({0})")
floor_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_floor_f3(&x, &result)
	return
}

@(purr = "Math.Floor({0})")
floor_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_floor_f4(&x, &result)
	return
}

@(purr = "Math.Floor({0})")
floor_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_floor_d(&x, &result)
	return
}

@(purr = "Math.Floor({0})")
floor_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_floor_d2(&x, &result)
	return
}

@(purr = "Math.Floor({0})")
floor_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_floor_d3(&x, &result)
	return
}

@(purr = "Math.Floor({0})")
floor_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_floor_d4(&x, &result)
	return
}

@(purr = "Math.Ceil({0})")
ceil_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_ceil_f(&x, &result)
	return
}

@(purr = "Math.Ceil({0})")
ceil_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_ceil_f2(&x, &result)
	return
}

@(purr = "Math.Ceil({0})")
ceil_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_ceil_f3(&x, &result)
	return
}

@(purr = "Math.Ceil({0})")
ceil_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_ceil_f4(&x, &result)
	return
}

@(purr = "Math.Ceil({0})")
ceil_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_ceil_d(&x, &result)
	return
}

@(purr = "Math.Ceil({0})")
ceil_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_ceil_d2(&x, &result)
	return
}

@(purr = "Math.Ceil({0})")
ceil_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_ceil_d3(&x, &result)
	return
}

@(purr = "Math.Ceil({0})")
ceil_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_ceil_d4(&x, &result)
	return
}

@(purr = "Math.Round({0})")
round_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_round_f(&x, &result)
	return
}

@(purr = "Math.Round({0})")
round_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_round_f2(&x, &result)
	return
}

@(purr = "Math.Round({0})")
round_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_round_f3(&x, &result)
	return
}

@(purr = "Math.Round({0})")
round_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_round_f4(&x, &result)
	return
}

@(purr = "Math.Round({0})")
round_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_round_d(&x, &result)
	return
}

@(purr = "Math.Round({0})")
round_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_round_d2(&x, &result)
	return
}

@(purr = "Math.Round({0})")
round_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_round_d3(&x, &result)
	return
}

@(purr = "Math.Round({0})")
round_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_round_d4(&x, &result)
	return
}

@(purr = "Math.Trunc({0})")
trunc_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_trunc_f(&x, &result)
	return
}

@(purr = "Math.Trunc({0})")
trunc_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_trunc_f2(&x, &result)
	return
}

@(purr = "Math.Trunc({0})")
trunc_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_trunc_f3(&x, &result)
	return
}

@(purr = "Math.Trunc({0})")
trunc_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_trunc_f4(&x, &result)
	return
}

@(purr = "Math.Trunc({0})")
trunc_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_trunc_d(&x, &result)
	return
}

@(purr = "Math.Trunc({0})")
trunc_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_trunc_d2(&x, &result)
	return
}

@(purr = "Math.Trunc({0})")
trunc_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_trunc_d3(&x, &result)
	return
}

@(purr = "Math.Trunc({0})")
trunc_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_trunc_d4(&x, &result)
	return
}

@(purr = "Math.Frac({0})")
frac_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_frac_f(&x, &result)
	return
}

@(purr = "Math.Frac({0})")
frac_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_frac_f2(&x, &result)
	return
}

@(purr = "Math.Frac({0})")
frac_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_frac_f3(&x, &result)
	return
}

@(purr = "Math.Frac({0})")
frac_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_frac_f4(&x, &result)
	return
}

@(purr = "Math.Frac({0})")
frac_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_frac_d(&x, &result)
	return
}

@(purr = "Math.Frac({0})")
frac_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_frac_d2(&x, &result)
	return
}

@(purr = "Math.Frac({0})")
frac_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_frac_d3(&x, &result)
	return
}

@(purr = "Math.Frac({0})")
frac_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_frac_d4(&x, &result)
	return
}

@(purr = "Math.Sqrt({0})")
sqrt_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_sqrt_f(&x, &result)
	return
}

@(purr = "Math.Sqrt({0})")
sqrt_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_sqrt_f2(&x, &result)
	return
}

@(purr = "Math.Sqrt({0})")
sqrt_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_sqrt_f3(&x, &result)
	return
}

@(purr = "Math.Sqrt({0})")
sqrt_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_sqrt_f4(&x, &result)
	return
}

@(purr = "Math.Sqrt({0})")
sqrt_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_sqrt_d(&x, &result)
	return
}

@(purr = "Math.Sqrt({0})")
sqrt_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_sqrt_d2(&x, &result)
	return
}

@(purr = "Math.Sqrt({0})")
sqrt_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_sqrt_d3(&x, &result)
	return
}

@(purr = "Math.Sqrt({0})")
sqrt_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_sqrt_d4(&x, &result)
	return
}

@(purr = "Math.Rsqrt({0})")
rsqrt_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_rsqrt_f(&x, &result)
	return
}

@(purr = "Math.Rsqrt({0})")
rsqrt_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_rsqrt_f2(&x, &result)
	return
}

@(purr = "Math.Rsqrt({0})")
rsqrt_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_rsqrt_f3(&x, &result)
	return
}

@(purr = "Math.Rsqrt({0})")
rsqrt_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_rsqrt_f4(&x, &result)
	return
}

@(purr = "Math.Rsqrt({0})")
rsqrt_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_rsqrt_d(&x, &result)
	return
}

@(purr = "Math.Rsqrt({0})")
rsqrt_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_rsqrt_d2(&x, &result)
	return
}

@(purr = "Math.Rsqrt({0})")
rsqrt_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_rsqrt_d3(&x, &result)
	return
}

@(purr = "Math.Rsqrt({0})")
rsqrt_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_rsqrt_d4(&x, &result)
	return
}

@(purr = "Math.Saturate({0})")
saturate_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_saturate_f(&x, &result)
	return
}

@(purr = "Math.Saturate({0})")
saturate_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_saturate_f2(&x, &result)
	return
}

@(purr = "Math.Saturate({0})")
saturate_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_saturate_f3(&x, &result)
	return
}

@(purr = "Math.Saturate({0})")
saturate_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_saturate_f4(&x, &result)
	return
}

@(purr = "Math.Saturate({0})")
saturate_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_saturate_d(&x, &result)
	return
}

@(purr = "Math.Saturate({0})")
saturate_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_saturate_d2(&x, &result)
	return
}

@(purr = "Math.Saturate({0})")
saturate_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_saturate_d3(&x, &result)
	return
}

@(purr = "Math.Saturate({0})")
saturate_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_saturate_d4(&x, &result)
	return
}

@(purr = "Math.Radians({0})")
radians_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_radians_f(&x, &result)
	return
}

@(purr = "Math.Radians({0})")
radians_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_radians_f2(&x, &result)
	return
}

@(purr = "Math.Radians({0})")
radians_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_radians_f3(&x, &result)
	return
}

@(purr = "Math.Radians({0})")
radians_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_radians_f4(&x, &result)
	return
}

@(purr = "Math.Radians({0})")
radians_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_radians_d(&x, &result)
	return
}

@(purr = "Math.Radians({0})")
radians_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_radians_d2(&x, &result)
	return
}

@(purr = "Math.Radians({0})")
radians_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_radians_d3(&x, &result)
	return
}

@(purr = "Math.Radians({0})")
radians_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_radians_d4(&x, &result)
	return
}

@(purr = "Math.Degrees({0})")
degrees_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_degrees_f(&x, &result)
	return
}

@(purr = "Math.Degrees({0})")
degrees_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_degrees_f2(&x, &result)
	return
}

@(purr = "Math.Degrees({0})")
degrees_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_degrees_f3(&x, &result)
	return
}

@(purr = "Math.Degrees({0})")
degrees_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_degrees_f4(&x, &result)
	return
}

@(purr = "Math.Degrees({0})")
degrees_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_degrees_d(&x, &result)
	return
}

@(purr = "Math.Degrees({0})")
degrees_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_degrees_d2(&x, &result)
	return
}

@(purr = "Math.Degrees({0})")
degrees_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_degrees_d3(&x, &result)
	return
}

@(purr = "Math.Degrees({0})")
degrees_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_degrees_d4(&x, &result)
	return
}

@(purr = "Math.Sin({0})")
sin_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_sin_f(&x, &result)
	return
}

@(purr = "Math.Sin({0})")
sin_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_sin_f2(&x, &result)
	return
}

@(purr = "Math.Sin({0})")
sin_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_sin_f3(&x, &result)
	return
}

@(purr = "Math.Sin({0})")
sin_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_sin_f4(&x, &result)
	return
}

@(purr = "Math.Sin({0})")
sin_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_sin_d(&x, &result)
	return
}

@(purr = "Math.Sin({0})")
sin_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_sin_d2(&x, &result)
	return
}

@(purr = "Math.Sin({0})")
sin_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_sin_d3(&x, &result)
	return
}

@(purr = "Math.Sin({0})")
sin_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_sin_d4(&x, &result)
	return
}

@(purr = "Math.Cos({0})")
cos_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_cos_f(&x, &result)
	return
}

@(purr = "Math.Cos({0})")
cos_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_cos_f2(&x, &result)
	return
}

@(purr = "Math.Cos({0})")
cos_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_cos_f3(&x, &result)
	return
}

@(purr = "Math.Cos({0})")
cos_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_cos_f4(&x, &result)
	return
}

@(purr = "Math.Cos({0})")
cos_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_cos_d(&x, &result)
	return
}

@(purr = "Math.Cos({0})")
cos_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_cos_d2(&x, &result)
	return
}

@(purr = "Math.Cos({0})")
cos_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_cos_d3(&x, &result)
	return
}

@(purr = "Math.Cos({0})")
cos_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_cos_d4(&x, &result)
	return
}

@(purr = "Math.Tan({0})")
tan_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_tan_f(&x, &result)
	return
}

@(purr = "Math.Tan({0})")
tan_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_tan_f2(&x, &result)
	return
}

@(purr = "Math.Tan({0})")
tan_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_tan_f3(&x, &result)
	return
}

@(purr = "Math.Tan({0})")
tan_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_tan_f4(&x, &result)
	return
}

@(purr = "Math.Tan({0})")
tan_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_tan_d(&x, &result)
	return
}

@(purr = "Math.Tan({0})")
tan_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_tan_d2(&x, &result)
	return
}

@(purr = "Math.Tan({0})")
tan_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_tan_d3(&x, &result)
	return
}

@(purr = "Math.Tan({0})")
tan_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_tan_d4(&x, &result)
	return
}

@(purr = "Math.Asin({0})")
asin_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_asin_f(&x, &result)
	return
}

@(purr = "Math.Asin({0})")
asin_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_asin_f2(&x, &result)
	return
}

@(purr = "Math.Asin({0})")
asin_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_asin_f3(&x, &result)
	return
}

@(purr = "Math.Asin({0})")
asin_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_asin_f4(&x, &result)
	return
}

@(purr = "Math.Asin({0})")
asin_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_asin_d(&x, &result)
	return
}

@(purr = "Math.Asin({0})")
asin_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_asin_d2(&x, &result)
	return
}

@(purr = "Math.Asin({0})")
asin_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_asin_d3(&x, &result)
	return
}

@(purr = "Math.Asin({0})")
asin_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_asin_d4(&x, &result)
	return
}

@(purr = "Math.Acos({0})")
acos_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_acos_f(&x, &result)
	return
}

@(purr = "Math.Acos({0})")
acos_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_acos_f2(&x, &result)
	return
}

@(purr = "Math.Acos({0})")
acos_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_acos_f3(&x, &result)
	return
}

@(purr = "Math.Acos({0})")
acos_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_acos_f4(&x, &result)
	return
}

@(purr = "Math.Acos({0})")
acos_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_acos_d(&x, &result)
	return
}

@(purr = "Math.Acos({0})")
acos_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_acos_d2(&x, &result)
	return
}

@(purr = "Math.Acos({0})")
acos_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_acos_d3(&x, &result)
	return
}

@(purr = "Math.Acos({0})")
acos_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_acos_d4(&x, &result)
	return
}

@(purr = "Math.Atan({0})")
atan_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_atan_f(&x, &result)
	return
}

@(purr = "Math.Atan({0})")
atan_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_atan_f2(&x, &result)
	return
}

@(purr = "Math.Atan({0})")
atan_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_atan_f3(&x, &result)
	return
}

@(purr = "Math.Atan({0})")
atan_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_atan_f4(&x, &result)
	return
}

@(purr = "Math.Atan({0})")
atan_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_atan_d(&x, &result)
	return
}

@(purr = "Math.Atan({0})")
atan_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_atan_d2(&x, &result)
	return
}

@(purr = "Math.Atan({0})")
atan_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_atan_d3(&x, &result)
	return
}

@(purr = "Math.Atan({0})")
atan_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_atan_d4(&x, &result)
	return
}

@(purr = "Math.Atan2({0}, {1})")
atan2_f :: proc "contextless" (y: f32, x: f32) -> (result: f32) {
	y := y
	x := x
	cheetah_atan2_f(&y, &x, &result)
	return
}

@(purr = "Math.Atan2({0}, {1})")
atan2_f2 :: proc "contextless" (y: [2]f32, x: [2]f32) -> (result: [2]f32) {
	y := y
	x := x
	cheetah_atan2_f2(&y, &x, &result)
	return
}

@(purr = "Math.Atan2({0}, {1})")
atan2_f3 :: proc "contextless" (y: [3]f32, x: [3]f32) -> (result: [3]f32) {
	y := y
	x := x
	cheetah_atan2_f3(&y, &x, &result)
	return
}

@(purr = "Math.Atan2({0}, {1})")
atan2_f4 :: proc "contextless" (y: [4]f32, x: [4]f32) -> (result: [4]f32) {
	y := y
	x := x
	cheetah_atan2_f4(&y, &x, &result)
	return
}

@(purr = "Math.Atan2({0}, {1})")
atan2_d :: proc "contextless" (y: f64, x: f64) -> (result: f64) {
	y := y
	x := x
	cheetah_atan2_d(&y, &x, &result)
	return
}

@(purr = "Math.Atan2({0}, {1})")
atan2_d2 :: proc "contextless" (y: [2]f64, x: [2]f64) -> (result: [2]f64) {
	y := y
	x := x
	cheetah_atan2_d2(&y, &x, &result)
	return
}

@(purr = "Math.Atan2({0}, {1})")
atan2_d3 :: proc "contextless" (y: [3]f64, x: [3]f64) -> (result: [3]f64) {
	y := y
	x := x
	cheetah_atan2_d3(&y, &x, &result)
	return
}

@(purr = "Math.Atan2({0}, {1})")
atan2_d4 :: proc "contextless" (y: [4]f64, x: [4]f64) -> (result: [4]f64) {
	y := y
	x := x
	cheetah_atan2_d4(&y, &x, &result)
	return
}

@(purr = "Math.Exp({0})")
exp_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_exp_f(&x, &result)
	return
}

@(purr = "Math.Exp({0})")
exp_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_exp_f2(&x, &result)
	return
}

@(purr = "Math.Exp({0})")
exp_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_exp_f3(&x, &result)
	return
}

@(purr = "Math.Exp({0})")
exp_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_exp_f4(&x, &result)
	return
}

@(purr = "Math.Exp({0})")
exp_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_exp_d(&x, &result)
	return
}

@(purr = "Math.Exp({0})")
exp_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_exp_d2(&x, &result)
	return
}

@(purr = "Math.Exp({0})")
exp_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_exp_d3(&x, &result)
	return
}

@(purr = "Math.Exp({0})")
exp_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_exp_d4(&x, &result)
	return
}

@(purr = "Math.Exp2({0})")
exp2_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_exp2_f(&x, &result)
	return
}

@(purr = "Math.Exp2({0})")
exp2_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_exp2_f2(&x, &result)
	return
}

@(purr = "Math.Exp2({0})")
exp2_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_exp2_f3(&x, &result)
	return
}

@(purr = "Math.Exp2({0})")
exp2_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_exp2_f4(&x, &result)
	return
}

@(purr = "Math.Exp2({0})")
exp2_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_exp2_d(&x, &result)
	return
}

@(purr = "Math.Exp2({0})")
exp2_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_exp2_d2(&x, &result)
	return
}

@(purr = "Math.Exp2({0})")
exp2_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_exp2_d3(&x, &result)
	return
}

@(purr = "Math.Exp2({0})")
exp2_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_exp2_d4(&x, &result)
	return
}

@(purr = "Math.Log({0})")
log_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_log_f(&x, &result)
	return
}

@(purr = "Math.Log({0})")
log_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_log_f2(&x, &result)
	return
}

@(purr = "Math.Log({0})")
log_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_log_f3(&x, &result)
	return
}

@(purr = "Math.Log({0})")
log_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_log_f4(&x, &result)
	return
}

@(purr = "Math.Log({0})")
log_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_log_d(&x, &result)
	return
}

@(purr = "Math.Log({0})")
log_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_log_d2(&x, &result)
	return
}

@(purr = "Math.Log({0})")
log_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_log_d3(&x, &result)
	return
}

@(purr = "Math.Log({0})")
log_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_log_d4(&x, &result)
	return
}

@(purr = "Math.Log2({0})")
log2_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_log2_f(&x, &result)
	return
}

@(purr = "Math.Log2({0})")
log2_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_log2_f2(&x, &result)
	return
}

@(purr = "Math.Log2({0})")
log2_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_log2_f3(&x, &result)
	return
}

@(purr = "Math.Log2({0})")
log2_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_log2_f4(&x, &result)
	return
}

@(purr = "Math.Log2({0})")
log2_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_log2_d(&x, &result)
	return
}

@(purr = "Math.Log2({0})")
log2_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_log2_d2(&x, &result)
	return
}

@(purr = "Math.Log2({0})")
log2_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_log2_d3(&x, &result)
	return
}

@(purr = "Math.Log2({0})")
log2_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_log2_d4(&x, &result)
	return
}

@(purr = "Math.Log10({0})")
log10_f :: proc "contextless" (x: f32) -> (result: f32) {
	x := x
	cheetah_log10_f(&x, &result)
	return
}

@(purr = "Math.Log10({0})")
log10_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]f32) {
	x := x
	cheetah_log10_f2(&x, &result)
	return
}

@(purr = "Math.Log10({0})")
log10_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]f32) {
	x := x
	cheetah_log10_f3(&x, &result)
	return
}

@(purr = "Math.Log10({0})")
log10_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]f32) {
	x := x
	cheetah_log10_f4(&x, &result)
	return
}

@(purr = "Math.Log10({0})")
log10_d :: proc "contextless" (x: f64) -> (result: f64) {
	x := x
	cheetah_log10_d(&x, &result)
	return
}

@(purr = "Math.Log10({0})")
log10_d2 :: proc "contextless" (x: [2]f64) -> (result: [2]f64) {
	x := x
	cheetah_log10_d2(&x, &result)
	return
}

@(purr = "Math.Log10({0})")
log10_d3 :: proc "contextless" (x: [3]f64) -> (result: [3]f64) {
	x := x
	cheetah_log10_d3(&x, &result)
	return
}

@(purr = "Math.Log10({0})")
log10_d4 :: proc "contextless" (x: [4]f64) -> (result: [4]f64) {
	x := x
	cheetah_log10_d4(&x, &result)
	return
}

@(purr = "Math.Pow({0}, {1})")
pow_f :: proc "contextless" (x: f32, y: f32) -> (result: f32) {
	x := x
	y := y
	cheetah_pow_f(&x, &y, &result)
	return
}

@(purr = "Math.Pow({0}, {1})")
pow_f2 :: proc "contextless" (x: [2]f32, y: [2]f32) -> (result: [2]f32) {
	x := x
	y := y
	cheetah_pow_f2(&x, &y, &result)
	return
}

@(purr = "Math.Pow({0}, {1})")
pow_f3 :: proc "contextless" (x: [3]f32, y: [3]f32) -> (result: [3]f32) {
	x := x
	y := y
	cheetah_pow_f3(&x, &y, &result)
	return
}

@(purr = "Math.Pow({0}, {1})")
pow_f4 :: proc "contextless" (x: [4]f32, y: [4]f32) -> (result: [4]f32) {
	x := x
	y := y
	cheetah_pow_f4(&x, &y, &result)
	return
}

@(purr = "Math.Pow({0}, {1})")
pow_d :: proc "contextless" (x: f64, y: f64) -> (result: f64) {
	x := x
	y := y
	cheetah_pow_d(&x, &y, &result)
	return
}

@(purr = "Math.Pow({0}, {1})")
pow_d2 :: proc "contextless" (x: [2]f64, y: [2]f64) -> (result: [2]f64) {
	x := x
	y := y
	cheetah_pow_d2(&x, &y, &result)
	return
}

@(purr = "Math.Pow({0}, {1})")
pow_d3 :: proc "contextless" (x: [3]f64, y: [3]f64) -> (result: [3]f64) {
	x := x
	y := y
	cheetah_pow_d3(&x, &y, &result)
	return
}

@(purr = "Math.Pow({0}, {1})")
pow_d4 :: proc "contextless" (x: [4]f64, y: [4]f64) -> (result: [4]f64) {
	x := x
	y := y
	cheetah_pow_d4(&x, &y, &result)
	return
}

@(purr = "Math.Step({0}, {1})")
step_f :: proc "contextless" (edge: f32, x: f32) -> (result: f32) {
	edge := edge
	x := x
	cheetah_step_f(&edge, &x, &result)
	return
}

@(purr = "Math.Step({0}, {1})")
step_f2 :: proc "contextless" (edge: [2]f32, x: [2]f32) -> (result: [2]f32) {
	edge := edge
	x := x
	cheetah_step_f2(&edge, &x, &result)
	return
}

@(purr = "Math.Step({0}, {1})")
step_f3 :: proc "contextless" (edge: [3]f32, x: [3]f32) -> (result: [3]f32) {
	edge := edge
	x := x
	cheetah_step_f3(&edge, &x, &result)
	return
}

@(purr = "Math.Step({0}, {1})")
step_f4 :: proc "contextless" (edge: [4]f32, x: [4]f32) -> (result: [4]f32) {
	edge := edge
	x := x
	cheetah_step_f4(&edge, &x, &result)
	return
}

@(purr = "Math.Step({0}, {1})")
step_d :: proc "contextless" (edge: f64, x: f64) -> (result: f64) {
	edge := edge
	x := x
	cheetah_step_d(&edge, &x, &result)
	return
}

@(purr = "Math.Step({0}, {1})")
step_d2 :: proc "contextless" (edge: [2]f64, x: [2]f64) -> (result: [2]f64) {
	edge := edge
	x := x
	cheetah_step_d2(&edge, &x, &result)
	return
}

@(purr = "Math.Step({0}, {1})")
step_d3 :: proc "contextless" (edge: [3]f64, x: [3]f64) -> (result: [3]f64) {
	edge := edge
	x := x
	cheetah_step_d3(&edge, &x, &result)
	return
}

@(purr = "Math.Step({0}, {1})")
step_d4 :: proc "contextless" (edge: [4]f64, x: [4]f64) -> (result: [4]f64) {
	edge := edge
	x := x
	cheetah_step_d4(&edge, &x, &result)
	return
}

@(purr = "Math.Lerp({0}, {1}, {2})")
lerp_f :: proc "contextless" (a: f32, b: f32, t: f32) -> (result: f32) {
	a := a
	b := b
	t := t
	cheetah_lerp_f(&a, &b, &t, &result)
	return
}

@(purr = "Math.Lerp({0}, {1}, {2})")
lerp_f2 :: proc "contextless" (a: [2]f32, b: [2]f32, t: [2]f32) -> (result: [2]f32) {
	a := a
	b := b
	t := t
	cheetah_lerp_f2(&a, &b, &t, &result)
	return
}

@(purr = "Math.Lerp({0}, {1}, {2})")
lerp_f3 :: proc "contextless" (a: [3]f32, b: [3]f32, t: [3]f32) -> (result: [3]f32) {
	a := a
	b := b
	t := t
	cheetah_lerp_f3(&a, &b, &t, &result)
	return
}

@(purr = "Math.Lerp({0}, {1}, {2})")
lerp_f4 :: proc "contextless" (a: [4]f32, b: [4]f32, t: [4]f32) -> (result: [4]f32) {
	a := a
	b := b
	t := t
	cheetah_lerp_f4(&a, &b, &t, &result)
	return
}

@(purr = "Math.Lerp({0}, {1}, {2})")
lerp_d :: proc "contextless" (a: f64, b: f64, t: f64) -> (result: f64) {
	a := a
	b := b
	t := t
	cheetah_lerp_d(&a, &b, &t, &result)
	return
}

@(purr = "Math.Lerp({0}, {1}, {2})")
lerp_d2 :: proc "contextless" (a: [2]f64, b: [2]f64, t: [2]f64) -> (result: [2]f64) {
	a := a
	b := b
	t := t
	cheetah_lerp_d2(&a, &b, &t, &result)
	return
}

@(purr = "Math.Lerp({0}, {1}, {2})")
lerp_d3 :: proc "contextless" (a: [3]f64, b: [3]f64, t: [3]f64) -> (result: [3]f64) {
	a := a
	b := b
	t := t
	cheetah_lerp_d3(&a, &b, &t, &result)
	return
}

@(purr = "Math.Lerp({0}, {1}, {2})")
lerp_d4 :: proc "contextless" (a: [4]f64, b: [4]f64, t: [4]f64) -> (result: [4]f64) {
	a := a
	b := b
	t := t
	cheetah_lerp_d4(&a, &b, &t, &result)
	return
}

@(purr = "Math.Unlerp({0}, {1}, {2})")
unlerp_f :: proc "contextless" (a: f32, b: f32, x: f32) -> (result: f32) {
	a := a
	b := b
	x := x
	cheetah_unlerp_f(&a, &b, &x, &result)
	return
}

@(purr = "Math.Unlerp({0}, {1}, {2})")
unlerp_f2 :: proc "contextless" (a: [2]f32, b: [2]f32, x: [2]f32) -> (result: [2]f32) {
	a := a
	b := b
	x := x
	cheetah_unlerp_f2(&a, &b, &x, &result)
	return
}

@(purr = "Math.Unlerp({0}, {1}, {2})")
unlerp_f3 :: proc "contextless" (a: [3]f32, b: [3]f32, x: [3]f32) -> (result: [3]f32) {
	a := a
	b := b
	x := x
	cheetah_unlerp_f3(&a, &b, &x, &result)
	return
}

@(purr = "Math.Unlerp({0}, {1}, {2})")
unlerp_f4 :: proc "contextless" (a: [4]f32, b: [4]f32, x: [4]f32) -> (result: [4]f32) {
	a := a
	b := b
	x := x
	cheetah_unlerp_f4(&a, &b, &x, &result)
	return
}

@(purr = "Math.Unlerp({0}, {1}, {2})")
unlerp_d :: proc "contextless" (a: f64, b: f64, x: f64) -> (result: f64) {
	a := a
	b := b
	x := x
	cheetah_unlerp_d(&a, &b, &x, &result)
	return
}

@(purr = "Math.Unlerp({0}, {1}, {2})")
unlerp_d2 :: proc "contextless" (a: [2]f64, b: [2]f64, x: [2]f64) -> (result: [2]f64) {
	a := a
	b := b
	x := x
	cheetah_unlerp_d2(&a, &b, &x, &result)
	return
}

@(purr = "Math.Unlerp({0}, {1}, {2})")
unlerp_d3 :: proc "contextless" (a: [3]f64, b: [3]f64, x: [3]f64) -> (result: [3]f64) {
	a := a
	b := b
	x := x
	cheetah_unlerp_d3(&a, &b, &x, &result)
	return
}

@(purr = "Math.Unlerp({0}, {1}, {2})")
unlerp_d4 :: proc "contextless" (a: [4]f64, b: [4]f64, x: [4]f64) -> (result: [4]f64) {
	a := a
	b := b
	x := x
	cheetah_unlerp_d4(&a, &b, &x, &result)
	return
}

@(purr = "Math.SmoothStep({0}, {1}, {2})")
smooth_step_f :: proc "contextless" (a: f32, b: f32, x: f32) -> (result: f32) {
	a := a
	b := b
	x := x
	cheetah_smoothstep_f(&a, &b, &x, &result)
	return
}

@(purr = "Math.SmoothStep({0}, {1}, {2})")
smooth_step_f2 :: proc "contextless" (a: [2]f32, b: [2]f32, x: [2]f32) -> (result: [2]f32) {
	a := a
	b := b
	x := x
	cheetah_smoothstep_f2(&a, &b, &x, &result)
	return
}

@(purr = "Math.SmoothStep({0}, {1}, {2})")
smooth_step_f3 :: proc "contextless" (a: [3]f32, b: [3]f32, x: [3]f32) -> (result: [3]f32) {
	a := a
	b := b
	x := x
	cheetah_smoothstep_f3(&a, &b, &x, &result)
	return
}

@(purr = "Math.SmoothStep({0}, {1}, {2})")
smooth_step_f4 :: proc "contextless" (a: [4]f32, b: [4]f32, x: [4]f32) -> (result: [4]f32) {
	a := a
	b := b
	x := x
	cheetah_smoothstep_f4(&a, &b, &x, &result)
	return
}

@(purr = "Math.SmoothStep({0}, {1}, {2})")
smooth_step_d :: proc "contextless" (a: f64, b: f64, x: f64) -> (result: f64) {
	a := a
	b := b
	x := x
	cheetah_smoothstep_d(&a, &b, &x, &result)
	return
}

@(purr = "Math.SmoothStep({0}, {1}, {2})")
smooth_step_d2 :: proc "contextless" (a: [2]f64, b: [2]f64, x: [2]f64) -> (result: [2]f64) {
	a := a
	b := b
	x := x
	cheetah_smoothstep_d2(&a, &b, &x, &result)
	return
}

@(purr = "Math.SmoothStep({0}, {1}, {2})")
smooth_step_d3 :: proc "contextless" (a: [3]f64, b: [3]f64, x: [3]f64) -> (result: [3]f64) {
	a := a
	b := b
	x := x
	cheetah_smoothstep_d3(&a, &b, &x, &result)
	return
}

@(purr = "Math.SmoothStep({0}, {1}, {2})")
smooth_step_d4 :: proc "contextless" (a: [4]f64, b: [4]f64, x: [4]f64) -> (result: [4]f64) {
	a := a
	b := b
	x := x
	cheetah_smoothstep_d4(&a, &b, &x, &result)
	return
}

@(purr = "Math.Dot({0}, {1})")
dot_f2 :: proc "contextless" (a: [2]f32, b: [2]f32) -> (result: f32) {
	a := a
	b := b
	cheetah_dot_f2(&a, &b, &result)
	return
}

@(purr = "Math.Dot({0}, {1})")
dot_f3 :: proc "contextless" (a: [3]f32, b: [3]f32) -> (result: f32) {
	a := a
	b := b
	cheetah_dot_f3(&a, &b, &result)
	return
}

@(purr = "Math.Dot({0}, {1})")
dot_f4 :: proc "contextless" (a: [4]f32, b: [4]f32) -> (result: f32) {
	a := a
	b := b
	cheetah_dot_f4(&a, &b, &result)
	return
}

@(purr = "Math.Dot({0}, {1})")
dot_d2 :: proc "contextless" (a: [2]f64, b: [2]f64) -> (result: f64) {
	a := a
	b := b
	cheetah_dot_d2(&a, &b, &result)
	return
}

@(purr = "Math.Dot({0}, {1})")
dot_d3 :: proc "contextless" (a: [3]f64, b: [3]f64) -> (result: f64) {
	a := a
	b := b
	cheetah_dot_d3(&a, &b, &result)
	return
}

@(purr = "Math.Dot({0}, {1})")
dot_d4 :: proc "contextless" (a: [4]f64, b: [4]f64) -> (result: f64) {
	a := a
	b := b
	cheetah_dot_d4(&a, &b, &result)
	return
}

@(purr = "Math.Length({0})")
length_f2 :: proc "contextless" (v: [2]f32) -> (result: f32) {
	v := v
	cheetah_length_f2(&v, &result)
	return
}

@(purr = "Math.Length({0})")
length_f3 :: proc "contextless" (v: [3]f32) -> (result: f32) {
	v := v
	cheetah_length_f3(&v, &result)
	return
}

@(purr = "Math.Length({0})")
length_f4 :: proc "contextless" (v: [4]f32) -> (result: f32) {
	v := v
	cheetah_length_f4(&v, &result)
	return
}

@(purr = "Math.Length({0})")
length_d2 :: proc "contextless" (v: [2]f64) -> (result: f64) {
	v := v
	cheetah_length_d2(&v, &result)
	return
}

@(purr = "Math.Length({0})")
length_d3 :: proc "contextless" (v: [3]f64) -> (result: f64) {
	v := v
	cheetah_length_d3(&v, &result)
	return
}

@(purr = "Math.Length({0})")
length_d4 :: proc "contextless" (v: [4]f64) -> (result: f64) {
	v := v
	cheetah_length_d4(&v, &result)
	return
}

@(purr = "Math.LengthSq({0})")
length_sq_f2 :: proc "contextless" (v: [2]f32) -> (result: f32) {
	v := v
	cheetah_lengthsq_f2(&v, &result)
	return
}

@(purr = "Math.LengthSq({0})")
length_sq_f3 :: proc "contextless" (v: [3]f32) -> (result: f32) {
	v := v
	cheetah_lengthsq_f3(&v, &result)
	return
}

@(purr = "Math.LengthSq({0})")
length_sq_f4 :: proc "contextless" (v: [4]f32) -> (result: f32) {
	v := v
	cheetah_lengthsq_f4(&v, &result)
	return
}

@(purr = "Math.LengthSq({0})")
length_sq_d2 :: proc "contextless" (v: [2]f64) -> (result: f64) {
	v := v
	cheetah_lengthsq_d2(&v, &result)
	return
}

@(purr = "Math.LengthSq({0})")
length_sq_d3 :: proc "contextless" (v: [3]f64) -> (result: f64) {
	v := v
	cheetah_lengthsq_d3(&v, &result)
	return
}

@(purr = "Math.LengthSq({0})")
length_sq_d4 :: proc "contextless" (v: [4]f64) -> (result: f64) {
	v := v
	cheetah_lengthsq_d4(&v, &result)
	return
}

@(purr = "Math.Distance({0}, {1})")
distance_f2 :: proc "contextless" (a: [2]f32, b: [2]f32) -> (result: f32) {
	a := a
	b := b
	cheetah_distance_f2(&a, &b, &result)
	return
}

@(purr = "Math.Distance({0}, {1})")
distance_f3 :: proc "contextless" (a: [3]f32, b: [3]f32) -> (result: f32) {
	a := a
	b := b
	cheetah_distance_f3(&a, &b, &result)
	return
}

@(purr = "Math.Distance({0}, {1})")
distance_f4 :: proc "contextless" (a: [4]f32, b: [4]f32) -> (result: f32) {
	a := a
	b := b
	cheetah_distance_f4(&a, &b, &result)
	return
}

@(purr = "Math.Distance({0}, {1})")
distance_d2 :: proc "contextless" (a: [2]f64, b: [2]f64) -> (result: f64) {
	a := a
	b := b
	cheetah_distance_d2(&a, &b, &result)
	return
}

@(purr = "Math.Distance({0}, {1})")
distance_d3 :: proc "contextless" (a: [3]f64, b: [3]f64) -> (result: f64) {
	a := a
	b := b
	cheetah_distance_d3(&a, &b, &result)
	return
}

@(purr = "Math.Distance({0}, {1})")
distance_d4 :: proc "contextless" (a: [4]f64, b: [4]f64) -> (result: f64) {
	a := a
	b := b
	cheetah_distance_d4(&a, &b, &result)
	return
}

@(purr = "Math.DistanceSq({0}, {1})")
distance_sq_f2 :: proc "contextless" (a: [2]f32, b: [2]f32) -> (result: f32) {
	a := a
	b := b
	cheetah_distancesq_f2(&a, &b, &result)
	return
}

@(purr = "Math.DistanceSq({0}, {1})")
distance_sq_f3 :: proc "contextless" (a: [3]f32, b: [3]f32) -> (result: f32) {
	a := a
	b := b
	cheetah_distancesq_f3(&a, &b, &result)
	return
}

@(purr = "Math.DistanceSq({0}, {1})")
distance_sq_f4 :: proc "contextless" (a: [4]f32, b: [4]f32) -> (result: f32) {
	a := a
	b := b
	cheetah_distancesq_f4(&a, &b, &result)
	return
}

@(purr = "Math.DistanceSq({0}, {1})")
distance_sq_d2 :: proc "contextless" (a: [2]f64, b: [2]f64) -> (result: f64) {
	a := a
	b := b
	cheetah_distancesq_d2(&a, &b, &result)
	return
}

@(purr = "Math.DistanceSq({0}, {1})")
distance_sq_d3 :: proc "contextless" (a: [3]f64, b: [3]f64) -> (result: f64) {
	a := a
	b := b
	cheetah_distancesq_d3(&a, &b, &result)
	return
}

@(purr = "Math.DistanceSq({0}, {1})")
distance_sq_d4 :: proc "contextless" (a: [4]f64, b: [4]f64) -> (result: f64) {
	a := a
	b := b
	cheetah_distancesq_d4(&a, &b, &result)
	return
}

@(purr = "Math.Normalize({0})")
normalize_f2 :: proc "contextless" (v: [2]f32) -> (result: [2]f32) {
	v := v
	cheetah_normalize_f2(&v, &result)
	return
}

@(purr = "Math.Normalize({0})")
normalize_f3 :: proc "contextless" (v: [3]f32) -> (result: [3]f32) {
	v := v
	cheetah_normalize_f3(&v, &result)
	return
}

@(purr = "Math.Normalize({0})")
normalize_f4 :: proc "contextless" (v: [4]f32) -> (result: [4]f32) {
	v := v
	cheetah_normalize_f4(&v, &result)
	return
}

@(purr = "Math.Normalize({0})")
normalize_d2 :: proc "contextless" (v: [2]f64) -> (result: [2]f64) {
	v := v
	cheetah_normalize_d2(&v, &result)
	return
}

@(purr = "Math.Normalize({0})")
normalize_d3 :: proc "contextless" (v: [3]f64) -> (result: [3]f64) {
	v := v
	cheetah_normalize_d3(&v, &result)
	return
}

@(purr = "Math.Normalize({0})")
normalize_d4 :: proc "contextless" (v: [4]f64) -> (result: [4]f64) {
	v := v
	cheetah_normalize_d4(&v, &result)
	return
}

@(purr = "Math.Reflect({0}, {1})")
reflect_f2 :: proc "contextless" (direction: [2]f32, normal: [2]f32) -> (result: [2]f32) {
	direction := direction
	normal := normal
	cheetah_reflect_f2(&direction, &normal, &result)
	return
}

@(purr = "Math.Reflect({0}, {1})")
reflect_f3 :: proc "contextless" (direction: [3]f32, normal: [3]f32) -> (result: [3]f32) {
	direction := direction
	normal := normal
	cheetah_reflect_f3(&direction, &normal, &result)
	return
}

@(purr = "Math.Reflect({0}, {1})")
reflect_f4 :: proc "contextless" (direction: [4]f32, normal: [4]f32) -> (result: [4]f32) {
	direction := direction
	normal := normal
	cheetah_reflect_f4(&direction, &normal, &result)
	return
}

@(purr = "Math.Reflect({0}, {1})")
reflect_d2 :: proc "contextless" (direction: [2]f64, normal: [2]f64) -> (result: [2]f64) {
	direction := direction
	normal := normal
	cheetah_reflect_d2(&direction, &normal, &result)
	return
}

@(purr = "Math.Reflect({0}, {1})")
reflect_d3 :: proc "contextless" (direction: [3]f64, normal: [3]f64) -> (result: [3]f64) {
	direction := direction
	normal := normal
	cheetah_reflect_d3(&direction, &normal, &result)
	return
}

@(purr = "Math.Reflect({0}, {1})")
reflect_d4 :: proc "contextless" (direction: [4]f64, normal: [4]f64) -> (result: [4]f64) {
	direction := direction
	normal := normal
	cheetah_reflect_d4(&direction, &normal, &result)
	return
}

@(purr = "Math.Csum({0})")
csum_f2 :: proc "contextless" (v: [2]f32) -> (result: f32) {
	v := v
	cheetah_csum_f2(&v, &result)
	return
}

@(purr = "Math.Csum({0})")
csum_f3 :: proc "contextless" (v: [3]f32) -> (result: f32) {
	v := v
	cheetah_csum_f3(&v, &result)
	return
}

@(purr = "Math.Csum({0})")
csum_f4 :: proc "contextless" (v: [4]f32) -> (result: f32) {
	v := v
	cheetah_csum_f4(&v, &result)
	return
}

@(purr = "Math.Csum({0})")
csum_d2 :: proc "contextless" (v: [2]f64) -> (result: f64) {
	v := v
	cheetah_csum_d2(&v, &result)
	return
}

@(purr = "Math.Csum({0})")
csum_d3 :: proc "contextless" (v: [3]f64) -> (result: f64) {
	v := v
	cheetah_csum_d3(&v, &result)
	return
}

@(purr = "Math.Csum({0})")
csum_d4 :: proc "contextless" (v: [4]f64) -> (result: f64) {
	v := v
	cheetah_csum_d4(&v, &result)
	return
}

@(purr = "Math.Cmin({0})")
cmin_f2 :: proc "contextless" (v: [2]f32) -> (result: f32) {
	v := v
	cheetah_cmin_f2(&v, &result)
	return
}

@(purr = "Math.Cmin({0})")
cmin_f3 :: proc "contextless" (v: [3]f32) -> (result: f32) {
	v := v
	cheetah_cmin_f3(&v, &result)
	return
}

@(purr = "Math.Cmin({0})")
cmin_f4 :: proc "contextless" (v: [4]f32) -> (result: f32) {
	v := v
	cheetah_cmin_f4(&v, &result)
	return
}

@(purr = "Math.Cmin({0})")
cmin_d2 :: proc "contextless" (v: [2]f64) -> (result: f64) {
	v := v
	cheetah_cmin_d2(&v, &result)
	return
}

@(purr = "Math.Cmin({0})")
cmin_d3 :: proc "contextless" (v: [3]f64) -> (result: f64) {
	v := v
	cheetah_cmin_d3(&v, &result)
	return
}

@(purr = "Math.Cmin({0})")
cmin_d4 :: proc "contextless" (v: [4]f64) -> (result: f64) {
	v := v
	cheetah_cmin_d4(&v, &result)
	return
}

@(purr = "Math.Cmax({0})")
cmax_f2 :: proc "contextless" (v: [2]f32) -> (result: f32) {
	v := v
	cheetah_cmax_f2(&v, &result)
	return
}

@(purr = "Math.Cmax({0})")
cmax_f3 :: proc "contextless" (v: [3]f32) -> (result: f32) {
	v := v
	cheetah_cmax_f3(&v, &result)
	return
}

@(purr = "Math.Cmax({0})")
cmax_f4 :: proc "contextless" (v: [4]f32) -> (result: f32) {
	v := v
	cheetah_cmax_f4(&v, &result)
	return
}

@(purr = "Math.Cmax({0})")
cmax_d2 :: proc "contextless" (v: [2]f64) -> (result: f64) {
	v := v
	cheetah_cmax_d2(&v, &result)
	return
}

@(purr = "Math.Cmax({0})")
cmax_d3 :: proc "contextless" (v: [3]f64) -> (result: f64) {
	v := v
	cheetah_cmax_d3(&v, &result)
	return
}

@(purr = "Math.Cmax({0})")
cmax_d4 :: proc "contextless" (v: [4]f64) -> (result: f64) {
	v := v
	cheetah_cmax_d4(&v, &result)
	return
}

@(purr = "Math.Cross({0}, {1})")
cross_f3 :: proc "contextless" (a: [3]f32, b: [3]f32) -> (result: [3]f32) {
	a := a
	b := b
	cheetah_cross_f3(&a, &b, &result)
	return
}

@(purr = "Math.Cross({0}, {1})")
cross_d3 :: proc "contextless" (a: [3]f64, b: [3]f64) -> (result: [3]f64) {
	a := a
	b := b
	cheetah_cross_d3(&a, &b, &result)
	return
}

@(purr = "Math.AsInt({0})")
as_int_f :: proc "contextless" (x: f32) -> (result: i32) {
	x := x
	cheetah_asint_f(&x, &result)
	return
}

@(purr = "Math.AsInt({0})")
as_int_f2 :: proc "contextless" (x: [2]f32) -> (result: [2]i32) {
	x := x
	cheetah_asint_f2(&x, &result)
	return
}

@(purr = "Math.AsInt({0})")
as_int_f3 :: proc "contextless" (x: [3]f32) -> (result: [3]i32) {
	x := x
	cheetah_asint_f3(&x, &result)
	return
}

@(purr = "Math.AsInt({0})")
as_int_f4 :: proc "contextless" (x: [4]f32) -> (result: [4]i32) {
	x := x
	cheetah_asint_f4(&x, &result)
	return
}

@(purr = "Math.AsFloat({0})")
as_float_i :: proc "contextless" (x: i32) -> (result: f32) {
	x := x
	cheetah_asfloat_i(&x, &result)
	return
}

@(purr = "Math.AsFloat({0})")
as_float_i2 :: proc "contextless" (x: [2]i32) -> (result: [2]f32) {
	x := x
	cheetah_asfloat_i2(&x, &result)
	return
}

@(purr = "Math.AsFloat({0})")
as_float_i3 :: proc "contextless" (x: [3]i32) -> (result: [3]f32) {
	x := x
	cheetah_asfloat_i3(&x, &result)
	return
}

@(purr = "Math.AsFloat({0})")
as_float_i4 :: proc "contextless" (x: [4]i32) -> (result: [4]f32) {
	x := x
	cheetah_asfloat_i4(&x, &result)
	return
}

@(purr = "Math.Hash({0})")
hash_i :: proc "contextless" (x: i32) -> (result: i32) {
	x := x
	cheetah_hash_i(&x, &result)
	return
}

@(purr = "Math.Hash({0})")
hash_i2 :: proc "contextless" (x: [2]i32) -> (result: i32) {
	x := x
	cheetah_hash_i2(&x, &result)
	return
}

@(purr = "Math.Hash({0})")
hash_i3 :: proc "contextless" (x: [3]i32) -> (result: i32) {
	x := x
	cheetah_hash_i3(&x, &result)
	return
}

@(purr = "Math.Hash({0})")
hash_i4 :: proc "contextless" (x: [4]i32) -> (result: i32) {
	x := x
	cheetah_hash_i4(&x, &result)
	return
}

@(purr = "Math.Hash({0})")
hash_l :: proc "contextless" (x: i64) -> (result: i32) {
	x := x
	cheetah_hash_l(&x, &result)
	return
}

@(purr = "Math.Hash({0})")
hash_f :: proc "contextless" (x: f32) -> (result: i32) {
	x := x
	cheetah_hash_f(&x, &result)
	return
}

@(purr = "Math.Hash({0})")
hash_f2 :: proc "contextless" (x: [2]f32) -> (result: i32) {
	x := x
	cheetah_hash_f2(&x, &result)
	return
}

@(purr = "Math.Hash({0})")
hash_f3 :: proc "contextless" (x: [3]f32) -> (result: i32) {
	x := x
	cheetah_hash_f3(&x, &result)
	return
}

@(purr = "Math.Hash({0})")
hash_f4 :: proc "contextless" (x: [4]f32) -> (result: i32) {
	x := x
	cheetah_hash_f4(&x, &result)
	return
}

@(purr = "Math.Hash({0})")
hash_d :: proc "contextless" (x: f64) -> (result: i32) {
	x := x
	cheetah_hash_d(&x, &result)
	return
}

@(purr = "Math.Hash({0})")
hash_d2 :: proc "contextless" (x: [2]f64) -> (result: i32) {
	x := x
	cheetah_hash_d2(&x, &result)
	return
}

@(purr = "Math.Hash({0})")
hash_d3 :: proc "contextless" (x: [3]f64) -> (result: i32) {
	x := x
	cheetah_hash_d3(&x, &result)
	return
}

@(purr = "Math.Hash({0})")
hash_d4 :: proc "contextless" (x: [4]f64) -> (result: i32) {
	x := x
	cheetah_hash_d4(&x, &result)
	return
}

@(purr = "Math.Perlin({0}, {1})")
perlin_f2 :: proc "contextless" (at: [2]f32, seed: i32 = 0) -> (result: f32) {
	at := at
	seed := seed
	cheetah_perlin_f2(&at, &seed, &result)
	return
}

@(purr = "Math.Perlin({0}, {1})")
perlin_f3 :: proc "contextless" (at: [3]f32, seed: i32 = 0) -> (result: f32) {
	at := at
	seed := seed
	cheetah_perlin_f3(&at, &seed, &result)
	return
}

@(purr = "Math.Simplex({0}, {1})")
simplex_f2 :: proc "contextless" (at: [2]f32, seed: i32 = 0) -> (result: f32) {
	at := at
	seed := seed
	cheetah_simplex_f2(&at, &seed, &result)
	return
}

@(purr = "Math.Simplex({0}, {1})")
simplex_f3 :: proc "contextless" (at: [3]f32, seed: i32 = 0) -> (result: f32) {
	at := at
	seed := seed
	cheetah_simplex_f3(&at, &seed, &result)
	return
}

@(purr = "Math.Cellular({0}, {1})")
cellular_f2 :: proc "contextless" (at: [2]f32, seed: i32 = 0) -> (result: [2]f32) {
	at := at
	seed := seed
	cheetah_cellular_f2(&at, &seed, &result)
	return
}

@(purr = "Math.Cellular({0}, {1})")
cellular_f3 :: proc "contextless" (at: [3]f32, seed: i32 = 0) -> (result: [2]f32) {
	at := at
	seed := seed
	cheetah_cellular_f3(&at, &seed, &result)
	return
}

@(purr = "Math.EaseIn({0})")
ease_in_f :: proc "contextless" (t: f32) -> (result: f32) {
	t := t
	cheetah_ease_in_f(&t, &result)
	return
}

@(purr = "Math.EaseOut({0})")
ease_out_f :: proc "contextless" (t: f32) -> (result: f32) {
	t := t
	cheetah_ease_out_f(&t, &result)
	return
}

@(purr = "Math.EaseInOut({0})")
ease_in_out_f :: proc "contextless" (t: f32) -> (result: f32) {
	t := t
	cheetah_ease_in_out_f(&t, &result)
	return
}

@(purr = "Math.EaseInBack({0})")
ease_in_back_f :: proc "contextless" (t: f32) -> (result: f32) {
	t := t
	cheetah_ease_in_back_f(&t, &result)
	return
}

@(purr = "Math.EaseOutBack({0})")
ease_out_back_f :: proc "contextless" (t: f32) -> (result: f32) {
	t := t
	cheetah_ease_out_back_f(&t, &result)
	return
}

@(purr = "Math.MoveTowards({0}, {1}, {2})")
move_towards_f :: proc "contextless" (current: f32, target: f32, step: f32) -> (result: f32) {
	current := current
	target := target
	step := step
	cheetah_movetowards_f(&current, &target, &step, &result)
	return
}

@(purr = "Math.MoveTowards({0}, {1}, {2})")
move_towards_f2 :: proc "contextless" (current: [2]f32, target: [2]f32, step: f32) -> (result: [2]f32) {
	current := current
	target := target
	step := step
	cheetah_movetowards_f2(&current, &target, &step, &result)
	return
}

@(purr = "Math.MoveTowards({0}, {1}, {2})")
move_towards_f3 :: proc "contextless" (current: [3]f32, target: [3]f32, step: f32) -> (result: [3]f32) {
	current := current
	target := target
	step := step
	cheetah_movetowards_f3(&current, &target, &step, &result)
	return
}

@(purr = "Math.Damp({0}, {1}, {2}, {3})")
damp_f :: proc "contextless" (current: f32, target: f32, rate: f32, dt: f32) -> (result: f32) {
	current := current
	target := target
	rate := rate
	dt := dt
	cheetah_damp_f(&current, &target, &rate, &dt, &result)
	return
}

@(purr = "Math.Damp({0}, {1}, {2}, {3})")
damp_f2 :: proc "contextless" (current: [2]f32, target: [2]f32, rate: f32, dt: f32) -> (result: [2]f32) {
	current := current
	target := target
	rate := rate
	dt := dt
	cheetah_damp_f2(&current, &target, &rate, &dt, &result)
	return
}

@(purr = "Math.Damp({0}, {1}, {2}, {3})")
damp_f3 :: proc "contextless" (current: [3]f32, target: [3]f32, rate: f32, dt: f32) -> (result: [3]f32) {
	current := current
	target := target
	rate := rate
	dt := dt
	cheetah_damp_f3(&current, &target, &rate, &dt, &result)
	return
}

@(purr = "Math.DeltaAngle({0}, {1})")
delta_angle_f :: proc "contextless" (from: f32, to: f32) -> (result: f32) {
	from := from
	to := to
	cheetah_deltaangle_f(&from, &to, &result)
	return
}

@(purr = "Math.WrapAngle({0})")
wrap_angle_f :: proc "contextless" (angle: f32) -> (result: f32) {
	angle := angle
	cheetah_wrapangle_f(&angle, &result)
	return
}

@(purr = "Math.MoveTowardsAngle({0}, {1}, {2})")
move_towards_angle_f :: proc "contextless" (current: f32, target: f32, step: f32) -> (result: f32) {
	current := current
	target := target
	step := step
	cheetah_movetowardsangle_f(&current, &target, &step, &result)
	return
}

@(purr = "Math.Dot({0}, {1})")
dot_q :: proc "contextless" (a: quaternion128, b: quaternion128) -> (result: f32) {
	a := a
	b := b
	cheetah_dot_q(&a, &b, &result)
	return
}

@(purr = "Math.Normalize({0})")
normalize_q :: proc "contextless" (q: quaternion128) -> (result: quaternion128) {
	q := q
	cheetah_normalize_q(&q, &result)
	return
}

@(purr = "Math.Mul({0}, {1})")
mul_q :: proc "contextless" (a: quaternion128, b: quaternion128) -> (result: quaternion128) {
	a := a
	b := b
	cheetah_mul_q(&a, &b, &result)
	return
}

@(purr = "Math.Rotate({0}, {1})")
rotate_q :: proc "contextless" (rotation: quaternion128, v: [3]f32) -> (result: [3]f32) {
	rotation := rotation
	v := v
	cheetah_rotate_q(&rotation, &v, &result)
	return
}

@(purr = "Math.Inverse({0})")
inverse_q :: proc "contextless" (q: quaternion128) -> (result: quaternion128) {
	q := q
	cheetah_inverse_q(&q, &result)
	return
}

@(purr = "Math.Conjugate({0})")
conjugate_q :: proc "contextless" (q: quaternion128) -> (result: quaternion128) {
	q := q
	cheetah_conjugate_q(&q, &result)
	return
}

@(purr = "Math.Slerp({0}, {1}, {2})")
slerp_q :: proc "contextless" (a: quaternion128, b: quaternion128, t: f32) -> (result: quaternion128) {
	a := a
	b := b
	t := t
	cheetah_slerp_q(&a, &b, &t, &result)
	return
}

@(purr = "Math.Nlerp({0}, {1}, {2})")
nlerp_q :: proc "contextless" (a: quaternion128, b: quaternion128, t: f32) -> (result: quaternion128) {
	a := a
	b := b
	t := t
	cheetah_nlerp_q(&a, &b, &t, &result)
	return
}

@(purr = "Math.Forward({0})")
forward_q :: proc "contextless" (q: quaternion128) -> (result: [3]f32) {
	q := q
	cheetah_forward_q(&q, &result)
	return
}

@(purr = "Math.Up({0})")
up_q :: proc "contextless" (q: quaternion128) -> (result: [3]f32) {
	q := q
	cheetah_up_q(&q, &result)
	return
}

@(purr = "Math.Right({0})")
right_q :: proc "contextless" (q: quaternion128) -> (result: [3]f32) {
	q := q
	cheetah_right_q(&q, &result)
	return
}

@(purr = "Math.Angle({0}, {1})")
angle_q :: proc "contextless" (a: quaternion128, b: quaternion128) -> (result: f32) {
	a := a
	b := b
	cheetah_angle_q(&a, &b, &result)
	return
}

@(purr = "quaternion.AxisAngle({0}, {1})")
axis_angle_q :: proc "contextless" (axis: [3]f32, angle: f32) -> (result: quaternion128) {
	axis := axis
	angle := angle
	cheetah_axisangle_q(&axis, &angle, &result)
	return
}

@(purr = "quaternion.Euler({0})")
euler_q :: proc "contextless" (radians: [3]f32) -> (result: quaternion128) {
	radians := radians
	cheetah_euler_q(&radians, &result)
	return
}

@(purr = "quaternion.LookRotation({0}, {1})")
look_rotation_q :: proc "contextless" (forward: [3]f32, up: [3]f32) -> (result: quaternion128) {
	forward := forward
	up := up
	cheetah_lookrotation_q(&forward, &up, &result)
	return
}

@(purr = "quaternion.FromToRotation({0}, {1})")
from_to_rotation_q :: proc "contextless" (from: [3]f32, to: [3]f32) -> (result: quaternion128) {
	from := from
	to := to
	cheetah_fromto_q(&from, &to, &result)
	return
}

@(purr = "Math.Mul({0}, {1})")
mul_f2x2 :: proc "contextless" (a: matrix[2, 2]f32, b: matrix[2, 2]f32) -> (result: matrix[2, 2]f32) {
	a := a
	b := b
	cheetah_mul_f2x2(&a, &b, &result)
	return
}

@(purr = "Math.Mul({0}, {1})")
mul_f3x3 :: proc "contextless" (a: matrix[3, 3]f32, b: matrix[3, 3]f32) -> (result: matrix[3, 3]f32) {
	a := a
	b := b
	cheetah_mul_f3x3(&a, &b, &result)
	return
}

@(purr = "Math.Mul({0}, {1})")
mul_f4x4 :: proc "contextless" (a: matrix[4, 4]f32, b: matrix[4, 4]f32) -> (result: matrix[4, 4]f32) {
	a := a
	b := b
	cheetah_mul_f4x4(&a, &b, &result)
	return
}

@(purr = "Math.Mul({0}, {1})")
mul_f2x2_f2 :: proc "contextless" (m: matrix[2, 2]f32, v: [2]f32) -> (result: [2]f32) {
	m := m
	v := v
	cheetah_mul_f2x2_f2(&m, &v, &result)
	return
}

@(purr = "Math.Mul({0}, {1})")
mul_f3x3_f3 :: proc "contextless" (m: matrix[3, 3]f32, v: [3]f32) -> (result: [3]f32) {
	m := m
	v := v
	cheetah_mul_f3x3_f3(&m, &v, &result)
	return
}

@(purr = "Math.Mul({0}, {1})")
mul_f4x4_f4 :: proc "contextless" (m: matrix[4, 4]f32, v: [4]f32) -> (result: [4]f32) {
	m := m
	v := v
	cheetah_mul_f4x4_f4(&m, &v, &result)
	return
}

@(purr = "Math.Transpose({0})")
transpose_f2x2 :: proc "contextless" (m: matrix[2, 2]f32) -> (result: matrix[2, 2]f32) {
	m := m
	cheetah_transpose_f2x2(&m, &result)
	return
}

@(purr = "Math.Transpose({0})")
transpose_f3x3 :: proc "contextless" (m: matrix[3, 3]f32) -> (result: matrix[3, 3]f32) {
	m := m
	cheetah_transpose_f3x3(&m, &result)
	return
}

@(purr = "Math.Transpose({0})")
transpose_f4x4 :: proc "contextless" (m: matrix[4, 4]f32) -> (result: matrix[4, 4]f32) {
	m := m
	cheetah_transpose_f4x4(&m, &result)
	return
}

@(purr = "Math.Inverse({0})")
inverse_f2x2 :: proc "contextless" (m: matrix[2, 2]f32) -> (result: matrix[2, 2]f32) {
	m := m
	cheetah_inverse_f2x2(&m, &result)
	return
}

@(purr = "Math.Inverse({0})")
inverse_f3x3 :: proc "contextless" (m: matrix[3, 3]f32) -> (result: matrix[3, 3]f32) {
	m := m
	cheetah_inverse_f3x3(&m, &result)
	return
}

@(purr = "Math.Inverse({0})")
inverse_f4x4 :: proc "contextless" (m: matrix[4, 4]f32) -> (result: matrix[4, 4]f32) {
	m := m
	cheetah_inverse_f4x4(&m, &result)
	return
}

@(purr = "Math.Determinant({0})")
determinant_f2x2 :: proc "contextless" (m: matrix[2, 2]f32) -> (result: f32) {
	m := m
	cheetah_determinant_f2x2(&m, &result)
	return
}

@(purr = "Math.Determinant({0})")
determinant_f3x3 :: proc "contextless" (m: matrix[3, 3]f32) -> (result: f32) {
	m := m
	cheetah_determinant_f3x3(&m, &result)
	return
}

@(purr = "Math.Determinant({0})")
determinant_f4x4 :: proc "contextless" (m: matrix[4, 4]f32) -> (result: f32) {
	m := m
	cheetah_determinant_f4x4(&m, &result)
	return
}

@(purr = "Math.Transform({0}, {1})")
transform_point_f4x4 :: proc "contextless" (m: matrix[4, 4]f32, point: [3]f32) -> (result: [3]f32) {
	m := m
	point := point
	cheetah_transform_f4x4(&m, &point, &result)
	return
}

@(purr = "Math.Rotate({0}, {1})")
rotate_f4x4 :: proc "contextless" (m: matrix[4, 4]f32, v: [3]f32) -> (result: [3]f32) {
	m := m
	v := v
	cheetah_rotate_f4x4(&m, &v, &result)
	return
}

@(purr = "float4x4.TRS({0}, {1}, {2})")
trs_f4x4 :: proc "contextless" (
	translation: [3]f32,
	rotation: quaternion128,
	scale: [3]f32,
) -> (
	result: matrix[4, 4]f32,
) {
	translation := translation
	rotation := rotation
	scale := scale
	cheetah_trs_f4x4(&translation, &rotation, &scale, &result)
	return
}

@(purr = "float4x4.Translate({0})")
translate_f4x4 :: proc "contextless" (translation: [3]f32) -> (result: matrix[4, 4]f32) {
	translation := translation
	cheetah_translate_f4x4(&translation, &result)
	return
}

@(purr = "float4x4.Scale({0})")
scaling_f4x4 :: proc "contextless" (scale: [3]f32) -> (result: matrix[4, 4]f32) {
	scale := scale
	cheetah_scaling_f4x4(&scale, &result)
	return
}

@(purr = "float4x4.PerspectiveFov({0}, {1}, {2}, {3})")
perspective_fov_f4x4 :: proc "contextless" (
	vertical_fov: f32,
	aspect: f32,
	near: f32,
	far: f32,
) -> (
	result: matrix[4, 4]f32,
) {
	vertical_fov := vertical_fov
	aspect := aspect
	near := near
	far := far
	cheetah_perspectivefov_f4x4(&vertical_fov, &aspect, &near, &far, &result)
	return
}

@(purr = "float4x4.Ortho({0}, {1}, {2}, {3})")
ortho_f4x4 :: proc "contextless" (width: f32, height: f32, near: f32, far: f32) -> (result: matrix[4, 4]f32) {
	width := width
	height := height
	near := near
	far := far
	cheetah_ortho_f4x4(&width, &height, &near, &far, &result)
	return
}

@(purr = "Math.Mul({0}, {1})")
mul_d2x2 :: proc "contextless" (a: matrix[2, 2]f64, b: matrix[2, 2]f64) -> (result: matrix[2, 2]f64) {
	a := a
	b := b
	cheetah_mul_d2x2(&a, &b, &result)
	return
}

@(purr = "Math.Mul({0}, {1})")
mul_d3x3 :: proc "contextless" (a: matrix[3, 3]f64, b: matrix[3, 3]f64) -> (result: matrix[3, 3]f64) {
	a := a
	b := b
	cheetah_mul_d3x3(&a, &b, &result)
	return
}

@(purr = "Math.Mul({0}, {1})")
mul_d4x4 :: proc "contextless" (a: matrix[4, 4]f64, b: matrix[4, 4]f64) -> (result: matrix[4, 4]f64) {
	a := a
	b := b
	cheetah_mul_d4x4(&a, &b, &result)
	return
}

@(purr = "Math.Mul({0}, {1})")
mul_d2x2_d2 :: proc "contextless" (m: matrix[2, 2]f64, v: [2]f64) -> (result: [2]f64) {
	m := m
	v := v
	cheetah_mul_d2x2_d2(&m, &v, &result)
	return
}

@(purr = "Math.Mul({0}, {1})")
mul_d3x3_d3 :: proc "contextless" (m: matrix[3, 3]f64, v: [3]f64) -> (result: [3]f64) {
	m := m
	v := v
	cheetah_mul_d3x3_d3(&m, &v, &result)
	return
}

@(purr = "Math.Mul({0}, {1})")
mul_d4x4_d4 :: proc "contextless" (m: matrix[4, 4]f64, v: [4]f64) -> (result: [4]f64) {
	m := m
	v := v
	cheetah_mul_d4x4_d4(&m, &v, &result)
	return
}

@(purr = "Math.Transpose({0})")
transpose_d4x4 :: proc "contextless" (m: matrix[4, 4]f64) -> (result: matrix[4, 4]f64) {
	m := m
	cheetah_transpose_d4x4(&m, &result)
	return
}

@(purr = "Math.Inverse({0})")
inverse_d4x4 :: proc "contextless" (m: matrix[4, 4]f64) -> (result: matrix[4, 4]f64) {
	m := m
	cheetah_inverse_d4x4(&m, &result)
	return
}

@(purr = "Math.Determinant({0})")
determinant_d4x4 :: proc "contextless" (m: matrix[4, 4]f64) -> (result: f64) {
	m := m
	cheetah_determinant_d4x4(&m, &result)
	return
}
