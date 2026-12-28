# Cheetah in Odin

Write the rules of a multiplayer game in [Odin](https://odin-lang.org), and run them in a program of your own.
[Cheetah](https://github.com/PurrNet/Cheetah) plays them as a match, with prediction and rollback, so no rule has to know
about the network. What you draw with is up to you: a match runs in any Odin program.

```odin
// A system runs in each tick, for each entity that has what its parameters name. What `^` stands before it can change
@(system, before = box2d.Physics_Stages.Step)
walk :: proc(player: ^Player, body: ^box2d.Body, controls: Controls, look: Look) {
	body.velocity = controls.move * SPEED
	if way := look.at - body.position; sim.length_sq(way) > 0.01 do player.facing = sim.normalize(way)
}

// What happens once and has to arrive. The program calls `commands.rename(&m, player, "Ada")`. `sim.Owned` lets players
// do it with their own entity alone
@(command)
rename :: proc(name: string, player: ^Player, _: sim.Owned) {
	if clean := sim.trim(name); clean != "" do player.name = sim.substring(clean, 0, 16)
}
```

It's for Windows, Odin dev-2026-12 and Cheetah 0.54.0. It isn't made or endorsed by PurrNet, who make Cheetah.

## Start

[Install](GUIDE.md#install) Odin and Cheetah's SDK. Then, in PowerShell, in this folder:

```powershell
.\cheetah.cmd build example/rules
.\cheetah.cmd odin run example -out:.build/example.exe
```

That's [the example](example/README.md): a floor with a station for each thing that Cheetah can do. While it runs, change
something in `example/rules`, such as `SPEED`, and build the rules again in a second terminal. The match goes on with them.

[The guide](GUIDE.md) explains how to write rules, how your program runs them, and how your own build tool can build them.

## What's here

| | |
|---|---|
| [GUIDE.md](GUIDE.md) | How to use it |
| [DESIGN.md](DESIGN.md) | How it works, and why it's made like this |
| [`example/`](example/README.md) | Rules that use everything there is, a program with raylib that shows them, and their tests |
| `cheetah/` | What your code imports: `cheetah:sim` for rules, `cheetah:match` to run a match, and Cheetah's packages, such as `cheetah:box2d` |
| `build/` | Checks and builds rules. For your own build tool, and used by the command |
| `command/`, `cheetah.cmd` | The `cheetah` command. It builds itself the first time |
| `compiler/` | Translates rules from Odin to Purr, Cheetah's own language |
| [`tests/`](tests/README.md) | The tests of all of it |

**Below:** [What works](#what-works) · [Limits](#limits) · [Working on it](#working-on-it) · [License](#license)

## What works

✅ works, and [a test](tests/README.md) runs it. 🟡 works differently than in Cheetah, only partly, or is untested: the
row says which. ❌ is missing.

### Language and data

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Constants, tables, conditional code | Packages, `@(rodata)`, `when`, `#load` | `language` |
| ✅ | Structs, enums, initial values | Structs, enums, distinct types, `@(initial)` | `language` `roles` |
| ✅ | Control flow | Labels, ranges, `fallthrough`, `defer`, several results | `language` |
| ✅ | Numbers | `i8` to `i64`, `u8` to `u64`, `f32`, `f64`, `rune`, with Odin's own rules | `language` |
| ✅ | Vectors, matrices, quaternions, flags | Arrays with swizzles, `matrix`, `quaternion128`, `bit_set` | `language` `kinds` |
| ✅ | Maths, noise, random numbers | 431 functions in `sim`, with the same bits natively | `maths` |
| ✅ | Generics, overloads, functions as arguments | `$T`, `$N`, procedure groups, constant procedures | `language` |
| ✅ | Unions, optional values | `union`, `Maybe(T)`, `or_else`, `or_return`, `or_break` | `language` `kinds` |
| ✅ | Arrays, lists, maps, sets | `[N]T`, `[dynamic]T`, `map[K]V`, `sim.Set(T)` | `language` `loops` |
| ✅ | Grids | `sim.Grid2`, `sim.Grid3`, `sim.grid_bytes`, `sim.read_grid` | `kinds` `roles` |
| ✅ | Text | `string`, `sim.format`, `sim.split`, `sim.substring`, `sim.parse_*` | `language` `more` |
| 🟡 | Slices | **Partly:** a whole list or array for a `[]T` parameter | `language` `refused` |
| 🟡 | JSON | **Partly:** no unions, `bit_set`s, `u64` or entities | `more` `refused` |
| 🟡 | More functions for text | **Partly:** no `Insert`, `Repeat`, `LastIndexOf`, `PadLeft`, `PadRight`, `TrimStart`, `TrimEnd`, `CompareTo` | |
| 🟡 | Functions that capture variables | **Differently:** give them as arguments, as in all of Odin | `refused` |
| ❌ | sRGB and linear light | | |

### Entities, scenes and tasks

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Systems, their order and stages | `@(system, after=, before=, stage=)` | `roles` |
| ✅ | Queries and filters | `[]Row`, `With`, `Without` | `roles` |
| ✅ | Any entity's components, handles | `sim.World`, `sim.get`, `sim.edit`, `sim.Ref(C)` | `roles` `kinds` |
| ✅ | Sparse components, last tick's values, near rows by index | `@(component, sparse)`, `sim.Previous`, `sim.indexed` | `roles` |
| ✅ | Loops on several threads | `sim.parallel`, `sim.parallel_places` | `roles` |
| ✅ | Slow motion, fixed steps | `sim.Time_Scale`, `@(system, fixed)` | `roles` |
| ✅ | Tasks that wait | `@(task)`, `sim.start`, `sim.wait_ticks`, `sim.await`, `sim.cancel` | `roles` `scenes` |
| ✅ | Transforms, children, prefabs | `sim.Transform`, `sim.set_parent`, `@(prefab)`, `sim.Prefab(C)` | `roles` `kinds` |
| ✅ | Scenes: load, switch, keep, join again | `@(scene)`, `sim.load_scene`, `switch_scene`, `keep_loaded`, `join_again` | `roles` `scenes` |
| ✅ | Prepare a scene on another thread | `@(prepare)`, `sim.is_prepared` | `more` |
| 🟡 | Filter by scene | **Partly:** `sim.In` and `sim.Not_In` for a system, not in a row | `roles` `refused` |
| 🟡 | Tasks with a result | **Differently:** write it to a component or singleton | |
| ❌ | A prefab value for any prefab | Only for those that share a component | |

### Input, commands and events

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Input: sample, check, guess | `@(input)`, `@(sample)`, `@(sanitize)`, `@(extrapolate)` | `kinds` `more` `net` |
| ✅ | Commands, and who may send them | `@(command)`, `sim.Sender`, `sim.Owned`, default values | `kinds` `refused` |
| ✅ | Ranges of a command's values | `purr:"min=0,max=10"` in a struct that's sent | `kinds` |
| ✅ | Command channels | `@(command, channel=Lanes.Chat)`, `@(command, unordered)`, `secret` | `more` |
| ✅ | Events: to all, to one entity, to each | `@(event)`, `@(on)`, `@(on, each)`, `sim.send_to` | `kinds` `roles` `net` |
| ✅ | Predicted and verified events | `match.events(m, T)`, `match.events(m, T, .Verified)` | `kinds` `net` |
| ✅ | React to a changed field | `@(on, field="health")`, `sim.Changed` | `roles` |
| 🟡 | Events shown once in spite of wrong guesses | **Partly:** `@(event, shown)`. In a game with secrets, a guest can hear a few again | `net` `secrets` |
| 🟡 | Ranges of a bare parameter | **Differently:** `clamp` it in the command | |

### Multiplayer

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Prediction and rollback | By itself, or `prediction = .Rollback` | `net` |
| ✅ | The confirmed state | `match.rows(m, T, .Verified)`, `get`, `singleton`, `exists` | `kinds` `net` |
| ✅ | Lag compensation | `max_rewind`, `sim.View_Time`, `box2d.rewind` | `packages` `net` |
| ✅ | Secrets: who's sent what | `sim.Visibility`, `sim.restrict`, audiences, groups | `secrets` `roles` |
| ✅ | Result and end of a match | `purr:"result"`, `sim.finish_match` | `more` `example` |
| ✅ | Sessions by address | `--host`, `--connect`, `match.request` | `net` `kinds` |
| ✅ | A dedicated server, on Windows | `cheetah server` | `dedicated` |
| ✅ | A simulated bad network, a check for desyncs | `--latency`, `--jitter`, `--loss`, `match.check_desync` | `net` |
| ✅ | Settings | `@(settings)`: each one reaches Cheetah | `settings` |
| 🟡 | Saved data | **Partly:** `sim.save`, `sim.load` and `sim.list_saved` work in Cheetah's own runner. [Not in your program](#matches-in-your-program) | `roles` |
| 🟡 | Smooth corrections, teleports | **Untested to the eye:** `purr:"position"`, `"rotation"`, `sim.snap`, `match.smooth_corrections` | `example` |
| 🟡 | Predict only one's own entities | **Partly:** `prediction = .Owned` was tried with one player | `scenes` |
| 🟡 | A world in regions (shards) | **Partly:** 1, 2 and 4 regions on one machine, as in Purr. Not on several servers, and without the `Shards` functions | `regions` |
| 🟡 | Input delay, prediction range, host migration | **Untested:** the settings reach Cheetah | `settings` |
| 🟡 | Rooms of the relay, Consensus, servers for Linux | **Untested:** `--join`, `--room`, `--region`, `--hosting consensus`, `cheetah server --linux` | |

### Packages and tools

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Box2D, Box3D, navigation, geometry, chunks, corner culling, behavior trees, state machines, vehicles, animator | `cheetah:box2d` and so on | `packages` `cars` `animated` `bound` |
| ✅ | Packages of others | `cheetah bind <folder>`, which says what it leaves out | `own_package` |
| ✅ | New rules in a running match | `cheetah build`, while your program runs | `letters` |
| ✅ | Console and cheats | `match.console`, `match.ask_console`, `@(command, dev)` | `kinds` `more` |
| ✅ | Time travel, recordings, replays, checkpoints | `match.pause`, `step`, `show`, `recording`, `save_checkpoint` | `kinds` `more` `net` |
| ✅ | Profile, schedule, rules without a window | `cheetah profile`, `schedule`, `run` | `command` |
| 🟡 | Cars driven by their pedals | **Untested:** `box3d.Car` and `vehicles.drive_car` are bound and compile | `bound` |
| 🟡 | Values to tune in `.tweaks` files | **Differently:** change the Odin source, or write an editor with `match.poke` | `kinds` |
| ❌ | What one package adds to another | The animator's shapes on bones, Box3D's walking bodies | |
| ❌ | Cheetah's own player camera in the input | Send your camera's values in an `@(input)` | |
| ❌ | Accounts, ranked matches, matchmaking, Shared Play, engine scenes, VR, web builds, consoles, phones | Cheetah has these around a match, or for one engine | |

## Limits

What doesn't work, or works in a way you may not expect, and what to do instead. **Tables** list what is **refused**: you
get an error at the line in your Odin source. **Lists** are about what **builds, but may surprise you**. Nothing warns
you there, unless the text says so.

### Rules

| Refused | Do this instead |
|---|---|
| Files, network, clocks, threads, `foreign`, assembly, most of `core:` | Do it in your program, and send input or a command. Use `sim.Time` and the maths in `sim` |
| Changing a package variable | Keep it in a component or singleton |
| Storing a pointer | Store a `sim.Entity` or an index |
| Allocators, `context` | Use `[dynamic]T`. The match manages the memory |
| A procedure chosen at run time | Use an enum and a `switch`, or pass a constant procedure |
| `sim.In` and `sim.Not_In` in a row | Ask for the scene in a system's parameter. In a row, Cheetah 0.54.0 finds nothing or everything |
| Other rows inside a loop over `sim.parallel` | Copy what you need from them into a list before the loop |
| An `@(on)` handler of an event for one entity with `sim.Self` alone | Say which entities it's for: take a component or a `sim.With` too |

- **`Player{}` is all zeros**, even if `@(initial)` names a constant for `Player`. Spawn that constant: `sim.spawn(PLAYER)`.
- **New entities and components appear in the next tick.** `sim.exists` is the exception: it's true for a new entity at once.
- **`sim.get` gives zeros for a missing component.** `body, ok := sim.try_get(world, id, Body)` says whether it's there.
- **Reading past the end gives zero, and writing there does nothing**, for lists, arrays, vectors and matrices. A missing
  map key reads as zero too. Native Odin stops at an index past the end, so calling a helper from a test finds such mistakes.
- **Dividing a whole number by zero gives 0, and `7 % 0` is 7.** Nothing stops. The flags of `cheetah odin` make native
  code do the same.
- **A setting of zero means Cheetah's default.**

### Commands and events

| Refused | Do this instead |
|---|---|
| A command's default other than a number, bool, string, enum value, `nil` or `{}` | Write a procedure that fills it in and sends the command |
| A map, set or grid in a command | Send lists of numbers: the keys and the values, or a grid's size and its cells. With text, send one entry per command |
| `[dynamic]string`, or a list whose elements hold text or lists, in a command | Send an array, `[4]string`, or one command per text |
| `to` or `m` as the name of something a command sends | Take another name: they're parameters of the procedure that sends it |

- **`min`, `max` and `clamp` only limit what players send**, and only fields of an input or of a struct in an input or
  command. Check single parameters yourself, and what your own rules write. `u64` and `uint` fields can't have these tags.
- **A command with a number that doesn't fit is skipped.** Cheetah's numbers are wider than a `u8`, and anyone can send 300.
  The console says so when you type one.
- **Predicted events can be heard again, or never have happened.** `.Verified` ones are certain. An event marked
  `@(event, shown)` is heard once, but a guest can hear a few again if the game hides things with `sim.Visibility`.
- **An event that's `shown` begins with `self: sim.Entity` and `line: i32`.** Cheetah tells two of them apart by these.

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
| `bit_set`, `u64`, entities or whole components in JSON | Use a list of enum values, an `i64`, and a struct of plain values |
| `i8`, `i16`, `u16` or `u32` in what `sim.read_json` reads | Read an `i32` or `i64` and convert it. Writing them works |
| An enum value and a type of one name in C, such as `Station.Carts` and `Station_Carts` | Rename one |
| Passing `&items[i]` or `&maybe_field`, when the call can also reach that component in another way | Copy it into a variable, pass that, and put it back |
| Passing a list as `[]T`, when the call can change the same list | Pass a clone |
| Passing a large array or struct by value beside a pointer to the same one | Copy it into a variable, and pass that |

- **Maps are looped over in the order the keys were added.** Native Odin's order is random.
- **Two kinds of loop can stop the match with an error:** a `#reverse` loop that removes several elements in one turn and
  then comes to one that's gone, and a loop over a map that comes to a key again after it was removed and added back. Do
  such changes after the loop.
- **JSON:** an enum's number is its declared value, and a vector needs exactly its number of elements.
- **An enum in a grid** reads as 0 if the stored number has no name. `sim.grid_bytes` is packed: its length isn't that of
  the cells.

### Tasks and scenes

| Refused | Do this instead |
|---|---|
| Waiting inside a `sim.edit` | End the edit, wait, and begin a new one |
| Starting tasks in `@(prepare)`, also from the handler of an event sent there | Start them in an `@(on)` handler of the scene's `sim.Early_Spawned` |
| `&ref.entity` of a `sim.Ref` | Assign it: `ref.entity = id` |
| A chosen `sim.Prefab(C)` in a constant or JSON, or without a shared component | Store an enum, and choose with `sim.prefab(Wolf, Enemy)` |

- **A task ends with the entity that it was started for:** the one whose component it takes, and also the one that the
  handler or system runs for that starts it. To go on, send an event, and start the task in a handler that runs for none.
- **What awaits a cancelled task never goes on.**
- **After a wait, a task sees new values** in its components and singletons, also in those without `^`. Copy a value into
  a variable before the wait to keep the old one.
- **Renaming a system or helper that spawns can change the match.** Entities run in the order of their numbers, and those
  of one tick are numbered by the name of what spawned them. It's still the same on every machine, but old recordings
  don't fit.
- **`offset` of `sim.parallel_places` counts within a block of `by`.**

### Matches in your program

- **Nothing is saved.** In a match that `match.start` began, `sim.save` does nothing, and `sim.load` and `sim.list_saved`
  are never answered. A task that waits for them doesn't go on. It's a fault of Cheetah 0.54.0: they work in its own runner,
  with `cheetah run`. Until then, let the rules send an event with the bytes, and give them back with a command.
- **One match at a time.** A program can run another one after `match.stop`.
- **`match.frame` keeps real time by the seconds you give it, and `match.run_ticks` doesn't.** A host that calls it in a loop
  runs as fast as it can, and guests stay behind.
- **While a match is paused, commands wait** for the next step.
- **After `match.load_checkpoint` no command is sent for two frames:** `commands.x` returns `false`, and `match.refused`
  says why. The rules hear no `sim.Player_Joined`, and the ticks for `match.show` count from 0 again. `sim.Time` goes on
  from where it was saved.
- **After going back in time, `match.tick` counts on.** The newest tick there is to show is `match.travel(&m).last`.
- **A guest whose host is gone tries again by itself:** the state is `.Connecting`, and `disconnects` in `match.status`
  counts up. To give up, stop the match.
- **Rules with `@(…, dev)` code are other rules without it.** So a development build and a release can't meet in one match:
  "Different simulation". Without such code they can.
- **A package's constant in a component is empty in your program**, such as an `animator.Controller`. Use the constant itself.
- **`match.poke` can't set a component with a grid.** It returns `false`.
- **`purr_embed.dll` can't be replaced while a program runs a match.** It only changes with Cheetah's version. New rules
  come as a file with a new number, so those are no problem.
- **`cheetah check` can miss a wrong read in a generic procedure** of your program. It shows when the code runs.

### Multiplayer and recordings

- **To join a match on a dedicated server, add `/0`** for a new match, or the number of a running one:
  `--connect 127.0.0.1:7777/0`.
- **The first player on a dedicated server is `sim.player(0)`**, who is the host elsewhere. If your rules let the host do
  more, decide who may on a server.
- **Play a recording with the build that made it.** After a change of the rules it can come out differently. `cheetah
  replay` checks every tick, and says so.
- **What `cheetah run --record-match` kept is only played by `cheetah run --replay-match`.** The library that your program
  uses has other data in its world.
- **In a game that hides things with `sim.Visibility`, only the host can record.** Guests only have their part of the match.

### Building

- **Odin's own optimization level can fail on a program that imports `build/`:** dev-2026-12 stops with an LLVM error
  about a "PHI node". Build your tool with `-debug`, `-o:none` or `-o:speed`.
- **Build rules for others with `--distribution`.** Libraries built in another way can have the path of a folder on your
  machine in them, and so perhaps your Windows user name.
- **`cheetah run` can't start from a folder with letters outside of the machine's code page.** Programs built with
  `cheetah odin` can. A package that you bind can't have a space or a `#` in its path.

### Rare types and expressions

| Refused | Do this instead |
|---|---|
| 128-bit numbers, `f16`, big-endian types | Use `i8` to `i64`, `u8` to `u64`, `f32` or `f64` |
| `quaternion256`, row-major matrices, complex numbers | Use `quaternion128`, normal matrices, two numbers |
| `any`, `typeid`, `cstring` | Use real types, type parameters, `string` |
| `%v` of a struct or array in `sim.format`, `%8d` | Write each value by itself. Only zeros can fill up a number: `%08d` |
| `x: T = ---`, `size_of` outside a `when`, most `transmute`s, a pointer that changes what it points to | Begin with zeros, and use indices |
| `u64` in `sim.format`, in random numbers or as a loop's counter | Use `i64` or `int`, and `i32` for the bounds of `sim.next_int`. Calculating with `u64` works |
| Enum values outside `i32`, a `bit_set` without an enum or beyond 0 to 63 | Use smaller values, and an enum |
| `ODIN_DEBUG`, `ODIN_OS`, `#config` or `core:` constants in a `when` of the rules, `#+build`, file names such as `x_windows.odin` | Use them in your program. The rules are translated once for all builds |
| `v == raise(&v)`, where the call changes a string, vector, array or struct used beside it | Do the call on its own line. Odin doesn't say which goes first |
| `half: Maybe(f32) = 3 / 2` | Write `f32(3) / 2`. Odin gives 1.5 here, and 1 elsewhere |
| `f(3)` and `f(3.0)` for a constant parameter `$F: f32` | Write both alike. Odin uses the first for both |
| `f32(2) * m` with a matrix | Write `2 * m`, or use a variable |
| Whole numbers beyond 128 bits (`1e39`), an untyped shift as a shift's count | Write `1.0e39`, `uint(1) << n` |
| Floats or strings as constants of generic structs | Use whole numbers, bools or enums |
| A `when` that asks for a name which another `when` inside it declares | Declare the name outside |
| `Maybe` with a zero entity or zero array as an initial value | Leave it empty, and set it in a procedure |
| `loc` passed to a list procedure or `assert` | Leave it out |

- **Some results differ from native Odin:** a vector divided by zero, a float converted to an integer it doesn't fit, the
  sign of zero from `min` and `max`, and the bits of a NaN. They're the same on all machines in a match.

## Working on it

- **Tests:** `.\cheetah.cmd odin test tests -debug` runs all of them. [What each one shows](tests/README.md).
- **Format** with [odinfmt](https://github.com/DanielGavin/ols), which reads `odinfmt.json`. VS Code does it with Odin's
  extension, which reads `ols.json` too: [editor setup](GUIDE.md#editor-setup).
- **A new version of Cheetah:** change `SDK` in `build/rules.odin`. `cheetah bind <package>` writes the declarations of its
  packages again, and the test `bound` says which have changed.

## License

[MIT](LICENSE). Some files are from Cheetah or made after its code: [NOTICE.md](NOTICE.md) lists them, with its license.
