// Plays one build of the arena by a script and writes a number for the whole state after each tick, so that two builds of
// the same rules can be compared tick by tick. arena.sh compiles this once against each build's own game.h and with a list
// of its tables (rows.h), as the two keep them in another order; the number doesn't depend on that.
#include "game.h"
#include "purr/host.h"
#include <inttypes.h>
enum { FX_ID = 9, PURR_COMMAND_ID_FIRST = 10, NEW_ROUND_ID = 18 }; // On the wire, the same for both: wire/ compares them
__declspec(dllimport) void *LoadLibraryA(const char *);
__declspec(dllimport) void *GetProcAddress(void *, const char *);

typedef struct { uint8_t data[256]; uint32_t bit; } Bits;
static void put(Bits *b, uint32_t v, int count) { for (int i = 0; i < count; i++, b->bit++) if (v >> i & 1) b->data[b->bit / 8] |= 1 << b->bit % 8; }
static void put_entity(Bits *b, purr_entity e) { put(b, (uint32_t)e.birth, 32); put(b, e.birth >> 32, 32); put(b, (uint32_t)e.lineage, 32); put(b, e.lineage >> 32, 32); }
static void put_int(Bits *b, int32_t v) { uint32_t z = (uint32_t)v << 1 ^ (uint32_t)(v >> 31); while (z >= 128) { put(b, z & 127 | 128, 8); z >>= 7; } put(b, z, 8); }
static void put_float(Bits *b, float f) { uint32_t u; memcpy(&u, &f, 4); put(b, u, 32); }

static uint64_t mix(uint64_t h, const void *p, size_t n) {
    for (size_t i = 0; i < n; i++) h = (h ^ ((const uint8_t *)p)[i]) * 0x100000001b3ull;
    return h ^ h >> 29;
}
static uint64_t word(const char *s) { return mix(0xcbf29ce484222325ull, s, strlen(s)); }

static const uint8_t *cell(const purr_table *t, uint32_t row, uint32_t columns, uint32_t shift, uint32_t column, uint32_t size) {
    return (const uint8_t *)purr_page_data(t->pages[(row >> shift) * columns + column]) + (size_t)(row & ((1u << shift) - 1)) * size;
}
static void gather(const purr_table *t, uint32_t row, uint32_t columns, uint32_t shift, uint32_t first, uint32_t size, void *out) {
    uint32_t w = purr_lane_width(size);
    for (uint32_t k = 0; k < size / w; k++) memcpy((uint8_t *)out + k * w, cell(t, row, columns, shift, first + k, w), w);
}

typedef struct { purr_entity id; Player player; } Hero;
static Hero heroes[PURR_GAME_PLAYERS];
static uint64_t jumps; // Of everyone alive, by the last look
static int live[8]; // Pos alone, Player, Enemy, Bolt, Blade, Gem, Pillar
static union { uint8_t bytes[256]; Player Player; Owner Owner; Bolt Bolt; Blade Blade; Gem Gem; } u;

