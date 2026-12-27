# Coverage

What Cheetah 0.53.0 can do, and how much of it works from Odin.

| | Meaning |
|:-:|---|
| ✅ | **Works.** A test runs it |
| 🟡 | **Works, but** differently than in Cheetah, only partly, or untested. Each row says which |
| ❌ | **Missing** |

One square is one row further down:

| Area | ✅ | 🟡 | ❌ | |
|---|--:|--:|--:|---|
| [🧩 Language](#-language) | 11 | 1 | 1 | 🟩🟩🟩🟩🟩🟩🟩🟩🟩🟩🟩🟨🟥 |
| [📦 Collections and data](#-collections-and-data) | 6 | 5 |  | 🟩🟩🟩🟩🟩🟩🟨🟨🟨🟨🟨 |
| [👾 Entities and systems](#-entities-and-systems) | 10 | 1 |  | 🟩🟩🟩🟩🟩🟩🟩🟩🟩🟩🟨 |
| [🏰 Scenes, prefabs and singletons](#-scenes-prefabs-and-singletons) | 7 | 1 | 1 | 🟩🟩🟩🟩🟩🟩🟩🟨🟥 |
| [🎮 Input, commands and events](#-input-commands-and-events) | 9 | 3 |  | 🟩🟩🟩🟩🟩🟩🟩🟩🟩🟨🟨🟨 |
| [🌐 Multiplayer](#-multiplayer) | 9 | 7 |  | 🟩🟩🟩🟩🟩🟩🟩🟩🟩🟨🟨🟨🟨🟨🟨🟨 |
| [🧰 Packages and the view](#-packages-and-the-view) | 6 | 5 | 3 | 🟩🟩🟩🟩🟩🟩🟨🟨🟨🟨🟨🟥🟥🟥 |
| [🔧 Tools](#-tools) | 8 | 3 |  | 🟩🟩🟩🟩🟩🟩🟩🟩🟨🟨🟨 |
| [🚧 Outside the simulation](#-outside-the-simulation) |  |  | 5 | 🟥🟥🟥🟥🟥 |
| **All 102** | **66** | **26** | **10** | |

What doesn't work, and what to do instead: [limits.md](limits.md). How to use what works: [guide.md](guide.md).

## 🧩 Language

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Constants, tables, conditional code | Packages, `@(rodata)`, `when`, `#load` | `language` |
| ✅ | Structs, defaults, enums | Structs, `@(initial)`, enums and distinct types | `language` `roles` |
| ✅ | Control flow, order of evaluation | Labels, ranges, `fallthrough`, `defer`, several results | `language` |
| ✅ | Helpers that change their arguments | Procedures with `^T` parameters | `language` `refused` |
| ✅ | Numbers | `i8`–`i64`, `u8`–`u64`, `f32`, `f64`, `rune`, with Odin's own rules | `language` |
| ✅ | Vectors, matrices, quaternions, flags, colors | Arrays with swizzles, `matrix`, `quaternion128`, `bit_set`, `sim.Color` | `language` `kinds` |
| ✅ | Math, noise, random numbers | 431 functions in `sim`, the same bits natively | `maths` `language` |
| ✅ | Generics, overloads, vector operators | `$T`, `$N`, procedure groups, array arithmetic | `language` |
| ✅ | Unions | `union`, `switch v in value`, `value.(T)` | `language` `kinds` |
| ✅ | Optional values, calls that can fail | `Maybe(T)`, `or_else`, `or_return`, `or_break` | `language` |
| ✅ | Functions as arguments | Constant procedures | `language` |
| 🟡 | Functions that capture locals | **Differently:** give them as arguments, as in all of Odin | `refused` |
| ❌ | sRGB and linear light (`Math.ToLinear`, `ToDisplay`) | | |

## 📦 Collections and data

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Arrays and lists | `[N]T`, `[dynamic]T`, `append`, `inject_at`, `ordered_remove` | `language` |
| 🟡 | Slices | **Partly:** a whole list or array for a `[]T` parameter. No parts of one, and none in a variable | `language` `refused` |
| ✅ | Maps and sets | `map[K]V`, `sim.Set(T)`, in the order the keys were added | `language` `kinds` `more` |
| ✅ | Sorting and searching | Loops, `sim.sort`, generic helpers | `language` |
| ✅ | Grids | `sim.Grid2`, `sim.Grid3`, `sim.grid_bytes`, `sim.read_grid` | `kinds` `roles` |
| ✅ | Text | `string`, `sim.format`, `sim.split`, `sim.substring`, `sim.parse_*` | `language` `more` |
| ✅ | JSON | `sim.read_json`, `sim.write_json`, `purr:"json=name"` | `more` |
| 🟡 | JSON of every type | **Partly:** no unions, `bit_set`s, `u64` or entities. `i8`, `i16`, `u16` and `u32` can only be written | `refused` |
| 🟡 | More text functions | **Partly:** no `Insert`, `Repeat`, `LastIndexOf`, `PadLeft`, `PadRight`, `TrimStart`, `TrimEnd`, `CompareTo` | |
| 🟡 | Data rows, build code | **Differently:** constant tables, `#load`, `when` | `language` |
| 🟡 | Asset imports | **Differently:** the view loads its files, and `#load` gives the rules a file's bytes | `raylib` `sdl3` `language` |

## 👾 Entities and systems

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Systems, their order and stages | `@(system, after=, before=, stage=)` | `roles` `arena` |
| ✅ | Entities | `sim.spawn`, `destroy`, `add`, `remove`, `sim.Owner` | `roles` `kinds` |
| ✅ | Queries and filters | `[]Row`, `With`, `Without`, `In`, `Not_In` | `roles` |
| ✅ | Any entity's components | `sim.World`, `sim.get`, `try_get`, `set`, `edit` | `roles` |
| ✅ | Typed handles | `sim.Ref(Component)` | `kinds` `more` |
| ✅ | Sparse components, last tick's values, near rows by index | `@(component, sparse)`, `sim.Previous`, `sim.indexed` | `roles` `packages` |
| ✅ | Loops on several threads | `sim.parallel`, `sim.parallel_places` | `roles` |
| ✅ | Slow motion, fixed steps | `sim.Time_Scale`, `@(system, fixed)` | `roles` |
| ✅ | Tasks that wait | `@(task)`, `sim.start`, `wait_ticks`, `wait_seconds`, `await`, `cancel` | `roles` |
| ✅ | An entity's tasks | `sim.count_tasks`, `sim.cancel_tasks` | `packages` |
| 🟡 | Tasks with a result | **Differently:** write it to a component or singleton | |

## 🏰 Scenes, prefabs and singletons

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Transforms, children, prefabs | `sim.Transform`, `sim.set_parent`, `@(prefab)` | `roles` |
| ✅ | A prefab as a value | `sim.Prefab(C)`, `sim.spawn_chosen` | `kinds` |
| ✅ | Whole singletons | `was := match^`, `match^ = {}` | `kinds` |
| ✅ | Load and unload scenes | `@(scene)`, `sim.load_scene`, `unload_scene` | `roles` |
| ✅ | Switch scenes, keep entities, join again | `sim.switch_scene`, `keep_loaded`, `scene_of`, `join_again` | `packages` |
| ✅ | Prepare a scene's data on another thread | `@(prepare)`, `sim.is_prepared` | `more` |
| ✅ | Spawn, send and roll while preparing | `sim.spawn`, `sim.send`, `sim.next_int` in `@(prepare)`, the same in a replay | `more` |
| 🟡 | Copy a singleton with lists, maps or grids | **Partly:** clone lists and maps field by field. One with a grid can't be copied | `kinds` `refused` |
| ❌ | A prefab value for any prefab | Only for those that share a component | |

## 🎮 Input, commands and events

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Input: sample, check, guess | `@(input)`, `@(sample)`, `@(sanitize)`, `@(extrapolate)` | `kinds` `net` |
| ✅ | Several kinds of input | Several `@(input)` types | `more` |
| ✅ | Commands, and who may send them | `@(command)`, `sim.Sender`, `sim.Owned` | `kinds` `refused` `cli` |
| ✅ | Defaults of a command's values | Default parameters | `kinds` |
| ✅ | Ranges of a command's values | `purr:"min=0,max=10"` in a struct that's sent | `kinds` |
| ✅ | Command channels | `@(command, channel=Lanes.Chat)` or `@(command, unordered)`, also with `secret`: each arrives | `more` |
| ✅ | Events: to all, to one entity, to each | `@(event)`, `@(on)`, `@(on, each)`, `sim.send_to` | `kinds` `roles` `net` |
| ✅ | Predicted and verified events | `match.events(m, T)`, `match.events(m, T, .Verified)` | `kinds` `arena` `net` |
| ✅ | React to a changed field | `@(on, field="health")`, `sim.Changed` | `roles` |
| 🟡 | Events shown once in spite of wrong guesses | **Partly:** `@(event, shown)`. In a game with secrets, a guest can hear a few again | `net` |
| 🟡 | Ranges of a bare parameter | **Differently:** `clamp` it in the command | |
| 🟡 | Order of commands on a poor network, secrecy of `secret` ones | **Untested:** left to Cheetah | |

## 🌐 Multiplayer

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Settings | `@(settings)`: each one reaches Cheetah | `cli` |
| ✅ | Prediction and rollback | By itself, or `prediction = .Rollback` | `net` `arena` |
| ✅ | The confirmed state | `match.rows(m, T, .Verified)`, `get`, `singleton`, `exists` | `kinds` `net` |
| ✅ | Lag compensation | `max_rewind`, `sim.View_Time`, `box2d.rewind` | `packages` `net` |
| ✅ | Desync check | `match.check_desync`, `--desync-check` | `raylib` `sdl3` `net` |
| ✅ | Secrets: who's sent what | `sim.Visibility`, `sim.restrict`, audiences, groups | `net` `roles` `packages` |
| ✅ | Result and end of a match | `purr:"result"`, `sim.finish_match` | `more` |
| ✅ | Saved data | `sim.save`, `load`, `list_saved`, `delete_saved` | `roles` |
| ✅ | Sessions by address | `--host`, `--connect`, `match.request` | `net` `kinds` |
| 🟡 | Smooth corrections, teleports | **Untested to the eye:** `purr:"position"`, `"rotation"` and `sim.snap` are accepted | `raylib` `sdl3` |
| 🟡 | Predict only one's own entities | **Partly:** `prediction = .Owned` was tried with one player | `packages` |
| 🟡 | Input delay in place of rollback, prediction range | **Untested over a network:** `.Delay`, `prediction_range` | `cli` |
| 🟡 | A world in regions (shards) | **Partly:** with 1, 2 and 4 regions on one machine, as in Purr. Never over several servers, and without the `Shards` functions | `packages` |
| 🟡 | Another player takes over when the host leaves | **Untested:** `host_migration = true` reaches Cheetah | `cli` |
| 🟡 | The program is told who joins, leaves and hosts | **Differently:** the rules hear it, in `@(on)` handlers of `sim.Player_Joined` and `sim.Player_Left` | `net` |
| 🟡 | Rooms of the relay, Consensus | **Untested:** `--join`, `--room`, `--region`, `--hosting consensus` would leave the test machine. A room is on the machine of the player who opens it, unless you say `--hosting consensus` | |

## 🧰 Packages and the view

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Box2D, Box3D, navigation, geometry, chunks, corner culling, behavior trees, state machines | `cheetah:box2d` … | `packages` |
| ✅ | Vehicles, animator | `cheetah:vehicles`, `cheetah:animator`: the same numbers as in Purr | `packages` |
| ✅ | Packages of others | `cheetah bind <folder>`, which says what it leaves out | `cli` |
| ✅ | A view with raylib | `cheetah:app`, `cheetah:raylib` | `raylib` `dev` |
| ✅ | A view with SDL3 and shaders | `"graphics": "sdl3"`, `cheetah:sdl3` | `sdl3` |
| ✅ | A match in any Odin program | `cheetah:match` | `kinds` `more` |
| 🟡 | Cars driven by their pedals | **Untested:** `box3d.Car` and `vehicles.drive_car` are bound and compile | |
| 🟡 | The rules call the view | **Differently:** send an event | |
| 🟡 | Code outside asks the running match | **Differently:** call the rules' own helpers on what the view has read | `language` `raylib` `sdl3` |
| 🟡 | Workers, with files and web requests | **Differently:** Odin's threads and `core:os` in the view, `@(prepare)` in the match | |
| 🟡 | Entities and fields that one machine alone has | **Differently:** the view's `State` | |
| ❌ | What one package adds to another | The animator's shapes on bones, Box3D's walking bodies | |
| ❌ | C code called by the rules | | |
| ❌ | Cheetah's own player camera in the input | Send your camera's values in an `@(input)` | |

## 🔧 Tools

| | Feature | In Odin | Tested by |
|:-:|---|---|---|
| ✅ | Change a running game | `cheetah dev`: new rules and a new view, state carried over | `dev` `carry` |
| ✅ | Console and cheats | Backquote key, `match.console`, `@(command, dev)` | `more` `kinds` |
| ✅ | Time travel, recordings, replays | `match.pause`, `step`, `show`, `recording`, `cheetah replay` | `kinds` `raylib` `sdl3` `host` |
| ✅ | Checkpoints | `match.save_checkpoint`, `load_checkpoint` | `kinds` |
| ✅ | Profile, schedule, rules without a window | `cheetah profile`, `schedule`, `rules` | `cli` `host` |
| ✅ | A simulated bad network | `--latency`, `--jitter`, `--loss` | `net` |
| ✅ | A package for players, on Windows | `cheetah package` | `raylib` `sdl3` `host` `cli` |
| ✅ | A dedicated server, on Windows | `cheetah server --run`, with two players | `cli` |
| 🟡 | How the console looks | **Untested** | |
| 🟡 | A server to put elsewhere, for Windows or Linux | **Untested:** `cheetah server`, `cheetah server --linux` | |
| 🟡 | Values to tune in `.tweaks` files | **Differently:** change the Odin source, or build an editor with `match.poke` | `dev` `raylib` `sdl3` |

## 🚧 Outside the simulation

Cheetah has these around a match or for one engine. This frontend has nothing for them.

| | Feature | What there is |
|:-:|---|---|
| ❌ | Accounts, proofs of who joins | `cheetah server --run` lets anyone in |
| ❌ | Ranked matches, verified results, matchmaking | The view can read a match's result |
| ❌ | Editing one running match together (Shared Play) | `cheetah dev` is for one machine |
| ❌ | Comparing two players' views of a match, to find leaked secrets | `net` counts what each guest is sent |
| ❌ | Curves, scriptable objects, inheritance, engine scenes, VR, web builds, links to share | |

## The tests

Each name is a test that `bash tests/all.sh` runs. [What each of them does](../README.md#tests).
