# Limits

The build tells you what it refuses and gives you a hint; this page explains why and what to write instead.
Entries marked **Not refused** describe code that builds but behaves differently from native Odin or needs care in a predicted match.
The alternatives are checked in [the limits game](../tests/games/features/limits/sim).

- [What rules can do](#what-rules-can-do)
- [Lists, maps and slices](#lists-maps-and-slices)
- [Types and declarations](#types-and-declarations)
- [Text and JSON](#text-and-json)
- [Expressions](#expressions)
- [Systems, queries and entities](#systems-queries-and-entities)
- [Commands and events](#commands-and-events)
- [Tasks and scenes](#tasks-and-scenes)
- [Matches in your program](#matches-in-your-program)
- [Multiplayer and recordings](#multiplayer-and-recordings)
- [Building and shipping](#building-and-shipping)

## What rules can do

### Calling the operating system

Rules must replay the same way on every player's machine, so they cannot use files, network connections, wall clocks,
threads, `foreign`, assembly, or most of `core:`. Do that work in your program and send its result as input or a command;
use `sim.Time` for match time and the math procedures in `sim`.

**Refused**

```odin refused
clock :: proc() -> i64 {return time.now()._nsec} // refused
```

A command can carry a result from your program into the rules:

```odin
@(command)
set_title :: proc(title: string, lobby: ^Lobby, _: sim.Sender) {
	lobby.title = title
}
```

### Keeping state between calls

A package variable belongs to the native program, not the rollback state, so rules cannot read or change it.
Keep changing state in a component or singleton instead; a local `@(static)` variable has the same problem.

**Refused**

```odin refused
counter := 0
outside_2 :: proc() {counter += 1} // refused
```

**Instead**

```odin
@(singleton)
Score :: struct {
	points: i32,
}

@(system)
count :: proc(score: ^Score) {
	score.points += 1
}
```

### Managing memory yourself

Rules have no allocator or `context`: the match owns their memory so that it can save and restore state.
Use `[dynamic]T` and its list operations instead of `new`, allocation calls or stored pointers.

**Refused**

```odin refused
p := new(i32) // refused
```

**Instead**

```odin
items: [dynamic]Item
append(&items, Item{name = "sword"}, Item{})
```

### Leaving settings at zero

**Not refused.** A zero field in `sim.Settings` selects Cheetah's default because the frontend omits zero-valued settings.
You cannot use `false` to disable a setting whose Cheetah default is `true`.
When a setting matters to your game, set it explicitly and check the resulting configuration.

## Lists, maps and slices

### Copying a list or map

A copy that would share backing memory is refused: Purr collections do not have Odin's aliasing behavior.
Use `sim.clone` for an independent collection, or `p := &list` when you mean to operate on the original.

**Refused**

```odin refused
a := [dynamic]i32{1}
b := a // refused
b[0] = 2
```

**Instead**

```odin
a := [dynamic]i32{1}
b := sim.clone(a)
b[0] = 2
return a[0] + b[0]
```

### Copying elements that contain lists

`sim.clone` cannot clone a collection whose elements own further collections: a shallow copy would still share them.
Construct each element and clone its inner collections explicitly.

**Refused**

```odin refused
b := sim.clone(a) // refused
```

Here `a` is a list of structs containing lists, as in the marked `clone_of_lists` test. For the `Item` type used here:

```odin
Item :: struct {
	name: string,
	xs:   [dynamic]i32,
}

copy_items :: proc(items: []Item) -> [dynamic]Item {
	copies: [dynamic]Item
	for it in items {
		append(&copies, Item{name = it.name, xs = sim.clone(it.xs)})
	}
	return copies
}
```

### Taking a slice of a list

A runtime slice cannot be kept in a variable or represent only part of a collection: Purr passes the whole collection.
Pass `list[:]` directly and pass the start and end indices beside it.

**Refused**

```odin refused
part_of_list :: proc(list: [dynamic]i32) -> i32 {return same_first(list[1:])} // refused
```

**Instead**

```odin
sum_range :: proc(scores: []i32, first, past: int) -> (sum: i32) {
	for i in first ..< past do sum += scores[i]
	return
}

scores := [dynamic]i32{10, 20, 30}
return sum_range(scores[:], 1, len(scores))
```

### Adding keys while walking a map

Adding keys while a map loop can continue is refused because the traversal would no longer visit the same entries as Odin.
Collect the new keys first and insert them after the loop. Updating existing entries is allowed; a loop that immediately
exits after inserting a key can also be accepted.

**Refused**

```odin refused
for k, v in m { // refused
	s += v
	if k < 3 do m[k + 10] = 1
}
```

**Instead**

```odin
m := map[int]int {
	1 = 1,
}
keys: [dynamic]int
for k in m do append(&keys, k + 10)
for k in keys do m[k] = 1
return len(m)
```

### Removing items while walking a collection

**Not refused in every case.** A reverse list loop can reach a missing index if one iteration removes several items;
a map loop can revisit an entry that you removed and reinserted. Such loops can stop the match, so defer removals and
reinsertions until traversal finishes. The build also refuses many cases where replacing or growing a collection
invalidates a live slice or pointer into it.

### Depending on map order

**Not refused.** Match maps iterate in insertion order, while native Odin maps do not promise that order.
If a helper must give the same answer in both, avoid order-dependent calculations or visit keys in an explicit order.

### Reading beyond the end

**Not refused for runtime indices.** Reads outside lists, arrays, vectors and matrices return zero, and writes do nothing;
a missing map key also reads as zero. These defaults can hide an indexing bug, so validate indices and test native helpers
with bounds checking enabled.

### Appending an empty value

In a multi-value `append`, Odin can interpret a trailing `{}` as a source location rather than another element.
Name the element type to make the value unambiguous; explicit `loc` arguments to list procedures and `assert` are refused.

**Refused**

```odin refused
append(&aimed, Aimed{1}, {}) // refused
```

**Instead**

```odin
items: [dynamic]Item
append(&items, Item{name = "sword"}, Item{})
```

### Copying a singleton with a grid

A grid has match-owned storage, so a singleton containing one cannot be copied whole.
Copy the other fields individually and use the grid API for the cells you need; a shallow struct copy is not a grid snapshot.

### Reading grid cells and packed bytes

**Not refused.** Reading an unknown enum value from a grid returns zero. `sim.grid_bytes` is packed data, so its length
need not equal the native size of its cells. Use `sim.read_grid` to read that representation rather than interpreting its bytes yourself.

## Types and declarations

### Keeping references to other objects

Pointers cannot be stored in components or unions, and a local pointer cannot change which place it names.
Store a `sim.Entity` or a list index instead; likewise, replace a struct containing a list of itself with one flat list
whose entries refer to each other by index. The generated Purr types cannot express that recursive ownership.
A `sim.Ref` has no addressable `entity` field: assign `ref.entity = id` instead of taking `&ref.entity`.

### Choosing a procedure at runtime

Match rules cannot store or change a runtime procedure value. Purr function values are restricted to local presentation code.
Choose with an enum and a `switch`, or pass a procedure known when the game is built to a helper.

### Representing optional values

Purr does not support a list or array of `Maybe(T)`, or nested `Maybe(Maybe(T))`.
Wrap the optional value in a struct field, or keep a flag beside the value. Unions cannot contain pointers or use
`#no_nil` or `#shared_nil`; use an enum with separate fields when those distinctions matter.

A union or `Maybe` can only be compared directly with `nil`. Extract the value before comparing it:

```odin
unwrap :: proc(value: Maybe(i32)) -> bool {
	if number, ok := value.?; ok do return number == 3
	return false
}
```

### Initializing an optional entity or array to zero

An initial `Maybe` containing a zero entity or zero array cannot preserve the distinction between empty and present in
Cheetah's initial data. Leave it empty, then assign the zero value in a procedure.

**Refused**

```odin refused
who  = sim.Entity{}, // refused
five = [5]i32{}, // refused
```

### Names that collide after translation

The generated C names can collide even when Odin keeps them separate: `Station.Carts` and `Station_Carts` are an example.
Rename one of them so the generated library has distinct names.

### Types without a match representation

These forms cannot be represented by the types used in Purr. Choose a supported representation before using them in rules.

| Refused | Why | Instead |
|---|---|---|
| Arrays outside 1–4096 elements | Purr array limit | Dynamic list |
| `i128`, `u128`, `f16`, big-endian types | No matching type | `i8`–`i64`, `u8`–`u64`, `f32`, `f64` |
| `quaternion256` | No matching type | `quaternion128` |
| Row-major or nonsquare matrices | Purr matrix layout | Square column-major matrices |
| Complex numbers | No matching type | Two real numbers |
| `any`, runtime `typeid` | No runtime type reflection | Concrete types or generics |
| `cstring`, raw or multi-pointers | No native address space | `string`, entities, indices |
| Enum values outside `i32` | Purr enum width | Smaller values |
| Non-enum `bit_set` | No matching set type | An enum-backed set |
| `bit_set` values outside 0–63 | Purr bit positions | Smaller enum values |
| Inferred `bit_set` storage extending past bit 63 | Odin offsets its storage | Explicit `bit_set[E; u64]` |
| Float or string generic struct constants | Unsupported specialization | Integer, bool, enum or type parameters |

## Text and JSON

### Counting or indexing text as bytes

Purr text is counted in characters, while Odin's `len`, indexing, slicing and indexed string loops use byte offsets.
For runtime text, use `sim.char_count`, `sim.char_at` and `sim.substring`; use `sim.to_bytes` when you need UTF-8 bytes.

**Refused**

```odin refused
length_of_text :: proc(s: string) -> int {return len(s)} // refused
```

**Instead**

```odin
text_size :: proc(text: string) -> i32 {
	return sim.char_count(text)
}
```

### Putting text in a constant array

A constant array cannot hold strings: Cheetah requires plain values in that representation. Use a `switch` for a small
text lookup, or `#load` JSON. Standalone string constants and constant records with slices can hold text:

```odin
Plan :: struct {
	name:  string,
	costs: []i32,
}

PLAN :: Plan {
	name  = "sword",
	costs = {10, 20},
}
```

### Choosing a JSON shape

JSON conversion accepts plain structs, dynamic lists, `sim.Set` and maps at the root. Match-specific identities and
unsupported numeric representations cannot round-trip safely; copy the data into plain values first.

| Refused | Why | Instead |
|---|---|---|
| Scalar, fixed array or `Maybe` root | Unsupported root shape | Plain struct wrapper |
| Component, entity or player ID | Match-specific identity | Plain saved fields |
| `bit_set` | Unsupported JSON shape | List of enum values |
| `uint`, `u64` | Signed JSON representation | `i64` within its range |
| Union | No JSON union encoding | Enum and separate fields |
| Union in a constant record with slices | No record union encoding | Flag and separate fields |
| Reading `i8`, `i16`, `u16`, `u32` | Cannot enforce their range there | Read wider, check, convert |

Writing those smaller integer types works. For reading, check the range before converting, or clamp it deliberately:

**Refused**

```odin refused
v := sim.read_json("{}", Small).? or_else {} // refused
```

Here the refused `Small` has an `i16` field. Read an `i32` instead:

```odin
Saved_Score :: struct {
	points: i32,
}

read_score :: proc(text: string) -> i16 {
	if saved, ok := sim.read_json(text, Saved_Score).?; ok {
		return i16(clamp(saved.points, -32768, 32767))
	}
	return 0
}
```

### Reading enum and vector values from JSON

**Not refused.** JSON writes enums by name. When supplying a number instead, use a declared enum value, not its position
in the declaration. Supply exactly the expected number of elements for a vector; otherwise reading can fail.

### Formatting a struct or array

`sim.format` cannot format a whole struct or array with `%v`, and integer field widths support zero padding only.
Format the fields separately and use a format such as `%08d` when you need padding.

**Refused**

```odin refused
whole_struct :: proc(c: [2]i32) -> string {return sim.format("%v", c)} // refused
```

**Instead**

```odin
format_position :: proc(at: [2]i32) -> string {
	return sim.format("%d, %d", at.x, at.y)
}
```

## Expressions

### Changing a value while another argument reads it

A call is refused when its arguments can reach the same mutable value in incompatible ways: Purr may pass a large
struct by reference or copy a list element or `Maybe` out and back. Copy the affected value into a local first, then
write it back explicitly if that is the intended result.

**Refused**

```odin refused
add_both(&x, &x) // refused
```

**Instead**

```odin
x: i32
other := x
add_both(&x, &other)
return x + other
```

The same precaution applies to `&items[i]` or `&maybe_field` beside another route to their component, and to a large
array or struct passed by value beside a pointer into it. If a call receives a list as `[]T` and can also change that
list, pass a clone so the reader has a stable collection.

### Relying on evaluation order

Odin leaves some evaluation order unspecified, so a string, vector, array or struct cannot be read beside a call that
changes it. Make the call on its own line, then use the value from the point in time you intend.

**Refused**

```odin refused
return at + far(&at) // refused
```

**Instead**

```odin
v: [2]f32
next := raise(&v)
return v + next
```

### Dividing by zero

**Not refused at runtime.** Integer division by zero returns zero; the remainder is the dividend.
`cheetah odin` enables the same behavior for native code. If a zero divisor means invalid game data, check it yourself;
a constant expression that divides by zero is still a build error.

### Numeric expressions with a different meaning in Odin

The translator refuses expressions whose implicit types would change their meaning in Purr.
Make the type or evaluation step explicit.

| Refused | Why | Instead |
|---|---|---|
| `half: Maybe(f32) = 3 / 2` | Ambiguous arithmetic conversion | `f32(3) / 2` |
| Both `f(3)` and `f(3.0)` for `$F: f32` | Indistinguishable specialization | Same literal form at every call |
| `f32(2) * matrix_value` | Odin treats the literal differently | `2 * matrix_value`, or a variable |
| Whole literal beyond 128 bits, `1e39` | Constant integer overflow | `1.0e39` |
| Untyped shift used as a shift count | Context changes its type | `uint(1) << n` |
| `u64` in formatting, random bounds or loop counters | Signed runtime operations | `i64` or `int`; `i32` random bounds |
| `x: T = ---` | No uninitialized match storage | Zero initialization |
| Runtime `size_of`, most `transmute` | No native layout in rules | Logical sizes and conversions |
| Nested `when` choosing a name it declares | Circular declaration selection | Declare the name outside |

Calculating with `u64` is supported; it is the listed operations that are limited.

### Expecting every floating-point edge case to match native code

**Not refused.** Native results can differ for vector division by zero, out-of-range float-to-integer conversions,
the sign of zero from `min` and `max`, and NaN bit patterns. Keep inputs in range and avoid using these edge cases to
compare native helper results bit for bit with a match.

## Systems, queries and entities

### Filtering a query by scene

`sim.In` and `sim.Not_In` are refused inside a query row because Cheetah 0.55.0 gets those filters wrong there
([#94](https://github.com/PurrNet/Cheetah/issues/94)). Put the filter on the system that processes the component instead.

**Refused**

```odin refused
@(row)
Placed :: struct {
	body: Body,
	_:    sim.In(Main), // refused
}
```

**Instead**

```odin
@(system)
in_arena :: proc(player: ^Player, _: sim.In(Arena)) {
	player.health = max(player.health, 0)
}
```

### Identifying the entity of a targeted handler

`sim.Self` alone does not give a targeted `@(on)` handler a component to match.
Add a component parameter or `sim.With(Component)` so Cheetah can select the entity.

```odin
@(on)
hit_player :: proc(hit: Hit, _: sim.Self, player: ^Player) {
	player.health -= hit.damage
}
```

### Doing work in parallel

Parallel loops can only write their own element or block; writing another collection, changing entity structure, or
accessing another query inside `sim.parallel` is refused. Copy the data you need from other queries into a list before
the loop, and apply structural changes outside it.

In `sim.parallel_places`, `by` is a positive compile-time block size and `offset` is the starting position of the first
block. Check the end of the collection before accessing the remaining elements of the last block.

### Expecting initial values from an empty literal

**Not refused.** `Player{}` is all zeros even when `Player` has an `@(initial)` declaration.
Spawn the initial constant when you want those values:

```odin
@(initial)
PLAYER :: Player {
	health = 100,
}

id := sim.spawn(PLAYER)
```

### Seeing spawns and removals in a query

**Not refused.** Queries see structural changes, including spawns, component additions and removals, and destruction,
from the next tick. `sim.exists` already returns true for a newly spawned entity. Keep the returned entity ID when you
need it immediately, and do not expect a second query in the same tick to enumerate the new structure.

### Reading a missing component

**Not refused.** `sim.get` returns zero values when the entity lacks the component, which can look like a real component
with zero health or position. Use `body, ok := sim.try_get(world, id, Body)` when presence matters.

## Commands and events

### Sending collections in a command

Cheetah's command encoding cannot carry maps, sets, grids, `[dynamic]string`, or lists whose elements contain text or
other lists. Send numeric lists for keys and values, or a grid's size and cells; for text, send a fixed array such as
`[4]string` or one entry per command.

```odin
@(command)
set_title :: proc(title: string, lobby: ^Lobby, _: sim.Sender) {
	lobby.title = title
}
```

### Declaring command parameters

The generated send procedure needs defaults it can reproduce and reserves some parameter names.
Keep these declarations small and fill in more complex defaults in a native helper before sending.

| Refused | Why | Instead |
|---|---|---|
| Default other than number, bool, string, enum, `nil`, `{}` | Generated default cannot express it | Helper that fills and sends |
| Sent parameter named `m` or `to` | Send procedure reserves it | Another name |
| Range tags on `uint` or `u64` | Cheetah stores them signed | Validate in the rules |

### Trusting field bounds to validate every assignment

**Not refused.** `min`, `max` and `clamp` constrain incoming inputs and plain struct fields in inputs or commands.
They do not validate every assignment your rules make or each individual command parameter; check those yourself.
An incoming integer outside its Odin type's range, such as 300 for a `u8`, can cause the whole command to be skipped.

### Handling predicted events once

**Not refused.** A predicted event can repeat or disappear after rollback. Wait for `.Verified` before committing a
result outside the match. For display duplicate suppression, mark the event `@(event, shown)`; guests can still see
duplicates after corrections involving hidden state.

A shown event must start with `self: sim.Entity` followed by `line: i32`, because these identify the event for suppression.
Other names or field order are refused:

**Refused**

```odin refused
@(event, shown)
Seen :: struct { // refused
	who:  sim.Entity,
	line: i32,
}
```

**Instead**

```odin
@(event, shown)
Hit :: struct {
	self:   sim.Entity,
	line:   i32,
	damage: i32,
}
```

## Tasks and scenes

### Waiting while editing a component

A `sim.edit` scope cannot span a wait: the component may change or disappear while the task is suspended.
End the edit before waiting and look up the component again afterward.

```odin
@(task)
heal_later :: proc(world: ^sim.World, id: sim.Entity) {
	if player, ok := sim.edit(world, id, Player); ok {
		player.health += 1
	}
	sim.wait_ticks(1)
	if player, ok := sim.edit(world, id, Player); ok {
		player.health += 1
	}
}
```

### Starting work during scene preparation

`@(prepare)` cannot load a scene or start tasks, including through an event handler it invokes, because preparation
runs before the scene joins the live match. Start that work from the scene's `sim.Early_Spawned` handler.

**Refused**

```odin refused
@(prepare)
prepares_by_starting :: proc(loft: Loft, wave: ^Wave) { // refused
	starts_later(loft.size)
	wave.n = 1
}
```

**Instead**

```odin
@(on)
begin :: proc(_: sim.Early_Spawned, _: sim.With(Arena), world: ^sim.World) {
	id := sim.spawn(PLAYER)
	sim.start(heal_later, world, id)
}
```

### Saving a prefab choice in a constant or JSON

A chosen `sim.Prefab(C)` cannot be stored in a constant or JSON, and the chosen prefab must contain the shared component
`C`: a prefab handle refers to a declaration in the current rules build. Store an enum and select with
`sim.prefab(Wolf, Enemy)` in a procedure.

### Losing a task when an entity is destroyed

**Not refused.** A task can end when the entity supplying its component is destroyed, or when the entity of the system
or handler that started it is destroyed. If the task must outlive that entity, send a broadcast event and start the task
from a handler with no entity parameters.

### Awaiting a canceled task

**Not refused.** A task awaiting a canceled task never resumes, so code after `sim.await` cannot report that cancellation.
When cancellation is a normal outcome, poll `sim.is_cancelled` and completion from a task or system that remains active.

### Reading parameters after a wait

**Not refused.** After a wait, task component and singleton parameters refer to current state, even when passed by value.
Copy the fields you need into locals before waiting if you need the earlier values; clone collections whose earlier
contents must survive changes.

## Matches in your program

### Saving files from embedded rules

**Not refused.** Rule-level storage is unavailable in embedded matches in Cheetah 0.55.0: `sim.save` has no effect, and
`sim.load` and `sim.list_saved` receive no reply ([#93](https://github.com/PurrNet/Cheetah/issues/93)). A task waiting for
a reply stays suspended. These calls work in Cheetah's own runner (`cheetah purr run`); in your own program, save bytes from a verified event and
send them back in a command. Checkpoints and recordings are separate and work in embedded matches.

### Running more than one match

**Not refused by the rules build.** The embedded library has room for one match per process.
Call `match.stop` before starting another, and check startup results; calls on a match that never started or has stopped
do nothing and return empty values.

### Advancing a networked match

**Not refused.** A host that loops over `match.run_ticks` can outrun its guests.
Use `match.frame` for real-time play so networking and simulation advance together.

### Reading after time travel or a checkpoint

**Not refused.** After changing the displayed tick, run a frame before reading or editing the new state.
`match.tick` reports the predicted tick; use `match.travel(&m).shown` and `.last` for the displayed and latest available ticks.

After loading a checkpoint, time travel history starts at tick zero while the simulation continues from the saved state.
Check the return value of generated commands, and inspect `match.refused` when Cheetah rejects one during the transition.

### Reading package constants through a component

**Not refused.** Package constants can be empty in the native view: for example, `animator.Animated.controller` has no
states in [the animated reader test](../tests/games/animated/tests/animated_test.odin).
Use the controller constant directly when you need its static contents.

### Editing grids from your program

**Not refused by the rules build.** Only rules can change a grid; `match.poke` returns `false` for a component containing one.
Send a command that changes the grid through the rules instead of treating a native copy as writable match storage.

### Relying only on static checking of native reads

**Not refused in every case.** `cheetah check` can miss invalid reads inside generic procedures.
Use the correct reader (`match.rows` for components, `match.singleton` for singletons), and also inspect `m.messages`
and `m.problems` at runtime.

## Multiplayer and recordings

### Treating player zero as the server

**Not refused.** A dedicated server has no local player, so `sim.player(0)` identifies a player, not server authority.
Connect with `/0` to create a match, for example `--connect 127.0.0.1:7777/0`, then use the assigned match number to join it.
Keep authority decisions separate from player IDs.

### Mixing development and release rules

**Not refused by each build separately.** Removing `dev` declarations can change the simulation and prevent a development
client from joining a release match. Give all players and replays the same rules build.

### Recording a guest's view of hidden state

**Not refused.** Guests do not receive the whole world when visibility rules hide state.
Record on the host when you need a recording of the complete match.

### Replaying with the wrong format or changed rules

**Not refused when recording.** There are two recording formats: use `cheetah replay <file>` for `match.save_recording`
files, and `cheetah purr run .out/purr --replay-match <file>` for `--record-match` files. Both verify replayed ticks.
Keep the matching rules build: even renaming a procedure that spawns entities can change their order and break a replay.

## Building and shipping

### Selecting rules by operating system or build flags

Rules are translated once for every build, so reachable rule declarations cannot depend on `ODIN_DEBUG`, `ODIN_OS`,
`#config`, or `core:` build constants. Use those choices in your native program; rules files cannot use `#+build` or
OS-specific names such as `move_windows.odin`. Such a filename is refused on every supported OS, not just Windows.

**Refused**

```odin refused
when ODIN_OS == .Windows do n += 1 // refused
```

### Choosing a build platform and output folder

**Not refused.** Windows x64, Linux x64 and macOS on Apple silicon are supported.
The build folder is `.out`, and `cheetah odin` builds programs in `.out/bin`; account for that location when
finding files beside your executable. With Odin dev-2026-12, tools importing [build/](../build/) need `-debug`, `-o:none`
or `-o:speed`.

### Shipping development libraries

**Not refused.** Development libraries can contain local paths.
Use `--distribution` for shipped rules and follow the [packaging instructions](GUIDE.md#give-it-to-others).

### Replacing Cheetah's engine while a match is running

**Not refused before the file operation.** On Windows, a running match locks `purr_embed.dll`, which has Cheetah's engine in
it. Another SDK brings another one, and so does a build with another option, such as `--release` or `-O0`. Stop running
matches before either. Rebuilding the rules with the same options works, because each changed library gets a new filename.

### Choosing paths for tools and packages

**Not refused in every case.** On Windows, `cheetah purr run` needs a folder name representable in the system code page;
`cheetah odin` builds native programs with a UTF-8 manifest. Use a representable path for the runner, and avoid spaces
and `#` in custom Purr package paths. `cheetah.cmd` is a batch file, so Windows changes `&` and `%` in arguments before it sees them.
