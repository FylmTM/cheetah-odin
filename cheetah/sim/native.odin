// Cheetah's own C, for native Odin: a view, a test or a tool that calls what the rules call gets the same bits. The
// rules never come here, as a match has these built in. `build.native_objects` compiles both files from ../native.
package sim

foreign import native {"../../.build/native/native.o", "../../.build/native/math64.o"}

@(private, default_calling_convention = "c")
foreign native {
	cheetah_abs_f :: proc(x, result: rawptr) ---
	cheetah_abs_f2 :: proc(x, result: rawptr) ---
	cheetah_abs_f3 :: proc(x, result: rawptr) ---
	cheetah_abs_f4 :: proc(x, result: rawptr) ---
	cheetah_abs_d :: proc(x, result: rawptr) ---
	cheetah_abs_d2 :: proc(x, result: rawptr) ---
	cheetah_abs_d3 :: proc(x, result: rawptr) ---
	cheetah_abs_d4 :: proc(x, result: rawptr) ---
	cheetah_abs_i :: proc(x, result: rawptr) ---
	cheetah_abs_i2 :: proc(x, result: rawptr) ---
	cheetah_abs_i3 :: proc(x, result: rawptr) ---
	cheetah_abs_i4 :: proc(x, result: rawptr) ---
	cheetah_abs_l :: proc(x, result: rawptr) ---
	cheetah_sign_f :: proc(x, result: rawptr) ---
	cheetah_sign_f2 :: proc(x, result: rawptr) ---
	cheetah_sign_f3 :: proc(x, result: rawptr) ---
	cheetah_sign_f4 :: proc(x, result: rawptr) ---
	cheetah_sign_d :: proc(x, result: rawptr) ---
	cheetah_sign_d2 :: proc(x, result: rawptr) ---
	cheetah_sign_d3 :: proc(x, result: rawptr) ---
	cheetah_sign_d4 :: proc(x, result: rawptr) ---
	cheetah_sign_i :: proc(x, result: rawptr) ---
	cheetah_sign_i2 :: proc(x, result: rawptr) ---
	cheetah_sign_i3 :: proc(x, result: rawptr) ---
	cheetah_sign_i4 :: proc(x, result: rawptr) ---
	cheetah_sign_l :: proc(x, result: rawptr) ---
	cheetah_min_f :: proc(a, b, result: rawptr) ---
	cheetah_min_f2 :: proc(a, b, result: rawptr) ---
	cheetah_min_f3 :: proc(a, b, result: rawptr) ---
	cheetah_min_f4 :: proc(a, b, result: rawptr) ---
	cheetah_min_d :: proc(a, b, result: rawptr) ---
	cheetah_min_d2 :: proc(a, b, result: rawptr) ---
	cheetah_min_d3 :: proc(a, b, result: rawptr) ---
	cheetah_min_d4 :: proc(a, b, result: rawptr) ---
	cheetah_min_i :: proc(a, b, result: rawptr) ---
	cheetah_min_i2 :: proc(a, b, result: rawptr) ---
	cheetah_min_i3 :: proc(a, b, result: rawptr) ---
	cheetah_min_i4 :: proc(a, b, result: rawptr) ---
	cheetah_min_l :: proc(a, b, result: rawptr) ---
	cheetah_max_f :: proc(a, b, result: rawptr) ---
	cheetah_max_f2 :: proc(a, b, result: rawptr) ---
	cheetah_max_f3 :: proc(a, b, result: rawptr) ---
	cheetah_max_f4 :: proc(a, b, result: rawptr) ---
	cheetah_max_d :: proc(a, b, result: rawptr) ---
	cheetah_max_d2 :: proc(a, b, result: rawptr) ---
	cheetah_max_d3 :: proc(a, b, result: rawptr) ---
	cheetah_max_d4 :: proc(a, b, result: rawptr) ---
	cheetah_max_i :: proc(a, b, result: rawptr) ---
	cheetah_max_i2 :: proc(a, b, result: rawptr) ---
	cheetah_max_i3 :: proc(a, b, result: rawptr) ---
	cheetah_max_i4 :: proc(a, b, result: rawptr) ---
	cheetah_max_l :: proc(a, b, result: rawptr) ---
	cheetah_clamp_f :: proc(x, low, high, result: rawptr) ---
	cheetah_clamp_f2 :: proc(x, low, high, result: rawptr) ---
	cheetah_clamp_f3 :: proc(x, low, high, result: rawptr) ---
	cheetah_clamp_f4 :: proc(x, low, high, result: rawptr) ---
	cheetah_clamp_d :: proc(x, low, high, result: rawptr) ---
	cheetah_clamp_d2 :: proc(x, low, high, result: rawptr) ---
	cheetah_clamp_d3 :: proc(x, low, high, result: rawptr) ---
	cheetah_clamp_d4 :: proc(x, low, high, result: rawptr) ---
	cheetah_clamp_i :: proc(x, low, high, result: rawptr) ---
	cheetah_clamp_i2 :: proc(x, low, high, result: rawptr) ---
	cheetah_clamp_i3 :: proc(x, low, high, result: rawptr) ---
	cheetah_clamp_i4 :: proc(x, low, high, result: rawptr) ---
	cheetah_clamp_l :: proc(x, low, high, result: rawptr) ---
	cheetah_floor_f :: proc(x, result: rawptr) ---
	cheetah_floor_f2 :: proc(x, result: rawptr) ---
	cheetah_floor_f3 :: proc(x, result: rawptr) ---
	cheetah_floor_f4 :: proc(x, result: rawptr) ---
	cheetah_floor_d :: proc(x, result: rawptr) ---
	cheetah_floor_d2 :: proc(x, result: rawptr) ---
	cheetah_floor_d3 :: proc(x, result: rawptr) ---
	cheetah_floor_d4 :: proc(x, result: rawptr) ---
	cheetah_ceil_f :: proc(x, result: rawptr) ---
	cheetah_ceil_f2 :: proc(x, result: rawptr) ---
	cheetah_ceil_f3 :: proc(x, result: rawptr) ---
	cheetah_ceil_f4 :: proc(x, result: rawptr) ---
	cheetah_ceil_d :: proc(x, result: rawptr) ---
	cheetah_ceil_d2 :: proc(x, result: rawptr) ---
	cheetah_ceil_d3 :: proc(x, result: rawptr) ---
	cheetah_ceil_d4 :: proc(x, result: rawptr) ---
	cheetah_round_f :: proc(x, result: rawptr) ---
	cheetah_round_f2 :: proc(x, result: rawptr) ---
	cheetah_round_f3 :: proc(x, result: rawptr) ---
	cheetah_round_f4 :: proc(x, result: rawptr) ---
	cheetah_round_d :: proc(x, result: rawptr) ---
	cheetah_round_d2 :: proc(x, result: rawptr) ---
	cheetah_round_d3 :: proc(x, result: rawptr) ---
	cheetah_round_d4 :: proc(x, result: rawptr) ---
	cheetah_trunc_f :: proc(x, result: rawptr) ---
	cheetah_trunc_f2 :: proc(x, result: rawptr) ---
	cheetah_trunc_f3 :: proc(x, result: rawptr) ---
	cheetah_trunc_f4 :: proc(x, result: rawptr) ---
	cheetah_trunc_d :: proc(x, result: rawptr) ---
	cheetah_trunc_d2 :: proc(x, result: rawptr) ---
	cheetah_trunc_d3 :: proc(x, result: rawptr) ---
	cheetah_trunc_d4 :: proc(x, result: rawptr) ---
	cheetah_frac_f :: proc(x, result: rawptr) ---
	cheetah_frac_f2 :: proc(x, result: rawptr) ---
	cheetah_frac_f3 :: proc(x, result: rawptr) ---
	cheetah_frac_f4 :: proc(x, result: rawptr) ---
	cheetah_frac_d :: proc(x, result: rawptr) ---
	cheetah_frac_d2 :: proc(x, result: rawptr) ---
	cheetah_frac_d3 :: proc(x, result: rawptr) ---
	cheetah_frac_d4 :: proc(x, result: rawptr) ---
	cheetah_sqrt_f :: proc(x, result: rawptr) ---
	cheetah_sqrt_f2 :: proc(x, result: rawptr) ---
	cheetah_sqrt_f3 :: proc(x, result: rawptr) ---
	cheetah_sqrt_f4 :: proc(x, result: rawptr) ---
	cheetah_sqrt_d :: proc(x, result: rawptr) ---
	cheetah_sqrt_d2 :: proc(x, result: rawptr) ---
	cheetah_sqrt_d3 :: proc(x, result: rawptr) ---
	cheetah_sqrt_d4 :: proc(x, result: rawptr) ---
	cheetah_rsqrt_f :: proc(x, result: rawptr) ---
	cheetah_rsqrt_f2 :: proc(x, result: rawptr) ---
	cheetah_rsqrt_f3 :: proc(x, result: rawptr) ---
	cheetah_rsqrt_f4 :: proc(x, result: rawptr) ---
	cheetah_rsqrt_d :: proc(x, result: rawptr) ---
	cheetah_rsqrt_d2 :: proc(x, result: rawptr) ---
	cheetah_rsqrt_d3 :: proc(x, result: rawptr) ---
	cheetah_rsqrt_d4 :: proc(x, result: rawptr) ---
	cheetah_saturate_f :: proc(x, result: rawptr) ---
	cheetah_saturate_f2 :: proc(x, result: rawptr) ---
	cheetah_saturate_f3 :: proc(x, result: rawptr) ---
	cheetah_saturate_f4 :: proc(x, result: rawptr) ---
	cheetah_saturate_d :: proc(x, result: rawptr) ---
	cheetah_saturate_d2 :: proc(x, result: rawptr) ---
	cheetah_saturate_d3 :: proc(x, result: rawptr) ---
	cheetah_saturate_d4 :: proc(x, result: rawptr) ---
	cheetah_radians_f :: proc(x, result: rawptr) ---
	cheetah_radians_f2 :: proc(x, result: rawptr) ---
	cheetah_radians_f3 :: proc(x, result: rawptr) ---
	cheetah_radians_f4 :: proc(x, result: rawptr) ---
	cheetah_radians_d :: proc(x, result: rawptr) ---
	cheetah_radians_d2 :: proc(x, result: rawptr) ---
	cheetah_radians_d3 :: proc(x, result: rawptr) ---
	cheetah_radians_d4 :: proc(x, result: rawptr) ---
	cheetah_degrees_f :: proc(x, result: rawptr) ---
	cheetah_degrees_f2 :: proc(x, result: rawptr) ---
	cheetah_degrees_f3 :: proc(x, result: rawptr) ---
	cheetah_degrees_f4 :: proc(x, result: rawptr) ---
	cheetah_degrees_d :: proc(x, result: rawptr) ---
	cheetah_degrees_d2 :: proc(x, result: rawptr) ---
	cheetah_degrees_d3 :: proc(x, result: rawptr) ---
	cheetah_degrees_d4 :: proc(x, result: rawptr) ---
	cheetah_sin_f :: proc(x, result: rawptr) ---
	cheetah_sin_f2 :: proc(x, result: rawptr) ---
	cheetah_sin_f3 :: proc(x, result: rawptr) ---
	cheetah_sin_f4 :: proc(x, result: rawptr) ---
	cheetah_sin_d :: proc(x, result: rawptr) ---
	cheetah_sin_d2 :: proc(x, result: rawptr) ---
	cheetah_sin_d3 :: proc(x, result: rawptr) ---
	cheetah_sin_d4 :: proc(x, result: rawptr) ---
	cheetah_cos_f :: proc(x, result: rawptr) ---
	cheetah_cos_f2 :: proc(x, result: rawptr) ---
	cheetah_cos_f3 :: proc(x, result: rawptr) ---
	cheetah_cos_f4 :: proc(x, result: rawptr) ---
	cheetah_cos_d :: proc(x, result: rawptr) ---
	cheetah_cos_d2 :: proc(x, result: rawptr) ---
	cheetah_cos_d3 :: proc(x, result: rawptr) ---
	cheetah_cos_d4 :: proc(x, result: rawptr) ---
	cheetah_tan_f :: proc(x, result: rawptr) ---
	cheetah_tan_f2 :: proc(x, result: rawptr) ---
	cheetah_tan_f3 :: proc(x, result: rawptr) ---
	cheetah_tan_f4 :: proc(x, result: rawptr) ---
	cheetah_tan_d :: proc(x, result: rawptr) ---
	cheetah_tan_d2 :: proc(x, result: rawptr) ---
	cheetah_tan_d3 :: proc(x, result: rawptr) ---
	cheetah_tan_d4 :: proc(x, result: rawptr) ---
	cheetah_asin_f :: proc(x, result: rawptr) ---
	cheetah_asin_f2 :: proc(x, result: rawptr) ---
	cheetah_asin_f3 :: proc(x, result: rawptr) ---
	cheetah_asin_f4 :: proc(x, result: rawptr) ---
	cheetah_asin_d :: proc(x, result: rawptr) ---
	cheetah_asin_d2 :: proc(x, result: rawptr) ---
	cheetah_asin_d3 :: proc(x, result: rawptr) ---
	cheetah_asin_d4 :: proc(x, result: rawptr) ---
	cheetah_acos_f :: proc(x, result: rawptr) ---
	cheetah_acos_f2 :: proc(x, result: rawptr) ---
	cheetah_acos_f3 :: proc(x, result: rawptr) ---
	cheetah_acos_f4 :: proc(x, result: rawptr) ---
	cheetah_acos_d :: proc(x, result: rawptr) ---
	cheetah_acos_d2 :: proc(x, result: rawptr) ---
	cheetah_acos_d3 :: proc(x, result: rawptr) ---
	cheetah_acos_d4 :: proc(x, result: rawptr) ---
	cheetah_atan_f :: proc(x, result: rawptr) ---
	cheetah_atan_f2 :: proc(x, result: rawptr) ---
	cheetah_atan_f3 :: proc(x, result: rawptr) ---
	cheetah_atan_f4 :: proc(x, result: rawptr) ---
	cheetah_atan_d :: proc(x, result: rawptr) ---
	cheetah_atan_d2 :: proc(x, result: rawptr) ---
	cheetah_atan_d3 :: proc(x, result: rawptr) ---
	cheetah_atan_d4 :: proc(x, result: rawptr) ---
	cheetah_atan2_f :: proc(y, x, result: rawptr) ---
	cheetah_atan2_f2 :: proc(y, x, result: rawptr) ---
	cheetah_atan2_f3 :: proc(y, x, result: rawptr) ---
	cheetah_atan2_f4 :: proc(y, x, result: rawptr) ---
	cheetah_atan2_d :: proc(y, x, result: rawptr) ---
	cheetah_atan2_d2 :: proc(y, x, result: rawptr) ---
	cheetah_atan2_d3 :: proc(y, x, result: rawptr) ---
	cheetah_atan2_d4 :: proc(y, x, result: rawptr) ---
	cheetah_exp_f :: proc(x, result: rawptr) ---
	cheetah_exp_f2 :: proc(x, result: rawptr) ---
	cheetah_exp_f3 :: proc(x, result: rawptr) ---
	cheetah_exp_f4 :: proc(x, result: rawptr) ---
	cheetah_exp_d :: proc(x, result: rawptr) ---
	cheetah_exp_d2 :: proc(x, result: rawptr) ---
	cheetah_exp_d3 :: proc(x, result: rawptr) ---
	cheetah_exp_d4 :: proc(x, result: rawptr) ---
	cheetah_exp2_f :: proc(x, result: rawptr) ---
	cheetah_exp2_f2 :: proc(x, result: rawptr) ---
	cheetah_exp2_f3 :: proc(x, result: rawptr) ---
	cheetah_exp2_f4 :: proc(x, result: rawptr) ---
	cheetah_exp2_d :: proc(x, result: rawptr) ---
	cheetah_exp2_d2 :: proc(x, result: rawptr) ---
	cheetah_exp2_d3 :: proc(x, result: rawptr) ---
	cheetah_exp2_d4 :: proc(x, result: rawptr) ---
	cheetah_log_f :: proc(x, result: rawptr) ---
	cheetah_log_f2 :: proc(x, result: rawptr) ---
	cheetah_log_f3 :: proc(x, result: rawptr) ---
	cheetah_log_f4 :: proc(x, result: rawptr) ---
	cheetah_log_d :: proc(x, result: rawptr) ---
	cheetah_log_d2 :: proc(x, result: rawptr) ---
	cheetah_log_d3 :: proc(x, result: rawptr) ---
	cheetah_log_d4 :: proc(x, result: rawptr) ---
	cheetah_log2_f :: proc(x, result: rawptr) ---
	cheetah_log2_f2 :: proc(x, result: rawptr) ---
	cheetah_log2_f3 :: proc(x, result: rawptr) ---
	cheetah_log2_f4 :: proc(x, result: rawptr) ---
	cheetah_log2_d :: proc(x, result: rawptr) ---
	cheetah_log2_d2 :: proc(x, result: rawptr) ---
	cheetah_log2_d3 :: proc(x, result: rawptr) ---
	cheetah_log2_d4 :: proc(x, result: rawptr) ---
	cheetah_log10_f :: proc(x, result: rawptr) ---
	cheetah_log10_f2 :: proc(x, result: rawptr) ---
	cheetah_log10_f3 :: proc(x, result: rawptr) ---
	cheetah_log10_f4 :: proc(x, result: rawptr) ---
	cheetah_log10_d :: proc(x, result: rawptr) ---
	cheetah_log10_d2 :: proc(x, result: rawptr) ---
	cheetah_log10_d3 :: proc(x, result: rawptr) ---
	cheetah_log10_d4 :: proc(x, result: rawptr) ---
	cheetah_pow_f :: proc(x, y, result: rawptr) ---
	cheetah_pow_f2 :: proc(x, y, result: rawptr) ---
	cheetah_pow_f3 :: proc(x, y, result: rawptr) ---
	cheetah_pow_f4 :: proc(x, y, result: rawptr) ---
	cheetah_pow_d :: proc(x, y, result: rawptr) ---
	cheetah_pow_d2 :: proc(x, y, result: rawptr) ---
	cheetah_pow_d3 :: proc(x, y, result: rawptr) ---
	cheetah_pow_d4 :: proc(x, y, result: rawptr) ---
	cheetah_step_f :: proc(edge, x, result: rawptr) ---
	cheetah_step_f2 :: proc(edge, x, result: rawptr) ---
	cheetah_step_f3 :: proc(edge, x, result: rawptr) ---
	cheetah_step_f4 :: proc(edge, x, result: rawptr) ---
	cheetah_step_d :: proc(edge, x, result: rawptr) ---
	cheetah_step_d2 :: proc(edge, x, result: rawptr) ---
	cheetah_step_d3 :: proc(edge, x, result: rawptr) ---
	cheetah_step_d4 :: proc(edge, x, result: rawptr) ---
	cheetah_lerp_f :: proc(a, b, t, result: rawptr) ---
	cheetah_lerp_f2 :: proc(a, b, t, result: rawptr) ---
	cheetah_lerp_f3 :: proc(a, b, t, result: rawptr) ---
	cheetah_lerp_f4 :: proc(a, b, t, result: rawptr) ---
	cheetah_lerp_d :: proc(a, b, t, result: rawptr) ---
	cheetah_lerp_d2 :: proc(a, b, t, result: rawptr) ---
	cheetah_lerp_d3 :: proc(a, b, t, result: rawptr) ---
	cheetah_lerp_d4 :: proc(a, b, t, result: rawptr) ---
	cheetah_unlerp_f :: proc(a, b, x, result: rawptr) ---
	cheetah_unlerp_f2 :: proc(a, b, x, result: rawptr) ---
	cheetah_unlerp_f3 :: proc(a, b, x, result: rawptr) ---
	cheetah_unlerp_f4 :: proc(a, b, x, result: rawptr) ---
	cheetah_unlerp_d :: proc(a, b, x, result: rawptr) ---
	cheetah_unlerp_d2 :: proc(a, b, x, result: rawptr) ---
	cheetah_unlerp_d3 :: proc(a, b, x, result: rawptr) ---
	cheetah_unlerp_d4 :: proc(a, b, x, result: rawptr) ---
	cheetah_smoothstep_f :: proc(a, b, x, result: rawptr) ---
	cheetah_smoothstep_f2 :: proc(a, b, x, result: rawptr) ---
	cheetah_smoothstep_f3 :: proc(a, b, x, result: rawptr) ---
	cheetah_smoothstep_f4 :: proc(a, b, x, result: rawptr) ---
	cheetah_smoothstep_d :: proc(a, b, x, result: rawptr) ---
	cheetah_smoothstep_d2 :: proc(a, b, x, result: rawptr) ---
	cheetah_smoothstep_d3 :: proc(a, b, x, result: rawptr) ---
	cheetah_smoothstep_d4 :: proc(a, b, x, result: rawptr) ---
	cheetah_dot_f2 :: proc(a, b, result: rawptr) ---
	cheetah_dot_f3 :: proc(a, b, result: rawptr) ---
	cheetah_dot_f4 :: proc(a, b, result: rawptr) ---
	cheetah_dot_d2 :: proc(a, b, result: rawptr) ---
	cheetah_dot_d3 :: proc(a, b, result: rawptr) ---
	cheetah_dot_d4 :: proc(a, b, result: rawptr) ---
	cheetah_length_f2 :: proc(v, result: rawptr) ---
	cheetah_length_f3 :: proc(v, result: rawptr) ---
	cheetah_length_f4 :: proc(v, result: rawptr) ---
	cheetah_length_d2 :: proc(v, result: rawptr) ---
	cheetah_length_d3 :: proc(v, result: rawptr) ---
	cheetah_length_d4 :: proc(v, result: rawptr) ---
	cheetah_lengthsq_f2 :: proc(v, result: rawptr) ---
	cheetah_lengthsq_f3 :: proc(v, result: rawptr) ---
	cheetah_lengthsq_f4 :: proc(v, result: rawptr) ---
	cheetah_lengthsq_d2 :: proc(v, result: rawptr) ---
	cheetah_lengthsq_d3 :: proc(v, result: rawptr) ---
	cheetah_lengthsq_d4 :: proc(v, result: rawptr) ---
	cheetah_distance_f2 :: proc(a, b, result: rawptr) ---
	cheetah_distance_f3 :: proc(a, b, result: rawptr) ---
	cheetah_distance_f4 :: proc(a, b, result: rawptr) ---
	cheetah_distance_d2 :: proc(a, b, result: rawptr) ---
	cheetah_distance_d3 :: proc(a, b, result: rawptr) ---
	cheetah_distance_d4 :: proc(a, b, result: rawptr) ---
	cheetah_distancesq_f2 :: proc(a, b, result: rawptr) ---
	cheetah_distancesq_f3 :: proc(a, b, result: rawptr) ---
	cheetah_distancesq_f4 :: proc(a, b, result: rawptr) ---
	cheetah_distancesq_d2 :: proc(a, b, result: rawptr) ---
	cheetah_distancesq_d3 :: proc(a, b, result: rawptr) ---
	cheetah_distancesq_d4 :: proc(a, b, result: rawptr) ---
	cheetah_normalize_f2 :: proc(v, result: rawptr) ---
	cheetah_normalize_f3 :: proc(v, result: rawptr) ---
	cheetah_normalize_f4 :: proc(v, result: rawptr) ---
	cheetah_normalize_d2 :: proc(v, result: rawptr) ---
	cheetah_normalize_d3 :: proc(v, result: rawptr) ---
	cheetah_normalize_d4 :: proc(v, result: rawptr) ---
	cheetah_reflect_f2 :: proc(direction, normal, result: rawptr) ---
	cheetah_reflect_f3 :: proc(direction, normal, result: rawptr) ---
	cheetah_reflect_f4 :: proc(direction, normal, result: rawptr) ---
	cheetah_reflect_d2 :: proc(direction, normal, result: rawptr) ---
	cheetah_reflect_d3 :: proc(direction, normal, result: rawptr) ---
	cheetah_reflect_d4 :: proc(direction, normal, result: rawptr) ---
	cheetah_csum_f2 :: proc(v, result: rawptr) ---
	cheetah_csum_f3 :: proc(v, result: rawptr) ---
	cheetah_csum_f4 :: proc(v, result: rawptr) ---
	cheetah_csum_d2 :: proc(v, result: rawptr) ---
	cheetah_csum_d3 :: proc(v, result: rawptr) ---
	cheetah_csum_d4 :: proc(v, result: rawptr) ---
	cheetah_cmin_f2 :: proc(v, result: rawptr) ---
	cheetah_cmin_f3 :: proc(v, result: rawptr) ---
	cheetah_cmin_f4 :: proc(v, result: rawptr) ---
	cheetah_cmin_d2 :: proc(v, result: rawptr) ---
	cheetah_cmin_d3 :: proc(v, result: rawptr) ---
	cheetah_cmin_d4 :: proc(v, result: rawptr) ---
	cheetah_cmax_f2 :: proc(v, result: rawptr) ---
	cheetah_cmax_f3 :: proc(v, result: rawptr) ---
	cheetah_cmax_f4 :: proc(v, result: rawptr) ---
	cheetah_cmax_d2 :: proc(v, result: rawptr) ---
	cheetah_cmax_d3 :: proc(v, result: rawptr) ---
	cheetah_cmax_d4 :: proc(v, result: rawptr) ---
	cheetah_cross_f3 :: proc(a, b, result: rawptr) ---
	cheetah_cross_d3 :: proc(a, b, result: rawptr) ---
	cheetah_asint_f :: proc(x, result: rawptr) ---
	cheetah_asint_f2 :: proc(x, result: rawptr) ---
	cheetah_asint_f3 :: proc(x, result: rawptr) ---
	cheetah_asint_f4 :: proc(x, result: rawptr) ---
	cheetah_asfloat_i :: proc(x, result: rawptr) ---
	cheetah_asfloat_i2 :: proc(x, result: rawptr) ---
	cheetah_asfloat_i3 :: proc(x, result: rawptr) ---
	cheetah_asfloat_i4 :: proc(x, result: rawptr) ---
	cheetah_hash_i :: proc(x, result: rawptr) ---
	cheetah_hash_i2 :: proc(x, result: rawptr) ---
	cheetah_hash_i3 :: proc(x, result: rawptr) ---
	cheetah_hash_i4 :: proc(x, result: rawptr) ---
	cheetah_hash_l :: proc(x, result: rawptr) ---
	cheetah_hash_f :: proc(x, result: rawptr) ---
	cheetah_hash_f2 :: proc(x, result: rawptr) ---
	cheetah_hash_f3 :: proc(x, result: rawptr) ---
	cheetah_hash_f4 :: proc(x, result: rawptr) ---
	cheetah_hash_d :: proc(x, result: rawptr) ---
	cheetah_hash_d2 :: proc(x, result: rawptr) ---
	cheetah_hash_d3 :: proc(x, result: rawptr) ---
	cheetah_hash_d4 :: proc(x, result: rawptr) ---
	cheetah_perlin_f2 :: proc(at, seed, result: rawptr) ---
	cheetah_perlin_f3 :: proc(at, seed, result: rawptr) ---
	cheetah_simplex_f2 :: proc(at, seed, result: rawptr) ---
	cheetah_simplex_f3 :: proc(at, seed, result: rawptr) ---
	cheetah_cellular_f2 :: proc(at, seed, result: rawptr) ---
	cheetah_cellular_f3 :: proc(at, seed, result: rawptr) ---
	cheetah_ease_in_f :: proc(t, result: rawptr) ---
	cheetah_ease_out_f :: proc(t, result: rawptr) ---
	cheetah_ease_in_out_f :: proc(t, result: rawptr) ---
	cheetah_ease_in_back_f :: proc(t, result: rawptr) ---
	cheetah_ease_out_back_f :: proc(t, result: rawptr) ---
	cheetah_movetowards_f :: proc(current, target, step, result: rawptr) ---
	cheetah_movetowards_f2 :: proc(current, target, step, result: rawptr) ---
	cheetah_movetowards_f3 :: proc(current, target, step, result: rawptr) ---
	cheetah_damp_f :: proc(current, target, rate, dt, result: rawptr) ---
	cheetah_damp_f2 :: proc(current, target, rate, dt, result: rawptr) ---
	cheetah_damp_f3 :: proc(current, target, rate, dt, result: rawptr) ---
	cheetah_deltaangle_f :: proc(from, to, result: rawptr) ---
	cheetah_wrapangle_f :: proc(angle, result: rawptr) ---
	cheetah_movetowardsangle_f :: proc(current, target, step, result: rawptr) ---
	cheetah_dot_q :: proc(a, b, result: rawptr) ---
	cheetah_normalize_q :: proc(q, result: rawptr) ---
	cheetah_mul_q :: proc(a, b, result: rawptr) ---
	cheetah_rotate_q :: proc(rotation, v, result: rawptr) ---
	cheetah_inverse_q :: proc(q, result: rawptr) ---
	cheetah_conjugate_q :: proc(q, result: rawptr) ---
	cheetah_slerp_q :: proc(a, b, t, result: rawptr) ---
	cheetah_nlerp_q :: proc(a, b, t, result: rawptr) ---
	cheetah_forward_q :: proc(q, result: rawptr) ---
	cheetah_up_q :: proc(q, result: rawptr) ---
	cheetah_right_q :: proc(q, result: rawptr) ---
	cheetah_angle_q :: proc(a, b, result: rawptr) ---
	cheetah_axisangle_q :: proc(axis, angle, result: rawptr) ---
	cheetah_euler_q :: proc(radians, result: rawptr) ---
	cheetah_lookrotation_q :: proc(forward, up, result: rawptr) ---
	cheetah_fromto_q :: proc(from, to, result: rawptr) ---
	cheetah_mul_f2x2 :: proc(a, b, result: rawptr) ---
	cheetah_mul_f3x3 :: proc(a, b, result: rawptr) ---
	cheetah_mul_f4x4 :: proc(a, b, result: rawptr) ---
	cheetah_mul_f2x2_f2 :: proc(m, v, result: rawptr) ---
	cheetah_mul_f3x3_f3 :: proc(m, v, result: rawptr) ---
	cheetah_mul_f4x4_f4 :: proc(m, v, result: rawptr) ---
	cheetah_transpose_f2x2 :: proc(m, result: rawptr) ---
	cheetah_transpose_f3x3 :: proc(m, result: rawptr) ---
	cheetah_transpose_f4x4 :: proc(m, result: rawptr) ---
	cheetah_inverse_f2x2 :: proc(m, result: rawptr) ---
	cheetah_inverse_f3x3 :: proc(m, result: rawptr) ---
	cheetah_inverse_f4x4 :: proc(m, result: rawptr) ---
	cheetah_determinant_f2x2 :: proc(m, result: rawptr) ---
	cheetah_determinant_f3x3 :: proc(m, result: rawptr) ---
	cheetah_determinant_f4x4 :: proc(m, result: rawptr) ---
	cheetah_transform_f4x4 :: proc(m, point, result: rawptr) ---
	cheetah_rotate_f4x4 :: proc(m, v, result: rawptr) ---
	cheetah_trs_f4x4 :: proc(translation, rotation, scale, result: rawptr) ---
	cheetah_translate_f4x4 :: proc(translation, result: rawptr) ---
	cheetah_scaling_f4x4 :: proc(scale, result: rawptr) ---
	cheetah_perspectivefov_f4x4 :: proc(vertical_fov, aspect, near, far, result: rawptr) ---
	cheetah_ortho_f4x4 :: proc(width, height, near, far, result: rawptr) ---
	cheetah_mul_d2x2 :: proc(a, b, result: rawptr) ---
	cheetah_mul_d3x3 :: proc(a, b, result: rawptr) ---
	cheetah_mul_d4x4 :: proc(a, b, result: rawptr) ---
	cheetah_mul_d2x2_d2 :: proc(m, v, result: rawptr) ---
	cheetah_mul_d3x3_d3 :: proc(m, v, result: rawptr) ---
	cheetah_mul_d4x4_d4 :: proc(m, v, result: rawptr) ---
	cheetah_transpose_d4x4 :: proc(m, result: rawptr) ---
	cheetah_inverse_d4x4 :: proc(m, result: rawptr) ---
	cheetah_determinant_d4x4 :: proc(m, result: rawptr) ---

	cheetah_random_seeded :: proc(seed: i64, r: ^Random) ---
	cheetah_random_int :: proc(r: ^Random) -> i32 ---
	cheetah_random_int_below :: proc(r: ^Random, most: i32) -> i32 ---
	cheetah_random_int_between :: proc(r: ^Random, least, most: i32) -> i32 ---
	cheetah_random_float :: proc(r: ^Random) -> f32 ---
	cheetah_random_float_below :: proc(r: ^Random, most: f32) -> f32 ---
	cheetah_random_float_between :: proc(r: ^Random, least, most: f32) -> f32 ---
	cheetah_random_bool :: proc(r: ^Random) -> bool ---
	cheetah_random_float2 :: proc(r: ^Random, result: ^[2]f32) ---
	cheetah_random_float2_between :: proc(r: ^Random, least, most, result: ^[2]f32) ---
	cheetah_random_float3 :: proc(r: ^Random, result: ^[3]f32) ---
	cheetah_random_float3_between :: proc(r: ^Random, least, most, result: ^[3]f32) ---
	cheetah_random_float2_direction :: proc(r: ^Random, result: ^[2]f32) ---
	cheetah_random_float3_direction :: proc(r: ^Random, result: ^[3]f32) ---
	cheetah_random_rotation :: proc(r: ^Random, result: ^quaternion128) ---

	cheetah_write_int :: proc(v: ^i32, format: i32, to: ^[512]byte) -> i32 ---
	cheetah_write_long :: proc(v: ^i64, format: i32, to: ^[512]byte) -> i32 ---
	cheetah_write_float :: proc(v: ^f32, format: i32, to: ^[512]byte) -> i32 ---
	cheetah_write_double :: proc(v: ^f64, format: i32, to: ^[512]byte) -> i32 ---
	cheetah_parse_int :: proc(text: [^]u8, size: i32, v: ^i32) -> bool ---
	cheetah_parse_long :: proc(text: [^]u8, size: i32, v: ^i64) -> bool ---
	cheetah_parse_float :: proc(text: [^]u8, size: i32, v: ^f32) -> bool ---
	cheetah_parse_double :: proc(text: [^]u8, size: i32, v: ^f64) -> bool ---
}
