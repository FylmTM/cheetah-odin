// What `sim` has from Cheetah itself, for native Odin (packages/sim/native.odin): its math, random numbers, and numbers as text.
//
// Cheetah's functions are inline ones in its headers, so nothing could link with them. Each gets a name here that can be linked
// with. Values go by pointers, as C compilers and Odin don't agree on how vectors are passed.
#include "purr/math.h"
#include "purr/random.h"

// -------------------------------------------------------------------------------------------------------------------- math

#define ONE(name, result, a) void cheetah_##name(const a *x, result *r) { *r = purr_##name(*x); }
#define TWO(name, result, a, b) void cheetah_##name(const a *x, const b *y, result *r) { *r = purr_##name(*x, *y); }
#define THREE(name, result, a, b, c) void cheetah_##name(const a *x, const b *y, const c *z, result *r) { *r = purr_##name(*x, *y, *z); }
#define FOUR(name, result, a, b, c, d) void cheetah_##name(const a *x, const b *y, const c *z, const d *w, result *r) { *r = purr_##name(*x, *y, *z, *w); }

// Of one type alone
#define SAME1(name, t) ONE(name, t, t)
#define SAME2(name, t) TWO(name, t, t, t)
#define SAME3(name, t) THREE(name, t, t, t, t)

#define VECTORS(form, name) \
    form(name##_f2, purr_float2) form(name##_f3, purr_float3) form(name##_f4, purr_float4) \
    form(name##_d2, purr_double2) form(name##_d3, purr_double3) form(name##_d4, purr_double4)
#define REALS(form, name) form(name##_f, float) form(name##_d, double) VECTORS(form, name)
#define NUMBERS(form, name) REALS(form, name) \
    form(name##_i, int32_t) form(name##_i2, purr_int2) form(name##_i3, purr_int3) form(name##_i4, purr_int4) form(name##_l, int64_t)

NUMBERS(SAME1, abs) NUMBERS(SAME1, sign) NUMBERS(SAME2, min) NUMBERS(SAME2, max) NUMBERS(SAME3, clamp)
REALS(SAME1, floor) REALS(SAME1, ceil) REALS(SAME1, round) REALS(SAME1, trunc) REALS(SAME1, frac)
REALS(SAME1, sqrt) REALS(SAME1, rsqrt) REALS(SAME1, saturate) REALS(SAME1, radians) REALS(SAME1, degrees)
REALS(SAME1, sin) REALS(SAME1, cos) REALS(SAME1, tan) REALS(SAME1, asin) REALS(SAME1, acos) REALS(SAME1, atan) REALS(SAME2, atan2)
REALS(SAME1, exp) REALS(SAME1, exp2) REALS(SAME1, log) REALS(SAME1, log2) REALS(SAME1, log10) REALS(SAME2, pow)
REALS(SAME2, step) REALS(SAME3, lerp) REALS(SAME3, unlerp) REALS(SAME3, smoothstep)
VECTORS(SAME1, normalize) VECTORS(SAME2, reflect)

// Of vectors, with a number as the result
#define TO_NUMBER1(name) \
    ONE(name##_f2, float, purr_float2) ONE(name##_f3, float, purr_float3) ONE(name##_f4, float, purr_float4) \
    ONE(name##_d2, double, purr_double2) ONE(name##_d3, double, purr_double3) ONE(name##_d4, double, purr_double4)
#define TO_NUMBER2(name) \
    TWO(name##_f2, float, purr_float2, purr_float2) TWO(name##_f3, float, purr_float3, purr_float3) TWO(name##_f4, float, purr_float4, purr_float4) \
    TWO(name##_d2, double, purr_double2, purr_double2) TWO(name##_d3, double, purr_double3, purr_double3) TWO(name##_d4, double, purr_double4, purr_double4)
TO_NUMBER2(dot) TO_NUMBER1(length) TO_NUMBER1(lengthsq) TO_NUMBER2(distance) TO_NUMBER2(distancesq)
TO_NUMBER1(csum) TO_NUMBER1(cmin) TO_NUMBER1(cmax)

SAME2(cross_f3, purr_float3) SAME2(cross_d3, purr_double3)
ONE(asint_f, int32_t, float) ONE(asint_f2, purr_int2, purr_float2) ONE(asint_f3, purr_int3, purr_float3) ONE(asint_f4, purr_int4, purr_float4)
ONE(asfloat_i, float, int32_t) ONE(asfloat_i2, purr_float2, purr_int2) ONE(asfloat_i3, purr_float3, purr_int3) ONE(asfloat_i4, purr_float4, purr_int4)
#define HASH(name, t) ONE(name, int32_t, t)
NUMBERS(HASH, hash)
TWO(perlin_f2, float, purr_float2, int32_t) TWO(perlin_f3, float, purr_float3, int32_t)
TWO(simplex_f2, float, purr_float2, int32_t) TWO(simplex_f3, float, purr_float3, int32_t)
TWO(cellular_f2, purr_float2, purr_float2, int32_t) TWO(cellular_f3, purr_float2, purr_float3, int32_t)
SAME1(ease_in_f, float) SAME1(ease_out_f, float) SAME1(ease_in_out_f, float) SAME1(ease_in_back_f, float) SAME1(ease_out_back_f, float)
#define TOWARDS(form, name) form(name##_f, float) form(name##_f2, purr_float2) form(name##_f3, purr_float3)
#define MOVE(name, t) THREE(name, t, t, t, float)
#define DAMP(name, t) FOUR(name, t, t, t, float, float)
TOWARDS(MOVE, movetowards) TOWARDS(DAMP, damp)
SAME2(deltaangle_f, float) SAME1(wrapangle_f, float) SAME3(movetowardsangle_f, float)

TWO(dot_q, float, purr_quaternion, purr_quaternion) TWO(angle_q, float, purr_quaternion, purr_quaternion)
SAME1(normalize_q, purr_quaternion) SAME1(inverse_q, purr_quaternion) SAME1(conjugate_q, purr_quaternion) SAME2(mul_q, purr_quaternion)
THREE(slerp_q, purr_quaternion, purr_quaternion, purr_quaternion, float) THREE(nlerp_q, purr_quaternion, purr_quaternion, purr_quaternion, float)
TWO(rotate_q, purr_float3, purr_quaternion, purr_float3)
ONE(forward_q, purr_float3, purr_quaternion) ONE(up_q, purr_float3, purr_quaternion) ONE(right_q, purr_float3, purr_quaternion)
TWO(axisangle_q, purr_quaternion, purr_float3, float) ONE(euler_q, purr_quaternion, purr_float3)
TWO(lookrotation_q, purr_quaternion, purr_float3, purr_float3) TWO(fromto_q, purr_quaternion, purr_float3, purr_float3)

SAME2(mul_f2x2, purr_float2x2) SAME2(mul_f3x3, purr_float3x3) SAME2(mul_f4x4, purr_float4x4)
SAME2(mul_d2x2, purr_double2x2) SAME2(mul_d3x3, purr_double3x3) SAME2(mul_d4x4, purr_double4x4)
TWO(mul_f2x2_f2, purr_float2, purr_float2x2, purr_float2) TWO(mul_f3x3_f3, purr_float3, purr_float3x3, purr_float3) TWO(mul_f4x4_f4, purr_float4, purr_float4x4, purr_float4)
TWO(mul_d2x2_d2, purr_double2, purr_double2x2, purr_double2) TWO(mul_d3x3_d3, purr_double3, purr_double3x3, purr_double3) TWO(mul_d4x4_d4, purr_double4, purr_double4x4, purr_double4)
SAME1(transpose_f2x2, purr_float2x2) SAME1(transpose_f3x3, purr_float3x3) SAME1(transpose_f4x4, purr_float4x4) SAME1(transpose_d4x4, purr_double4x4)
SAME1(inverse_f2x2, purr_float2x2) SAME1(inverse_f3x3, purr_float3x3) SAME1(inverse_f4x4, purr_float4x4) SAME1(inverse_d4x4, purr_double4x4)
ONE(determinant_f2x2, float, purr_float2x2) ONE(determinant_f3x3, float, purr_float3x3) ONE(determinant_f4x4, float, purr_float4x4) ONE(determinant_d4x4, double, purr_double4x4)
TWO(transform_f4x4, purr_float3, purr_float4x4, purr_float3) TWO(rotate_f4x4, purr_float3, purr_float4x4, purr_float3)
THREE(trs_f4x4, purr_float4x4, purr_float3, purr_quaternion, purr_float3) ONE(translate_f4x4, purr_float4x4, purr_float3) ONE(scaling_f4x4, purr_float4x4, purr_float3)
FOUR(perspectivefov_f4x4, purr_float4x4, float, float, float, float) FOUR(ortho_f4x4, purr_float4x4, float, float, float, float)

// What those call that isn't in the header. math64.cpp has the rest of it
#include "math.c"
#include "noise.c"

// ---------------------------------------------------------------------------------------------------------- random numbers

void cheetah_random_seeded(const int64_t seed, purr_random *r) { *r = purr_random_seeded(seed); }
int32_t cheetah_random_int(purr_random *r) { return purr_random_next_int(r); }
int32_t cheetah_random_int_below(purr_random *r, int32_t most) { return purr_random_next_int_below(r, most); }
int32_t cheetah_random_int_between(purr_random *r, int32_t least, int32_t most) { return purr_random_next_int_between(r, least, most); }
float cheetah_random_float(purr_random *r) { return purr_random_next_float(r); }
float cheetah_random_float_below(purr_random *r, float most) { return purr_random_next_float_below(r, most); }
float cheetah_random_float_between(purr_random *r, float least, float most) { return purr_random_next_float_between(r, least, most); }
bool cheetah_random_bool(purr_random *r) { return purr_random_next_bool(r); }
void cheetah_random_float2(purr_random *r, purr_float2 *result) { *result = purr_random_next_float2(r); }
void cheetah_random_float2_between(purr_random *r, const purr_float2 *least, const purr_float2 *most, purr_float2 *result) { *result = purr_random_next_float2_between(r, *least, *most); }
void cheetah_random_float3(purr_random *r, purr_float3 *result) { *result = purr_random_next_float3(r); }
void cheetah_random_float3_between(purr_random *r, const purr_float3 *least, const purr_float3 *most, purr_float3 *result) { *result = purr_random_next_float3_between(r, *least, *most); }
void cheetah_random_float2_direction(purr_random *r, purr_float2 *result) { *result = purr_random_next_float2_direction(r); }
void cheetah_random_float3_direction(purr_random *r, purr_float3 *result) { *result = purr_random_next_float3_direction(r); }
void cheetah_random_rotation(purr_random *r, purr_quaternion *result) { *result = purr_random_next_quaternion_rotation(r); }

// -------------------------------------------------------------------------------------------------------- numbers as text

#include "text.c"
#define is_digit json_is_digit
#include "json.c"
#undef is_digit
#include "purr/heap.h"
#include "purr/list.h"
#include "purr/page.h"

// What text.c needs for lists and shared memory, which writing a number never comes to
uint64_t purr_heap_alloc(purr_heap *h, uint32_t bytes) { (void)h; (void)bytes; abort(); }
void purr_heap_release(purr_heap *h, uint64_t block) { (void)h; (void)block; abort(); }
purr_block *purr_heap_write_shared(purr_heap *h, uint64_t block) { (void)h; (void)block; abort(); }
purr_heap *purr_heap_run_of(purr_heap *base, uint32_t run) { (void)base; (void)run; abort(); }
const uint16_t *purr_heap_slots;
purr_heap *purr_heaps_make(purr_heaps *hs) { (void)hs; abort(); }
const void *purr_list_asset_at(purr_list l, int32_t i, uint32_t size) { (void)l; (void)i; (void)size; abort(); }
purr_list purr_list_from(const void *items, int32_t count, uint32_t size) { (void)items; (void)count; (void)size; abort(); }
_Noreturn void purr_out_of_memory(void) { abort(); }
bool purr_memory_wait(uint64_t bytes, uint32_t *waited_ms) { (void)bytes; (void)waited_ms; return false; }
void purr_memory_waited(uint64_t bytes, uint32_t waited_ms) { (void)bytes; (void)waited_ms; }
_Noreturn void purr_memory_ran_out(const char *what, uint32_t waited_ms) { (void)what; (void)waited_ms; abort(); }
void *purr_realloc(void *p, size_t old_size, size_t size) { (void)old_size; return realloc(p, size); }
uint64_t purr_time_now_ns(void) { return 0; }

static int32_t given(const purr_str s, const uint64_t mark, char *to)
{
    const int32_t n = s.bytes < 512 ? (int32_t)s.bytes : 512;
    memcpy(to, s.ptr, (size_t)n);
    purr_scratch_reset(mark);
    return n;
}
#define WRITE(name, type, add)                                             \
    int32_t name(const type *v, const int32_t format, char *to)            \
    {                                                                      \
        const uint64_t mark = purr_scratch_mark();                         \
        return given(add(PURR_STR_EMPTY, *v, format), mark, to);            \
    }
WRITE(cheetah_write_int, int32_t, purr_str_add_int)
WRITE(cheetah_write_long, int64_t, purr_str_add_long)
WRITE(cheetah_write_float, float, purr_str_add_float)
WRITE(cheetah_write_double, double, purr_str_add_double)

#define PARSE(name, type, parse)                                           \
    bool name(const char *text, const int32_t size, type *v)               \
    {                                                                      \
        return parse((purr_str){text ? text : "", size, size}, v);         \
    }
PARSE(cheetah_parse_int, int32_t, purr_str_parse_int)
PARSE(cheetah_parse_long, int64_t, purr_str_parse_long)
PARSE(cheetah_parse_float, float, purr_str_parse_float)
PARSE(cheetah_parse_double, double, purr_str_parse_double)
