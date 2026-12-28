# Cheetah in Odin

Write multiplayer game rules in [Odin](https://odin-lang.org). [Cheetah](https://github.com/PurrNet/Cheetah)
runs them as a match. Your Odin program uses `cheetah:match` to supply input and read the game state.
You choose how to render it.

Cheetah predicts missing input so players can see motion immediately. If the server corrects a prediction,
Cheetah rolls back and runs the affected ticks again. The same rules handle both passes.

This system runs once per matching entity each tick. It can change the components marked with `^`.
The command lets a player rename an entity they own.

```odin
@(system, before = box2d.Physics_Stages.Step)
walk :: proc(player: ^Player, body: ^box2d.Body, controls: Controls, look: Look) {
	body.velocity = controls.move * SPEED
	if way := look.at - body.position; sim.length_sq(way) > 0.01 do player.facing = sim.normalize(way)
}

@(command)
rename :: proc(name: string, player: ^Player, _: sim.Owned) {
	if clean := sim.trim(name); clean != "" do player.name = sim.substring(clean, 0, 16)
}
```

This project targets Windows x64, Odin dev-2026-12 and Cheetah 0.54.0.
PurrNet makes Cheetah and does not produce or endorse this Odin frontend.

## Start

[Install Odin and the SDK](GUIDE.md#install). From the repository root, run these commands in PowerShell.
In Git Bash, use `./cheetah` instead of `.\cheetah.cmd`.

```powershell
.\cheetah.cmd build example/rules
.\cheetah.cmd odin run example -out:.build/example.exe
```

In [the example](example/README.md), move with WASD and press F1 for controls.
Change `SPEED` in `example/rules/game.odin` and repeat the build command in a second terminal.
The running match picks up the new speed.

**Next steps** &nbsp; [Build a small game](GUIDE.md#a-game-of-your-own) · [What works](#what-works) ·
[Limits](#limits) · [Working on it](#working-on-it) · [License](#license)

## What's here

| Path | Purpose |
|---|---|
| [GUIDE.md](GUIDE.md) | Installation, tutorial, API and command reference |
| [DESIGN.md](DESIGN.md) | How the compiler, match library and program fit together |
| [example/](example/README.md) | Rules, a raylib program and headless tests |
| [packages/](packages/) | Import `cheetah:sim` for rules, `cheetah:match` for your program and packages such as `cheetah:box2d` |
| [build/](build/) | Check and compile rules from your own build tool |
| [command/](command/), [cheetah.cmd](cheetah.cmd), [cheetah](cheetah) | The command line and its launchers for PowerShell and bash. The first call builds the command, which rebuilds itself when its sources change |
| [compiler/](compiler/) | Translates Odin rules to Purr, Cheetah's language |
| [tests/](tests/README.md) | Test commands and coverage |

## What works

✅ means a [test](tests/README.md) exercises the feature. 🟡 marks partial support, workarounds and untested behavior.
❌ marks missing features. The last column names tests for the supported behavior.

### Language and data

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Constants, tables, conditional code | Packages, `@(rodata)`, `when`, `#load` | `language` |
| ✅ | Structs, enums, initial values | Structs, enums, distinct types, `@(initial)` | `language` `roles` |
| ✅ | Control flow | Labels, ranges, `fallthrough`, `defer`, several results | `language` |
| ✅ | Numbers | `i8` to `i64`, `u8` to `u64`, `f32`, `f64`, `rune` | `language` |
| ✅ | Vectors, matrices, quaternions, flags | Arrays with swizzles, `matrix`, `quaternion128`, `bit_set` | `language` `kinds` |
| ✅ | Maths, noise, random numbers | `sim` math functions give bit-identical results in the native and match tests | `maths` |
| ✅ | Generics, overloads, functions as arguments | `$T`, `$N`, procedure groups, constant procedures | `language` |
| ✅ | Unions, optional values | `union`, `Maybe(T)`, `or_else`, `or_return`, `or_break` | `language` `kinds` |
| ✅ | Arrays, lists, maps, sets | `[N]T`, `[dynamic]T`, `map[K]V`, `sim.Set(T)` | `language` `loops` |
| ✅ | Grids | `sim.Grid2`, `sim.Grid3`, `sim.grid_bytes`, `sim.read_grid` | `kinds` `roles` |
| ✅ | Text | `string`, `sim.format`, `sim.split`, `sim.substring`, `sim.parse_*` | `language` `more` |
| 🟡 | Slices | Pass a whole list or array to a `[]T` parameter | `language` `refused` |
| 🟡 | JSON | See [JSON type limits](#lists-maps-and-values) | `more` `refused` |
| 🟡 | Text editing | `sim.trim` and `sim.substring` are available. Missing operations include `Insert`, `Repeat`, `LastIndexOf`, padding and one-sided trimming | `more` `language` |
| 🟡 | Functions that capture variables | Pass captured values as explicit arguments | `refused` |
| ❌ | sRGB and linear light | | |

### Entities, scenes and tasks

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Systems, their order and stages | `@(system, after=, before=, stage=)` | `roles` |
| ✅ | Queries and filters | `[]Row`, `With`, `Without` | `roles` |
| ✅ | Any entity's components, handles | `sim.World`, `sim.get`, `sim.edit`, `sim.Ref(C)` | `roles` `kinds` |
| ✅ | Sparse components, tick-start values, indexed queries | `@(component, sparse)`, `sim.Previous`, `sim.indexed` | `roles` |
| ✅ | Parallel loops | `sim.parallel`, `sim.parallel_places` | `roles` |
| ✅ | Slow motion, fixed steps | `sim.Time_Scale`, `@(system, fixed)` | `roles` |
| ✅ | Tasks that wait | `@(task)`, `sim.start`, `sim.wait_ticks`, `sim.await`, `sim.cancel` | `roles` `scenes` |
| ✅ | Transforms, children, prefabs | `sim.Transform`, `sim.set_parent`, `@(prefab)`, `sim.Prefab(C)` | `roles` `kinds` |
| ✅ | Scenes: load, switch, keep, join again | `@(scene)`, `sim.load_scene`, `switch_scene`, `keep_loaded`, `join_again` | `roles` `scenes` |
| ✅ | Prepare a scene on another thread | `@(prepare)`, `sim.is_prepared` | `more` |
| 🟡 | Filter by scene | Use `sim.In` and `sim.Not_In` on systems only | `roles` `refused` |
| 🟡 | Task results | Write the result to a component or singleton, as in the light show | `example` |
| ❌ | A prefab value for any prefab | Only for those that share a component | |

### Input, commands and events

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Input sampling, validation and prediction | `@(input)`, `@(sample)`, `@(sanitize)`, `@(extrapolate)` | `kinds` `more` `net` |
| ✅ | Commands and sender checks | `@(command)`, `sim.Sender`, `sim.Owned`, default values | `kinds` `refused` |
| ✅ | Command field bounds | `purr:"min=0,max=10"` in a struct that's sent | `kinds` |
| ✅ | Command channels | `@(command, channel=Lanes.Chat)`, `@(command, unordered)`, `secret` | `more` |
| ✅ | Broadcast, targeted and per-entity events | `@(event)`, `@(on)`, `@(on, each)`, `sim.send_to` | `kinds` `roles` `net` |
| ✅ | Predicted and verified events | `match.events(m, T)`, `match.events(m, T, .Verified)` | `kinds` `net` |
| ✅ | React to a changed field | `@(on, field="health")`, `sim.Changed` | `roles` |
| 🟡 | Suppress duplicate predicted events | `@(event, shown)` can repeat after corrections involving hidden state | `net` `secrets` |
| 🟡 | Bounds on individual command parameters | Validate values in the command body, as in `rename` | `example` |

### Multiplayer

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Prediction and rollback | Default or explicit `prediction = .Rollback` | `net` |
| ✅ | The confirmed state | `match.rows(m, T, .Verified)`, `get`, `singleton`, `exists` | `kinds` `net` |
| ✅ | Lag compensation | `max_rewind`, `sim.View_Time`, `box2d.rewind` | `packages` `net` |
| ✅ | Visibility and hidden state | `sim.Visibility`, `sim.restrict`, audiences, groups | `secrets` `roles` |
| ✅ | Result and end of a match | `purr:"result"`, `sim.finish_match` | `more` `example` |
| ✅ | Sessions by address | `--host`, `--connect`, `match.request` | `net` `kinds` |
| ✅ | A dedicated server, on Windows | `cheetah server` | `dedicated` |
| ✅ | Network simulation and desync checks | `--latency`, `--jitter`, `--loss`, `match.check_desync` | `net` |
| ✅ | Settings | `@(settings)` fields translate to Purr | `settings` |
| 🟡 | Saved data | `sim.save`, `sim.load` and `sim.list_saved` work in the runner. See [embedded match limits](#matches-in-your-program) | `roles` |
| 🟡 | Smooth corrections, teleports | **No visual test** for `purr:"position"`, `"rotation"`, `sim.snap`, `match.smooth_corrections` | `example` |
| 🟡 | Predict locally owned entities | `prediction = .Owned` tested with one player | `scenes` |
| 🟡 | A world in regions (shards) | Tested with 1, 2 and 4 regions on one machine. Multi-server deployment is untested. No `Shards` bindings | `regions` |
| 🟡 | Input delay, prediction range, host migration | Tests check translation only | `settings` |

Relay rooms, Consensus hosting and Linux server builds are untested.

### Packages and tools

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Box2D, Box3D, navigation, geometry, chunks, corner culling, behavior trees, state machines, vehicles, animator | `cheetah:box2d` and so on | `packages` `cars` `animated` `bound` |
| ✅ | Custom Purr packages | `cheetah bind ./package ./bindings/package` reports how many functions it skips | `own_package` |
| ✅ | New rules in a running match | `cheetah build`, while your program runs | `letters` `places` |
| ✅ | Console and cheats | `match.console`, `match.ask_console`, `@(command, dev)` | `kinds` `more` |
| ✅ | Time travel, recordings, replays, checkpoints | `match.pause`, `step`, `show`, `recording`, `save_checkpoint` | `kinds` `more` `net` `recordings` |
| ✅ | Profile, schedule, rules without a window | `cheetah profile`, `schedule`, `run` | `command` |
| 🟡 | Pedal input for cars | **Untested:** `box3d.Car` and `vehicles.drive_car` are bound and compile | `bound` |
| 🟡 | Values to tune in `.tweaks` files | Edit the Odin source or build an editor with `match.poke` | `kinds` |
| ❌ | Cross-package extensions | The animator's shapes on bones, Box3D's walking bodies | |
| ❌ | Cheetah's own player camera in the input | Send your camera's values in an `@(input)` | |
| ❌ | Accounts, ranked matches, matchmaking, Shared Play, engine scenes, VR, web builds, consoles, phones | Outside the Odin frontend | |

## Limits

The tables list **build errors** and alternatives. The bullets describe **runtime behavior** that can differ
from native Odin or from what you expect in a networked game.

### Rules

| Refused | Do this instead |
|---|---|
| Files, network, clocks, threads, `foreign`, assembly, most of `core:` | Do it in your program, and send input or a command. Use `sim.Time` and the maths in `sim` |
| Changing a package variable | Keep it in a component or singleton |
| Storing a pointer | Store a `sim.Entity` or an index |
| Allocators, `context` | Use `[dynamic]T`. The match manages the memory |
| Fixed arrays outside 1–4096 elements | Use a dynamic list |
| A procedure chosen at run time | Use an enum and a `switch`, or pass a constant procedure |
| `sim.In` and `sim.Not_In` in a row | Put the scene filter on the system instead. Cheetah gets them wrong in queries ([#94](https://github.com/PurrNet/Cheetah/issues/94)) |
| Accessing other queries inside `sim.parallel` | Copy what you need from them into a list before the loop |
| A targeted `@(on)` handler with only `sim.Self` to identify the entity | Add a component or a `sim.With` filter |

- **Parallel loops** can only write their own element or block. In `sim.parallel_places`, `offset` sets the
  starting position of the first block.
- **`Player{}` is all zeros**, even with an `@(initial)` declaration. To use the initial values, call `sim.spawn(PLAYER)`.
- **Structural changes become visible next tick.** Queries see spawns, additions, removals and destruction
  after the current tick. `sim.exists` already returns true for a newly spawned entity.
- **`sim.get` returns zero values for a missing component.** Use `body, ok := sim.try_get(world, id, Body)`
  to test for presence.
- **Out-of-bounds reads return zero and writes have no effect** for lists, arrays, vectors and matrices.
  A missing map key also reads as zero. Test helpers in native Odin with bounds checking to catch indexing errors.
- **Integer division by zero at runtime returns zero.** The remainder is the dividend.
  `cheetah odin` enables the same behavior in native code.
- **Zero settings select Cheetah's defaults.**

### Commands and events

| Refused | Do this instead |
|---|---|
| A `shown` event without `self: sim.Entity` and `line: i32` as its first fields | Declare both in that order |
| Range tags on `uint` or `u64` | Check bounds in the rules |
| A command's default other than a number, bool, string, enum value, `nil` or `{}` | Write a procedure that fills it in and sends the command |
| A map, set or grid in a command | Send lists of numbers: the keys and the values, or a grid's size and its cells. With text, send one entry per command |
| `[dynamic]string`, or a list whose elements hold text or lists, in a command | Send an array, `[4]string`, or one command per text |
| `to` or `m` as the name of something a command sends | Take another name: they're parameters of the procedure that sends it |

- **Field bounds apply to incoming data.** `min`, `max` and `clamp` apply to inputs and plain struct fields in
  inputs or commands. Check individual parameters and values written by your rules yourself.
- **Out-of-range integers can cause a command to be skipped.** For example, a client can send 300 for a `u8`.
- **Predicted events can repeat or disappear after rollback.** Use `.Verified` before committing a result.
  For duplicate suppression, mark an event `@(event, shown)`. Cheetah identifies it by the first two fields,
  `self: sim.Entity` and `line: i32`. Guests can still see duplicates after corrections involving hidden state.

### Lists, maps and values

| Refused | Do this instead |
|---|---|
| Adding a map key while looping over the map | Collect the new ones in a list, and add them after the loop |
| `append(&list, a, {})` | Write `T{}`. Odin takes the `{}` for a source location |
| Copying a list or map where both would share memory | `sim.clone` it, or use a pointer: `p := &list` |
| `len(text)`, `text[i]`, `text[a:b]` with a string that isn't a constant | `sim.char_count`, `sim.char_at`, `sim.substring`. They count characters, not bytes |
| A part of a list as a slice, `list[1:]`, or a slice kept in a variable | Pass the whole `list[:]`, and the indices beside it |
| `sim.clone` of a list or map whose elements hold lists | Build each element anew: `Item{name = it.name, xs = sim.clone(it.xs)}` |
| Copying a singleton that holds a grid | Assign the other fields one by one |
| A struct that holds a list of itself | Keep them all in one list, and store indices |
| Text in a constant table | A `switch` that returns it, or `#load` a JSON file |
| Comparing a union or `Maybe` with anything but `nil` | Take the value out first: `v, ok := x.?`, or a type switch |
| A list or array of `Maybe(T)`, or `Maybe(Maybe(T))` | A struct with a `Maybe` field, or a flag beside the value |
| Pointers in a union, `#no_nil`, `#shared_nil`, a union in JSON or in a table whose rows hold slices | Store an enum and separate fields |
| `bit_set`, `uint`, `u64`, entity or player IDs, or whole components in JSON | Use a list of enum values, an `i64`, and a struct of plain values |
| A scalar, fixed array or `Maybe` as the root JSON value | Wrap it in a plain struct |
| `i8`, `i16`, `u16` or `u32` in `sim.read_json` | Read an `i32` or `i64` and convert it. Writing them works |
| An enum value and a type of one name in C, such as `Station.Carts` and `Station_Carts` | Rename one |
| Passing `&items[i]` or `&maybe_field`, when the call can also reach that component in another way | Copy it into a variable, pass that, and put it back |
| Passing a list as `[]T`, when the call can change the same list | Pass a clone |
| Passing a large array or struct by value beside a pointer to the same one | Copy it into a variable, and pass that |

- **Map iteration follows insertion order.** Native Odin doesn't guarantee that order.
- **Mutating a collection during iteration can stop the match.** A `#reverse` loop can reach a missing index if
  you remove several items in one iteration. A map loop can revisit a key you removed and reinserted.
  Defer these changes until after the loop.
- **JSON writes enums by name.** When reading a number, use the declared enum value. Supply exactly the
  expected number of elements for a vector.
- **Grids** return zero for unknown enum values. `sim.grid_bytes` returns packed data, so its byte count can
  differ from the size of the cells.

### Tasks and scenes

| Refused | Do this instead |
|---|---|
| Waiting inside a `sim.edit` | End the edit, wait, and begin a new one |
| Loading scenes or starting tasks in `@(prepare)`, including starting tasks from its event handlers | Wait until the scene's `sim.Early_Spawned` handler |
| `&ref.entity` of a `sim.Ref` | Assign it: `ref.entity = id` |
| A chosen `sim.Prefab(C)` in a constant or JSON, or without a shared component | Store an enum, and choose with `sim.prefab(Wolf, Enemy)` |

- **Task lifetime depends on the entity.** Destroying the entity whose component the task takes can end the task.
  So can destroying the entity the starting system or handler ran for. To start an independent task,
  send a broadcast event and start the task from a handler with no entity parameters.
- **A task awaiting a cancelled task never resumes.** Use `sim.is_cancelled` if you need to handle cancellation.
- **After a wait, a task reads current components and singletons**, even for parameters passed by value.
  Copy values to local variables before waiting if you need the earlier state.

### Matches in your program

- **Rule-level file storage is unavailable in embedded matches.** In Cheetah 0.54.0, `sim.save` has no effect
  and `sim.load` and `sim.list_saved` receive no reply ([Cheetah #93](https://github.com/PurrNet/Cheetah/issues/93)).
  A task waiting for one stays suspended. These calls work in `cheetah run`. In your own program, save bytes from a verified event and send them back in a command.
  [Checkpoints and recordings](GUIDE.md#tests) are separate and work in embedded matches.
- **Run one match per process.** Call `match.stop` before starting another. Calls on a match that didn't start or
  has stopped do nothing and return empty values.
- **Use `match.frame` for real-time play.** A host looping over `match.run_ticks` can outrun its guests.
- **After loading a checkpoint**, time travel history starts at tick zero. The simulation continues from
  its saved state. Check the return value of generated commands and inspect `match.refused` if Cheetah
  rejects one during the transition.
- **After changing the displayed tick**, run a frame before reading or editing the new state.
  `match.tick` reports the predicted tick. Use `match.travel(&m).shown` and `.last` for the displayed and
  latest available ticks.
- **Package constants can be empty in the view.** For example, `animator.Animated.controller` has no states
  in [the native reader test](tests/games/animated/tests/animated_test.odin). Use the controller constant directly.
- **Only the rules can change a grid.** `match.poke` returns `false` for a component containing one.
- **Check native reads at runtime too.** `cheetah check` can miss invalid reads inside generic procedures.
  Check `m.messages` and `m.problems`.

### Multiplayer and recordings

- **Dedicated servers.** Append `/0` to create a match, as in `--connect 127.0.0.1:7777/0`.
  Use the assigned match number to join an existing match. The server has no local player.
  Treat `sim.player(0)` as a player ID, never as proof of server authority.
- **Use compatible rules.** Removing `dev` declarations can change the simulation and prevent a development
  client from joining a release match. Use the same build for all players and replays.
- **Record on the host** when visibility rules hide state from guests. Guests lack part of the world.
- **Use the matching replay command.** Run `cheetah replay <file>` for `match.save_recording` files.
  Use `cheetah run <rules> --replay-match <file>` for `--record-match` files. Both check replayed ticks.
  Even renaming a procedure that spawns entities can affect their order and change a replay.

### Building

- **For tools that import [build/](build/)** use `-debug`, `-o:none` or `-o:speed` with Odin dev-2026-12.
- **Use `--distribution` for rules you ship.** Development libraries can contain local paths.
  See [packaging instructions](GUIDE.md#give-it-to-others).
- **Stop running matches before updating the SDK.** Windows can lock `purr_embed.dll` while a match uses it.
  Rebuilding the rules alone works because each changed library gets a new filename.
- **Paths.** For `cheetah run`, use a folder name representable in the system code page. `cheetah odin`
  builds programs with a UTF-8 manifest. Avoid spaces and `#` in custom Purr package paths.

### Rare types and expressions

| Refused | Do this instead |
|---|---|
| 128-bit numbers, `f16`, big-endian types | Use `i8` to `i64`, `u8` to `u64`, `f32` or `f64` |
| `quaternion256`, row-major matrices, complex numbers | Use `quaternion128`, normal matrices, two numbers |
| `any`, `typeid`, `cstring` | Use concrete types, generic parameters and `string` |
| `%v` of a struct or array in `sim.format`, `%8d` | Format fields separately and use zero padding such as `%08d` |
| `x: T = ---`, `size_of` outside a `when`, most `transmute`s, a pointer that changes what it points to | Begin with zeros, and use indices |
| `u64` in `sim.format`, in random numbers or as a loop's counter | Use `i64` or `int`, and `i32` for the bounds of `sim.next_int`. Calculating with `u64` works |
| Enum values outside `i32`, a `bit_set` without an enum or beyond 0 to 63 | Use smaller values, and an enum |
| `ODIN_DEBUG`, `ODIN_OS`, `#config` or `core:` constants in a `when` of the rules, `#+build`, file names such as `x_windows.odin` | Use them in your program. The rules are translated once for all builds |
| `v == raise(&v)`, where the call changes a string, vector, array or struct used beside it | Do the call on its own line. Odin doesn't say which goes first |
| `half: Maybe(f32) = 3 / 2` | Make the intended division explicit with `f32(3) / 2` |
| `f(3)` and `f(3.0)` for a constant parameter `$F: f32` | Use the same literal form at every call site |
| `f32(2) * m` with a matrix | Write `2 * m`, or use a variable |
| Whole numbers beyond 128 bits (`1e39`), an untyped shift as a shift's count | Write `1.0e39`, `uint(1) << n` |
| Floats or strings as constants of generic structs | Use whole numbers, bools or enums |
| A `when` condition that depends on a declaration inside a nested `when` | Declare the name outside |
| `Maybe` with a zero entity or zero array as an initial value | Leave it empty, and set it in a procedure |
| `loc` passed to a list procedure or `assert` | Leave it out |

- **Native results can differ** for vector division by zero, out-of-range float-to-integer conversions,
  the sign of zero from `min` and `max`, and NaN bit patterns.

## Working on it

- See [the test index](tests/README.md) for the full suite and how to select individual tests.
- Begin each source file with a comment that says what it's for. The test `sources_in_order` checks this
  and which packages may import each other.
- Format with [odinfmt](https://github.com/DanielGavin/ols). See [editor setup](GUIDE.md#editor-setup).
- When updating Cheetah, change `SDK` in [build/rules.odin](build/rules.odin) and the installation instructions.
  Run `bound` to identify changed packages, then regenerate their bindings with `cheetah bind <package>`.

## License

[MIT](LICENSE). See [NOTICE.md](NOTICE.md) for code derived from Cheetah and its license.
