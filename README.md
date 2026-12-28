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

It runs on Windows x64, macOS on Apple silicon and Linux x64, and needs Odin dev-2026-12 and Cheetah 0.55.0.
PurrNet makes Cheetah and does not produce or endorse this Odin frontend.

## Start

Install [Odin](https://odin-lang.org/docs/install/) and clone this repository. The first command builds the tool and
downloads Cheetah's SDK into `.out/sdk`. See [the guide](docs/GUIDE.md#install) for details.

```sh
./cheetah build example/rules
./cheetah odin run example
```

In PowerShell, use `.\cheetah.cmd` instead of `./cheetah`.

In [the example](example/README.md), move with WASD and press F1 for controls.
Change `SPEED` in `example/rules/game.odin` and repeat the build command in a second terminal.
The running match picks up the new speed.

## Read on

| | |
|---|---|
| [GUIDE.md](docs/GUIDE.md) | Install, build a small game, then the API and the `cheetah` command |
| [FEATURES.md](docs/FEATURES.md) | Every feature with an example in Odin, Purr and Unity C#, and what's missing and why |
| [LIMITS.md](docs/LIMITS.md) | What the build refuses, why, and what to write instead |
| [DESIGN.md](docs/DESIGN.md) | How the compiler, the match library and your program fit together |
| [example/](example/README.md) | Rules, a raylib program and tests that need no window |
| [tests/](tests/README.md) | What each test covers, and how to add one |

## Features

✅ works and is tested. 🟡 works in part or in another way, or isn't tested. ❌ isn't there. Each name leads to its entry in
[FEATURES.md](docs/FEATURES.md), with code in the three languages and the reasons for what's missing.

### Language and data

| | Feature | In Odin |
|:-:|---|---|
| ✅ | [Constants, tables and conditional code](docs/FEATURES.md#constants-tables-and-conditional-code) | `::`, `@(rodata)`, `when`, `#load` |
| ✅ | [Structs, enums and initial values](docs/FEATURES.md#structs-enums-and-initial-values) | `struct`, `enum`, `@(initial)` |
| ✅ | [Control flow](docs/FEATURES.md#control-flow) | `for`, `switch`, labels, `defer`, several results |
| ✅ | [Numbers](docs/FEATURES.md#numbers) | `i8` to `i64`, `u8` to `u64`, `f32`, `f64`, `rune` |
| ✅ | [Vectors, matrices and quaternions](docs/FEATURES.md#vectors-matrices-and-quaternions) | `[3]f32` with swizzles, `matrix`, `quaternion128` |
| ✅ | [Flags](docs/FEATURES.md#flags) | `bit_set` |
| ✅ | [Math](docs/FEATURES.md#math) | `sim.sqrt`, `sim.normalize` |
| ✅ | [Noise](docs/FEATURES.md#noise) | `sim.perlin`, `sim.simplex` |
| ✅ | [Random numbers](docs/FEATURES.md#random-numbers) | `sim.Random`, `sim.next_int` |
| ✅ | [Generics and overloads](docs/FEATURES.md#generics-and-overloads) | `$T`, `$N`, procedure groups |
| ✅ | [Procedures as arguments](docs/FEATURES.md#procedures-as-arguments) | Constant procedures |
| ✅ | [Unions and optional values](docs/FEATURES.md#unions-and-optional-values) | `union`, `Maybe(T)`, `or_else`, `or_return` |
| ✅ | [Arrays, lists and maps](docs/FEATURES.md#arrays-lists-and-maps) | `[N]T`, `[dynamic]T`, `map[K]V` |
| ✅ | [Sets](docs/FEATURES.md#sets) | `sim.Set(T)` |
| ✅ | [Grids](docs/FEATURES.md#grids) | `sim.Grid2(T)`, `sim.Grid3(T)` |
| ✅ | [Text](docs/FEATURES.md#text) | `string`, `sim.format`, `sim.split`, `sim.parse_*` |
| 🟡 | [Slices](docs/FEATURES.md#slices) | `[]T` parameters; no partial slices |
| 🟡 | [JSON](docs/FEATURES.md#json) | Plain data only; restricted integer types |
| 🟡 | [Text editing](docs/FEATURES.md#text-editing) | No padding, insertion or repetition wrappers |
| 🟡 | [Functions that capture variables](docs/FEATURES.md#functions-that-capture-variables) | Pass the values as arguments |
| ❌ | [sRGB and linear light](docs/FEATURES.md#srgb-and-linear-light) | Not implemented yet |

### Entities, scenes and tasks

| | Feature | In Odin |
|:-:|---|---|
| ✅ | [Systems, order and stages](docs/FEATURES.md#systems-order-and-stages) | `@(system, after=, before=, stage=)` |
| ✅ | [Queries and filters](docs/FEATURES.md#queries-and-filters) | `@(row)`, `[]Row`, `sim.With`, `sim.Without` |
| ✅ | [Any entity's components and handles](docs/FEATURES.md#any-entitys-components-and-handles) | `sim.World`, `sim.try_get`, `sim.edit`, `sim.Ref(C)` |
| ✅ | [Sparse components](docs/FEATURES.md#sparse-components) | `@(component, sparse)` |
| ✅ | [Tick-start values](docs/FEATURES.md#tick-start-values) | `sim.Previous(C)` |
| ✅ | [Indexed queries](docs/FEATURES.md#indexed-queries) | `sim.indexed` |
| ✅ | [Parallel loops](docs/FEATURES.md#parallel-loops) | `sim.parallel`, `sim.parallel_places` |
| ✅ | [Slow motion and fixed steps](docs/FEATURES.md#slow-motion-and-fixed-steps) | `sim.set_time_scale`, `@(system, fixed)` |
| ✅ | [Tasks that wait](docs/FEATURES.md#tasks-that-wait) | `@(task)`, `sim.start`, `sim.wait_seconds`, `sim.await` |
| ✅ | [Transforms and children](docs/FEATURES.md#transforms-and-children) | `sim.Transform`, `sim.set_parent` |
| ✅ | [Prefabs](docs/FEATURES.md#prefabs) | `@(prefab)`, `sim.spawn_prefab`, `sim.Prefab(C)` |
| ✅ | [Scenes: load, switch, keep and join again](docs/FEATURES.md#scenes-load-switch-keep-and-join-again) | `@(scene)`, `sim.load_scene`, `sim.switch_scene`, `sim.keep_loaded` |
| ✅ | [Preparing a scene on another thread](docs/FEATURES.md#preparing-a-scene-on-another-thread) | `@(prepare)`, `sim.is_prepared` |
| 🟡 | [Filter by scene](docs/FEATURES.md#filter-by-scene) | `sim.In`, `sim.Not_In` on systems, not in rows |
| 🟡 | [Task results](docs/FEATURES.md#task-results) | Write the result to a component or singleton |
| ❌ | [A prefab value for any prefab](docs/FEATURES.md#a-prefab-value-for-any-prefab) | Prefabs that share a component: `sim.Prefab(C)` |

### Input, commands and events

| | Feature | In Odin |
|:-:|---|---|
| ✅ | [Input sampling](docs/FEATURES.md#input-sampling) | `@(input)`, `@(sample)`, `match.set_input` |
| ✅ | [Validating input](docs/FEATURES.md#validating-input) | `@(sanitize)`, `purr:"clamp=-1..1"` |
| ✅ | [Predicting input](docs/FEATURES.md#predicting-input) | `@(extrapolate)`, `purr:"once"` |
| ✅ | [Commands and sender checks](docs/FEATURES.md#commands-and-sender-checks) | `@(command)`, `sim.Owned`, `sim.Sender` |
| ✅ | [Command field bounds](docs/FEATURES.md#command-field-bounds) | `purr:"min=0,max=10"` in a struct that's sent |
| ✅ | [Command channels](docs/FEATURES.md#command-channels) | `@(command, channel=)`, `unordered`, `secret` |
| ✅ | [Broadcast and targeted events](docs/FEATURES.md#broadcast-and-targeted-events) | `@(event)`, `@(on)`, `sim.send`, `sim.send_to` |
| ✅ | [Per-entity broadcast handlers](docs/FEATURES.md#per-entity-broadcast-handlers) | `@(on, each)` |
| ✅ | [Predicted and verified events](docs/FEATURES.md#predicted-and-verified-events) | `match.events(m, T)`, `match.events(m, T, .Verified)` |
| ✅ | [Reacting to a changed field](docs/FEATURES.md#reacting-to-a-changed-field) | `@(on, field=)`, `sim.Changed` |
| 🟡 | [Suppressing duplicate predicted events](docs/FEATURES.md#suppressing-duplicate-predicted-events) | `@(event, shown)`, except after corrections of hidden state |
| 🟡 | [Bounds on individual command parameters](docs/FEATURES.md#bounds-on-individual-command-parameters) | Check them in the command |

### Multiplayer

| | Feature | In Odin |
|:-:|---|---|
| ✅ | [Prediction and rollback](docs/FEATURES.md#prediction-and-rollback) | The default |
| ✅ | [The confirmed state](docs/FEATURES.md#the-confirmed-state) | `match.rows(m, T, .Verified)` |
| ✅ | [Lag compensation](docs/FEATURES.md#lag-compensation) | `max_rewind`, `sim.View_Time`, `box2d.rewind` |
| ✅ | [Visibility and hidden state](docs/FEATURES.md#visibility-and-hidden-state) | `sim.Visibility`, `sim.create_group`, `sim.restrict` |
| ✅ | [Result and end of a match](docs/FEATURES.md#result-and-end-of-a-match) | `purr:"result"`, `sim.finish_match` |
| ✅ | [Sessions by address](docs/FEATURES.md#sessions-by-address) | `--host`, `--connect`, `match.request` |
| ✅ | [Dedicated server](docs/FEATURES.md#dedicated-server) | `cheetah purr build --server` |
| ✅ | [Network simulation and desync checks](docs/FEATURES.md#network-simulation-and-desync-checks) | `--latency`, `--jitter`, `--loss`, `match.check_desync` |
| ✅ | [Settings](docs/FEATURES.md#settings) | `@(settings)` |
| 🟡 | [Saved data](docs/FEATURES.md#saved-data) | `sim.save`, `sim.load` in `cheetah purr run`, not in your program's match |
| 🟡 | [Smooth corrections and teleports](docs/FEATURES.md#smooth-corrections-and-teleports) | `purr:"position"`, `sim.snap`. How it looks is untested |
| 🟡 | [Predict locally owned entities](docs/FEATURES.md#predict-locally-owned-entities) | `prediction = .Owned`, tested with one player |
| 🟡 | [A world in regions](docs/FEATURES.md#a-world-in-regions) | `shards = true`, tested on one machine |
| 🟡 | [Input delay](docs/FEATURES.md#input-delay) | `prediction = .Delay`, untested in play |
| 🟡 | [Prediction range](docs/FEATURES.md#prediction-range) | `prediction_range`, untested in play |
| 🟡 | [Host migration](docs/FEATURES.md#host-migration) | `host_migration`, untested in play |
| 🟡 | [Relay rooms](docs/FEATURES.md#relay-rooms) | `--join`, `match.request`, untested against a relay |
| 🟡 | [Consensus hosting](docs/FEATURES.md#consensus-hosting) | `--hosting consensus`, untested |

### Packages and tools

| | Feature | In Odin |
|:-:|---|---|
| ✅ | [Desktop platforms](docs/FEATURES.md#desktop-platforms) | Windows x64, macOS on Apple silicon, Linux x64 |
| ✅ | [Box2D](docs/FEATURES.md#box2d) | `cheetah:box2d` |
| ✅ | [Box3D](docs/FEATURES.md#box3d) | `cheetah:box3d` |
| ✅ | [Chunks](docs/FEATURES.md#chunks) | `cheetah:chunks` |
| ✅ | [Corner culling](docs/FEATURES.md#corner-culling) | `cheetah:cornerculling` |
| 🟡 | [Vehicles](docs/FEATURES.md#vehicles) | `cheetah:vehicles`. Pedal input is untested |
| ✅ | [Navigation](docs/FEATURES.md#navigation) | `cheetah:navigation` |
| ✅ | [Geometry](docs/FEATURES.md#geometry) | `cheetah:geometry` |
| ✅ | [Animator](docs/FEATURES.md#animator) | `cheetah:animator` |
| ✅ | [State machines](docs/FEATURES.md#state-machines) | `cheetah:statemachines` |
| ✅ | [Behavior trees](docs/FEATURES.md#behavior-trees) | `cheetah:behaviortrees` |
| ✅ | [Custom Purr packages](docs/FEATURES.md#custom-purr-packages) | `cheetah bind` |
| ✅ | [New rules in a running match](docs/FEATURES.md#new-rules-in-a-running-match) | `cheetah build` while your program runs |
| ✅ | [Console and cheats](docs/FEATURES.md#console-and-cheats) | `match.console`, `@(command, dev)` |
| ✅ | [Time travel](docs/FEATURES.md#time-travel) | `match.keep`, `match.pause`, `match.step`, `match.show` |
| ✅ | [Recordings and replays](docs/FEATURES.md#recordings-and-replays) | `match.save_recording`, `cheetah replay` |
| ✅ | [Checkpoints](docs/FEATURES.md#checkpoints) | `match.save_checkpoint`, `match.load_checkpoint` |
| ✅ | [Profile and schedule](docs/FEATURES.md#profile-and-schedule) | `cheetah purr run --profile`, `cheetah purr schedule` |
| ✅ | [Running without a window](docs/FEATURES.md#running-without-a-window) | `cheetah purr run` |
| 🟡 | [Values to tune in tweak files](docs/FEATURES.md#values-to-tune-in-tweak-files) | Edit the constant and rebuild, or use `match.poke` |
| ❌ | [Cross-package extensions](docs/FEATURES.md#cross-package-extensions) | Not implemented yet |
| ❌ | [Cheetah player camera input](docs/FEATURES.md#cheetah-player-camera-input) | Send your camera's values in an `@(input)` |
| ❌ | [Engine scenes and editors](docs/FEATURES.md#engine-scenes-and-editors) | Out of scope |
| ❌ | [VR, web, phones and consoles](docs/FEATURES.md#vr-web-phones-and-consoles) | Out of scope |
| ❌ | [Accounts, ranked matches and matchmaking](docs/FEATURES.md#accounts-ranked-matches-and-matchmaking) | Out of scope |
| ❌ | [Shared Play](docs/FEATURES.md#shared-play) | Out of scope |

## Limits

Rules are ordinary Odin, but not all of Odin. They have no files, clocks, threads, stored pointers or allocators, because
every machine has to run them alike and go back in time. The build refuses what a match can't have, at its line, and says
what to write instead. [LIMITS.md](docs/LIMITS.md) explains each case.

A few things build and still surprise people:

- [`Player{}` is all zeros](docs/LIMITS.md#expecting-initial-values-from-an-empty-literal), even if `Player` has initial values.
- [Spawns and removals](docs/LIMITS.md#seeing-spawns-and-removals-in-a-query) show in queries from the next tick.
- [Reads outside a list](docs/LIMITS.md#reading-beyond-the-end) and [missing components](docs/LIMITS.md#reading-a-missing-component)
  give zeros.
- [Predicted events](docs/LIMITS.md#handling-predicted-events-once) can come twice, or be taken back. Wait for `.Verified` before
  you do anything that can't be undone.

## What's in the repository

| Path | Purpose |
|---|---|
| [packages/](packages/) | What you import: `cheetah:sim` for rules, `cheetah:match` for your program, and Cheetah's packages, such as `cheetah:box2d` |
| [cheetah](cheetah), [cheetah.cmd](cheetah.cmd), [command/](command/) | The command line, with a launcher for each kind of terminal |
| [build/](build/) | Checks and compiles rules, for the command or for your own build tool |
| [compiler/](compiler/) | Translates Odin rules to Purr, Cheetah's language |

To work on it, see [AGENTS.md](AGENTS.md), [the tests](tests/README.md), [updating Cheetah](tests/README.md#updating-cheetah) and
[editor setup](docs/GUIDE.md#editor-setup). Begin each source file with a comment that says what it's for, and format with
[odinfmt](https://github.com/DanielGavin/ols).

## License

[MIT](LICENSE). See [NOTICE.md](NOTICE.md) for code derived from Cheetah and its license.
