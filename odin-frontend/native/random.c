// Cheetah's random numbers for native Odin (cheetah/sim/random.odin).
#include "purr/random.h"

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
