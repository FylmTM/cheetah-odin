# Guide

First you play the example. Then you write a small game of your own: its rules, its program and its test. After that comes
all else that rules can do, with code from [the example](example/README.md).

- **Start:** [Install](#install) · [The example](#the-example) · [How it fits together](#how-it-fits-together) ·
  [A game of your own](#a-game-of-your-own)
- **Rules:** [State and entities](#state-and-entities) · [Systems and queries](#systems-and-queries) ·
  [Change entities](#change-entities) · [Input](#input) · [Commands](#commands) · [Events](#events) · [Tasks](#tasks) ·
  [Scenes](#scenes) · [Prefabs](#prefabs) · [Lists, maps and text](#lists-maps-and-text) ·
  [Secrets, packages and the end](#secrets-packages-and-the-end)
- **Around them:** [Your program](#your-program) · [Tests](#tests) · [While you develop](#while-you-develop) ·
  [Multiplayer](#multiplayer) · [Give it to others](#give-it-to-others)
- **Look up:** [Your own build tool](#your-own-build-tool) · [The `cheetah` command](#the-cheetah-command) ·
  [Editor setup](#editor-setup)

## Install

It runs on Windows only so far. You need Odin dev-2026-12 on your `PATH`, and Cheetah's SDK 0.54.0.

These PowerShell lines put the SDK (about 108 MB) where Cheetah's own installer puts it. If you have Cheetah's Unity,
Godot or web package of that version, it's already there.

```powershell
$zip = "$env:TEMP\purr-windows-x64.zip"
Invoke-WebRequest https://github.com/PurrNet/Cheetah/releases/download/v0.54.0/purr-windows-x64.zip -OutFile $zip
Expand-Archive $zip "$env:LOCALAPPDATA\PurrNet\Cheetah\purr\0.54.0-63979c6d9872"
```

To keep it somewhere else, set `CHEETAH_SDK` to the folder that contains `bin\purr.exe`.

Then add this repository to the `PATH` of this PowerShell session, from its root. The command `cheetah` in it builds
itself the first time you use it. After you update this repository, delete `.build\cheetah.exe`, and it does so again.

```powershell
$env:Path = "$PWD;$env:Path"
```

Each new terminal needs that line again, unless you add the folder to your `PATH` in Windows' settings.

## The example

```powershell
cheetah build example/rules
cheetah odin run example -out:.build/example.exe
```

Walk with WASD and look at the stations: each one shows something else, and says which keys it knows. F1 lists the others.

Now change `SPEED :: 6` in `example/rules/game.odin`, and run the first line again in a second terminal. The game goes on
with the new speed, without a restart.

## How it fits together

| | |
|---|---|
| **Rules** | An Odin package that says what the game is. They use `cheetah:sim`, and know nothing of windows or networks |
| **Match** | One session of the game. A **tick** moves its rules one step on |
| **Your program** | It runs a match with `cheetah:match`, reads it each frame, and draws it with whatever you like. To change something, it sends input or a command |

Every machine runs the same rules. When another player's input isn't there yet, Cheetah guesses it: that's **prediction**.
When the guess was wrong, Cheetah goes back to that tick and runs the rules again. That's **rollback**, and you write nothing
for it.

`cheetah build` makes a library of the rules, which the match runs. Your program and your tests import the same package as
ordinary Odin: they share its types and constants, and can call helpers that don't touch the match.

Everything that's made goes into `.build` in the folder you're in. You can delete it.

[DESIGN.md](DESIGN.md) says more about how this works.

## A game of your own

It has three files. Make a folder for it anywhere, and put this into `rules/rules.odin`:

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

This is `main.odin`, the program. It draws with raylib, which comes with Odin:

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

And `tests/tests.odin` plays it without a window:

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

In that folder:

```powershell
cheetah build rules
cheetah odin test tests -out:.build/tests.exe
cheetah odin run . -out:.build/coins.exe
```

`cheetah odin` is Odin with the flags that such a package needs. Everything after the package is Odin's own.

For a second player, start two copies, each in a terminal of its own:

```powershell
.build\coins.exe --host 7777
.build\coins.exe --connect 127.0.0.1:7777
```

## State and entities

Everything that a match remembers is in components and singletons. A component belongs to an entity, a singleton exists
once in the match. Rules can't change package variables.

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
- `sim.Ref(Arm)` is an entity that should have an `Arm`. Nothing enforces it: `sim.try_get` tells.
- [`sim.Settings`](cheetah/sim/sim.odin) has all of Cheetah's settings.

A tag says more about a field. Several go together with commas: `purr:"min=0,max=10"`.

| Tag | What it does |
|---|---|
| `position`, `rotation` | Your program sees it moving smoothly, and corrections eased. Call `sim.snap(entity)` when it jumps |
| `snap` | Your program sees the value of the tick. Without it, every `f32` is interpolated |
| `min=0`, `max=10`, `clamp=-1..1` | Limits what players send, in an input or in a struct inside one or inside a command. Not for `u64` and `uint` |
| `absolute`, `once` | How to guess another player's input: keep the last value (aiming), or never repeat it (a press) |
| `required` | Building fails if a prefab leaves this `sim.Entity` empty. What code spawns or loads isn't checked |
| `json=name` | Its name in JSON |
| `result` | This field of a singleton is part of the match's result |

## Systems and queries

A `@(system)` runs every tick. Its parameters say what it needs, and Cheetah works out what can run at the same time.
This one runs once for each entity that has a `Player`, a `box2d.Body` and an owner whose input it gets:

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
| `birds: []Bird_Row` | All entities that have what the fields of that `@(row)` struct name. Rows are read-only |
| `_: sim.With(C)`, `_: sim.Without(C)` | Only entities with `C`, or without it. Works in rows too |
| `controls: Controls` | The input of the player who owns the entity |
| `self: sim.Self` | The entity it runs for |
| `time: sim.Time` | `dt`, `t`, `tick`, `tick_rate` |
| `world: sim.World`, `world: ^sim.World` | Any entity's components, to read or to change |
| `before: sim.Previous(C)`, in a row only | `C` as it was at the start of the tick. For one entity: `sim.get_previous(world, entity, C)` |
| `_: sim.In(Cave)`, `_: sim.Not_In(Cave)` | Only what belongs to a loaded scene `Cave`, or doesn't. `Main` isn't a loaded scene |
| `speed: ^sim.Time_Scale` | The speed of the match, for `sim.set_time_scale` |

**Order.** Say what matters with `after = walk` or `before = {walk, use}`. `stage = Stage.Last` uses an enum of yours,
whose values run in order. Otherwise, systems that touch the same data run in the order they're written, file by file. Look
at the result with `cheetah schedule`.

**Big loops.** `for row in sim.indexed(rows)` finds near rows through an index, if the loop starts by skipping what's far
away. `sim.parallel(rows)` uses several threads. Building fails if the result could depend on the order.
[flock.odin](example/rules/flock.odin) has both.

**Maths.** Use `sim.sqrt`, `sim.sin`, `sim.normalize` and [the others](cheetah/sim/math.odin) instead of `core:math`. They
give the same bits on every machine.

## Change entities

`sim.edit` changes a component of any entity. It goes into the initializer of an `if`.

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

Input is for what goes on all the time, such as moving. Each player's machine fills it once per tick in `@(sample)`.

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

- In `sample`, `pressed` is true while a key is held, and `down` when it just went down.
- A system gets the input of the entity's owner: that's its `sim.Owner`. An entity without one gets the host's input. Add
  `_: sim.With(sim.Owner)` if that matters.
- Without `@(extrapolate)`, missing input is guessed as a repeat of the last one, for 0.15 seconds.
- Your program can take part too: `match.set_input(&m, rules.Look{at = …})` sets what only it knows, such as where in the
  world the mouse is.
- A game can have several `@(input)` types, each with its own `@(sample)`.

## Commands

A command is for what happens once and has to arrive, such as buying something.

```odin
@(command)
rename :: proc(name: string, player: ^Player, _: sim.Owned) {
	if clean := sim.trim(name); clean != "" do player.name = sim.substring(clean, 0, 16)
}
```

Whoever calls it sends the `name`. The other parameters come from the match, as in a system. This command takes a component,
so it's sent to an entity. `cheetah` writes a typed procedure for it into the package `gen:commands`, for your program:

```odin
			commands.rename(m, mine.entity, s.name)
```

**Anyone can send any command with any values.** So check them:

- `_: sim.Owned` only lets players send it to their own entities.
- `sender: sim.Sender` says who sent it. `_: sim.Sender` says that anyone may. Building fails if a command says nothing
  about its sender.
- Check the values. A number could be a million.

`@(command, dev)` only exists while you develop. It's for cheats and tools. `@(command, channel = Channel.Talk)` arrives in
order with the others of that channel, `unordered` in any order, and nobody but the match's own machine is sent a `secret` one.

## Events

An event tells what happened. Your program hears it, and so do `@(on)` procedures in the rules.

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

- `sim.send(event)` tells everyone. `sim.send_to(entity, event)` runs the handlers for that entity. With `@(on, each)` a
  handler runs once for every entity that has its components.
- Cheetah sends `sim.Player_Joined`, `sim.Player_Left`, `sim.Early_Spawned`, `sim.Spawned` and `sim.Destroyed` itself.
- `@(on, field = "health")` with a parameter `change: sim.Changed(Target, i32)` hears that a field changed. It has the `old`
  and the new `value`.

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

- `sim.start(light_show, lights, 3)` starts it, and gives a `sim.Task` to keep. `sim.cancel(&task)` ends it,
  `sim.is_running(task)` asks whether it runs, and `sim.await(task)` waits for it in another task.
- **A task ends with its entity:** the one whose component it takes, or that the handler runs for that started it.
- After a wait, components and singletons have their **new** values. Copy what you want to remember into a local variable.

## Scenes

The match starts in `Main`. Other scenes are loaded and unloaded while it goes on, with everything they spawned.

```odin
@(scene)
Cave :: struct {
	depth, seed: i32,
}
```

- `sim.load_scene(Cave{depth = 1})` gives an entity that stands for the scene, for `sim.unload_scene`. `sim.switch_scene`
  loads one in place of all the others. `sim.keep_loaded(entity)` lets an entity outlive its scene.
- `@(on) fill_cave :: proc(_: sim.Early_Spawned, cave: Cave)` spawns what's in it.
- `@(prepare) dig :: proc(cave: Cave, caves: ^Caves)` is for slow work, such as generating a level. It runs on a thread of its
  own. The match waits for it, but your window doesn't. It can fill singletons, spawn and send events.
  [cave.odin](example/rules/cave.odin) has all of these.

**Level data** can be a constant table, or a file: `#load("level.bin")` or `#load("board.json", string)`.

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

- `sim.spawn_prefab(Coal_Cart, Cargo{name = "gold"})` spawns one, here with another `Cargo` than its `@(initial)` constant has.
- **Choose one at run time.** `sim.Prefab(Cargo)` holds any prefab with a `Cargo`, or none, which is `{}`.
  `sim.prefab(Coal_Cart, Cargo)` is such a value, and `sim.spawn_chosen` spawns it. In your program it's
  `match.prefab(&m, rules.Coal_Cart, rules.Cargo)`.

## Lists, maps and text

- Lists and maps work as in Odin, with `append`, `inject_at`, `ordered_remove`, `pop`, `len`, `in` and `delete_key`. You
  don't free anything: the match manages their memory.
- `sim.clone(list)` makes a copy, and `p := &list` lets you work with the same one. Plain `a := b` is refused where both
  would share memory.
- Pass a list to a `[]T` parameter as `list[:]`. Only whole lists can be passed.
- Text is counted in characters, not bytes. Use `sim.char_count`, `sim.char_at` and `sim.substring` instead of `len` and
  indices.
- `sim.sort(&list, less)` keeps equal elements in order.
- A map's keys can be whole numbers, enums, runes, `[2]i32` to `[4]i32`, strings, entities and player IDs. Loops
  visit them in the order they were added, the same on every machine.
- `sim.grid2(64, 64, u8)` makes a grid, for `sim.cell(grid, at)` and `sim.set_cell(&grid, at, value)`.
- `sim.format("%s has %d", name, gold)`, `sim.split`, `sim.parse_i32` and more are in [text.odin](cheetah/sim/text.odin), with
  `sim.write_json(value)` and `sim.read_json(text, Type)` for plain structs, lists, sets and maps.
- For random numbers, keep a `random: sim.Random` in a singleton: `sim.next_float(&game.random, -1, 1)`.

## Secrets, packages and the end

- **Secrets.** Give an entity a `sim.Visibility{group}`, and only that group's players receive it.
  `sim.create_group(sim.only(player))` makes a group. `sim.restrict` hides a single component. What a player isn't sent can't
  be found in their machine's memory either. See [cards.odin](example/rules/cards.odin).
- **Packages.** `import "cheetah:box2d"`, and so on: `box3d`, `navigation`, `geometry`, `chunks`, `vehicles`, `statemachines`,
  `behaviortrees`, `cornerculling`, `animator`. For another Purr package, `cheetah bind path\to\package` generates the Odin
  side, and says what it had to leave out.
- **The end.** `sim.finish_match()` ends the match. The fields tagged `purr:"result"` are its result. Your program can still
  read them then, when `match.status(&m).state` is `.None`.
- **Saving.** Cheetah's `sim.save` and `sim.load` don't work in your program's match yet: [limits](README.md#matches-in-your-program).

## Your program

`cheetah:match` opens no window, plays no sound and draws nothing. It needs three things from your program:

| | |
|---|---|
| `match.start(&m, folder, args)` | Loads the library that `cheetah build` made, and starts a match. `match.FOLDER` is `.build/match`, from the folder the program runs in. `args` are Cheetah's own, such as `--host 7777` |
| `match.frame(&m, seconds, &input, size)` | Once per frame, with how long the last one took and what the devices did. It runs as many ticks as are due |
| `match.stop(&m)` | Ends it. A program can run one match at a time |

A `match.Input` is plain data. Fill it from raylib as [devices.odin](example/devices.odin) does, or from SDL3's events, a script
or a test. After the frame, read the match in the types of the rules:

```odin
	for plate in match.rows(m, rules.Plate) {
		if body, ok := match.get(m, plate.entity, box2d.Body); ok {
```

- `match.rows` gives all entities with a component: its fields, the `entity`, and `mine`, if this machine's player owns it.
  `match.get` reads another component of an entity, and `match.singleton` a singleton.
- **What you read is predicted**, and can turn out wrong. An event can be heard again, or never have happened. Pass
  `.Verified` for what's certain, a little later: for scores, counts and saves.

```odin
	// An event is there twice: as this machine guessed it, at once, and once more when it's certain
	for shot in match.events(m, rules.Shot) do append(&s.sparks, Spark{shot.from, shot.to, 0.15, shot.hit})
	for shot in match.events(m, rules.Shot, .Verified) {
		if shot.hit && shot.self == mine.entity do s.kills += 1
	}
```

- Strings and lists from the match are valid until the next frame. Copy what you keep.
- They're allocated with the temporary allocator: call `free_all(context.temp_allocator)` once per frame.
- `m.messages` has what Cheetah said, and `m.problems` counts faults. They're printed too, unless `m.quiet` is set.

`match.poke(&m, value, entity)` writes a component from outside, for tests and for an editor of your own. `m.layout` describes
every type of the match, so that an inspector can show whatever there is.

## Tests

A test can call a helper, or start a match and play it, as in [a game of your own](#a-game-of-your-own). No window opens.

```powershell
cheetah odin test example/tests -out:.build/example-tests.exe -define:ODIN_TEST_THREADS=1
```

- A program runs one match at a time, so tests that start one run one after the other: `ODIN_TEST_THREADS=1`.
- `match.run_ticks(&m, 60, &input)` runs as many ticks as you say, without waiting.
- `match.poke(&m, value, entity)` sets a component, to begin a test in a certain situation.
- `match.save_checkpoint(&m, folder, "boss")` and `match.load_checkpoint` begin one in the middle of a game.
- `match.check_desync(&m)` runs every tick twice from then on. What differs is counted in `m.problems`.
- Call `match.keep(&m, 10)` first to record the match. Then `match.recording(&m)` gives the recording, and
  `match.check_recording(&m, data)` plays it and compares every tick.

## While you develop

**New rules in a running match.** `cheetah build` puts a new library beside the last one, and the match takes it in its next
frame. If components have changed, Cheetah moves the match to the new types: fields that still exist keep their values.
If your program was built with other types than that, it says so, and has nothing to show until it's built again.

**Faster changes.** Windows' antivirus reads each new library before a match can load it. In a PowerShell that runs as
administrator, you can exclude the folder that has your projects in it. Nothing in there is scanned any more, so don't
download into it:

```powershell
Add-MpPreference -ExclusionPath 'C:\path\to\my\games'
```

**Console.** `match.console(&m, "give 100")` runs a line, and `match.ask_console` completes one. `help` lists what it knows, and
`entities` what's in the match. It also runs your commands, if they are marked `@(command, dev)`.

**Time travel.** `match.keep(&m, 10)` keeps the last ten seconds. Then `match.pause`, `match.step`, `match.show` and
`match.continue_from_here` stop the match and go back in it. `match.save_recording` keeps it in a file, and `match.replay` shows
that. [tools.odin](example/tools.odin) has a console and keys for all of this: about 200 lines to copy.

**Without your program.** Cheetah has a runner of its own, without a window. The first line simulates a bad connection between
two players and records the match. The second plays the recording, and checks that every tick comes out the same. The third
shows where the time goes.

```powershell
cheetah run example/rules --players 2 --latency 100 --loss 5 --frames 3600 --record-match .build/two.rec
cheetah run example/rules --replay-match .build/two-1.rec
cheetah profile example/rules
```

## Multiplayer

The rules say nothing about the network. What your program gives to `match.start` does:

| | |
|---|---|
| `--host 7777` | Others can join, at this port |
| `--connect 127.0.0.1:7777` | Joins one |
| `--latency 100`, `--jitter 20`, `--loss 5` | Simulates a bad connection |
| `--seed 7` | The match's random numbers |

While the match runs, `match.request(&m, .Open, number = 7777)`, `.Close`, `.Leave` and
`match.request(&m, .Connect, "127.0.0.1", 7777)` do the same. `match.status(&m)` says how the connection does.

**The firewall.** A program that hosts takes players from everywhere, so Windows asks the user about it. After
`match.only_this_machine()` it only takes them from this machine, and nobody is asked. `match.stays_here(args)` says whether
that would do.

A dedicated server has no player and no window, and runs many matches:

```powershell
cheetah server example/rules
.build\server\server.exe --anonymous --udp-only --port 7777
```

`--anonymous` lets anyone in. Players start a new match with `--connect <address>:7777/0`. The first one's
`match.status(&m).room_bytes` then has the address by which others join it.

## Give it to others

```powershell
cheetah build rules --distribution
cheetah odin build . -out:.build/coins.exe -o:speed -subsystem:windows
```

`--distribution` optimizes the rules, leaves out what's marked `dev`, and keeps the paths of your machine out of them. Your
program needs `.build\match` at the path that it gives to `match.start`: copy the folder, and give a path beside the program.
Build into an empty folder, with `-into:`, so that no older libraries are in it.

Add the licenses of Cheetah, Odin and what else you use: [NOTICE.md](NOTICE.md) has Cheetah's.

## Your own build tool

The command is a thin layer over the package `build/`, which your own tool can import. It prints nothing, and gives you the
messages with their places:

```odin tool/main.odin
package tool

import "../../build"
import "core:fmt"
import "core:os"

main :: proc() {
	r := build.Rules {
		folder = "rules",
		out    = ".build",
	}
	ok := build.open(&r) && build.translate(&r)
	if ok do ok = build.check_native(&r, "tests") && build.compile(&r, {dev = true}, ".build/match")
	if ok do ok = build.native_objects(&r)
	for m in r.messages do fmt.eprintln(build.message_text(m))
	if !ok do os.exit(1)
	fmt.println("odin build .", build.odin_flags(r), build.program_flags(r))
}
```

| | |
|---|---|
| `open` | Finds Odin, Cheetah's SDK and this repository. Call it first |
| `translate` | Rules to Purr, and the package `gen:commands`. Then `r.packages` and `r.loads` are the folders and files that the rules are made of, to watch for changes |
| `check` | What Cheetah has against the rules, without building them |
| `check_native` | Whether a package of yours only reads the match in ways that work |
| `compile` | Builds the library, and puts it where `match.start` finds it |
| `files_to_place`, `place` | The second half of that, for a tool that has more to swap in at the same moment |
| `library_number`, `names_of` | Which library a match takes next, and whether two have the same types |
| `native_objects`, `odin_flags`, `program_flags` | What Odin needs to build a program that runs a match |
| `run_rules`, `server`, `bind` | What the commands of these names do |

The import is the path to `build/` from your tool, or a collection of yours. `cheetah odin run tool -debug` builds and runs it.
Give it `-debug` or `-o:speed`: at its usual level Odin dev-2026-12 fails on this package.

## The `cheetah` command

`cheetah help` lists the options.

| Command | What it does |
|---|---|
| `check <rules> [<package>...]` | Checks the rules, and that packages which use them fit |
| `build <rules>` | Builds them for `match.start`. `--release` optimizes, `--distribution` is for others |
| `odin <arguments>` | Runs Odin with the flags that a package needs which uses the rules or `cheetah:match` |
| `run <rules>` | Runs the rules alone, with simulated players and connections |
| `profile <rules>` | Measures the time each system takes |
| `server <rules>` | Builds a dedicated server |
| `schedule <rules>` | Shows what runs together, and why other systems wait |
| `replay <file>...` | Plays what `match.save_recording` kept, and checks every tick. Compares several with each other |
| `bind <package> [<folder>]` | Generates Odin declarations for a Purr package |

`-collection:name=folder` adds a collection that your packages import from, and `-into:folder` makes everything there instead
of in `.build`.

## Editor setup

Odin's language server (ols) reads `ols.json` in the folder you open. The one here works as it is, in VS Code with the
extension [Odin Language](https://marketplace.visualstudio.com/items?itemName=DanielGavin.ols), once `cheetah build example/rules`
has made `gen:commands`. It takes the `odin` from your `PATH`. If that's another version, add the path of dev-2026-12's:
`"odin_command": "C:/odin/odin.exe"`.

For a project of your own, copy it and change the two collections: `cheetah` is the folder `cheetah` of this repository, and
`gen` your project's `.build/gen`. `odinfmt.json` says how the code here is formatted.