static bool show; // Prints it all, to find what differs
static uint64_t look(const purr_world *w) {
    uint64_t sum = 0;
    jumps = 0;
    memset(heroes, 0, sizeof heroes); memset(live, 0, sizeof live);
#define EACH(arch, columns, shift, ...) \
    for (uint32_t row = 0; row < w->arch.count; row++) { \
        const purr_table *t = &w->arch; \
        const uint32_t cols = columns, sh = shift; \
        purr_entity id; memcpy(&id, cell(t, row, cols, sh, 0, sizeof id), sizeof id); \
        if (purr_row_gone(&id)) continue; \
        __VA_ARGS__ }
// An entity by its own id, the components it has, and which row of theirs it's in
#define TABLE(arch, columns, shift, PARTS) EACH(arch, columns, shift, int owner = -1; \
        uint64_t place = mix(mix(word(strchr(#arch, '_')), &row, sizeof row), &id, sizeof id); sum += place; \
        if (show) printf("%s row %u id %016" PRIx64 " %016" PRIx64 "\n", strchr(#arch, '_'), row, id.birth, id.lineage); PARTS)
#define PART(arch, Type) { \
        gather(t, row, cols, sh, purr_column_##arch##_##Type, sizeof(Type), u.bytes); \
        if (!strcmp(#Type, "Owner")) owner = purr_player_index(u.Owner.player); \
        if (!strcmp(#Type, "Player")) { live[1]++; if (owner >= 0) heroes[owner] = (Hero){id, u.Player}; } \
        if (!strcmp(#Type, "Enemy")) live[2]++; if (!strcmp(#Type, "Bolt")) live[3]++; if (!strcmp(#Type, "Blade")) live[4]++; \
        if (!strcmp(#Type, "Gem")) live[5]++; if (!strcmp(#Type, "Pillar")) live[6]++; \
        if (show) { printf("%s row %u %s", strchr(#arch, '_'), row, #Type); \
            for (uint32_t k = 0; k < sizeof(Type) / 4; k++) { int32_t i; float f; memcpy(&i, u.bytes + k * 4, 4); memcpy(&f, &i, 4); if (i > -100000 && i < 100000) printf(" %d", i); else printf(" %.9g", f); } printf("\n"); } \
        sum += mix(mix(word(#Type), &place, sizeof place), u.bytes, sizeof(Type)); }
#include "rows.h"
    for (uint32_t i = 0, used = purr_entity_slots_used(&w->entities); i < used; i++) { // How often each was told to jump
        const purr_entity_slot *s = purr_entity_slot_of(&w->entities, i);
        if (!s->snaps || s->archetype == PURR_ARCHETYPE_NONE) continue;
        jumps += s->snaps;
        sum += mix(mix(word("snaps"), &s->entity, sizeof s->entity), &s->snaps, sizeof s->snaps);
    }
    sum = mix(sum, &w->Match, sizeof w->Match);
    sum = mix(sum, &w->Tuning, sizeof w->Tuning);
    sum = mix(sum, &w->Time, sizeof w->Time);
    return mix(sum, &w->purr_identity_clock, 8);
}

static uint32_t chance(uint32_t a, uint32_t b, uint32_t c) { // The same number for the same place in the script
    uint64_t x = (uint64_t)a * 0x9E3779B97F4A7C15ull ^ (uint64_t)b * 0xC2B2AE3D27D4EB4Full ^ (uint64_t)c * 0x165667B19E3779F9ull;
    x ^= x >> 31; x *= 0xBF58476D1CE4E5B9ull; x ^= x >> 29; x *= 0x94D049BB133111EBull; return (uint32_t)(x >> 32);
}

static uint32_t seed, first_id = PURR_COMMAND_ID_FIRST, sequence[PURR_GAME_PLAYERS];
static int commands_taken, commands_refused;
static const purr_game *g;
static const purr_host_game *host;
static void *local_; // The host's own, which a sample is given too

// What the first player's hands are on, rather than what comes of it
static void sample(uint32_t r, Controls *input) {
    static purr_devices d;
    memset(&d, 0, sizeof d);
    purr_button *keys[] = {&d.keyboard.w, &d.keyboard.a, &d.keyboard.s, &d.keyboard.d, &d.keyboard.upArrow, &d.keyboard.leftArrow, &d.keyboard.downArrow, &d.keyboard.rightArrow};
    for (int i = 0; i < 8; i++) if (r >> i * 2 & 1 && r >> i * 2 & 2) keys[i]->pressed = true;
    if (r % 5 == 0) d.gamepad.leftStick = (purr_float2){(float)(r % 21) / 10 - 1, (float)(r / 21 % 21) / 10 - 1};
    host->sample_input(&d, local_, input);
}

static void tell(purr_world *w, int who, int which, purr_entity to, Bits *b) {
    Bits all = {0};
    put(&all, first_id + which, 16); put_entity(&all, to);
    for (uint32_t i = 0; i < b->bit; i++) put(&all, b->data[i / 8] >> i % 8 & 1, 1);
    uint32_t channel = 9, size = (all.bit + 7) / 8;
    if (!g->check_command(all.data, size, &channel)) { fprintf(stderr, "command %d isn't one\n", which); exit(2); }
    purr_player_id id = purr_player_from_index(who);
    if (g->command(w, id, channel, g->command_sequence(w, id, channel) + 1, all.data, size)) commands_taken++; else commands_refused++;
}

static bool here(const purr_world *w, int tick, int p) {
    static const int came[] = {0, 100, 250, 400};
    return tick > came[p] && !(p == 2 && tick > 2000 && tick <= 2400);
}

// What everyone does before a tick. `wrong`: a guess that didn't come true
static void play(purr_world *w, int tick, bool wrong, const char *mode) {
    static const int came[] = {0, 100, 250, 400};
    look(w);
    for (int p = 0; p < 4; p++) {
        purr_player_id id = purr_player_from_index(p);
        if (tick == came[p] + 1 || p == 2 && tick == 2401) g->player_joined(w, id);
        if (p == 2 && tick == 2001) g->player_left(w, id);
        if (!here(w, tick, p)) continue;
        Controls input = {0};
        uint32_t r = chance(seed + wrong * 77, tick / (20 + p * 7), p);
        input.move = (purr_float2){(float)(r % 201) / 100 - 1, (float)(r / 201 % 201) / 100 - 1};
        if (r % 13 == 0) input.move = (purr_float2){0, 0};
        static const purr_float2 far_[] = {{3000, -2}, {999, 5}, {0, 1000}, {-1001, 0}, {100.5f, 1}, {1.0f, 0}, {0.6f, -0.8f}, {INFINITY, 0}, {0, NAN}, {-0.0f, 1e-30f}};
        if (r % 23 == 0) input.move = far_[r / 23 % (sizeof far_ / sizeof *far_)];
        if (p == 0) { memset(&input, 0, sizeof input); sample(r, &input); }
        if (!strcmp(mode, "together")) input.move = (purr_float2){0, r % 5 == 0 ? (tick / 40 % 2 ? 0.2f : -0.2f) : 0}; // Close enough to help each other up
        g->set_input(w, id, &input);
        purr_entity me = heroes[p].id, none = {0};
        uint32_t c = chance(seed, tick, 100 + p) % 1000;
        float x = (float)(chance(seed, tick, 200) % 4600) / 100 - 1, y = (float)(chance(seed, tick, 300) % 4600) / 100 - 1;
        Bits b = {0};
        if (wrong) continue;
        if (!strcmp(mode, "together") && p == 0 && tick % 1500 < 160 && tick % 40 == 0) tell(w, p, 7, none, &b); // A quiet time to do it in
        else if (c < 60 && me.birth) { put_int(&b, (int)(c % 5) - 1); tell(w, p, 0, me, &b); }
        else if (c >= 60 && c < 65 && !strcmp(mode, "together")) continue; // Nobody wanders off by themselves
        else if (c < 63 && me.birth) { put(&b, c & 1, 1); tell(w, p, 1, me, &b); }
        else if (c < 65 && heroes[(p + 1) % 4].id.birth) { put(&b, 1, 1); tell(w, p, 1, heroes[(p + 1) % 4].id, &b); } // Somebody else's
        else if (c < 75) tell(w, p, 2, none, &b);
        else if (c < 78) { put_int(&b, (int)(c * tick % 7) - 1); put_float(&b, x); put_float(&b, y); put_int(&b, tick % 23); tell(w, p, 3, none, &b); }
        else if (c < 80) { put_float(&b, x); put_float(&b, y); tell(w, p, 4, none, &b); }
        else if (c < 82) { put_float(&b, x); put_float(&b, y); tell(w, p, 5, none, &b); }
        else if (c < 83) tell(w, p, 6, none, &b);
        else if (c == 83 && tick % 7 == 0) tell(w, p, 7, none, &b);
    }
    if (tick == 30) {
        if (!strcmp(mode, "immortal")) w->Tuning.immortal = true;
        if (!strcmp(mode, "crowd")) { w->Tuning.immortal = true; w->Tuning.crowd = 350; }
        if (!strcmp(mode, "flood")) { w->Tuning.immortal = true; w->Tuning.crowd = 1200; } // More gems than there may be
    }
}

int main(int argc, char **argv) {
    // library, ticks, seed, mode, roll back?, file for the numbers
    if (argc != 7) return 2;
    static purr_world w, was, then;
    void *lib = LoadLibraryA(argv[1]);
    if (!lib) { fprintf(stderr, "%s can't be loaded\n", argv[1]); return 2; }
    uint64_t (*shape)(void) = GetProcAddress(lib, PURR_HOST_LIBRARY_SHAPE);
    const purr_host_game *(*entry)(void) = GetProcAddress(lib, PURR_HOST_LIBRARY);
    if (!shape || shape() != PURR_HOST_SHAPE || !entry) return 2;
    host = entry();
    g = host->game;
    local_ = calloc(1, host->local_size + 1);
    if (host->local_init) host->local_init(local_);
    if (g->world_size != sizeof w || g->input_size != sizeof(Controls)) { fprintf(stderr, "another build's game.h\n"); return 2; }
    int ticks = atoi(argv[2]), rolled = 0, runs = 0, most[8] = {0};
    seed = strtoul(argv[3], 0, 10);
    const char *mode = argv[4];
    bool rollbacks = atoi(argv[5]);
    FILE *out = fopen(argv[6], "wb");
    purr_event_log log = {0};
    int events = 0, news = 0, rounds = 0, downs = 0, over = 0;
    uint64_t most_jumps = 0;
    int helped = 0, banked = 0, bank = 0;
    bool lay[4] = {0};
    float before = 0;
    g->start(&w, 1.0f / 60, NULL, seed);
    for (int i = 1; i <= ticks; i++) {
        if (rollbacks && i % 53 == 0 && i + 40 < ticks) { // Guess wrong for a while, go back, and do it right twice
            int back = 1 + chance(seed, i, 900) % 30;
            uint64_t right[32], wrong = 0;
            g->copy_world(&was, &w);
            for (int k = 0; k < back; k++) { play(&w, i + k, true, mode); g->tick(&w, NULL); wrong = g->hash_world(&w); }
            g->copy_world(&w, &was);
            for (int k = 0; k < back; k++) { play(&w, i + k, false, mode); g->tick(&w, NULL); right[k] = g->hash_world(&w); }
            g->copy_world(&w, &was);
            g->copy_world(&then, &was);
            for (int k = 0; k < back; k++) {
                play(&then, i + k, false, mode); g->tick(&then, NULL); runs++;
                if (g->hash_world(&then) != right[k]) { fprintf(stderr, "tick %d comes out otherwise when it runs again\n", i + k); return 1; }
            }
            rolled += wrong != right[back - 1];
        }
        play(&w, i, false, mode);
        log.size = log.count = 0;
        g->tick_events(&w, NULL, &log);
        show = getenv("SHOW") && atoi(getenv("SHOW")) == i;
        uint64_t n = look(&w);
        uint32_t at = 0;
        for (const purr_heard *r; (r = purr_event_log_next(&log, &at));) { // What was sent, in its order and with its number
            if (show) {
                printf("event %05u: %u of tick %u, for %u", at, r->event, r->tick, r->wants);
                printf(" to %016" PRIx64 " %016" PRIx64, r->target.birth, r->target.lineage);
                if (r->event == FX_ID) for (uint32_t k = 0; k < sizeof(Fx) / 4; k++) printf(" %08x", ((const uint32_t *)(r + 1))[k]);
                printf("\n");
            }
            n = mix(mix(mix(mix(n, &r->event, sizeof r->event), &r->tick, sizeof r->tick), &r->wants, sizeof r->wants), &r->target, sizeof r->target);
            if (r->event == FX_ID) n = mix(n, r + 1, sizeof(Fx));
            events += r->event == FX_ID; news += r->event == NEW_ROUND_ID;
        }
        show = false;
        fwrite(&n, 8, 1, out);
        for (int k = 0; k < 8; k++) if (live[k] > most[k]) most[k] = live[k];
        banked += w.Match.BANK > bank; bank = w.Match.BANK;
        rounds += w.Match.time < before; before = w.Match.time;
        over += w.Match.over; most_jumps = jumps > most_jumps ? jumps : most_jumps;
        for (int p = 0; p < 4; p++) { downs += heroes[p].player.down; helped += lay[p] && !heroes[p].player.down && heroes[p].player.hurt > 1.9f; lay[p] = heroes[p].player.down; }
    }
    fclose(out);
    uint64_t last = look(&w);
    printf("seed %u %s: %d ticks, %d new rounds, over for %d, down for %d, helped up %d times, at most %d players %d enemies %d bolts %d blades %d gems (%d banked) %d pillars, %d kills, %d commands, %d + %d events, "
           "%d jumps, %d ticks run again after %d wrong guesses, last %016" PRIx64 "\n",
           seed, mode, ticks, rounds, over, downs, helped, most[1], most[2], most[3], most[4], most[5], banked, most[6], w.Match.kills, commands_taken, events, news, (int)most_jumps, runs, rolled, last);
    return 0;
}
