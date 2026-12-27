# Limits

What doesn't work, or works in a way you may not expect, and what to do instead. The most common things come first.

- **Tables** list what is **refused**: you get a build error at the line in your Odin source.
- **Lists** are about what **builds, but may surprise you**. Nothing warns you there, unless the text says so.

[Rules](#rules) · [Commands and events](#commands-and-events) · [Lists, maps and values](#lists-maps-and-values) ·
[Tasks and scenes](#tasks-and-scenes) · [Multiplayer and recordings](#multiplayer-and-recordings) ·
[While developing](#while-developing) · [Rare types and expressions](#rare-types-and-expressions) · [Not tested](#not-tested)

## Rules

| Refused | Do this instead |
|---|---|
| Files, network, clocks, threads, `foreign`, assembly, most of `core:` | Do it in the view, and send input or a command. Use `sim.Time` and the maths in `sim` |
| Changing a package variable | Keep it in a component or singleton |
| Storing a pointer | Store a `sim.Entity` or an index |
| Allocators, `context` | Use `[dynamic]T`. The match manages the memory |
| A procedure chosen at run time | Use an enum and a `switch`, or pass a constant procedure |

- **`Player{}` is all zeros**, even if `@(initial)` names a constant for `Player`. Spawn that constant: `sim.spawn(PLAYER)`.
- **New entities and components appear in the next tick.** `sim.exists` is the exception: it's true for a new entity at once.
- **`sim.get` gives zeros for a missing component.** `body, ok := sim.try_get(world, id, Body)` says whether it's there.
- **Reading past the end gives zero, and writing there does nothing**, for lists, arrays, vectors and matrices. A missing map
  key reads as zero too. Native Odin stops at an index past the end, so calling a rule from a test finds such mistakes.
- **A setting of zero means Cheetah's default.**

## Commands and events

- **`min`, `max` and `clamp` only limit what players send**, and only fields of an input or of a struct in an input or
  command. Check single parameters yourself, and what your own rules write. `u64` and `uint` fields can't have these tags.
- **A command with a number that doesn't fit is skipped.** Cheetah's numbers are wider than a `u8`, and anyone can send 300.
  The console says so when you type one.
- **Predicted events can be heard again, or never have happened.** `.Verified` ones are certain. An event marked
  `@(event, shown)` is heard once, but a guest can hear a few again if the game hides things with `sim.Visibility`.

| Refused | Do this instead |
|---|---|
| A command's default other than a number, bool, string, enum value, `nil` or `{}` | Write a procedure that fills it in and sends the command |
| A map, set or grid in a command | Send lists of numbers: the keys and the values, or a grid's size and its cells. With text, send one entry per command |
| `[2][2]string`, or `[2]Named` where `Named` holds text or lists, in a command | Send `[2]string`, or separate fields. Cheetah loses the nested ones on the way from the view |

## Lists, maps and values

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
| Comparing a union or `Maybe` with anything but `nil` | Take the value out first: `v, ok := x.?`, or a type switch |
| A list or array of `Maybe(T)` | Make it a list of a struct with a `Maybe` field |
| `Maybe(Maybe(T))`, a `Maybe` in a table whose rows are `@(data)` or hold slices | Store a flag beside the value |
| Pointers in a union, `#no_nil`, `#shared_nil`, a union in JSON or in such a table | Store an enum and separate fields |
| `bit_set`, `u64`, entities or whole components in JSON | Use a list of enum values, an `i64`, and a struct of plain values |
| `i8`, `i16`, `u16` or `u32` in what `sim.read_json` reads | Read an `i32` or `i64` and convert it. Writing them works |
| Passing `&items[i]` or `&maybe_field`, when the call can also reach that component in another way | Copy it into a variable, pass that, and put it back |
| Passing a list as `[]T`, when the call can change the same list | Pass a clone |
| Passing a large array or struct by value beside a pointer to the same one | Copy it into a variable, and pass that. Odin would show the change |

- **Maps are looped over in the order the keys were added.** Native Odin's order is random.
- **Two kinds of loop can stop the match with an error:** a `#reverse` loop that removes several elements in one turn and then
  comes to one that's gone, and a loop over a map that comes to a key again after it was removed and added back. Do such
  changes after the loop.
- **JSON:** an enum's number is its declared value, and a vector needs exactly its number of elements.
- **An enum in a grid** reads as 0 if the stored number has no name.

## Tasks and scenes

| Refused | Do this instead |
|---|---|
| Waiting inside a `sim.edit` | End the edit, wait, and begin a new one |
| Spawning, sending events, creating groups or starting tasks in `@(prepare)` | Fill a list there, and spawn from it in an `@(on)` handler of `sim.Early_Spawned`. Cheetah would number the entities differently in a replay |
| `&ref.entity` of a `sim.Ref` | Assign it: `ref.entity = id` |
| A chosen `sim.Prefab(C)` in a constant or JSON, or without a shared component | Store an enum, and choose with `sim.prefab(Wolf, Enemy)` |

- **After a wait, a task sees new values** in its components and singletons, also in those without `^`. Copy a value into a
  variable before the wait to keep the old one.
- **Renaming a system or helper that spawns can change the match.** Entities run in the order of their numbers, and those of
  one tick are numbered by the name of what spawned them. It's still the same on every machine, but old recordings don't fit.
- **After `match.load_checkpoint`, the ticks for `match.show` count from 0 again.** `sim.Time` goes on from where it was saved.
- **`offset` of `sim.parallel_places` counts within a block of `by`.**

## Multiplayer and recordings

- **`--connect address:port` doesn't get you into a match on a dedicated server.** Add `/0` for a new match, or the number of
  a running one.
- **The first player on a dedicated server is `sim.player(0)`**, who is the host elsewhere. If your rules let the host do
  more, decide who may on a server. Arena Survivors gives its editor to that player.
- **Play a recording with the build that made it.** After a change of the rules it can come out differently. `cheetah replay`
  checks every tick, and says so.
- **In a game that hides things with `sim.Visibility`, only the host can record.** Guests only have their part of the match.

## While developing

- **A reload begins the view's `State` anew, and says so,** if it holds an `any`, a `typeid`, or a `#raw_union` with addresses,
  or a map or slice whose element type changed. A `[dynamic]` list with a changed element type is carried over.
- **A renamed or moved field of `State` starts at zero.** Data that only a `rawptr` or `[^]T` leads to is kept as it is.
- **Each reload of the view takes some megabytes** until you close the game.
- **`cheetah check` can miss a wrong read in a generic procedure** of the view. It shows when the code runs.
- **A package's constant in a component is empty in the view**, such as an `animator.Controller`. Use the constant itself.
- **`match.poke` can't set a component with a grid.** It returns `false`.
- **A packaged game that uses Cheetah's packages, such as `box2d`, contains the path of the SDK**, and so perhaps your Windows user
  name. To avoid that, package it with `CHEETAH_SDK` set to a copy in a folder such as `C:\cheetah-sdk`.
- **What a package only has together with another one isn't there**, such as the animator's shapes on bones (`OnBone`).
- **Only one build of a game runs at a time.** Others wait.
- **`cheetah rules --frames` also counts frames in which a scene is still being prepared.**
- **If you mix builds of view and rules**, a command whose `sim.Prefab(red.Enemy)` became a `sim.Prefab(blue.Enemy)` isn't
  noticed. `cheetah` always builds both together.

## Rare types and expressions

| Refused | Do this instead |
|---|---|
| 128-bit numbers, `f16`, big-endian types | Use `i8` to `i64`, `u8` to `u64`, `f32` or `f64` |
| `quaternion256`, row-major matrices, complex numbers | Use `quaternion128`, normal matrices, two numbers |
| `any`, `typeid`, `cstring` | Use real types, type parameters, `string` |
| `%v` of a struct or array in `sim.format`, `%8d` | Write each value by itself. Only zeros can fill up a number: `%08d` |
| `x: T = ---`, `size_of` outside a `when`, most `transmute`s, a pointer that changes what it points to | Begin with zeros, and use indices |
| `u64` in `sim.format`, in random numbers or as a loop's counter | Use `i64` or `int`, and `i32` for the bounds of `sim.next_int`. Calculating with `u64` works |
| Enum values outside `i32`, a `bit_set` without an enum or beyond 0 to 63 | Use smaller values, and an enum |
| Two file-private generics with the same name in different files | Rename one |
| `ODIN_DEBUG`, `ODIN_OS`, `#config` or `core:` constants in a `when` of the rules, `#+build`, file names such as `x_windows.odin` | Use them in the view. The rules are translated once for all builds |
| `v == raise(&v)`, where the call changes a string, vector, array or struct used beside it | Do the call on its own line. Odin doesn't say which goes first |
| `half: Maybe(f32) = 3 / 2` | Write `f32(3) / 2`. Odin gives 1.5 here, and 1 elsewhere |
| `f(3)` and `f(3.0)` for a constant parameter `$F: f32` | Write both alike. Odin uses the first for both |
| `f32(2) * m` with a matrix | Write `2 * m`, or use a variable |
| Whole numbers beyond 128 bits (`1e39`), an untyped shift as a shift's count | Write `1.0e39`, `uint(1) << n` |
| Floats or strings as constants of generic structs | Use whole numbers, bools or enums |
| A `when` that asks for a name which another `when` inside it declares | Declare the name outside |
| `Maybe` with a zero entity or zero array as an initial value | Leave it empty, and set it in a procedure |
| `loc` passed to a list procedure or `assert` | Leave it out |

- **Some results differ from native Odin:** a vector divided by zero, a float converted to an integer it doesn't fit, the sign
  of zero from `min` and `max`, and the bits of a NaN. They're the same on all machines in a match.

## Not tested

Linux servers, relay rooms over the internet, a sharded world on several servers, host migration, `.Delay` prediction over a
network, consoles and phones. [coverage.md](coverage.md) shows what is tested.
