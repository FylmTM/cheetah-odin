// A match's own way of writing and reading numbers, for native Odin: sim.format and sim.parse_f32 give the same on both sides.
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
