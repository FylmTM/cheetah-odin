# Features

What rules in Odin can use, how it looks, and how the same thing looks in Purr, Cheetah's own language, and in C# for Unity.
All three run in the same match, so the difference is in how they read and in what each language offers.

Each entry shows the same thing three times, in this order: **Odin**, **Purr**, **Unity C#**. Every example is part of a [source that the tests build](../tests/games/features/), in each of the three languages.

| | State | |
|:-:|---|---|
| ✅ | Works | A test of this repository uses it |
| 🟡 | In part | It works for some cases or in another way, or no test shows that it works. The entry says which |
| ❌ | Missing | The entry says why, and what to do instead |

Where something is missing, **Why** begins with one of these:

| Reason | What it means |
|---|---|
| Language | Odin has no way to say it, or says something else with it |
| Upstream | Cheetah lacks it, or has a bug there |
| Not implemented | This frontend could have it and doesn't yet |
| Not needed | Odin or your own program does it already |
| Out of scope | It belongs to a game engine or an online service |
| Untested | It should work, and no test shows that it does |

For what the build refuses and what to write instead, see [LIMITS.md](LIMITS.md).

**[Language and data](#language-and-data)** · [Constants, tables and conditional code](#constants-tables-and-conditional-code) · [Structs, enums and initial values](#structs-enums-and-initial-values) · [Control flow](#control-flow) · [Numbers](#numbers) · [Vectors, matrices and quaternions](#vectors-matrices-and-quaternions) · [Flags](#flags) · [Math](#math) · [Noise](#noise) · [Random numbers](#random-numbers) · [Generics and overloads](#generics-and-overloads) · [Procedures as arguments](#procedures-as-arguments) · [Unions and optional values](#unions-and-optional-values) · [Arrays, lists and maps](#arrays-lists-and-maps) · [Sets](#sets) · [Grids](#grids) · [Text](#text) · [Slices](#slices) · [JSON](#json) · [Text editing](#text-editing) · [Functions that capture variables](#functions-that-capture-variables) · [sRGB and linear light](#srgb-and-linear-light)

**[Entities, scenes and tasks](#entities-scenes-and-tasks)** · [Systems, order and stages](#systems-order-and-stages) · [Queries and filters](#queries-and-filters) · [Any entity's components and handles](#any-entitys-components-and-handles) · [Sparse components](#sparse-components) · [Tick-start values](#tick-start-values) · [Indexed queries](#indexed-queries) · [Parallel loops](#parallel-loops) · [Slow motion and fixed steps](#slow-motion-and-fixed-steps) · [Tasks that wait](#tasks-that-wait) · [Transforms and children](#transforms-and-children) · [Prefabs](#prefabs) · [Scenes: load, switch, keep and join again](#scenes-load-switch-keep-and-join-again) · [Preparing a scene on another thread](#preparing-a-scene-on-another-thread) · [Filter by scene](#filter-by-scene) · [Task results](#task-results) · [A prefab value for any prefab](#a-prefab-value-for-any-prefab)

**[Input, commands and events](#input-commands-and-events)** · [Input sampling](#input-sampling) · [Validating input](#validating-input) · [Predicting input](#predicting-input) · [Commands and sender checks](#commands-and-sender-checks) · [Command field bounds](#command-field-bounds) · [Command channels](#command-channels) · [Broadcast and targeted events](#broadcast-and-targeted-events) · [Per-entity broadcast handlers](#per-entity-broadcast-handlers) · [Predicted and verified events](#predicted-and-verified-events) · [Reacting to a changed field](#reacting-to-a-changed-field) · [Suppressing duplicate predicted events](#suppressing-duplicate-predicted-events) · [Bounds on individual command parameters](#bounds-on-individual-command-parameters)

**[Multiplayer](#multiplayer)** · [Prediction and rollback](#prediction-and-rollback) · [The confirmed state](#the-confirmed-state) · [Lag compensation](#lag-compensation) · [Visibility and hidden state](#visibility-and-hidden-state) · [Result and end of a match](#result-and-end-of-a-match) · [Sessions by address](#sessions-by-address) · [Dedicated server](#dedicated-server) · [Network simulation and desync checks](#network-simulation-and-desync-checks) · [Settings](#settings) · [Saved data](#saved-data) · [Smooth corrections and teleports](#smooth-corrections-and-teleports) · [Predict locally owned entities](#predict-locally-owned-entities) · [A world in regions](#a-world-in-regions) · [Input delay](#input-delay) · [Prediction range](#prediction-range) · [Host migration](#host-migration) · [Relay rooms](#relay-rooms) · [Consensus hosting](#consensus-hosting)

**[Packages and tools](#packages-and-tools)** · [Desktop platforms](#desktop-platforms) · [Box2D](#box2d) · [Box3D](#box3d) · [Chunks](#chunks) · [Corner culling](#corner-culling) · [Vehicles](#vehicles) · [Navigation](#navigation) · [Geometry](#geometry) · [Animator](#animator) · [State machines](#state-machines) · [Behavior trees](#behavior-trees) · [Custom Purr packages](#custom-purr-packages) · [New rules in a running match](#new-rules-in-a-running-match) · [Console and cheats](#console-and-cheats) · [Time travel](#time-travel) · [Recordings and replays](#recordings-and-replays) · [Checkpoints](#checkpoints) · [Profile and schedule](#profile-and-schedule) · [Running without a window](#running-without-a-window) · [Values to tune in tweak files](#values-to-tune-in-tweak-files) · [Cross-package extensions](#cross-package-extensions) · [Cheetah player camera input](#cheetah-player-camera-input) · [Engine scenes and editors](#engine-scenes-and-editors) · [VR, web, phones and consoles](#vr-web-phones-and-consoles) · [Accounts, ranked matches and matchmaking](#accounts-ranked-matches-and-matchmaking) · [Shared Play](#shared-play)

## Language and data

### Constants, tables and conditional code

✅ Keep compile-time values in packages and numeric lookup tables in `@(rodata)` declarations. `when` selects code at compile time; `#load` embeds a file.

**Odin**

```odin
HARD_MODE :: true

@(rodata)
DAMAGE := [3]i32{4, 8, 12}

LOOT_TEXT :: #load("loot.txt")

weapon_damage :: proc(level: i32) -> i32 {
	damage := DAMAGE[level]
	when HARD_MODE do damage *= 2
	return damage
}
```

**Purr**

```csharp purr
const bool HardMode = true;
const int[3] Damage = [4, 8, 12];
const string LootText = "coins";

int WeaponDamage(int level)
{
    mut int damage = Damage[level];
    if (HardMode) damage *= 2;
    return damage;
}
```

**Unity C#**

```csharp unity
const bool HardMode = true;
static readonly int[] Damage = { 4, 8, 12 };
const string LootText = "coins";

static int WeaponDamage(int level)
{
    int damage = Damage[level];
    if (HardMode) damage *= 2;
    return damage;
}
```

Odin embeds `loot.txt` with `#load`; the Purr and C# examples write the same constant text directly. Their constant `if` replaces Odin's `when`.

**Tested by:** `language`

### Structs, enums and initial values

✅ Group values with structs and enums, and give components, singletons and prefabs defaults with `@(initial)`. An Odin `Health{}` is still zero; spawn `HEALTH` to use the declared defaults.

**Odin**

```odin
Team :: enum {
	Red,
	Blue,
}

@(component)
Health :: struct {
	hp:   i32,
	team: Team,
}

@(initial)
HEALTH :: Health {
	hp   = 100,
	team = .Blue,
}
```

**Purr**

```csharp purr
enum Team
{
    Red, Blue
}

component Health
{
    int hp = 100;
    Team team = Team.Blue;
}
```

**Unity C#**

```csharp unity
public enum Team
{
    Red, Blue
}

public struct Health : IComponent
{
    [Default(100)] public int hp;
    [Default(Team.Blue)] public Team team;
}
```

**Tested by:** `language` `roles`

### Control flow

✅ Loops, ranges, `switch` with `fallthrough`, `defer`, and labels that `break` and `continue` can name work as in any Odin.
A procedure can return several values.

**Odin**

```odin
// The first free place in a bag of 3 rows with 4 places each
free_place :: proc(bag: [12]i32) -> (row, column: i32, found: bool) {
	search: for y in i32(0) ..< 3 {
		for x in i32(0) ..< 4 {
			if bag[y * 4 + x] != 0 do continue
			row, column, found = y, x, true
			break search
		}
	}
	return
}
```

**Purr**

```csharp purr
struct Place { int row; int column; bool found; }

// The first free place in a bag of 3 rows with 4 places each
Place FreePlace(int[12] bag)
{
    for (int y = 0; y < 3; y++)
    {
        for (int x = 0; x < 4; x++)
        {
            if (bag[y * 4 + x] == 0) return Place { row = y, column = x, found = true };
        }
    }
    return Place { };
}
```

**Unity C#**

```csharp unity
// The first free place in a bag of 3 rows with 4 places each
static (int row, int column, bool found) FreePlace(int[] bag)
{
    for (int y = 0; y < 3; y++)
    {
        for (int x = 0; x < 4; x++)
        {
            if (bag[y * 4 + x] == 0) return (y, x, true);
        }
    }
    return default;
}
```

The Purr example exits both loops with `return` and bundles the three results in `Place`.

**Tested by:** `language`

### Numbers

✅ Numbers include signed and unsigned integers from 8 to 64 bits, `f32`, `f64` and `rune`. Integer division by zero at runtime returns zero in the match; its remainder is the dividend.

**Odin**

```odin
ammo_score :: proc(ammo: u8, score: i64, speed: f32) -> f64 {
	bonus := i64(ammo) * 100
	return f64(score + bonus) * f64(speed)
}
```

**Purr**

```csharp purr
double AmmoScore(byte ammo, long score, float speed)
{
    long bonus = long(ammo) * 100;
    return double(score + bonus) * double(speed);
}
```

**Unity C#**

```csharp unity
static double AmmoScore(byte ammo, long score, float speed)
{
    long bonus = (long)ammo * 100;
    return (double)(score + bonus) * speed;
}
```

**Tested by:** `language`

### Vectors, matrices and quaternions

✅ Use numeric arrays with swizzles for vectors, `matrix` types for matrices and `quaternion128` for rotations. `sim` supplies vector geometry and rotation functions with the match's deterministic implementation.

**Odin**

```odin
turn_shot :: proc(direction: [3]f32) -> [3]f32 {
	turn := sim.axis_angle([3]f32{0, 1, 0}, f32(90))
	basis: matrix[4, 4]f32 = sim.trs({0, 0, 0}, turn, {1, 1, 1})
	return sim.rotate(basis, direction)
}
```

**Purr**

```csharp purr
float3 TurnShot(float3 direction)
{
    var turn = quaternion.AxisAngle(float3(0, 1, 0), 90);
    var basis = float4x4.TRS(float3(0, 0, 0), turn, float3(1, 1, 1));
    return Math.Rotate(basis, direction);
}
```

**Unity C#**

```csharp unity
static float3 TurnShot(float3 direction)
{
    var turn = quaternion.AxisAngle(new float3(0, 1, 0), 90);
    var basis = float4x4.TRS(new float3(0, 0, 0), turn, new float3(1, 1, 1));
    return Math.Rotate(basis, direction);
}
```

**Tested by:** `language` `kinds`

### Flags

✅ Use `bit_set[Enum]` for named flags, membership and set operations. Enum values select bit positions; C# flags declare the corresponding masks.

**Odin**

```odin
Ability :: enum {
	Jump,
	Dash,
}

Loadout :: struct {
	abilities: bit_set[Ability],
}

can_dash :: proc(loadout: Loadout) -> bool {
	return .Dash in loadout.abilities
}
```

**Purr**

```csharp purr
flags enum Ability
{
    None = 0, Jump = 1, Dash = 2
}

struct Loadout
{
    Ability abilities;
}

bool CanDash(Loadout loadout)
{
    return (loadout.abilities & Ability.Dash) != Ability.None;
}
```

**Unity C#**

```csharp unity
[Flags] public enum Ability
{
    None = 0, Jump = 1, Dash = 2
}

public struct Loadout
{
    public Ability abilities;
}

static bool CanDash(Loadout loadout)
{
    return (loadout.abilities & Ability.Dash) != Ability.None;
}
```

**Tested by:** `language`

### Math

✅ The `sim` math wrappers use Cheetah's implementation for scalar and vector operations, in native tests and in the match. Keep inputs within the [documented numeric limits](LIMITS.md#expecting-every-floating-point-edge-case-to-match-native-code) when comparing results bit for bit.

**Odin**

```odin
braking_speed :: proc(distance, deceleration: f32) -> f32 {
	return sim.sqrt(2 * deceleration * max(distance, 0))
}
```

**Purr**

```csharp purr
float BrakingSpeed(float distance, float deceleration)
{
    return Math.Sqrt(2 * deceleration * Math.Max(distance, 0));
}
```

**Unity C#**

```csharp unity
static float BrakingSpeed(float distance, float deceleration)
{
    return Math.Sqrt(2 * deceleration * Math.Max(distance, 0));
}
```

**Tested by:** `maths`

### Noise

✅ Sample deterministic Perlin or simplex noise in two or three dimensions with `sim.perlin` and `sim.simplex`. Both accept an integer seed.

**Odin**

```odin
terrain_height :: proc(at: [2]f32, seed: i32) -> f32 {
	return sim.perlin(at * 0.1, seed) * 20
}
```

**Purr**

```csharp purr
float TerrainHeight(float2 at, int seed)
{
    return Math.Perlin(at * 0.1, seed) * 20;
}
```

**Unity C#**

```csharp unity
static float TerrainHeight(float2 at, int seed)
{
    return Math.Perlin(at * 0.1f, seed) * 20;
}
```

**Tested by:** `maths`

### Random numbers

✅ Keep a `sim.Random` in match state or create one with `sim.random_seeded`. Draws advance its state, so rollback repeats the sequence; integer upper bounds are exclusive.

**Odin**

```odin
roll_loot :: proc(seed: i32) -> i32 {
	random := sim.random_seeded(i64(seed))
	return sim.next_int(&random, 1, 7)
}
```

**Purr**

```csharp purr
int RollLoot(int seed)
{
    mut var random = Random(seed);
    return random.NextInt(1, 7);
}
```

**Unity C#**

```csharp unity
static int RollLoot(int seed)
{
    var random = new PurrNet.Cheetah.Builtins.Random(seed);
    return random.NextInt(1, 7);
}
```

**Tested by:** `maths`

### Generics and overloads

✅ Specialize procedures and structs with `$T` and `$N`, and select overloads with procedure groups. Specialization happens at compile time.

**Odin**

```odin
keep :: proc(value: $T) -> T {return value}

boost :: proc {
	boost_ammo,
	boost_speed,
}

boost_ammo :: proc(ammo: i32) -> i32 {return keep(ammo) * 2}

boost_speed :: proc(speed: f32) -> f32 {return keep(speed) * 2}
```

**Purr**

```csharp purr
T Keep<T>(T value)
{
    return value;
}

int Boost(int ammo)
{
    return Keep(ammo) * 2;
}

float Boost(float speed)
{
    return Keep(speed) * 2;
}
```

**Unity C#**

```csharp unity
static T Keep<T>(T value)
{
    return value;
}

static int Boost(int ammo)
{
    return Keep(ammo) * 2;
}

static float Boost(float speed)
{
    return Keep(speed) * 2;
}
```

**Tested by:** `language`

### Procedures as arguments

✅ Pass a constant procedure to a helper or to `sim.sort`. The frontend specializes the caller for that procedure; a procedure selected at runtime cannot be stored and called.

**Odin**

```odin
add_one :: proc(value: i32) -> i32 {return value + 1}

apply_bonus :: proc(change: proc(_: i32) -> i32, value: i32) -> i32 {
	return change(value)
}

bonus_damage :: proc() -> i32 {return apply_bonus(add_one, 4)}
```

**Purr**

```csharp purr
int AddOne(int value)
{
    return value + 1;
}
// Specialize the helper for this procedure, as the Odin frontend does.
int ApplyBonus(int value)
{
    return AddOne(value);
}

int BonusDamage()
{
    return ApplyBonus(4);
}
```

**Unity C#**

```csharp unity
static int AddOne(int value)
{
    return value + 1;
}

static int ApplyBonus(Func<int, int> change, int value)
{
    return change(value);
}

static int BonusDamage()
{
    return ApplyBonus(AddOne, 4);
}
```

Purr function values can be used in local presentation code, but not in match rules. The Purr example calls `AddOne` directly; Cheetah specializes the C# `Func` argument for the match.

**Tested by:** `language`

### Unions and optional values

✅ Use `union` for alternatives and `Maybe(T)` for a value that may be absent. Unwrap with `.?` or a type switch and handle an absent value with `or_else`; `or_return`, `or_break` and `or_continue` handle an absent result.

**Odin**

```odin
Reward :: union {
	i32,
	string,
}

reward_coins :: proc(reward: Reward, fallback: Maybe(i32)) -> i32 {
	switch value in reward {
	case i32:
		return value
	case string:
		return sim.parse_i32(value) or_else 0
	}
	return fallback.? or_else 0
}
```

**Purr**

```csharp purr
struct Reward
{
    int? coins;
    string? label;
}

int RewardCoins(Reward reward, int? fallback)
{
    if (reward.coins is int coins) return coins;
    if (reward.label is string label) return int.TryParse(label, out int coins) ? coins : 0;
    return fallback ?? 0;
}
```

**Unity C#**

```csharp unity
public struct Reward
{
    public int? coins;
    public bool text;
    public string label;
}

static int RewardCoins(Reward reward, int? fallback)
{
    if (reward.coins is int coins) return coins;
    if (reward.text) return int.TryParse(reward.label, out int parsed) ? parsed : 0;
    return fallback ?? 0;
}
```

Purr and C# use a struct of optional fields here instead of Odin's tagged union; the caller must select only one alternative.

**Tested by:** `language` `kinds`

### Arrays, lists and maps

✅ Collections use `[N]T`, `[dynamic]T` and `map[K]V`, with indexing, loops and Odin collection operations. Use `sim.clone` when you need an independent list or map; match maps iterate in insertion order.

**Odin**

```odin
stock_ammo :: proc() -> i32 {
	ammo := [3]i32{4, 8, 12}
	recent: [dynamic]i32
	append(&recent, ammo[1])
	stock: map[i32]i32
	stock[7] = recent[0]
	return stock[7]
}
```

**Purr**

```csharp purr
int StockAmmo()
{
    int[3] ammo = [4, 8, 12];
    mut List<int> recent = [];
    recent.Add(ammo[1]);
    mut Map<int, int> stock = default;
    stock[7] = recent[0];
    return stock[7];
}
```

**Unity C#**

```csharp unity
static int StockAmmo()
{
    int[] ammo = { 4, 8, 12 };
    var recent = new List<int>();
    recent.Add(ammo[1]);
    var stock = new Dictionary<int, int>();
    stock[7] = recent[0];
    return stock[7];
}
```

**Tested by:** `language` `loops`

### Sets

✅ Sets keep each value once with `sim.Set(T)`. `sim.set_add`, `sim.set_has`, `sim.set_remove`, `sim.set_len` and `sim.set_clear` manage membership in insertion order.

**Odin**

```odin
open_chest :: proc(opened: ^sim.Set(i32), id: i32) -> bool {
	if sim.set_has(opened^, id) do return false
	return sim.set_add(opened, id)
}
```

**Purr**

```csharp purr
bool OpenChest(mut Set<int> opened, int id)
{
    if (opened.Has(id)) return false;
    return opened.Add(id);
}
```

**Unity C#**

```csharp unity
static bool OpenChest(HashSet<int> opened, int id)
{
    if (opened.Contains(id)) return false;
    return opened.Add(id);
}
```

**Tested by:** `language`

### Grids

✅ Grids store two- or three-dimensional cells in `sim.Grid2(T)` or `sim.Grid3(T)`. A zero-sized axis is unbounded; `sim.grid_bytes` and `sim.read_grid` pack and restore cells.

**Odin**

```odin
make_tiles :: proc() -> sim.Grid2(i32) {
	tiles := sim.grid2(8, 8, i32)
	sim.set_cell(&tiles, {2, 3}, 7)
	return tiles
}
```

**Purr**

```csharp purr
Grid2<int> MakeTiles()
{
    mut Grid2<int> tiles = Grid2(8, 8);
    tiles[int2(2, 3)] = 7;
    return tiles;
}
```

**Unity C#**

```csharp unity
static Grid2<int> MakeTiles()
{
    var tiles = new Grid2<int>(8, 8);
    tiles[new int2(2, 3)] = 7;
    return tiles;
}
```

**Tested by:** `kinds` `roles`

### Text

✅ Count and index characters with `sim.char_count` and `sim.char_at`, rather than Odin byte indexing. `sim.format`, `sim.split`, `sim.parse_*` and UTF-8 byte conversion connect text to game data.

**Odin**

```odin
score_label :: proc(line: string) -> string {
	parts := sim.split(line, ":")
	if len(parts) != 2 do return "invalid"
	score := sim.parse_i32(parts[1]) or_else 0
	return sim.format("%s: %d", parts[0], score)
}
```

**Purr**

```csharp purr
string ScoreLabel(string line)
{
    var parts = line.Split(":");
    if (parts.count != 2) return "invalid";
    int score = int.TryParse(parts[1], out int parsed) ? parsed : 0;
    return $"{parts[0]}: {score}";
}
```

**Unity C#**

```csharp unity
static string ScoreLabel(string line)
{
    var parts = line.Split(':');
    if (parts.Length != 2) return "invalid";
    int score = int.TryParse(parts[1], out int parsed) ? parsed : 0;
    return $"{parts[0]}: {score}";
}
```

**Tested by:** `language` `more`

### Slices

🟡 Pass a whole array or list to a `[]T` parameter.

**Works:** Whole-collection arguments and read-only iteration through slice parameters.

**Doesn't:** Partial slices, stored slice variables or returned slices.

**Instead:** Pass the whole collection and separate start and end indices.

**Why:** Language. Odin slices are borrowed views; Purr collections are values. The frontend specializes a slice parameter for its backing array or list and refuses a view with bounds or an independent lifetime.

**Odin**

```odin
total_ammo :: proc(ammo: []i32) -> (total: i32) {
	for n in ammo do total += n
	return
}

starting_ammo :: proc() -> i32 {
	ammo := [3]i32{4, 8, 12}
	return total_ammo(ammo[:])
}
```

**Purr**

```csharp purr
int TotalAmmo(int[3] ammo)
{
    mut int total = 0;
    foreach (var n in ammo) total += n;
    return total;
}

int StartingAmmo()
{
    return TotalAmmo([4, 8, 12]);
}
```

**Unity C#**

```csharp unity
static int TotalAmmo(int[] ammo)
{
    int total = 0;
    foreach (var n in ammo) total += n;
    return total;
}

static int StartingAmmo()
{
    return TotalAmmo(new[] { 4, 8, 12 });
}
```

**Tested by:** `language` `refused`

### JSON

🟡 Read JSON with `sim.read_json` and write it with `sim.write_json`; reading returns `Maybe(T)`.

**Works:** Plain structs, lists, maps and sets as roots, with supported fields, enum names and optional fields.

**Doesn't:** Scalar, fixed-array or `Maybe` roots; unions, bit sets, `uint`, `u64`, entity/player IDs or whole components. Reading `i8`, `i16`, `u16` and `u32` is refused, although writing them works.

**Instead:** Wrap a scalar in a struct, replace a union with an enum and fields, and read narrow integers as `i32` or `i64` before checking and converting them.

**Why:** Not implemented. `compiler/read_back.odin` restricts the JSON boundary to representations it can round-trip safely: Purr stores several Odin integer types in wider signed types and has no corresponding Odin-union JSON representation. Entities, player IDs, components and singletons are excluded.

**Odin**

```odin
Save_Data :: struct {
	coins: i32 `purr:"json=gold"`,
}

read_coins :: proc(text: string) -> i32 {
	loaded := sim.read_json(text, Save_Data)
	return (loaded.? or_else Save_Data{}).coins
}

save_coins :: proc(coins: i32) -> string {
	return sim.write_json(Save_Data{coins = coins})
}
```

**Purr**

```csharp purr
struct SaveData
{
    [Json("gold")] int coins;
}

int ReadCoins(string text)
{
    var loaded = Json.Read<SaveData>(text);
    return (loaded ?? SaveData { }).coins;
}

string SaveCoins(int coins)
{
    return Json.Write(SaveData { coins = coins });
}
```

**Unity C#**

```csharp unity
public struct SaveData
{
    public int gold;
}

static int ReadCoins(string text)
{
    var loaded = Json.Read<SaveData>(text);
    return (loaded ?? new SaveData()).gold;
}

static string SaveCoins(int coins)
{
    return Json.Write(new SaveData { gold = coins });
}
```

The C# example names the serialized field `gold` directly.

**Tested by:** `more` `refused`

### Text editing

🟡 Replace text, change ASCII case, trim both ends and take a substring with the functions in `sim`.

**Works:** `sim.replace`, `sim.to_upper`, `sim.to_lower`, `sim.trim` and the start-and-count `sim.substring`.

**Doesn't:** Purr's `Insert`, `Repeat`, `PadLeft`, `PadRight`, `TrimStart`, `TrimEnd`, `LastIndexOf`, `CompareTo`, `IndexOf` with a start index, one-argument `Substring`, character overloads of search, replacement and `Split`, or the `Split` overloads that choose whether to keep empty pieces.

**Instead:** Compose substrings and concatenation for insertion, loop for repetition, and use string arguments for searches and replacement.

**Why:** Not implemented. These Purr methods are registered in Cheetah's `builtins.c`, but `packages/sim/text.odin` has no wrappers for them. The existing wrappers only accept string search/replacement arguments.

**Odin**

```odin
pilot_tag :: proc(name: string) -> string {
	clean := sim.to_upper(sim.trim(name))
	return sim.substring(clean, 0, 3)
}
```

**Purr**

```csharp purr
string PilotTag(string name)
{
    var clean = name.Trim().ToUpper();
    return clean.Substring(0, 3);
}
```

**Unity C#**

```csharp unity
static string PilotTag(string name)
{
    var clean = name.Trim().ToUpper();
    return clean.Substring(0, 3);
}
```

**Tested by:** `more` `language`

### Functions that capture variables

🟡 Pass values explicitly when a helper needs local state.

**Works:** Constant procedures, including nested procedures that refer to constants.

**Doesn't:** Capturing local variables or keeping a runtime-selected procedure.

**Instead:** Add parameters for the captured values.

**Why:** Language. Odin procedures do not close over local variables. The translator carries visible constants into nested procedures and specializes constant procedure arguments; it does not create closure objects.

**Odin**

```odin
with_bonus :: proc(value, bonus: i32) -> i32 {return value + bonus}

boosted_damage :: proc() -> i32 {
	bonus: i32 = 3
	return with_bonus(4, bonus)
}
```

**Purr**

```csharp purr
int WithBonus(int value, int bonus)
{
    return value + bonus;
}

int BoostedDamage()
{
    int bonus = 3;
    return WithBonus(4, bonus);
}
```

**Unity C#**

```csharp unity
static int BoostedDamage()
{
    int bonus = 3;
    Func<int, int> boosted = value => value + bonus;
    return boosted(4);
}
```

**Tested by:** `refused`

### sRGB and linear light

❌ You have no `sim` wrapper for converting sRGB values to linear light and back.

**Why:** Not implemented. Cheetah registers `Math.ToLinear` and `Math.ToDisplay` for `float`, `float3` and `Color`; `packages/sim/math.odin` does not expose them. These conversions clamp RGB to 0–1, map NaN to zero and preserve alpha.

**Purr**

```csharp purr
float BlendLight(float a, float b)
{
    return Math.ToDisplay((Math.ToLinear(a) + Math.ToLinear(b)) * 0.5);
}
```

**Unity C#**

```csharp unity
static float BlendLight(float a, float b)
{
    return Math.ToDisplay((Math.ToLinear(a) + Math.ToLinear(b)) * 0.5f);
}
```

## Entities, scenes and tasks

### Systems, order and stages

✅ Tick procedures are marked with `@(system)` and declare their component and singleton access in parameters. `before`, `after` and enum-valued `stage` attributes constrain their order.

**Odin**

```odin
@(system, stage = Order.Normal)
heal :: proc(body: ^Body) {body.hp += 1}

@(system, after = heal)
count :: proc(body: Body, totals: ^Totals) {totals.n += body.hp}
```

**Purr**

```csharp purr
[Stage(Order.Normal)]
system Heal(mut Body body)
{
    body.hp += 1;
}

[After(Heal)]
system Count(Body body, mut Totals totals)
{
    totals.n += body.hp;
}
```

**Unity C#**

```csharp unity
public static class Ordered
{
    [Simulate, Stage(Order.Normal)] static void Heal(ref Body body)
    {
        body.hp += 1;
    }

    [Simulate, After(nameof(Heal))]
    static void Count(Body body, ref Totals totals)
    {
        totals.n += body.hp;
    }
}
```

**Tested by:** `roles`

### Queries and filters

✅ Declare a `@(row)` struct and request `[]Row` in a system. `sim.With(C)` and `sim.Without(C)` select entities by component presence without reading the component.

**Odin**

```odin
@(row)
Awake_Row :: struct {
	body: Body,
	_:    sim.Without(Sleeping),
}

@(system)
count_awake :: proc(rows: []Awake_Row, totals: ^Totals) {
	for row in rows do totals.n += row.body.hp
}
```

**Purr**

```csharp purr
system CountAwake(query (Body body, without Sleeping) rows, mut Totals totals)
{
    foreach (var row in rows) totals.n += row.body.hp;
}
```

**Unity C#**

```csharp unity
[Without<Sleeping>]
public struct AwakeRow : IRow
{
    public Body body;
}

public static class Queries
{
    [Simulate] static void CountAwake(Query<AwakeRow> rows, ref Totals totals)
    {
        foreach (var row in rows) totals.n += row.body.hp;
    }
}
```

**Tested by:** `roles`

### Any entity's components and handles

✅ Store a `sim.Entity` or a typed `sim.Ref(C)` handle and read it through `sim.World`. `sim.try_get` checks presence; `sim.edit` grants temporary mutable access, while `sim.get` returns zeros for a missing component.

**Odin**

```odin
@(system)
heal_target :: proc(world: ^sim.World, totals: Totals) {
	if body, ok := sim.edit(world, totals.target, Body); ok {
		body.hp += 1
	}
}
```

**Purr**

```csharp purr
system HealTarget(mut World world, Totals totals)
{
    world.Edit<Body>(totals.target, body)
    {
        body.hp += 1;
    }
}
```

**Unity C#**

```csharp unity
public static class Handles
{
    [Simulate] static void HealTarget(ref World world, Totals totals)
    {
        world.Edit(totals.target, (ref Body body) =>
        {
            body.hp += 1;
        });
    }
}
```

**Tested by:** `roles` `kinds`

### Sparse components

✅ Mark frequently added and removed components with `@(component, sparse)`. Cheetah keeps a presence bit beside their storage so changing presence does not move the entity between component combinations.

**Odin**

```odin
@(component, sparse)
Burning :: struct {
	ticks: i32,
}

@(system)
burn :: proc(body: ^Body, burning: Burning) {
	if burning.ticks > 0 do body.hp -= 1
}
```

**Purr**

```csharp purr
[Sparse] component Burning
{
    int ticks;
}

system Burn(mut Body body, Burning burning)
{
    if (burning.ticks > 0) body.hp -= 1;
}
```

**Unity C#**

```csharp unity
[Sparse] public struct Burning : IComponent
{
    public int ticks;
}

public static class Fire
{
    [Simulate] static void Burn(ref Body body, Burning burning)
    {
        if (burning.ticks > 0) body.hp -= 1;
    }
}
```

**Tested by:** `roles`

### Tick-start values

✅ Read a component as it was at the start of the tick through `sim.Previous(C)`. Earlier systems can change the current component without changing this read.

**Odin**

```odin
@(row)
Before_Row :: struct {
	was: sim.Previous(Body),
}

@(system)
count_before :: proc(rows: []Before_Row, totals: ^Totals) {
	for row in rows do totals.n += row.was.value.hp
}
```

**Purr**

```csharp purr
system CountBefore(query (previous Body was) rows, mut Totals totals)
{
    foreach (var row in rows) totals.n += row.was.hp;
}
```

**Unity C#**

```csharp unity
public struct BeforeRow : IRow
{
    [Previous] public Body was;
}

public static class BeforeTick
{
    [Simulate] static void CountBefore(Query<BeforeRow> rows, ref Totals totals)
    {
        foreach (var row in rows) totals.n += row.was.hp;
    }
}
```

**Tested by:** `roles`

### Indexed queries

✅ Wrap a row query in `sim.indexed` when its loop must use an index. A position-tagged field and a suitable comparison let Cheetah narrow the candidates; the loop still checks its condition.

**Odin**

```odin
@(row)
Nearby_Row :: struct {
	body: Body,
}

@(system)
nearby :: proc(body: Body, rows: []Nearby_Row, totals: ^Totals) {
	for row in sim.indexed(rows) {
		if sim.distance(row.body.at, body.at) > 1 do continue
		totals.n += 1
	}
}
```

**Purr**

```csharp purr
system Nearby(Body body, query (Body body) rows, mut Totals totals)
{
    indexed foreach (var row in rows)
    {
        if (Math.Distance(row.body.at, body.at) > 1) continue;
        totals.n += 1;
    }
}
```

**Unity C#**

```csharp unity
public struct NearbyRow : IRow
{
    public Body body;
}

public static class Near
{
    [Simulate] static void Nearby(Body body, Query<NearbyRow> rows, ref Totals totals)
    {
        foreach (var row in rows.Indexed())
        {
            if (PurrNet.Cheetah.Math.Distance(row.body.at, body.at) > 1) continue;
            totals.n += 1;
        }
    }
}
```

**Tested by:** `roles`

### Parallel loops

✅ Use `sim.parallel` for row queries and `sim.parallel_places` for list or grid indices. Each iteration may write only its own element or block; copy data from other queries before the loop.

**Odin**

```odin
@(singleton)
Heat :: struct {
	cells: [dynamic]i32,
}

@(system)
cool :: proc(heat: ^Heat) {
	for i in sim.parallel_places(heat.cells) do heat.cells[i] /= 2
}
```

**Purr**

```csharp purr
singleton Heat
{
    List<int> cells;
}

system Cool(mut Heat heat)
{
    parallel (var i in heat.cells) heat.cells[i] /= 2;
}
```

**Unity C#**

```csharp unity
public struct Heat : ISingleton
{
    public List<int> cells;
}

public static class Cooling
{
    [Simulate] static void Cool(ref Heat heat)
    {
        var cells = heat.cells;
        Parallel.For(cells, i =>
        {
            cells[i] /= 2;
        });
    }
}
```

**Tested by:** `roles`

### Slow motion and fixed steps

✅ Change simulation speed with `sim.set_time_scale` on `sim.Time_Scale`. Ordinary systems still run every tick with scaled `time.delta`; `@(system, fixed)` runs only when a fixed simulation step occurs.

**Odin**

```odin
@(system)
slow :: proc(scale: ^sim.Time_Scale) {sim.set_time_scale(scale, 0.5)}

@(system, fixed)
fixed_step :: proc(totals: ^Totals) {totals.steps += 1}
```

**Purr**

```csharp purr
system Slow(mut Time.Scale scale)
{
    Time.SetScale(scale, 0.5, "Slow");
}

[FixedStep]
system FixedStep(mut Totals totals)
{
    totals.steps += 1;
}
```

**Unity C#**

```csharp unity
public class ClockExample : SimulatedIdentity
{
    public int steps;

    [Simulate] void Slow()
    {
        Match.timeScale = 0.5f;
    }

    [Simulate] void FixedUpdate()
    {
        steps += 1;
    }
}
```

**Tested by:** `roles`

### Tasks that wait

✅ Mark a procedure with `@(task)` and start it with `sim.start`. Its local state survives waits and rollback; use `sim.await`, `sim.cancel` and status predicates to coordinate tasks.

**Odin**

```odin
@(task)
arm :: proc() {sim.wait_seconds(0.5)}

@(task)
arm_then_fire :: proc(totals: ^Totals) {
	pending := sim.start(arm)
	sim.await(pending)
	totals.n += 1
}
```

**Purr**

```csharp purr
async void Arm()
{
    await Wait.Seconds(0.5);
}

async void ArmThenFire(mut Totals totals)
{
    var pending = Arm();
    await pending;
    totals.n += 1;
}
```

**Unity C#**

```csharp unity
IEnumerator Arm()
{
    yield return new WaitForSeconds(0.5f);
}

IEnumerator ArmThenFire()
{
    var pending = StartCoroutine(Arm());
    yield return pending;
    shots += 1;
}
```

**Tested by:** `roles` `scenes`

### Transforms and children

✅ Store local position, rotation and scale in `sim.Transform` and parent entities with `sim.set_parent`. Read children and world transforms through `sim.World`; the default `keep = true` preserves world position when reparenting.

**Odin**

```odin
@(on)
make_child :: proc(_: sim.Spawned, _: sim.With(Main)) {
	parent := sim.spawn(sim.Transform{})
	child := sim.spawn(sim.Transform{})
	sim.set_parent(child, parent, keep = false)
}
```

**Purr**

```csharp purr
event(Spawned) MakeChild(with Main)
{
    var parent = Spawn(Transform { });
    var child = Spawn(Transform { });
    child.SetParent(parent, false);
}
```

**Unity C#**

```csharp unity
public class ChildExample : SimulatedIdentity
{
    public ChildExample parent;

    [On<Events.Spawned>] void Attach()
    {
        if (parent != null) transform.SetParent(parent.transform, false);
    }
}
```

The Unity example parents an existing scene object. Odin and Purr create the two entities in code.

**Tested by:** `roles` `kinds`

### Prefabs

✅ Declare component bundles and child trees with `@(prefab)` and spawn them with `sim.spawn_prefab`. `sim.Prefab(C)` lets fields and lists choose among prefabs whose root shares component `C`.

**Odin**

```odin
@(prefab)
Guard :: struct {
	body: Body,
}

@(initial)
GUARD :: Guard {
	body = {hp = 20},
}

@(on)
spawn_guard :: proc(_: sim.Spawned, _: sim.With(Main)) {
	chosen := sim.prefab(Guard, Body)
	sim.spawn_chosen(chosen)
}
```

**Purr**

```csharp purr
prefab Guard
{
    Body { hp = 20 };
}

event(Spawned) SpawnGuard(with Main)
{
    Prefab<Body> chosen = Guard;
    Spawn(chosen);
}
```

**Unity C#**

```csharp unity
public class GuardExample : SimulatedIdentity
{
    public int hp = 20;
}

public class GuardSpawner : SimulatedIdentity
{
    public GameObject chosen;

    [On<Events.Spawned>] void SpawnGuard()
    {
        if (chosen != null) Instantiate(chosen);
    }
}
```

**Unity C#:** Put `GuardExample` on a GameObject, save it as a prefab asset, and assign it to `chosen`. Unity converts the asset to a simulation prefab; this repository checks the C# without editor assets.

**Tested by:** `roles` `kinds`

### Scenes: load, switch, keep and join again

✅ Use `sim.load_scene` to add a scene and `sim.switch_scene` to replace loaded scenes. `sim.keep_loaded` detaches an entity and its children from scene lifetime, while `sim.join_again` sends the scene's player-joined events again.

**Odin**

```odin
@(scene)
Arena :: struct {
	round: i32,
}

@(on)
open_arena :: proc(_: sim.Spawned, _: sim.With(Main), totals: Totals) {
	sim.keep_loaded(totals.target)
	arena := sim.load_scene(Arena{round = 2})
	sim.join_again(arena)
}
```

**Purr**

```csharp purr
scene Arena
{
    int round;
}

event(Spawned) OpenArena(with Main, Totals totals)
{
    Scene.Keep(totals.target);
    var arena = Scene.Load(Arena { round = 2 });
    Scene.JoinAgain(arena);
}
```

**Unity C#**

```csharp unity
public struct Arena : IScene
{
    public int round;
}

public class SceneExample : SimulatedIdentity
{
    [On<Events.Spawned>] void OpenArena()
    {
        DontDestroyOnLoad(gameObject);
        PurrNet.Cheetah.Builtins.Scene.Load(new Arena { round = 2 });
    }
}
```

The C# example keeps its own GameObject; `Scene.JoinAgain` has no C# wrapper. `Scene.Load` and `Scene.Switch` accept scene structs through `PurrNet.Cheetah.Builtins`.

**Tested by:** `roles` `scenes`

### Preparing a scene on another thread

✅ Mark a scene's setup procedure with `@(prepare)`. It runs once on its own thread before the scene's `Early_Spawned` handlers; simulation time waits while the window continues, and `sim.is_prepared` reports completion.

**Odin**

```odin
@(scene)
Cave :: struct {
	rooms: i32,
}

@(prepare)
dig :: proc(cave: Cave, totals: ^Totals) {
	for _ in 0 ..< cave.rooms do totals.n += 1
}
```

**Purr**

```csharp purr
scene Cave
{
    int rooms;
    prepare(mut Totals totals)
    {
        for (int i = 0; i < rooms; i++) totals.n += 1;
    }
}
```

**Unity C#:** The C# frontend has no declaration for Purr's scene `prepare` block. Generate a shared level in simulated code from the match seed. `[Worker]` jobs are for local work started by views, local handlers or ordinary Unity code, so their completion cannot determine match state.

**Tested by:** `more`

### Filter by scene

🟡 Select a scene's entities with `sim.In(Scene)` or exclude them with `sim.Not_In(Scene)` on a system.

**Works:** Scene filters in the system's own parameter list.

**Doesn't:** Scene filters inside `@(row)` queries.

**Instead:** Run a system for each matching entity and put the scene filter on that system.

**Why:** Upstream. Cheetah 0.55.0 accepts scene filters in query syntax but returns no rows for `with scene` and all rows for `without scene` ([#94](https://github.com/PurrNet/Cheetah/issues/94)). `compiler/rows.odin` explicitly rejects those query filters to avoid the incorrect result.

**Odin**

```odin
@(system)
arena_heal :: proc(body: ^Body, _: sim.In(Arena)) {
	body.hp += 1
}
```

**Purr**

```csharp purr
system ArenaHeal(mut Body body, with scene Arena)
{
    body.hp += 1;
}
```

**Unity C#:** There is no C# attribute for Purr's `with scene` or `without scene` filter. Add a marker component to the scene's entities and filter on that component.

**Tested by:** `roles` `refused`

### Task results

🟡 Wait for task completion, but a user-defined `@(task)` cannot return a value.

**Works:** `sim.Task` completion, cancellation and waits; special APIs such as `sim.wait_load` return their own results.

**Doesn't:** A result type on a user-defined task, or a typed `sim.Task(T)` handle.

**Instead:** Write the result to a component or singleton, then read it after `sim.await`.

**Why:** Not implemented. `compiler/procedures.odin` rejects task result types, and `sim.start` accepts only procedures with no result. Purr has typed task results, but this frontend does not bind them.

**Odin**

```odin
@(task)
count_later :: proc(totals: ^Totals) {
	sim.wait_seconds(0.5)
	totals.result = 7
}

@(on)
start_count :: proc(_: sim.Spawned, _: sim.With(Main), totals: ^Totals) {
	sim.start(count_later, totals)
}
```

**Purr**

```csharp purr
async int CountLater()
{
    await Wait.Seconds(0.5);
    return 7;
}

async event(Spawned) StartCount(with Main, mut Totals totals)
{
    totals.result = await CountLater();
}
```

**Unity C#**

```csharp unity
public class ResultExample : SimulatedIdentity
{
    public int result;

    [On<Events.Spawned>] void Begin()
    {
        StartCoroutine(CountLater());
    }

    IEnumerator CountLater()
    {
        yield return new WaitForSeconds(0.5f);
        result = 7;
    }
}
```

**Tested by:** `example`

### A prefab value for any prefab

❌ You have no untyped prefab handle that can name every prefab.

**Why:** Not implemented. Purr has both `Prefab` and `Prefab<C>`, but `packages/sim/sim.odin` exposes only the generic form and `sim.spawn_chosen` requires it.

**Instead:** Add a common marker component to candidate prefab roots and store `sim.Prefab(Marker)`.

**Purr**

```csharp purr
prefab Chest
{
    Loot { coins = 7 };
}

event(Spawned) SpawnAny(with Main)
{
    Prefab chosen = Chest;
    Spawn(chosen);
}
```

**Unity C#**

```csharp unity
public class AnyPrefabExample : SimulatedIdentity
{
    public GameObject chosen;

    [On<Events.Spawned>] void SpawnAny()
    {
        if (chosen != null) Instantiate(chosen);
    }
}
```

## Input, commands and events

### Input sampling

✅ You declare the values to send in an `@(input)` struct and fill them from `sim.Devices` in an `@(sample)` procedure. Systems that take the input read their entity owner's sample; native programs can also supply values with `match.set_input`.

**Odin**

```odin
@(input)
Steering :: struct {
	move: f32,
}

@(sample)
sample_steering :: proc(input: ^Steering, devices: sim.Devices) {
	input.move = devices.gamepad.left_stick.x
}
```

**Purr**

```csharp purr
input Steering
{
    float move;

    Sample(Devices devices)
    {
        move = devices.gamepad.leftStick.x;
    }
}
```

**Unity C#**

```csharp unity
public struct Steering : IInput
{
    public float move;

    void Sample(in Devices devices)
    {
        move = devices.gamepad.leftStick.x;
    }
}
```

Unity can also infer device input directly from simulated calls to `Input`.

**Tested by:** `kinds` `more` `net`

### Validating input

✅ Use `@(sanitize)` to repair incoming input before the rules read it. Field tags such as `purr:"clamp=-1..1"` bound incoming values; the sanitizer can enforce relationships between fields.

**Odin**

```odin
@(input)
Limited_Steering :: struct {
	move: f32,
}

@(sanitize)
sanitize_steering :: proc(input: ^Limited_Steering) {
	input.move = clamp(input.move, -1, 1)
}
```

**Purr**

```csharp purr
input LimitedSteering
{
    float move;

    Sanitize()
    {
        move = Math.Clamp(move, -1, 1);
    }
}
```

**Unity C#**

```csharp unity
public struct LimitedSteering : IInput
{
    public float move;

    void Sanitize()
    {
        move = UnityEngine.Mathf.Clamp(move, -1f, 1f);
    }
}
```

**Tested by:** `kinds` `more`

### Predicting input

✅ Use `@(extrapolate)` to change the guess for another player's missing input. `purr:"absolute"` retains a field's last value, while `purr:"once"` clears it in a guess; these do not impose a timeout on input the server keeps using.

**Odin**

```odin
@(input)
Fading_Steering :: struct {
	move: f32,
}

@(extrapolate)
extrapolate_steering :: proc(input: ^Fading_Steering) {
	input.move *= 0.7
}
```

**Purr**

```csharp purr
input FadingSteering
{
    float move;

    Extrapolate()
    {
        move *= 0.7;
    }
}
```

**Unity C#**

```csharp unity
public struct FadingSteering : IInput
{
    public float move;

    void Extrapolate()
    {
        move *= 0.7f;
    }
}
```

**Tested by:** `kinds` `net`

### Commands and sender checks

✅ A command carries a reliable request to a shared match tick. Require `sim.Owned` for the target's owner, or take `sim.Sender` and check that player yourself; supported literal defaults become defaults on the generated sending procedure.

**Odin**

```odin
// Only the player who owns this racer may rename it
@(command)
rename :: proc(name: string, racer: ^Racer, _: sim.Owned) {
	if n := sim.char_count(name); n >= 1 && n <= 16 do racer.name = name
}
```

```odin
// Any player may take a racer that nobody has
@(command)
claim :: proc(self: sim.Self, racer: ^Racer, sender: sim.Sender) {
	if racer.taken do return
	racer.taken = true
	sim.add(self, sim.Owner{sender})
}
```

**Purr**

```csharp purr
// Only the player who owns this racer may rename it
command(string name) Rename(mut Racer racer, with ownership)
{
    if (name.length >= 1 && name.length <= 16) racer.name = name;
}
```

```csharp purr
// Any player may take a racer that nobody has
command() Claim(mut Racer racer, PlayerID sender)
{
    if (racer.taken) return;
    racer.taken = true;
    this.Add(Owner { player = sender });
}
```

**Unity C#**

```csharp unity
// Only the player who owns this racer may rename it
[Command, WithOwnership]
public void Rename(string newName)
{
    if (newName.Length >= 1 && newName.Length <= 16) racerName = newName;
}
```

```csharp unity
// Any player may take a racer that nobody has
[Command]
public void Claim([Sender] PlayerID sender = default)
{
    if (taken) return;
    taken = true;
    GiveOwnership(sender);
}
```

**Tested by:** `kinds` `refused`

### Command field bounds

✅ Bound fields inside a command's struct with `min`, `max` or `clamp` tags. The bounds apply to incoming data, not assignments made by the rules; `uint` and `u64` range tags are refused because Purr stores them in signed integers.

**Odin**

```odin
Purchase :: struct {
	count: i32 `purr:"min=0,max=10"`,
}

@(command)
buy :: proc(order: Purchase, racer: ^Racer, _: sim.Owned) {
	racer.name = sim.format("Bought %d", order.count)
}
```

**Purr**

```csharp purr
struct Purchase { [Min(0), Max(10)] int count; }

command(Purchase order) Buy(mut Racer racer, with ownership)
{
    racer.name = $"Bought {order.count}";
}
```

**Unity C#**

```csharp unity
public struct Purchase { [Min(0), Max(10)] public int count; }

[Command, WithOwnership]
public void Buy(Purchase order)
{
    racerName = $"Bought {order.count}";
}
```

**Tested by:** `kinds`

### Command channels

✅ Put independent traffic on an enum channel with `@(command, channel = Lanes.Chat)` so it does not wait behind another channel. `unordered` removes ordering between requests; `secret` keeps the command's data on the server in a match that hides state, rather than broadcasting it to guests.

**Odin**

```odin
Lanes :: enum {
	Game,
	Chat,
}

@(command, channel = Lanes.Chat)
say :: proc(text: string, racer: ^Racer, _: sim.Owned) {
	racer.name = text
}

@(command, unordered)
wave :: proc(racer: ^Racer, _: sim.Owned) {racer.taken = true}

@(command, secret)
whisper :: proc(text: string, racer: ^Racer, _: sim.Owned) {racer.name = text}
```

**Purr**

```csharp purr
enum Lanes { Game, Chat }
[Channel(Lanes.Chat)]
command(string text) Say(mut Racer racer, with ownership)
{
    racer.name = text;
}

[Unordered] command() Wave(mut Racer racer, with ownership) { racer.taken = true; }

[Secret] command(string text) Whisper(mut Racer racer, with ownership) { racer.name = text; }
```

**Unity C#**

```csharp unity
[Command, WithOwnership, Channel(Lanes.Chat)]
public void Say(string text)
{
    racerName = text;
}

[Command, WithOwnership, Unordered]
public void Wave() { taken = true; }

[Command, WithOwnership, Secret]
public void Whisper(string text) { racerName = text; }
```

**Tested by:** `more`

### Broadcast and targeted events

✅ Declare an `@(event)` and send it with `sim.send` to the match or `sim.send_to` to one entity. A normal `@(on)` handler with components receives targeted events; `@(on, each)` also runs for each matching entity when the event is broadcast.

**Odin**

```odin
@(command)
blast :: proc(target: sim.Entity, _: sim.Sender) {
	sim.send(Blast{damage = 1})
	sim.send_to(target, Hit{damage = 2})
}
```

**Purr**

```csharp purr
command(Entity target) BlastAll(PlayerID sender)
{
    Send(Blast { damage = 1 });
    target.Send(Hit { damage = 2 });
}
```

**Unity C#**

```csharp unity
[Command]
public void BlastAll(Health target, [Sender] PlayerID sender = default)
{
    Match.Send(new Blast { damage = 1 });
    target.Send(new Hit { damage = 2 });
}
```

Unity refuses an instance handler whose event type is used for both broadcast and targeted sends. These examples use `Blast` for the broadcast and `Hit` for the target.

**Tested by:** `kinds` `roles` `net`

### Per-entity broadcast handlers

✅ Mark a handler `@(on, each)` to apply a broadcast to every entity with its component parameters. Targeted events still select only the addressed entity.

**Odin**

```odin
@(on, each)
hurt :: proc(hit: Blast, health: ^Health) {
	health.value -= hit.damage
}
```

**Purr**

```csharp purr
[Each] event(Blast hit) Hurt(mut Health health)
{
    health.value -= hit.damage;
}
```

**Unity C#**

```csharp unity
[On<Blast>]
void HurtAll(Blast hit)
{
    value -= hit.damage;
}
```

Unity runs this instance handler for each matching object when `Blast` is broadcast.

**Tested by:** `roles`

### Predicted and verified events

✅ Read `match.events(m, T)` for immediate effects, or pass `.Verified` for confirmed events. A predicted event can disappear or repeat after rollback; persist scores and other irreversible outcomes from confirmed events.

**Odin**

```odin
show_hits :: proc(m: ^match.Match, display: ^Hit_Display) {
	for hit in match.events(m, rules.Hit) do display.predicted = hit.damage
	for hit in match.events(m, rules.Hit, .Verified) do display.confirmed = hit.damage
}
```

**Purr**

```csharp purr
local event(Hit hit) PredictedHit(mut HitDisplay display)
{
    display.predicted = hit.damage;
}

local event(verified Hit hit) VerifiedHit(mut HitDisplay display)
{
    display.confirmed = hit.damage;
}
```

**Unity C#**

```csharp unity
[On<Hit>, Local]
void PredictedHit(Hit hit) { predictedDamage = hit.damage; }

[On<Hit>, Local, Verified]
void VerifiedHit(Hit hit) { confirmedDamage = hit.damage; }
```

**Tested by:** `kinds` `net`

### Reacting to a changed field

✅ Use `@(on, field = "value")` with `sim.Changed(Health, i32)` to receive the old and new values when a tick changes that field. This handler runs in the match and can update simulated state.

**Odin**

```odin
@(on, field = "value")
health_changed :: proc(change: sim.Changed(Health, i32), health: ^Health) {
	health.lost = max(change.old - change.value, 0)
}
```

**Purr**

```csharp purr
event(Changed<Health.value> change) HealthChanged(mut Health health)
{
    health.lost = Math.Max(change.old - change.value, 0);
}
```

**Unity C#**

```csharp unity
[OnChanged(nameof(value))]
void HealthChanged(int oldValue, int newValue)
{
    lost = Mathf.Max(oldValue - newValue, 0);
}
```

**Tested by:** `roles`

### Suppressing duplicate predicted events

🟡 Mark a presentation event `@(event, shown)` to give it a stable entity and call-site identity.

**Works:** The first fields, `self: sim.Entity` and `line: i32`, let Cheetah suppress repeated presentation after rollback.

**Doesn't:** Guests can still receive duplicates after corrections involving hidden state.

**Instead:** Read `.Verified` for effects that must count exactly once.

**Why:** Upstream. The hidden-state correction path can present the same shown event again; the frontend emits Cheetah's `[Shown]` mechanism unchanged.

**Odin**

```odin
@(event, shown)
Impact :: struct {
	self: sim.Entity,
	line: i32,
}
```

**Purr**

```csharp purr
[Shown] event Impact
{
    Entity self;
    int line;
}
```

**Unity C#**

```csharp unity
[ViewCall]
void PlayImpact() { impact.Play(); }

[Simulate]
void ShowImpact() { if (value == 1) PlayImpact(); }
```

Unity creates the shown event for a `[ViewCall]`; Odin and Purr declare and populate its identity fields explicitly.

**Tested by:** `net` `secrets`

### Bounds on individual command parameters

🟡 You can validate a scalar parameter inside a command, but cannot attach a Purr range tag directly to that parameter.

**Works:** Body checks and tagged fields of a wrapper struct.

**Doesn't:** Parameter-level `[Clamp]`, as Purr and Unity accept it.

**Instead:** Clamp in the body, or send a struct such as `Purchase`.

**Why:** Language. Odin has struct field tags but no equivalent attribute syntax on procedure parameters; this frontend reads range tags from struct fields.

**Odin**

```odin
@(command)
buy_count :: proc(count: i32, racer: ^Racer, _: sim.Owned) {
	racer.name = sim.format("Bought %d", clamp(count, 0, 10))
}
```

**Purr**

```csharp purr
command([Clamp(0, 10)] int count) BuyCount(mut Racer racer, with ownership)
{
    racer.name = $"Bought {count}";
}
```

**Unity C#**

```csharp unity
[Command, WithOwnership]
public void BuyCount([Clamp(0, 10)] int count)
{
    racerName = $"Bought {count}";
}
```

**Tested by:** `example` `kinds`

## Multiplayer

### Prediction and rollback

✅ Cheetah predicts ahead and reruns ticks when the server's result differs. Rollback is the default prediction mode; run real-time sessions with `match.frame` so the host gives guests time to send input.

**Odin**

```odin
host :: proc(m: ^match.Match) -> bool {
	why, ok := match.start(m, ".out/match", {"--host"})
	if !ok do fmt.println(why)
	return ok
}
```

**Purr:** The runner uses rollback unless `settings.prediction` selects another mode.

**Unity C#:** The default is `Prediction.Rollback`; Cheetah's runner drives the match on Unity frames.

**Tested by:** `net`

### The confirmed state

✅ Pass `.Verified` to `match.rows`, `match.get`, `match.singleton` or `match.exists` to read the host-confirmed world. This is separate from the predicted world you display immediately.

**Odin**

```odin
confirmed_position :: proc(m: ^match.Match, entity: sim.Entity) -> (at: [3]f32, ok: bool) {
	pawn, found := match.get(m, entity, rules.Pawn, .Verified)
	return pawn.position, found
}
```

**Purr**

```csharp purr
view Confirmed(verified Pawn pawn, mut ConfirmedMarker marker)
{
    marker.position = pawn.position;
}
```

**Unity C#**

```csharp unity
[View]
static void Confirmed(Pawn pawn, [Verified] in PurrNet.Cheetah.Builtins.Transform at)
{
    pawn.marker.position = at.localPosition;
}
```

Purr and Unity views interpolate between confirmed ticks. The Odin read returns the confirmed tick value. Unity applies `[Verified]` to a component, not a `SimulatedIdentity` class; assign a separate display object to `marker`.

**Tested by:** `kinds` `net`

### Lag compensation

✅ Set `max_rewind` and enable `rewind` on bodies that need history. `sim.View_Time` records what the player saw; `box2d.rewind` supplies that past physics scene for a hit query, while bodies without history stay at their current poses.

**Odin**

```odin
@(command)
aim :: proc(_: sim.Sender, time: sim.View_Time, physics: box2d.Physics) {
	past, ok := box2d.rewind(physics, time)
	if ok {
		_, hit := box2d.raycast(past, {0, 0}, {10, 0})
		if hit do sim.send(Target_Hit{})
	}
}
```

**Purr**

```csharp purr
command() Aim(PlayerID sender, ViewTime time, Box2D.Physics physics)
{
    if (physics.Rewind(time, out var past))
    {
        var hit = past.Raycast(float2(0, 0), float2(10, 0), out var contact);
    }
}
```

**Unity C#**

```csharp unity
[Simulate]
void Aim()
{
    if (!PurrPhysics2D.Rewind(out var world)) return;
    hitAny = world.Raycast(Vector2.zero, Vector2.right, 10f);
}
```

The examples cast from zero toward positive X for 10 units. Unity's ray takes a direction and distance; the Purr and Odin calls take endpoints.

**Tested by:** `packages` `net`

### Visibility and hidden state

✅ Visibility controls what reaches a guest's memory, not just what it draws. Put an entity in a group with `sim.create_group` and `sim.Visibility`, or restrict one component with `sim.restrict(&visibility, audience, Component)`; use `sim.only`, `sim.these`, `sim.everyone` and `sim.nobody` for audiences.

**Odin**

```odin
@(on)
private_pawn :: proc(joined: sim.Player_Joined) {
	group := sim.create_group(sim.only(joined.player))
	sim.spawn(Pawn{}, sim.Owner{joined.player}, sim.Visibility{group = group})
}
```

**Purr**

```csharp purr
event(PlayerJoined joined) PrivatePawn()
{
    var group = Visibility.CreateGroup(Audience.Only(joined.player));
    Spawn(Pawn {}, Owner { player = joined.player }, Visibility { group = group });
}
```

**Unity C#**

```csharp unity
[On<Events.Spawned>]
void Hide()
{
    var group = Visibility.CreateGroup(Audience.Only(owner));
    AddComponent(new Visibility { group = group });
}
```

Host migration is refused when the match hides state: a guest cannot restore state it never received.

**Tested by:** `secrets` `roles`

### Result and end of a match

✅ A singleton field tagged `purr:"result"` keeps the final result available after `sim.finish_match` ends simulation. Put the result in your own struct, which is also the form Unity requires.

**Odin**

```odin
Race_Result :: struct {
	winner: sim.Player_Id,
}

@(singleton)
Race :: struct {
	result: Race_Result `purr:"result"`,
}

@(command)
finish :: proc(sender: sim.Sender, race: ^Race) {
	race.result.winner = sender
	sim.finish_match()
}
```

**Purr**

```csharp purr
struct RaceResult { PlayerID winner; }
singleton Race { [MatchResult] RaceResult result; }
command() Finish(mut Race race, PlayerID sender)
{
    race.result.winner = sender;
    Scene.Finish();
}
```

**Unity C#**

```csharp unity
[MatchResult] public static RaceResult result;
[Command]
public void Finish([Sender] PlayerID sender = default)
{
    result.winner = sender;
    Match.Finish();
}
```

**Tested by:** `more` `example`

### Sessions by address

✅ Start with `--host` or `--connect address:port`, or change sessions with `match.request`. `.Open`, `.Connect`, `.Close` and `.Leave` control a running program's session; inspect the returned reason when a request fails.

**Odin**

```odin
connect :: proc(m: ^match.Match) {
	why, ok := match.request(m, .Connect, "127.0.0.1", 7777)
	if !ok do fmt.println(why)
}
```

**Purr**

```csharp purr
void ConnectToHost()
{
    Session.Connect("127.0.0.1", 7777);
}
```

**Unity C#**

```csharp unity
public void ConnectToHost()
{
    Session.Connect("127.0.0.1", 7777);
}
```

Call these session helpers from local presentation code, such as a menu button, rather than from match rules.

**Tested by:** `net` `kinds`

### Dedicated server

✅ `purr build --server` builds a match host with no local player. Connect to `127.0.0.1:7777/0` to create a match, then use the assigned match number to join it.

**Odin:** Run `cheetah translate rules`, then `cheetah purr build .out/purr --server --embedded-clients --distribution -o .out/server/server`. `--linux` requests a Linux server build.

**Purr:** The same `purr build --server`, on your game's folder.

**Unity C#:** Cheetah can build the simulation's dedicated server without running Unity.

The `dedicated` test builds a server for the system it runs on, creates a match and joins it. No test builds for Linux from another system with `--linux`. A server built that way on macOS did start and listen on Linux.

**Tested by:** `dedicated`

### Network simulation and desync checks

✅ Pass `--latency`, `--jitter` and `--loss` in `match.start` arguments to simulate a poor connection. `match.check_desync` reruns ticks and reports differing state; it is a debugging aid with extra simulation cost.

**Odin**

```odin
check_network :: proc(m: ^match.Match) {
	match.check_desync(m)
}
```

**Purr:** The runner accepts the same network simulation options.

**Unity C#:** Enable the runner's desync check and network simulation controls while testing.

**Tested by:** `net`

### Settings

✅ One `@(settings)` constant sets the match's player limit, prediction mode, rewind history and other build settings. Zero-valued fields are omitted by the frontend and select Cheetah's defaults; they cannot override a true or nonzero default with zero.

**Odin**

```odin
@(settings)
SETTINGS :: sim.Settings {
	max_players      = 4,
	max_rewind       = 0.5,
	prediction_range = 30,
}
```

**Purr**

```csharp purr
settings
{
    maxPlayers = 4;
    maxRewind = 0.5;
    predictionRange = 30;
}
```

**Unity C#**

```csharp unity
[assembly: Settings(
    maxPlayers = 4, maxRewind = 0.5f,
    predictionRange = 30)]
```

**Tested by:** `settings`

### Saved data

🟡 Rule-level storage keeps bytes under keys on the host or server with `sim.save`, `sim.load` and `sim.list_saved`.

**Works:** The standalone runner answers storage requests; `roles` exercises saving, loading and listing.

**Doesn't:** Embedded matches in Cheetah 0.55.0 do not service these requests. A task awaiting a reply stays suspended.

**Instead:** Save from a verified event in your native program, then send loaded data back in a command. Checkpoints and recordings are separate and work.

**Why:** Upstream. The embedded host does not service the storage request path used by the standalone runner; [Cheetah #93](https://github.com/PurrNet/Cheetah/issues/93) remains reproducible in `example/tests/tests.odin`.

**Odin**

```odin
@(command)
save_score :: proc(_: sim.Sender) {
	sim.save("score", sim.to_bytes("42"))
	sim.load("score")
}
```

**Purr**

```csharp purr
command() SaveScore(PlayerID sender)
{
    Storage.Save("score", "42".ToBytes());
    Storage.Load("score");
}
```

**Unity C#**

```csharp unity
[Command]
public void SaveScore([Sender] PlayerID sender = default)
{
    Storage.Save("score", "42".ToBytes());
    Storage.Load("score");
}
```

These examples request a save and load; handle the loaded reply before using its contents.

**Tested by:** `roles` `example`

### Smooth corrections and teleports

🟡 Position and rotation tags tell Cheetah which fields need correction smoothing. `sim.snap` clears correction and interpolation for a teleport.

**Works:** `purr:"position"`, `purr:"rotation"`, `sim.snap` and `match.smooth_corrections` are exposed and compile.

**Doesn't:** No visual test establishes the appearance of a correction or teleport.

**Why:** Untested. The example exercises the APIs but does not compare rendered frames.

**Odin**

```odin
@(command)
teleport :: proc(pawn: ^Pawn, self: sim.Self, _: sim.Owned) {
	pawn.position = {10, 0, 0}
	sim.snap(self)
}
```

**Purr**

```csharp purr
command() Teleport(mut Pawn pawn, with ownership)
{
    pawn.position = float3(10, 0, 0);
    this.Snap();
}
```

**Unity C#**

```csharp unity
[Command, WithOwnership]
public void Teleport()
{
    transform.position = new Vector3(10, 0, 0);
    entity.Snap();
}
```

`match.smooth_corrections(m, 2)` doubles the smoothing time; `0` applies corrections immediately. This changes presentation, not simulated state.

**Tested by:** `example`

### Predict locally owned entities

🟡 `prediction = .Owned` predicts the local player's entities and shows the rest from confirmed ticks.

**Works:** The setting translates, and the `scenes` test runs it with one player.

**Doesn't:** This repository has no multi-player Owned-mode behavior test.

**Why:** Untested. The one-player comparison cannot establish the behavior of another player's objects.

**Odin**

```odin
@(settings)
SETTINGS :: sim.Settings {
	prediction     = .Owned,
	host_migration = true,
}
```

**Purr**

```csharp purr
settings
{
    prediction = Prediction.Owned;
    hostMigration = true;
}
```

**Unity C#**

```csharp unity
[assembly: Settings(
    prediction = Prediction.Owned,
    hostMigration = true)]
```

**Tested by:** `scenes` `settings`

### A world in regions

🟡 `shards = true` and `reach` let Cheetah divide a world spatially.

**Works:** The `regions` test compares Odin and Purr with 1, 2 and 4 regions on one machine.

**Doesn't:** Multi-server deployment is untested, and the frontend has no `Shards` API bindings.

**Why:** Not implemented. Cheetah runs the regions selected by these settings, but the explicit shard-management API has no Odin binding. Distributed deployment also lacks a repository test.

**Odin**

```odin
@(settings)
SETTINGS :: sim.Settings {
	shards = true,
	reach  = 8,
}
```

**Purr**

```csharp purr
settings
{
    shards = true;
    reach = 8;
}
```

**Unity C#**

```csharp unity
[assembly: Settings(
    shards = true,
    reach = 8)]
```

**Tested by:** `regions` `settings`

### Input delay

🟡 Delay prediction waits for inputs instead of guessing.

**Works:** The setting is translated and checked by `settings`.

**Doesn't:** No test measures input timing in a multiplayer session with network delay.

**Why:** Untested. `settings` checks generated Purr, not a session exercising the option.

**Odin**

```odin
@(settings)
SETTINGS :: sim.Settings {
	prediction = .Delay,
}
```

**Purr**

```csharp purr
settings
{
    prediction = Prediction.Delay;
}
```

**Unity C#**

```csharp unity
[assembly: Settings(
    prediction = Prediction.Delay
)]
```

**Tested by:** `settings`

### Prediction range

🟡 A prediction range limits rollback prediction to nearby entities with spatial positions.

**Works:** The setting is translated and checked by `settings`.

**Doesn't:** No test exercises the range in a multiplayer session. Cheetah refuses `predictionRange` with modes other than `Rollback`.

**Why:** Untested. `settings` checks generated Purr, not a session exercising the option.

**Odin**

```odin
@(settings)
SETTINGS :: sim.Settings {
	max_players      = 4,
	max_rewind       = 0.5,
	prediction_range = 30,
}
```

**Purr**

```csharp purr
settings
{
    maxPlayers = 4;
    maxRewind = 0.5;
    predictionRange = 30;
}
```

**Unity C#**

```csharp unity
[assembly: Settings(
    maxPlayers = 4, maxRewind = 0.5f,
    predictionRange = 30)]
```

**Tested by:** `settings`

### Host migration

🟡 Host migration allows another player to take over a player-hosted match.

**Works:** The setting is translated and checked by `settings`.

**Doesn't:** No repository test verifies this behavior in a multi-player session. The compiler refuses it with Visibility, Chunks or Storage; a guest cannot recover hidden state or the old host's files.

**Why:** Untested. `settings` checks generated Purr, not a session exercising the option.

**Odin**

```odin
@(settings)
SETTINGS :: sim.Settings {
	prediction     = .Owned,
	host_migration = true,
}
```

**Purr**

```csharp purr
settings
{
    prediction = Prediction.Owned;
    hostMigration = true;
}
```

**Unity C#**

```csharp unity
[assembly: Settings(
    prediction = Prediction.Owned,
    hostMigration = true)]
```

**Tested by:** `settings`

### Relay rooms

🟡 Room-code requests can be forwarded to Cheetah's relay.

**Works:** `match.request(m, .Join, code)` and the `--join` start argument are exposed.

**Doesn't:** No repository test joins a real relay room.

**Why:** Untested. The native API forwards the request, while local tests avoid external relay services.

**Odin**

```odin
join_room :: proc(m: ^match.Match, code: string) {
	why, ok := match.request(m, .Join, code)
	if !ok do fmt.println(why)
}
```

**Purr**

```csharp purr
void JoinRoom(string code)
{
    Session.Join(code);
}
```

**Unity C#**

```csharp unity
public void JoinRoom(string code)
{
    Session.Join(code);
}
```

`kinds` covers request handling, not a live relay connection.

**Tested by:** `kinds`

### Consensus hosting

🟡 `match.start` forwards `--hosting consensus` to Cheetah.

**Works:** The hosting argument reaches the embedded runner; ordinary starts default to player hosting.

**Doesn't:** No repository test provisions or joins a Consensus-hosted match.

**Why:** Untested. Consensus needs a PurrNet project and the external hosting service; forwarding arguments does not verify that service.

**Odin**

```odin
consensus :: proc(m: ^match.Match) -> bool {
	why, ok := match.start(m, ".out/match", {"--hosting", "consensus"})
	if !ok do fmt.println(why)
	return ok
}
```

**Purr:** `purr run` has no such option. A program that has a Purr match in it passes `--hosting consensus`, as here.

**Unity C#:** Configure the project and Consensus hosting in Cheetah's runner.

`kinds` covers embedded startup, not the Consensus service.

**Tested by:** `kinds`

## Packages and tools

### Desktop platforms

✅ You can build, run and test on Windows x64, macOS on Apple silicon and Linux x64. `cheetah odin run|build|test <package>` supplies the collections and puts programs in `.out/bin`; the SDK downloads automatically to `.out/sdk`.

**Odin:** Use `cheetah` on macOS and Linux, or `cheetah.cmd` on Windows. The default rules folder is `rules`, and generated output stays under `.out`.

**Purr:** The SDK supplies a platform-specific compiler and runner.

**Unity C#:** Unity's host editor and player build targets are a separate choice from this frontend's three desktop targets.

**Tested by:** `command` `launcher` `example`

### Box2D

✅ `cheetah:box2d` supplies deterministic 2D bodies, shapes, contacts and spatial queries. Start from `box2d.BODY` and shape constants to preserve the package's nonzero defaults.

**Odin**

```odin
@(on)
drop_ball :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	body := box2d.BODY
	body.position = {0, 5}
	sim.spawn(body, box2d.CIRCLE)
}
```

**Purr**

```csharp purr
event(EarlySpawned) DropBall(with Main)
{
    var body = Box2D.Body { position = float2(0, 5) };
    Spawn(body, Box2D.Circle {});
}
```

**Unity C#:** Put `PurrRigidbody2D` and a Purr circle collider on the object, and set its position in the scene.

**Tested by:** `packages` `bound`

### Box3D

✅ `cheetah:box3d` supplies deterministic 3D bodies, shapes, contacts, casts and character-controller bindings. Tests verify bodies settling, collision events and queries; character-controller calls are compile-checked, without a walking behavior test.

**Odin**

```odin
@(on)
drop_marble :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	body := box3d.BODY
	body.position = {0, 5, 0}
	sim.spawn(body, box3d.SPHERE)
}
```

**Purr**

```csharp purr
event(EarlySpawned) DropMarble(with Main)
{
    var body = Box3D.Body { position = float3(0, 5, 0) };
    Spawn(body, Box3D.Sphere {});
}
```

**Unity C#:** Put `PurrRigidbody` and a Purr sphere collider on the object, and set its position in the scene.

**Tested by:** `packages` `bound`

### Chunks

✅ `cheetah:chunks` keeps spatial chunks around viewers and emits loading and unloading events. Chunks also group visibility; `chunks.key` gives a stable storage key from coordinates and dimension.

**Odin**

```odin
@(on)
fill_chunk :: proc(_: chunks.Loading, chunk: chunks.Chunk) {
	sim.spawn(Terrain{key = chunks.key(chunk.at, chunk.dimension)}, sim.Visibility{group = chunk.group})
}
```

**Purr**

```csharp purr
event(Chunks.Loading) FillChunk(Chunks.Chunk chunk)
{
    Spawn(Terrain { key = Chunks.Key(chunk.at, chunk.dimension) }, Visibility { group = chunk.group });
}
```

**Unity C#**

```csharp unity
[On<Chunks.Loading>]
void FillChunk(Chunk chunk)
{
    Spawn(new Terrain { key = chunk.Key }, inChunk: chunk);
}
```

Add `chunks.Viewer` (Purr: `Chunks.Viewer`; Unity: `PurrChunkViewer`) to a positioned entity to request nearby chunks. These handlers create visible terrain when a chunk loads; remove that terrain when the chunk unloads.

**Tested by:** `packages` `bound`

### Corner culling

✅ `cheetah:cornerculling` tests whether occluders hide a target's bounds from an observer. Build the culling world, then inspect the query result; connect it to your own visibility policy.

**Odin**

```odin
@(on)
check_wall :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	world: cornerculling.Culling_World
	wall := cornerculling.OCCLUDER
	wall.bounds = {
		center  = {5, 0, 0},
		extents = {0.5, 5, 5},
	}
	cornerculling.rebuild(&world, []cornerculling.Occluder{wall})
	query := cornerculling.CULLING_QUERY
	query.target.center = {10, 0, 0}
	result := cornerculling.query(world, query)
}
```

**Purr**

```csharp purr
event(EarlySpawned) CheckWall(with Main)
{
    mut var world = CornerCulling.CullingWorld {};
    var wall = CornerCulling.Occluder { bounds = CornerCulling.Bounds { center = float3(5, 0, 0), extents = float3(0.5, 5, 5) } };
    world.Rebuild([wall]);
    var query = CornerCulling.CullingQuery { target = CornerCulling.Bounds { center = float3(10, 0, 0) } };
    var result = world.Query(query);
}
```

**Unity C#:** This package is a Purr-level culling algorithm rather than a Unity renderer component.

**Tested by:** `packages` `bound`

### Vehicles

🟡 `cheetah:vehicles` builds vehicle behavior on Box3D wheels.

**Works:** The `cars` comparison exercises direct wheel physics, steering, torque, suspension and contacts. `box3d.Car` and `vehicles.drive_car` are bound and compile.

**Doesn't:** The higher-level pedal-to-wheel behavior has no runtime test.

**Why:** Untested. `bound` compiles the calls but does not drive a car through throttle, brake and handbrake scenarios.

**Odin**

```odin
@(system)
steer_car :: proc(car: ^box3d.Car) {
	car.throttle = 0.5
	car.steer = 0.2
}
```

**Purr**

```csharp purr
system SteerCar(mut Box3D.Car car)
{
    car.throttle = 0.5;
    car.steer = 0.2;
}
```

**Unity C#**

```csharp unity
[Simulate]
void SteerCar(PurrCar car)
{
    car.throttle = 0.5f;
    car.steer = 0.2f;
}
```

This example uses higher-level car inputs. Direct wheel torque and steering are the path tested by `cars`.

**Tested by:** `cars` `bound`

### Navigation

✅ `cheetah:navigation` builds a navigation mesh from vertices and indices, finds routes and projects points onto it. `navigation.find_path` fills a list of corners and reports whether a route is complete, partial or invalid.

**Odin**

```odin
@(component)
Navigator :: struct {
	mesh: navigation.Nav_Mesh,
}

@(system)
find_route :: proc(nav: Navigator) {
	corners: [dynamic][3]f32
	status := navigation.find_path(nav.mesh, {0, 0, 0}, {8, 0, 8}, -1, &corners)
}
```

**Purr**

```csharp purr
component Navigator { Navigation.NavMesh mesh; }
system FindRoute(Navigator nav)
{
    mut List<float3> corners = [];
    var status = nav.mesh.FindPath(float3(0), float3(8, 0, 8), -1, corners);
}
```

**Unity C#**

```csharp unity
[Simulate]
void FindRoute()
{
    var corners = new List<Vector3>();
    var status = nav.FindPath(Vector3.zero, new Vector3(8, 0, 8), corners);
}
```

Supply a built mesh in `Navigator.mesh` or `nav` first. The Unity wrapper supplies the default area mask; Odin and Purr pass `-1`.

**Tested by:** `packages` `bound`

### Geometry

✅ `cheetah:geometry` creates and transforms mesh data and computes bounds and triangle counts. These are deterministic rule-level operations; your program chooses how to render the resulting mesh.

**Odin**

```odin
@(on)
make_box :: proc(_: sim.Early_Spawned, _: sim.With(Main), info: ^Mesh_Info) {
	mesh: geometry.Mesh
	geometry.add_box(&mesh, {0, 0, 0}, {2, 4, 6})
	info.triangles = geometry.triangle_count(mesh)
}
```

**Purr**

```csharp purr
event(EarlySpawned) MakeBox(with Main, mut MeshInfo info)
{
    mut var mesh = Geometry.Mesh {};
    mesh.AddBox(float3(0), float3(2, 4, 6));
    info.triangles = mesh.TriangleCount();
}
```

**Unity C#**

```csharp unity
[On<Events.Spawned>]
void MakeBox()
{
    var mesh = new Geometry.Mesh();
    mesh.AddBox(Vector3.zero, new Vector3(2, 4, 6));
    triangles = mesh.TriangleCount();
}
```

**Tested by:** `packages` `bound`

### Animator

✅ `cheetah:animator` evaluates animation controllers, clips, transitions, root motion and animation events in the match. The `animated` test compares numeric output with the same Purr controller.

**Odin**

```odin
@(system)
walk_animation :: proc(animated: ^animator.Animated) {
	animator.set_value(animated, 0, 1)
}
```

**Purr**

```csharp purr
system WalkAnimation(mut Animator.Animated animated)
{
    Animator.SetValue(animated, 0, 1);
}
```

**Unity C#**

```csharp unity
[Simulate]
void WalkAnimation(PurrAnimator anim)
{
    anim.SetFloat("Speed", 1f);
}
```

The Odin and Purr examples address parameter 0; name that controller parameter `Speed` for Unity. Unity bakes its controller and clips; Odin declares controller data and loads clip bytes.

**Tested by:** `animated` `bound`

### State machines

✅ `cheetah:statemachines` tracks state changes, the entry tick and restart requests. `statemachines.change` detects entry so you can run exit and entry logic.

**Odin**

```odin
@(component)
Guard :: struct {
	machine: statemachines.Machine,
	mood:    i32,
	entries: i32,
}

@(system)
enter_mood :: proc(guard: ^Guard, time: sim.Time) {
	if previous, entered := statemachines.change(&guard.machine, guard.mood, time.tick); entered {
		guard.entries += 1
	}
}
```

**Purr**

```csharp purr
component Guard { StateMachines.Machine machine; int mood; int entries; }
system EnterMood(mut Guard guard, Time time)
{
    if (guard.machine.Change(guard.mood, time.tick, out var previous))
        guard.entries += 1;
}
```

**Unity C#**

```csharp unity
public class Guard : SimulatedIdentity
{
    public int mood, entries;
    public int previous = -1;

    [Simulate]
    void EnterMood()
    {
        if (previous == mood) return;
        entries += 1;
        previous = mood;
    }
}
```

Unity can express this with simulated fields and methods; the Odin and Purr helper also keeps transition counts and time in the state. Spawn a guard with `machine = statemachines.MACHINE` to preserve its initial state of `-1`.

**Tested by:** `packages` `bound`

### Behavior trees

✅ `cheetah:behaviortrees` walks a tree while your rules execute its leaves. `behaviortrees.next` selects work and `behaviortrees.report` returns success, failure or running.

**Odin**

```odin
@(component)
Thinker :: struct {
	mind: behaviortrees.Mind,
}

@(system)
think :: proc(thinker: ^Thinker, time: sim.Time) {
	NODES :: []behaviortrees.Node{{kind = .Leaf, parent = -1, first = -1, next = -1}}
	if _, more := behaviortrees.next(&thinker.mind, NODES, time.tick); more {
		behaviortrees.report(&thinker.mind, .Success)
	}
}
```

**Purr**

```csharp purr
component Thinker { BehaviorTrees.Mind mind; }
system Think(mut Thinker thinker, Time time)
{
    if (thinker.mind.Next([BehaviorTrees.Node { kind = BehaviorTrees.Kind.Leaf, parent = -1, first = -1, next = -1 }], time.tick, out var leaf))
        thinker.mind.Report(BehaviorTrees.Status.Success);
}
```

**Unity C#**

```csharp unity
public class Thinker : SimulatedIdentity
{
    static readonly BehaviorTree<Thinker> Brain = BehaviorTree<Thinker>.Selector(t => t.Act());

    [Simulate]
    void Think() { Brain.Run(this); }
    BehaviorStatus Act() { return BehaviorStatus.Success; }
}
```

Unity uses `BehaviorTree<T>` helpers and callbacks; Odin and Purr use node data and a `Mind`. Initialize a newly spawned mind from `behaviortrees.MIND` to preserve its initial tick.

**Tested by:** `packages` `bound`

### Custom Purr packages

✅ `cheetah bind ./package ./bindings/package` generates Odin declarations for a Purr package. It reports skipped functions, so check the output before treating the whole package as bound.

**Odin:** Import the generated bindings; `PURR_PACKAGE` tells the build which package to include.

**Purr:** List the package's folder in `purr.packages`.

**Unity C#:** This command produces Odin bindings, not a Unity C# wrapper. Unity's frontend needs its own mapping for custom Purr APIs.

**Tested by:** `own_package`

### New rules in a running match

✅ Rebuild with `cheetah build` while your native program runs to reload rules. Each changed library gets a new filename; `match.frame` checks for new builds.

**Odin:** Build into the same folder passed to `match.start`.

**Purr:** Cheetah's runner watches its compiled rules for reloads.

**Unity C#:** Cheetah rebuilds the simulated code as project scripts change; Unity's own script reload is separate.

**Tested by:** `letters` `places`

### Console and cheats

✅ Development builds expose `match.console` for complete lines and `match.ask_console` for submission, completion and help. Mark cheat commands `dev` so `--release`, `--distribution` or `--no-dev` removes them.

**Odin**

```odin
@(command, dev)
give_coins :: proc(coins: ^Cheat_Coins, _: sim.Sender) {
	coins.value += 100
}
```

**Purr**

```csharp purr
dev command() GiveCoins(mut CheatCoins coins, PlayerID sender)
{
    coins.value += 100;
}
```

**Unity C#**

```csharp unity
[Command, Dev]
public void GiveCoins([Sender] PlayerID sender = default)
{
    coins += 100;
}
```

Use matching development or release rules on every peer; removing declarations can change compatibility.

**Tested by:** `kinds` `more`

### Time travel

✅ `match.keep` retains recent worlds so a debugging session can pause, step and inspect an earlier tick. After `match.show` or a step, run a frame before reading the newly displayed state.

**Odin**

```odin
travel :: proc(m: ^match.Match) {
	match.keep(m, 30)
	match.pause(m)
	match.step(m)
}
```

**Purr:** The runner's development tools expose time travel.

**Unity C#:** Use Cheetah's time-travel controls in the editor.

`match.travel(m).shown` identifies the displayed tick; `match.tick(m)` is the predicted tick.

**Tested by:** `kinds` `more`

### Recordings and replays

✅ `match.save_recording` keeps a match for replay with compatible rules. `cheetah replay` reruns recorded ticks and checks their state; record on the host when guests lack hidden state.

**Odin**

```odin
record :: proc(m: ^match.Match) -> bool {
	return match.save_recording(m, ".out/race.recording")
}
```

**Purr:** Runner recordings made with `--record-match` are replayed with `--replay-match`, not `cheetah replay`.

**Unity C#:** Cheetah's runner and editor have recording and replay controls.

Changes to rules, including entity-spawning call sites, can invalidate a replay. `recordings` checks whole and truncated recording parsing.

**Tested by:** `recordings` `kinds` `more` `net`

### Checkpoints

✅ `match.save_checkpoint` stores a world that `match.load_checkpoint` can resume later. Check its return value: loading resets time-travel history to tick zero while simulation continues from the saved state.

**Odin**

```odin
checkpoint :: proc(m: ^match.Match) -> bool {
	_, ok := match.save_checkpoint(m, ".out/checkpoints", "race")
	return ok
}
```

**Purr:** Checkpoint tooling saves and restores a world separately from replaying recorded input.

**Unity C#**

```csharp unity
public byte[] SaveCheckpoint(PurrRunner runner)
{
    return runner.SaveCheckpoint(out var reason);
}

public bool RestoreCheckpoint(PurrRunner runner, byte[] saved)
{
    return saved != null && runner.LoadCheckpoint(saved, out var reason);
}
```

A null C# save result means saving failed. Keep the bytes in your program or write them to a file.

**Tested by:** `kinds` `example`

### Profile and schedule

✅ `purr run --profile` measures where tick time goes. `purr schedule` shows which systems can run together and why others wait, in the names and lines of your Odin rules.

**Odin:** Translate the rules, and give the result to `purr`. `cheetah check` writes the schedule too, to `.out/schedule.txt`.

```sh
cheetah translate tests/games/features/tools/sim -into:tests/games/features/tools/.out
cheetah purr schedule tests/games/features/tools/.out/purr
cheetah purr run tests/games/features/tools/.out/purr --release --frames 180 --profile .out/profile.json --profile-warmup 60
```

**Purr:** `purr run --profile <file.json>` and `purr schedule`, from the SDK.

**Unity C#:** Open **Tools > PurrNet Cheetah > Profiler** to measure systems and views, or **Tools > PurrNet Cheetah > Schedule** to inspect system order and dependencies.

**Tested by:** `command`

### Running without a window

✅ `purr run` executes rules in the standalone runner for tests and tools. A frame limit makes the run finite; `--players` can exercise a simulated network.

**Odin:** Translate the rules, and run the result.

```sh
cheetah translate tests/games/features/tools/sim -into:tests/games/features/tools/.out
cheetah purr run tests/games/features/tools/.out/purr --frames 60
```

**Purr:** `purr run` runs a Purr game without an engine window.

**Unity C#:** Cheetah can run exported simulation rules without loading Unity.

**Tested by:** `command`

### Values to tune in tweak files

🟡 Purr's `tweak` declarations are not generated from Odin.

**Works:** Edit an Odin constant and rebuild, or keep tunable values in a singleton and edit it through `match.poke`.

**Doesn't:** Odin values are not automatically exposed in `.tweaks` files.

**Instead:** Keep values in match state and call `match.poke` from a debugging editor.

**Why:** Not implemented. The translator does not generate `tweak` declarations, and `cheetah bind` skips them.

**Odin**

```odin
tune :: proc(m: ^match.Match) -> bool {
	return match.poke(m, rules.Tuning{run_speed = 5})
}
```

**Purr**

```csharp purr
tweak float RunSpeed = 5;

component Runner { float distance; }
system Run(mut Runner runner, Time time)
{
    runner.distance += RunSpeed * time.delta;
}
```

**Unity C#:** Tune serialized fields in the Inspector and use Cheetah's editor workflow; this is not an Odin `.tweaks` binding.

**Tested by:** `kinds`

### Cross-package extensions

❌ Optional package declarations such as `Animator.OnBone` and `Animator.RootMotionWalks` are absent from the generated Odin bindings.

**Why:** Not implemented. `build/bind_read.odin` evaluates `PACKAGE_*` conditions using a package's declared dependencies, not every optional package in a game; Animator's Box3D-only declarations are therefore skipped.

**Instead:** Implement attachments in your own rules or provide a custom Purr package with explicit bindings.

**Purr**

```csharp purr
void AttachHitbox(Entity animated)
{
    Spawn(Box3D.Box {}, Animator.OnBone { animated = animated, bone = 0, shape = Animator.BoneShape.Box });
}
```

**Unity C#:** Put colliders on animated bones; the scene baker creates the attachments.

The missing walking integration is `Animator.RootMotionWalks`, which applies root motion to Box3D bodies without a character controller. Box3D's own `Character_Controller` is separately bound.

### Cheetah player camera input

❌ There is no Odin binding for Cheetah's built-in player-camera input stream.

**Why:** Not implemented. `sim.Devices` and the native input packet expose device controls, but the frontend does not bind `PurrPlayerCamera.Of` or populate that camera stream.

**Instead:** Send your own camera position and direction in an `@(input)` struct, and read it as the entity owner's input.

**Purr**

```csharp purr
singleton CameraView { float3 position; }
system ReadCamera(mut CameraView camera)
{
    camera.position = PurrPlayerCamera.Of(PlayerID(0)).position;
}
```

**Unity C#**

```csharp unity
public class CameraView : SimulatedIdentity
{
    public Vector3 position;

    [Simulate]
    void ReadCamera()
    {
        position = PlayerCamera.Of(owner).position;
    }
}
```

### Engine scenes and editors

❌ The frontend does not import Unity scenes, prefabs, Inspector metadata or engine editor tools.

**Why:** Out of scope. It translates an Odin rules package and provides an embedded match API; it has no engine scene baker.

**Instead:** Construct simulation scenes in Odin and build the presentation and editor in your own program.

**Unity C#:** Cheetah's Unity integration bakes supported objects and components from Unity scenes.

### VR, web, phones and consoles

❌ This frontend has no VR integration or web, phone or console build targets.

**Why:** Out of scope. Its build and embedded-library paths target Windows x64, macOS arm64 and Linux x64; engine runtimes and other platforms need their own integrations.

**Instead:** Use an engine integration that supports the target, or implement a host and platform port.

**Unity C#:** XR input and player-build tooling belong to the Unity integration; they are not features of this Odin command.

### Accounts, ranked matches and matchmaking

❌ There is no Odin API for account login, ranked-match submission or matchmaking services.

**Why:** Out of scope. The native wrapper exposes sessions and match requests, not a service client for identity, ranking or queues.

**Instead:** Integrate those services in your native program, then connect players to the selected match.

### Shared Play

❌ The frontend has no Shared Play integration.

**Why:** Out of scope. Shared Play is an engine and service workflow; the Odin command builds rules and native programs and does not provide that publishing or player-sharing interface.
