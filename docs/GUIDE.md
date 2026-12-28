# Guide

Start with the [example](../example/README.md), then build **Coins**, a small multiplayer game with a headless test.
The rest of the guide uses excerpts from the example. See [Limits](LIMITS.md) for unsupported Odin
features and differences between native code and a match.

- **Start** [Install](#install) · [The example](#the-example) · [How it fits together](#how-it-fits-together) ·
  [A game of your own](#a-game-of-your-own)
- **Rules** [State and entities](#state-and-entities) · [Systems and queries](#systems-and-queries) ·
  [Change entities](#change-entities) · [Input](#input) · [Commands](#commands) · [Events](#events) · [Tasks](#tasks) ·
  [Scenes](#scenes) · [Prefabs](#prefabs) · [Lists, maps and text](#lists-maps-and-text) ·
  [Secrets, packages and the end](#secrets-packages-and-the-end)
- **Program** [Your program](#your-program) · [Tests](#tests) · [While you develop](#while-you-develop) ·
  [Multiplayer](#multiplayer) · [Give it to others](#give-it-to-others)
- **Reference** [Your own build tool](#your-own-build-tool) · [The `cheetah` command](#the-cheetah-command) ·
  [Editor setup](#editor-setup)

## Install

Cheetah runs on Windows x64, macOS on Apple silicon and Linux x64.

1. Install [Odin](https://odin-lang.org/docs/install/) dev-2026-12 or newer, and put it on your `PATH`.
   Run `odin version` to check which one your terminal finds. We test with dev-2026-12a, and recommend it over the
   first dev-2026-12, which gets some constants wrong that are computed from the fields of others.
2. Clone this repository and open a terminal in its root folder.
3. Put the repository on your `PATH`, so that `cheetah` works from the folder of any project. This is for the current
   terminal:

   ```powershell
   $env:Path = "$PWD;$env:Path"   # PowerShell
   ```

   ```sh
   export PATH="$PWD:$PATH"       # macOS, Linux and Git Bash
   ```

Odin compiles the `cheetah` command each time that you use it, so it's always as new as its sources.
The first one downloads Cheetah's SDK, about 100 MB, into `.out/sdk` in this repository, and checks it against a known SHA-256.
After a `git pull` that asks for another version, the next one downloads that.

- `cheetah build` uses the engine that comes compiled with the SDK. With `--release`, `--distribution` or a level such as
  `-O0`, Cheetah's compiler compiles it first, which takes some seconds. It's kept in `.out/sdk` too, for all of your projects.
  What you start with `cheetah purr` compiles its own, once for each game and each set of such options.
- To remove everything that was downloaded or built, delete the `.out` folder.
- To use an SDK that you have already, set `CHEETAH_SDK` to its folder, the one with `bin` and `include` in it.
- The download needs `curl`, which Windows, macOS and most Linux distributions include.
- On Linux, raylib's window needs the X11 and OpenGL development packages. On Ubuntu:
  `libx11-dev libxrandr-dev libxinerama-dev libxcursor-dev libxi-dev libgl-dev`.

Use the PowerShell `PATH` command in PowerShell and the `export` command in bash or zsh.
On Windows, built executables have an `.exe` suffix.

## The example

```sh
cheetah build example/rules
cheetah odin run example
```

Move with WASD. Press F1 for controls. In `example/rules/game.odin`, change `SPEED :: 6` and save.
Run `cheetah build example/rules` in a second terminal from the same directory. The running match picks up the new speed.

## How it fits together

- **Rules** are an Odin package that imports `cheetah:sim`. They define the game state and how it changes.
- A **match** is one session of the game. A **tick** advances the simulation by one step.
- **Your program** runs the match with `cheetah:match`. Each frame it supplies input, reads the state and draws it.
  It can also send commands for one-off actions.

With the default networking settings, a guest runs ahead of the server and guesses missing input.
That's **prediction**. If the server's result differs, Cheetah restores an earlier state and runs the ticks
again with the correction. That's **rollback**. Keep drawing, sound and other side effects in your program.

`cheetah build` compiles the rules into a match library. Your program and tests import the rules as ordinary Odin
to share types, constants and helpers. Everything that's built goes to `.out` under the current directory.
See [Design](DESIGN.md) for the compilation and reload process.

## A game of your own

Create a project folder called `coins` anywhere. Run the commands below from that folder.
Create `rules/rules.odin` with the following code. Each player moves with WASD and collects nearby coins.

```odin rules/rules.odin
package rules

import "cheetah:sim"

@(settings)
SETTINGS :: sim.Settings {
	title       = "Coins",
	tick_rate   = 60,
	max_players = 4,
}

@(component)
Player :: struct {
	at:    [2]f32 `purr:"position"`, // Shown moving smoothly between two ticks
	coins: i32,
}

@(component)
Coin :: struct {
	at: [2]f32,
}

@(input)
Controls :: struct {
	move: [2]f32 `purr:"clamp=-1..1"`,
}

@(sample)
sample :: proc(controls: ^Controls, devices: sim.Devices) {
	keys := devices.keyboard
	if keys.d.pressed do controls.move.x += 1
	if keys.a.pressed do controls.move.x -= 1
	if keys.s.pressed do controls.move.y += 1
	if keys.w.pressed do controls.move.y -= 1
}

// Where the match starts
@(scene)
Main :: struct {}

@(on)
begin :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	for n in 1 ..= 5 do sim.spawn(Coin{at = {f32(n) * 2, 0}})
}

@(on)
join :: proc(joined: sim.Player_Joined) {
	sim.spawn(Player{}, sim.Owner{joined.player})
}

SPEED :: 5

@(system)
walk :: proc(player: ^Player, controls: Controls, time: sim.Time) {
	player.at += controls.move * SPEED * time.dt
}

@(row)
Player_Row :: struct {
	entity: sim.Entity,
	player: Player,
}

@(system, after = walk)
collect :: proc(self: sim.Self, coin: Coin, players: []Player_Row, world: ^sim.World) {
	for row in players {
		if sim.distance(row.player.at, coin.at) > 0.5 do continue
		if player, ok := sim.edit(world, row.entity, Player); ok do player.coins += 1
		sim.destroy(self)
		return
	}
}
```

Create `main.odin` in the project root. It uses Odin's bundled raylib package to draw the match.

```odin main.odin
package main

import "cheetah:match"
import "core:fmt"
import "core:os"
import "rules"
import rl "vendor:raylib"

main :: proc() {
	args := os.args[1:]
	if match.stays_here(args) do match.only_this_machine() // Then no firewall asks
	m: match.Match
	if why, ok := match.start(&m, match.FOLDER, args); !ok {
		fmt.eprintln(why)
		os.exit(1)
	}
	defer match.stop(&m)

	rl.SetConfigFlags({.VSYNC_HINT, .WINDOW_ALWAYS_RUN})
	rl.InitWindow(1280, 720, "Coins")
	defer rl.CloseWindow()
	for !rl.WindowShouldClose() {
		free_all(context.temp_allocator)
		input: match.Input
		match.key_set(&input, .W, rl.IsKeyDown(.W))
		match.key_set(&input, .A, rl.IsKeyDown(.A))
		match.key_set(&input, .S, rl.IsKeyDown(.S))
		match.key_set(&input, .D, rl.IsKeyDown(.D))
		match.frame(&m, rl.GetFrameTime(), &input)

		rl.BeginDrawing()
		rl.ClearBackground(rl.DARKGREEN)
		middle := [2]f32{640, 360}
		for coin in match.rows(&m, rules.Coin) {
			rl.DrawCircleV(middle + coin.at * 40, 8, rl.GOLD)
		}
		for player in match.rows(&m, rules.Player) {
			rl.DrawCircleV(middle + player.at * 40, 14, rl.SKYBLUE if player.mine else rl.ORANGE)
			if player.mine do rl.DrawText(rl.TextFormat("%d coins", player.coins), 10, 10, 20, rl.WHITE)
		}
		rl.EndDrawing()
	}
}
```

Create `tests/tests.odin`. This test holds D for one second and checks how many coins the player collected.

```odin tests/tests.odin
package tests

import "../rules"
import "cheetah:match"
import "core:testing"

@(test)
coins_are_collected :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)
	match.only_this_machine()
	m: match.Match
	if why, ok := match.start(&m, match.FOLDER); !ok do testing.fail_now(t, why)
	defer match.stop(&m)

	// Hold D for a second
	input: match.Input
	match.key_set(&input, .D, true)
	match.run_ticks(&m, 60, &input)
	players := match.rows(&m, rules.Player)
	testing.expect_value(t, len(players), 1)
	testing.expect_value(t, players[0].coins, 2)
	testing.expect_value(t, len(match.rows(&m, rules.Coin)), 3)
}
```

Build the rules first. Then run the test and launch the game.

```sh
cheetah build
cheetah odin test tests
cheetah odin run .
```

`cheetah build` takes the folder `rules` if you don't name another. `cheetah odin` is Odin itself, with the flags that a
program with a match in it needs. Rebuild the rules after editing them. Rebuild the program too if the types it reads have changed.

For two players on this computer, build the program and start it in two terminals. It goes to `.out/bin`, under the name of its
folder, here `coins`.

```sh
cheetah odin build .
.out/bin/coins --host 7777
.out/bin/coins --connect 127.0.0.1:7777
```

With `cheetah odin run`, what comes after `--` goes to the program: `cheetah odin run . -- --host 7777`.

## State and entities

An **entity** is an ID with a collection of **components**. Each `@(component)` holds one aspect of an entity,
such as a player's score or a body's velocity. A `@(singleton)` holds state shared across the match,
such as the current round. Rules can't change package variables.

```odin
@(component)
Player :: struct {
	name:   string,
	number: i32, // From 0, in the order they came
	color:  sim.Color,
	score:  i32,
	facing: [2]f32,
	waved:  i32, // The tick
}

// What a component begins with, where the rules spawn this constant. `Player{}` is all zeros, as in any Odin
@(initial)
PLAYER :: Player {
	name   = "somebody",
	facing = {1, 0},
	waved  = -1000,
}
```

- `@(initial)` names a constant with the initial values of a type. A singleton starts as its constant.
- Fields can be numbers, bools, strings, enums, `bit_set`s, vectors, matrices, structs, fixed arrays, lists, maps, `Maybe`,
  unions, `sim.Entity`, and `sim.Set`, `sim.Grid2`, `sim.Grid3`, `sim.Random` and `sim.Task`. Pointers can't be stored.
- `sim.Ref(Arm)` stores an entity ID. Use `sim.try_get` to check that the entity still has an `Arm`.
- [`sim.Settings`](../packages/sim/sim.odin) lists the supported settings. A zero value selects Cheetah's default.

Use `purr` tags to describe fields. Separate multiple tags with commas, as in `purr:"min=0,max=10"`.

| Tag | Effect |
|---|---|
| `position`, `rotation` | Smooth prediction corrections in the view. Call `sim.snap(entity)` for a teleport |
| `snap` | Show the tick value without interpolating between ticks |
| `min=0`, `max=10`, `clamp=-1..1` | Limit incoming values on input fields and plain struct fields in inputs or commands. Excludes `u64` and `uint` |
| `absolute`, `once` | When predicting remote input, keep the last value (aim) or clear it immediately (a button press) |
| `required` | Require an entity reference in a prefab. This check doesn't cover runtime spawns |
| `json=name` | Use `name` as the JSON field name |
| `result` | Include a singleton field in the match result |

## Systems and queries

Cheetah schedules systems based on the data they read and write. By default a system runs every tick.
This one runs for each entity with both `Player` and `box2d.Body`. The pointers let it modify those components.
The two input parameters supply the owner's controls and aim.

```odin
@(system, before = box2d.Physics_Stages.Step)
walk :: proc(player: ^Player, body: ^box2d.Body, controls: Controls, look: Look) {
	body.velocity = controls.move * SPEED
	if way := look.at - body.position; sim.length_sq(way) > 0.01 do player.facing = sim.normalize(way)
}
```

| Parameter | What you get |
|---|---|
| `player: Player`, `player: ^Player` | A component, to read or to change |
| `game: Game`, `game: ^Game` | A singleton. A system with neither a component nor a filter such as `sim.With` runs once per tick |
| `birds: []Bird_Row` | A read-only query over entities matching the components and filters in `@(row) Bird_Row` |
| `_: sim.With(C)`, `_: sim.Without(C)` | Only entities with `C`, or without it. Works in rows too |
| `controls: Controls` | The input of the player who owns the entity |
| `self: sim.Self` | The entity it runs for |
| `time: sim.Time` | `tick` and `tick_rate`, unscaled `dt` and `t`, and scaled `delta` and `now` |
| `world: sim.World`, `world: ^sim.World` | Any entity's components, to read or to change |
| `before: sim.Previous(C)` (row field only) | `C` at the start of the tick. For a specific entity use `sim.get_previous(world, entity, C)` |
| `_: sim.In(Cave)`, `_: sim.Not_In(Cave)` | Only what belongs to the scene `Cave`, or doesn't. For systems, not for rows |
| `screen: sim.View_Time` | The time the player saw, for [lag compensation](../example/rules/range.odin). Set `max_rewind` in the settings |
| `speed: ^sim.Time_Scale` | The speed of the match, for `sim.set_time_scale` |

**Order and timing.** Use `after = walk` or `before = {walk, use}` to specify dependencies.
Use an enum to group systems into ordered stages, as in `stage = Stage.Last`.
`cheetah check rules` writes the result to `.out/schedule.txt`. A system marked `@(system, fixed)` follows scaled game time.
At half speed it runs half as often. See [clock.odin](../example/rules/clock.odin).

**Large queries.** Use `sim.indexed(rows)` when the loop starts by rejecting distant rows.
Use `sim.parallel(rows)` to split work across threads. Cheetah rejects loops with conflicting accesses.
See [flock.odin](../example/rules/flock.odin) for both patterns.

**Math.** Use `sim.sqrt`, `sim.sin`, `sim.normalize` and the [other math functions](../packages/sim/math.odin)
in shared helpers. They use Cheetah's implementation in both the match and native Odin.

## Change entities

Use `sim.edit` in an `if` initializer to change another entity's component. The body runs only if the component exists.

```odin
add_score :: proc(world: ^sim.World, who: sim.Entity, points: i32) {
	if player, ok := sim.edit(world, who, Player); ok do player.score += points
}
```

- `sim.spawn(A{}, B{})` gives the new entity. `sim.destroy`, `sim.add` and `sim.remove` change one.
- **These take effect at the end of the tick.** Queries and `sim.has` don't see them before that. Only `sim.exists` of a
  new entity is true at once.
- `body, ok := sim.try_get(world, entity, Body)` also says whether the component is there. `sim.get` gives zeros if not.
- `sim.Transform`, `sim.set_parent` and `sim.local_to_world` are for 3D and for things attached to others.

## Input

Use input for continuous actions such as movement. A `@(sample)` procedure reads local devices into an input struct.

```odin
@(input)
Controls :: struct {
	move:  [2]f32 `purr:"clamp=-1..1"`,
	fire:  bool,
	use:   bool `purr:"once"`, // Never guessed
	again: bool `purr:"once"`,
}

// What a player sends isn't to be trusted: their program can be another one
@(sanitize)
sanitize :: proc(controls: ^Controls) {
	if sim.length(controls.move) > 1 do controls.move = sim.normalize(controls.move)
}

// How another player's input is guessed for a tick that it isn't there for yet
@(extrapolate)
guess :: proc(controls: ^Controls) {controls.move *= 0.95}
```

- In `@(sample)`, `pressed` means down at any point since the last tick. `down` marks a new press.
  See [game.odin](../example/rules/game.odin).
- A system reads input from the player named by `sim.Owner`. Without an owner it gets the host's input.
  Add `_: sim.With(sim.Owner)` to skip unowned entities.
- Use `@(sanitize)` to enforce constraints such as maximum movement speed.
- By default a guest repeats ordinary remote input for up to 0.15 seconds. Use `@(extrapolate)` to customize
  prediction. The server can keep using the last sample longer. A late press can miss a tick entirely.
- You can define several input types. For values only your program knows, such as the mouse position in
  world coordinates, call `match.set_input(&m, rules.Look{at = …})` before `match.frame`. This value persists until replaced
  and supplies the starting value for `@(sample)`.

## Commands

Use a command for a one-off request that needs reliable delivery, such as buying an item or changing a name.

```odin
@(command)
rename :: proc(name: string, player: ^Player, _: sim.Owned) {
	if clean := sim.trim(name); clean != "" do player.name = sim.substring(clean, 0, 16)
}
```

`cheetah build` generates a typed procedure in `gen:commands`. Import `"gen:commands"` in your program.
Here `m` is a pointer to the match. The caller supplies the target entity and the name.
Cheetah looks up the component and checks ownership.

```odin
			if commands.rename(m, mine.entity, s.name) do s.name = "" // Else it's tried again with the next frame
```

**Validate each request in the rules.** A client can submit values your UI would never offer.

- `_: sim.Owned` restricts the command to the sender's entities. `_: sim.Without(sim.Owned)` excludes them.
- Use `sender: sim.Sender` to check permissions yourself, or `_: sim.Sender` to allow any sender.
  The compiler rejects commands without a sender or ownership declaration.
- If the generated procedure returns `false`, check `m.messages` and `match.refused(m)`
  for the reason. A successful send doesn't guarantee that the rules will accept the action.

Commands on the same ordered channel arrive in order. Select one with `channel = Channel.Talk`.
Use `unordered` when order doesn't matter, `secret` to keep the payload from other guests, and
`dev` for development-only commands.

## Events

Events report what happened. Rules react with `@(on)` handlers. Your program reads events with `match.events`.

```odin
// Somebody pressed E or R at a station. The files of the stations hear it with @(on)
@(event)
Used :: struct {
	by:      sim.Entity,
	player:  sim.Player_Id,
	station: Station,
	again:   bool,
}

@(on)
use_carts :: proc(used: Used, carts: ^Cart_Orders) {
	if used.station != .Carts do return
```

- `sim.send(event)` broadcasts an event. `sim.send_to(entity, event)` targets a single entity.
  Use `@(on, each)` to handle a broadcast once per matching entity.
- Cheetah emits lifecycle events including `sim.Player_Joined`, `sim.Player_Left`, `sim.Early_Spawned`,
  `sim.Spawned` and `sim.Destroyed`.
- To watch a field, use `@(on, field = "health")` with `change: sim.Changed(Target, i32)`.
  Compare `change.old` with `change.value`. See [range.odin](../example/rules/range.odin).

## Tasks

A task is a procedure that takes time. It's part of the match, so it's rolled back and saved with it.

```odin
@(task)
light_show :: proc(lights: ^Lights, rounds: i32) {
	for lights.rounds = 0; lights.rounds < rounds; lights.rounds += 1 {
		for n in i32(0) ..< LAMPS {
			sim.send(Lit{n})
			sim.wait_ticks(5)
		}
		sim.wait_seconds(0.25) // Longer in slow motion. sim.wait_unscaled_seconds isn't
	}
}
```

- `sim.start(light_show, lights, 3)` returns a `sim.Task` handle. Use `sim.is_running(task)` to check its status
  or `sim.cancel(&task)` to stop it.
- `sim.await(task)` suspends the calling task until the other finishes. Read the
  [cancellation and lifetime rules](LIMITS.md#tasks-and-scenes) before waiting.
- After a wait, components and singletons reflect the current tick. Copy any values you need into locals first.

## Scenes

The match starts in `Main`. You can load additional scenes during play. Unloading a scene removes its entities.

```odin
@(scene)
Cave :: struct {
	depth, seed: i32,
}
```

- `sim.load_scene(Cave{depth = 1})` returns the scene entity. Pass it to `sim.unload_scene` to remove the scene.
  `sim.switch_scene` replaces the other loaded scenes. Use `sim.keep_loaded(entity)` to let an entity outlive its scene.
- Handle `sim.Early_Spawned` with a `cave: Cave` parameter to populate the scene.
- Use `@(prepare)` for expensive work such as level generation. It runs on a worker thread while the simulation
  waits and the window keeps updating. It can populate singletons, spawn entities and send events.
  See [cave.odin](../example/rules/cave.odin).

For level data, use a constant table or embed a file with `#load("level.bin")` or `#load("board.json", string)`.

## Prefabs

A prefab's fields are the components it's spawned with. Other prefabs in it are its children.

```odin
@(prefab)
Coal_Cart :: struct {
	place:       sim.Transform,
	cart:        Cart,
	arm:         Arm `purr:"crane=crane"`,
	cargo:       Cargo,
	back, front: Wheel_Part,
	crane:       Crane,
}
```

- `purr:"crane=crane"` connects the `Arm.crane` entity reference to the child prefab named `crane`.
- `sim.spawn_prefab(Coal_Cart, Cargo{name = "gold"})` overrides the prefab's initial `Cargo`.
- To choose at runtime, store `sim.prefab(Coal_Cart, Cargo)` in a `sim.Prefab(Cargo)` and call `sim.spawn_chosen`.
  Any prefab with a `Cargo` component fits. The zero value `{}` means no selection.
  In your program, use `match.prefab(&m, rules.Coal_Cart, rules.Cargo)`.

## Lists, maps and text

- Use Odin operations such as `append`, `ordered_remove`, `pop`, `len`, `in` and `delete_key`.
  The match manages storage. Use `sim.clone(list)` for an independent copy or `p := &list` to share it.
- Pass a whole list or array to a `[]T` parameter with `list[:]`. Pass indices separately for a subrange.
- `sim.sort(&list, less)` keeps equal elements in order. Map iteration follows insertion order.
- Create a grid with `sim.grid2(64, 64, u8)`. Read with `sim.cell(grid, at)` and write with
  `sim.set_cell(&grid, at, value)`. See [collections.odin](../packages/sim/collections.odin).
- Use `sim.char_count`, `sim.char_at` and `sim.substring` to work in Unicode code points.
  [text.odin](../packages/sim/text.odin) also defines `sim.format`, `sim.split` and numeric parsers.
- `sim.write_json(value)` serializes plain structs, lists, sets and maps. `sim.read_json(text, Type)` returns
  a `Maybe(Type)`. See [type restrictions](LIMITS.md#choosing-a-json-shape).
- Store `random: sim.Random` in a singleton and draw values with `sim.next_float(&game.random, -1, 1)`.

## Secrets, packages and the end

- **Visibility.** Create a group with `sim.create_group(sim.only(player))`. Give an entity `sim.Visibility{group}`
  to limit which guests receive it. Use `sim.restrict` to hide one component. The host still has the full state.
  See [cards.odin](../example/rules/cards.odin).
- **Packages.** Import `"cheetah:box2d"` or another SDK binding from [packages/](../packages/).
  For a custom Purr package, supply both paths, for example `cheetah bind ./physics ./bindings/physics`.
  The command reports how many functions it skipped.
- **Results.** `sim.finish_match()` ends the match. Your program can still read singleton fields tagged
  `purr:"result"` when `match.status(&m).state` is `.None`.
- **Saving.** Check the [embedded match limits](LIMITS.md#saving-files-from-embedded-rules) before using `sim.save` or `sim.load`.

## Your program

Your program owns the window, rendering and audio. Run one match per process at a time.

| Call | When to use it |
|---|---|
| `match.start(&m, folder, args)` | Load the rules and start a match. `match.FOLDER` defaults to `.out/match` relative to the working directory. Check the returned error message and success flag |
| `match.frame(&m, seconds, &input, size)` | Once per frame, pass elapsed seconds, device state and window size. Cheetah advances the simulation |
| `match.stop(&m)` | Release the match before starting another or exiting |

Fill `match.Input` from your devices or a test script. See [devices.odin](../example/devices.odin) for a raylib adapter.
After each frame, read the match using the types from your rules.

```odin
	for plate in match.rows(m, rules.Plate) {
		if body, ok := match.get(m, plate.entity, box2d.Body); ok {
```

- `match.rows` returns a component's fields plus `entity`, `place` and `mine`. The last tells you whether
  the local player owns the entity. If a component uses one of those field names, use `match.values` instead.
- `match.get` reads a component by entity ID. `match.singleton` reads shared state. Both return a success flag.
- Reads default to **predicted** state. Use it for immediate feedback. Pass `.Verified` for confirmed state
  or events before doing anything irreversible, such as saving a score.

```odin
	// An event is there twice: as this machine guessed it, at once, and once more when it's certain
	for shot in match.events(m, rules.Shot) do append(&s.sparks, Spark{shot.from, shot.to, 0.15, shot.hit})
	for shot in match.events(m, rules.Shot, .Verified) {
		if shot.hit && shot.self == mine.entity do s.kills += 1
	}
```

- Match rows and their nested data use a match-owned arena that resets each frame. Copy any data you need to keep,
  including strings and lists. Clear Odin's temporary allocator separately with `free_all(context.temp_allocator)`.
- Check `m.messages` for diagnostics and `m.problems` for the error count. Set `m.quiet` to suppress printing.
- For an inspector, use `m.layout` to examine the schema and `match.poke` to edit values.

## Tests

Test pure helpers directly or run a headless match as in [Coins](#a-game-of-your-own).
Build the example rules first with `cheetah build example/rules`. A program has one match at a time, so
`cheetah odin test` runs one test after another. For tests without a match, `-define:ODIN_TEST_THREADS=0` uses every core.

```sh
cheetah odin test example/tests
```

- `match.run_ticks(&m, 60, &input)` advances a local match with the same input without pacing it in real time.
  On a guest, network synchronization determines how far it advances.
- `match.poke(&m, value, entity)` sets up a component. Use `match.save_checkpoint(&m, folder, "boss")` and
  `match.load_checkpoint` to repeat a scenario.
- `match.check_desync(&m)` replays ticks locally on the host. A guest compares its state with the server's.
  Check `m.problems` for differences.
- Call `match.keep(&m, 10)` to enable recording. Retrieve the bytes with `match.recording(&m)`
  and verify the replay with `match.check_recording(&m, data)`.

## While you develop

**Reloading.** Rebuild the rules in the same output folder. The match checks periodically for new builds.
Call `match.take_build(&m)` to request a check for the next frame. Cheetah migrates state to the new types.
If the program reports a type mismatch, rebuild it against the updated rules.

**Console.** In a development build of the example, `match.console(&m, "give 100")` invokes a `dev` command.
Try `help` for available commands and `entities` to list entities. Use `match.ask_console` for completion.

**Time travel.** `match.keep(&m, 10)` keeps ten seconds of history. Use `match.pause`, `match.step` and `match.show`
to inspect it. `match.continue_from_here` discards later ticks. Use `match.save_recording` and `match.replay`
to save and play a recording. See [tools.odin](../example/tools.odin).

**Headless runner.** Cheetah's own runner plays the rules without your program. These commands simulate a poor connection,
replay the host's recording to check each tick, then measure the rules. Runner recordings and
[embedded recordings](LIMITS.md#replaying-with-the-wrong-format-or-changed-rules) use different replay commands.

```sh
cheetah translate example/rules
cheetah purr run .out/purr --players 2 --latency 100 --loss 5 --frames 3600 --record-match .out/two.rec
cheetah purr run .out/purr --replay-match .out/two-1.rec
cheetah purr run .out/purr --release --frames 1200 --profile .out/profile.json --profile-warmup 60
```

`cheetah purr help run` lists its options. With `--host` or `--join`, others on the network can take part, and your system may ask
for firewall access. Set the environment variable `PURR_HIDDEN` to `1` to keep it to this computer. Add `--data-dir <folder>` if your rules save files. Without it they go to a folder in your
user profile, which all games share.

## Multiplayer

Pass connection options to `match.start` through `args`.

| Option | Effect |
|---|---|
| `--host 7777` | Open a match on UDP port 7777 |
| `--connect 127.0.0.1:7777` | Join the local host |
| `--latency 100`, `--jitter 20`, `--loss 5` | Simulate latency and jitter in milliseconds and packet loss in percent |
| `--seed 7` | Set the random seed |

During play, call `match.request(&m, .Open, number = 7777)` or
`match.request(&m, .Connect, "127.0.0.1", 7777)`. Use `.Close` to stop accepting players or `.Leave` to leave.
Check `match.status(&m)` for connection state.

**Local play.** Both examples call `match.only_this_machine()` before starting when `match.stays_here(args)`
returns true. That includes `--host`, so by default only local players can join. To host over a network,
omit that call on the host or set the environment variable `PURR_HIDDEN` to `0` before launching. Your system may ask for
firewall access.

**Dedicated server.** A server can run multiple matches without a local player. The following commands build
and start a server that accepts anonymous players. Add `--linux` to the second to build it for Linux.

```sh
cheetah translate example/rules
cheetah purr build .out/purr --server --embedded-clients --distribution -o .out/server/server
.out/server/server --anonymous --udp-only --port 7777
```

Use `--connect <address>:7777/0` to create a match. On the first client, assign
`status := match.status(&m)` and use `match.text_of(status.room_bytes[:])` to get the address and
match number for other players.

## Give it to others

From the Coins project root, choose a fresh output folder to avoid shipping older development DLLs.

```powershell
cheetah build --distribution -into:.out/ship
cheetah odin build . -into:.out/ship -out:.out/ship/coins.exe -define:CHEETAH_MATCH=match -o:speed -subsystem:windows
```

On macOS and Linux, leave out `.exe` and `-subsystem:windows`. Build on the system that you ship for.

`--distribution` optimizes the rules, omits `dev` declarations and strips local build paths from the rules.
Distribute `coins.exe` and the entire `match` subfolder together. The define changes `match.FOLDER` to `match`.
Launch from the folder containing the executable, or resolve the library path in your program.

Include the applicable licenses for Cheetah, Odin and your other dependencies. See [NOTICE.md](../NOTICE.md).

## Your own build tool

Import [build/](../build/rules.odin) to run the same steps as the command line. The package collects diagnostics in
`r.messages`. Set `r.show` to get each command that it starts. The [settings](../build/compile.odin) passed to `compile` choose development code and optimization. Adjust the import below to point from `tool/` to this repository's `build/` directory.

```odin tool/main.odin
package tool

import "../../build"
import "core:fmt"
import "core:os"

main :: proc() {
	r := build.Rules {
		folder = "rules",
		out    = ".out",
	}
	ok := build.open(&r) && build.translate(&r)
	if ok do ok = build.check_native(&r, "tests") && build.compile(&r, {dev = true}, ".out/match")
	if ok do ok = build.native_objects(&r)
	for m in r.messages do fmt.eprintln(build.message_text(m))
	if !ok do os.exit(1)
	fmt.println("odin build .", build.odin_flags(r), build.program_flags(r))
}
```

| Step | Purpose |
|---|---|
| `open` | Finds this repository, and downloads Cheetah's SDK if it isn't there. Call it first |
| `translate` | Generate Purr and `gen:commands`. Watch `r.packages` and `r.loads` for source and asset changes |
| `check` | Check the generated Purr without compiling a library |
| `check_native` | Check native code for unsupported match access |
| `compile` | Builds the library, and puts it where `match.start` finds it |
| `files_to_place`, `place` | List and install files after calling `compile` without a destination. The list comes with the number that the library gets |
| `library_number`, `names_of` | Get the latest library number in a folder and the name mapping for a library. `m.library_number` is the one that a match runs |
| `native_objects`, `odin_flags`, `program_flags` | What Odin needs to build a program that runs a match |
| `source_folder` | Where `translate` writes the rules in Purr, for your own calls of `purr` (`r.purr`) |
| `bind` | Generate package bindings |

Run `cheetah odin run tool -debug` from the project root. See [build limits](LIMITS.md#building-and-shipping)
for compiler flags.

## The `cheetah` command

`cheetah help` lists the options. Where a command takes `<rules>`, it uses the folder `rules` if you leave it out.

| Command | What it does |
|---|---|
| `translate [<rules>]` | Writes the rules as a Purr game to `.out/purr` |
| `build [<rules>]` | Translates them and builds a match library. `--no-dev` removes development code, `--release` also optimizes, and `--distribution` also strips local paths |
| `check [<rules>] [<package>...]` | Checks rules and optionally their use in native packages. `.out/schedule.txt` then says what runs together, and why other systems wait |
| `odin run\|build\|test <package>` | Runs Odin with the flags that a program with a match needs |
| `purr <command>` | Runs the command line of Cheetah's SDK, with nothing added |
| `replay <file>...` | Verifies embedded recordings tick by tick and compares multiple recordings |
| `bind <package> [<folder>]` | Generates Odin bindings. The output folder is required for custom packages |

**What happens.** The script `cheetah` is one call: `odin run command`, in this repository. The command then prints each program that it starts,
after a `>`, with all that it gives to it. You can run the same yourself. PowerShell wants a `&` before a program in quotes.
Between the calls of `odin` and `purr` it does three things that neither of them can:

1. It translates. `odin check` writes down what each name in the rules stands for, and from that `cheetah` writes `.out/purr`: the
   rules in Purr, a map back to your Odin lines, and `names-<number>.json` with what Odin calls each type. `.out/gen` gets the
   package that sends commands.
2. It makes `.out/native`, Cheetah's own math for your program, with the compiler in the SDK (`purr cc`).
3. It puts the library in `.out/match` after `purr unity` has built it, together with its names, and keeps the last 20. `purr` alone deletes the
   one before, and a match that stood still for two builds, as in a debugger, would never find the newest.

So this makes a match that your program can start, too. What Cheetah's compiler keeps for the next build is beside it then:

```sh
cheetah translate rules
cheetah purr unity .out/purr -o .out/match --dev
cp .out/purr/names-*.json .out/match/
```

**`cheetah odin`** passes everything on to Odin, and fills in what you leave out:

| Option | Without it |
|---|---|
| `-out:<file>` | The program goes to `.out/bin`, under the name of its folder: `example`, or `example-tests` for `example/tests` |
| `-define:CHEETAH_MATCH=<folder>` | The program loads its match from the folder that `cheetah build` writes with the same `-into` |
| `-define:ODIN_TEST_THREADS=<n>` | `test` runs one test after another. `0` uses every core |

**`cheetah build`** without an option builds the rules in little time and takes Cheetah's engine as it comes with the SDK,
optimized. With `-O0` neither is optimized: a match runs about four times slower in the example, and a build after a change
to a component's fields takes half the time.

**For all but `purr`:** `-collection:name=folder` adds an import collection. `-into:folder` puts everything that's made in another
folder than `.out`. Use the same `-into` for the rules and the program.

## Editor setup

Open the repository root in an editor with the [Odin language server](https://github.com/DanielGavin/ols).
Run `cheetah build example/rules` to generate `gen:commands`. The repository includes
[ols.json](../ols.json) for the language server and [odinfmt.json](../odinfmt.json) for formatting.

For your own project, copy `ols.json` and update both collections. Point `cheetah` at this repository's
`packages/` folder and `gen` at your project's `.out/gen`. Replace the example and test paths in
`profiles[].checker_path` with the packages in your project.
