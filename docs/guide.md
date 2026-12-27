# Guide

First you create Coins, a small game, and play it with two players. Then you write a game of your own, in which players
throw rocks: its rules, its view and its tests.

- **Start:** [Install](#install) · [Your first game](#your-first-game) · [How it fits together](#how-it-fits-together)
- **Rules:** [Build the rock game](#build-the-rock-game) · [State and entities](#state-and-entities) ·
  [Systems and queries](#systems-and-queries) · [Change entities](#change-entities) · [Input](#input) ·
  [Commands](#commands) · [Events](#events) · [Tasks](#tasks) · [Scenes and prefabs](#scenes-and-prefabs) ·
  [Lists, maps and text](#lists-maps-and-text) · [Saving, visibility and packages](#saving-visibility-and-packages)
- **Around them:** [The view](#the-view) · [Tests](#tests) · [Live changes and recordings](#live-changes-and-recordings) ·
  [Multiplayer](#multiplayer) · [Share your game](#share-your-game)
- **Look up:** [The `cheetah` command](#the-cheetah-command) · [Editor setup](#editor-setup)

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
itself the first time you use it.

```powershell
$env:Path = "$PWD;$env:Path"
```

Each new terminal needs that line again, unless you add the folder to your `PATH` in Windows' settings.

In Git Bash, run `bash build.sh` here, then `alias cheetah="$PWD/.build/cheetah.exe"`.

## Your first game

```powershell
cheetah new .\coins "Coins"
Set-Location .\coins
cheetah dev
```

Move with WASD or the arrow keys and collect the gold coins. Now change `SPEED :: 6` to `SPEED :: 5` in `sim/game.odin`
and save. The game goes on with the new speed, without a restart.

Close the window, then try these:

```powershell
cheetah test              # Runs the tests in tests/
cheetah run --together 2  # Two players in one match
```

## How it fits together

| Path | What goes there |
|---|---|
| `cheetah.json` | The game's [settings](#settings) |
| `sim/` | The rules. They use `cheetah:sim` |
| `view/` | Drawing, sound and tools. They use `engine:app`, `cheetah:match` and raylib or SDL3 |
| `tests/` | Ordinary Odin `@(test)` procedures. They use `cheetah:match` too |
| `assets/` | Files for the view: `app.asset(a, "atlas.png")` gives the path of one |
| `.build/` | Everything generated. You can delete it, and lose only the keys that you bound in the console |

- A **match** is one session of the game. A **tick** moves its rules one step on.
- The **view** reads the match and draws a frame. To change something, it sends input or a command.
- Every machine runs the same rules. When another player's input isn't there yet, Cheetah guesses it: that's **prediction**.
- When the guess was wrong, Cheetah goes back to that tick and runs the rules again. That's **rollback**, and you write
  nothing for it.

`cheetah` translates `sim/` to Purr, Cheetah's own language, and compiles that. You only edit Odin. The view and the tests
import the rules as `game:sim`: they share the types, and can call helpers that don't touch the match.

[design.md](design.md) says more about how this works.

### Settings

`cheetah.json` marks a game's folder. Each setting has a default, so `{}` is enough:

| Setting | | Default |
|---|---|---|
| `name` | What the program and its files are called: letters, digits, `-` and `_` | The folder's name |
| `title` | What the window says | The `name` |
| `graphics` | What the view draws with: `"raylib"` or `"sdl3"` | `"raylib"` |
| `window` | The window's size at first | `[1280, 720]` |
| `simulation_folder` | The folder with the rules, imported as `game:<folder>` | `"sim"` |
| `engine_folder` | An engine of your own instead of the one here, from the game's folder: `"../engine"`. It has the packages `app` and that of `graphics` | This repository's `engine/` |
| `engine_name` | What the engine is imported as: with `"mine"` it's `mine:app` | `"engine"` |

## Build the rock game

```powershell
cheetah new ..\rocks "Rocks"
Set-Location ..\rocks
```

Everything from here on is one game. To follow along, replace three files:

- `sim/game.odin` gets the code of the rules, from `package game` to `stones`, one block after the other. Only the short
  snippet that imports `gen:commands` isn't part of it.
- `view/view.odin` gets the code in [The view](#the-view).
- `tests/game_test.odin` gets the code in [Tests](#tests).

## State and entities

Everything that the match remembers is in components and singletons. A component belongs to an entity, a singleton exists
once in the match. Rules can't change package variables.

```odin sim
package game

import "cheetah:sim"

@(settings) SETTINGS :: sim.Settings{title = "Rocks", tick_rate = 60, max_players = 4}

@(scene) Main :: struct {}

@(component) Player :: struct {
	at:     [2]f32 `purr:"position"`, // Glides between ticks in the view
	health: i32,
}
@(initial) PLAYER :: Player{health = 100}

@(component) Rock    :: struct { at: [2]f32, size: f32 }
@(component) Stunned :: struct { ticks: i32 }
@(component) Chest   :: struct { gold: i32 }

@(singleton) Match :: struct { round, gold: i32, wave: sim.Task }
@(initial) MATCH :: Match{round = 1}
```

- `@(initial)` names a constant with the initial values of a type. The singleton starts as `MATCH`.
- Entities don't get theirs by themselves: spawn `PLAYER` for 100 health. `Player{}` is all zeros, as in any Odin.
- Fields can be numbers, bools, strings, enums, `bit_set`s, vectors, matrices, structs, fixed arrays, lists, maps, `Maybe`,
  unions, `sim.Entity`, and `sim.Set`, `sim.Grid2`, `sim.Grid3`, `sim.Random` and `sim.Task`. Pointers can't be stored.
- `sim.Ref(Rock)` is an entity that should have a `Rock`. Nothing enforces it: `sim.try_get` tells.
- [`sim.Settings`](../frontend/cheetah/sim/sim.odin) has all of Cheetah's settings.

A tag says more about a field. Several go together with commas: `purr:"min=0,max=10"`.

| Tag | What it does |
|---|---|
| `position`, `rotation` | The view shows it moving smoothly, and eases corrections. Call `sim.snap(entity)` when it jumps |
| `snap` | The view shows the value of the tick. Without it, every `f32` is interpolated |
| `min=0`, `max=10`, `clamp=-1..1` | Limits what players send, in an input or in a struct inside one or inside a command. Not for `u64` and `uint` |
| `absolute`, `once` | How to guess another player's input: keep the last value (aiming), or never repeat it (a press) |
| `required` | Building fails if a prefab leaves this `sim.Entity` empty. What code spawns or loads isn't checked |
| `json=name` | Its name in JSON |
| `result` | This field of a singleton is part of the match's result |

## Systems and queries

A `@(system)` runs every tick. Its parameters say what it needs, and Cheetah works out what can run at the same time.
`walk` runs once for each entity that has a `Player` and isn't `Stunned`.

```odin sim
SPEED :: 5

@(system)
walk :: proc(player: ^Player, controls: Controls, time: sim.Time, _: sim.Without(Stunned)) {
	player.at += controls.move * SPEED * time.dt
}

@(row) Rock_Row :: struct { entity: sim.Entity, rock: Rock }

@(system, after=walk)
push_out :: proc(player: ^Player, rocks: []Rock_Row) {
	for row in rocks {
		away := player.at - row.rock.at
		if sim.length(away) < row.rock.size {
			player.at = row.rock.at + sim.normalize(away) * row.rock.size
		}
	}
}

@(system, after=push_out)
wake :: proc(entity: sim.Self, stunned: ^Stunned) {
	stunned.ticks -= 1
	if stunned.ticks <= 0 do sim.remove(entity, Stunned)
}
```

| Parameter | What you get |
|---|---|
| `player: Player`, `player: ^Player` | A component, to read or to change |
| `match: Match`, `match: ^Match` | A singleton. A system with neither a component nor a filter such as `sim.With` runs once per tick |
| `rocks: []Rock_Row` | All entities that have what the row's fields name. Rows are read-only |
| `_: sim.With(C)`, `_: sim.Without(C)` | Only entities with `C`, or without it. Works in rows too |
| `controls: Controls` | The input of the player who owns the entity |
| `entity: sim.Self` | The entity it runs for |
| `time: sim.Time` | `dt`, `t`, `tick`, `tick_rate` |
| `world: sim.World`, `world: ^sim.World` | Any entity's components, to read or to change |
| `was: sim.Previous(C)`, in a row only | `C` as it was at the start of the tick. For one entity: `sim.get_previous(world, entity, C)` |
| `_: sim.In(Cave)`, `_: sim.Not_In(Cave)` | Only what belongs to a loaded scene `Cave`, or doesn't. `Main` isn't a loaded scene |
| `scale: ^sim.Time_Scale` | The speed of the match, for `sim.set_time_scale` |

**Order.** Say what matters with `after=walk` or `before={walk, wake}`. `stage=Order.Late` uses an enum of yours, whose
values run in order. Otherwise, systems that touch the same data run in the order they're written, file by file. Look at
the result with `cheetah schedule`.

**Big loops.** `for row in sim.indexed(rows)` finds near rows through an index, if the loop starts by skipping what's far
away. `sim.parallel(rows)` uses several threads. Building fails if the result could depend on the order.

**Maths.** Use `sim.sqrt`, `sim.sin`, `sim.normalize` and [the others](../frontend/cheetah/sim/math_generated.odin) instead of
`core:math`. They give the same bits on every machine.

## Change entities

`sim.edit` changes a component of any entity. It goes into the initializer of an `if`.

```odin sim
hurt :: proc(world: ^sim.World, who: sim.Entity, damage: i32) {
	if player, ok := sim.edit(world, who, Player); ok {
		player.health = max(player.health - damage, 0)
		if player.health == 0 do sim.send(Fell{who, player.at})
	}
}

@(row) Player_Row :: struct { entity: sim.Entity, player: Player }

@(system, after=push_out)
rocks_hurt :: proc(world: ^sim.World, players: []Player_Row, rocks: []Rock_Row) {
	for row in players {
		for other in rocks {
			if sim.distance(row.player.at, other.rock.at) > other.rock.size + 0.1 do continue
			if sim.has(world^, row.entity, Stunned) do continue
			hurt(world, row.entity, 10)
			sim.add(row.entity, Stunned{ticks = 30})
			break
		}
	}
}
```

- `sim.spawn(A{}, B{})` gives the new entity. `sim.destroy`, `sim.add` and `sim.remove` change one.
- **These take effect at the end of the tick.** Queries and `sim.has` don't see them before that. Only `sim.exists` of a
  new entity is true at once.
- `body, ok := sim.try_get(world, entity, Body)` also says whether the component is there. `sim.get` gives zeros if not.
- `sim.Transform`, `sim.set_parent` and `sim.local_to_world` are for 3D and for things attached to others.

## Input

Input is for what goes on all the time, such as moving. Each player's machine fills it once per tick in `@(sample)`.

```odin sim
@(input) Controls :: struct { move: [2]f32 `purr:"clamp=-1..1"` }

@(sample)
sample :: proc(controls: ^Controls, devices: sim.Devices) {
	keys := devices.keyboard
	if keys.d.pressed do controls.move.x += 1
	if keys.a.pressed do controls.move.x -= 1
	if keys.s.pressed do controls.move.y += 1
	if keys.w.pressed do controls.move.y -= 1
}

@(sanitize)
sanitize :: proc(controls: ^Controls) {
	if sim.length(controls.move) > 1 do controls.move = sim.normalize(controls.move)
}
```

- `pressed` is true while a key is held, `down` when it just went down.
- `@(sanitize)` corrects what players send, whatever their program does.
- A system gets the input of the entity's owner. The [join handler](#events) sets the `sim.Owner`. An entity without one gets
  the host's input: add `_: sim.With(sim.Owner)` if that matters.
- Missing input of another player is guessed as a repeat of the last one, for 0.15 seconds. Write an
  `@(extrapolate) proc(controls: ^Controls)` for a better guess.
- The view can take part too: `match.set_input(a.m, controls)` sets the values that `sample` starts from.
- A game can have several `@(input)` types, each with its own `@(sample)`.

## Commands

A command is for what happens once and has to arrive, such as buying something.

```odin sim
@(command)
throw_rock :: proc(at: [2]f32, size: f32, player: ^Player, owner: sim.Owner, sender: sim.Sender) {
	if sender != owner.player || size > 2 || size <= 0 do return
	sim.spawn(Rock{at, size})
}
```

The caller sends `at` and `size`. The other parameters come from the match, as in a system. This command takes components,
so it's sent to an entity. `cheetah` generates a typed procedure for it. This is how the view calls it (not part of the rules):

```odin
import "gen:commands"

commands.throw_rock(a.m, me, {3, 4}, 1) // `me` is the entity it's for
```

**Anyone can send any command with any values.** So check them:

- Compare the `sim.Sender`, as above. Or take `_: sim.Owned`: then it only runs for the sender's own entities.
- `_: sim.Sender` says that anyone may send it. Building fails if a command says nothing about its sender.
- Check the values. `size` could be a million.

`@(command, dev)` only exists while you develop. It's for cheats and tools.

## Events

An event tells what happened. The view hears it, and so do `@(on)` procedures in the rules.

```odin sim
@(event) Fell :: struct { who: sim.Entity, at: [2]f32 }

@(on)
fallen :: proc(fell: Fell, world: ^sim.World) {
	if player, ok := sim.edit(world, fell.who, Player); ok {
		player.health = PLAYER.health
		player.at = {}
	}
}

@(on)
begin :: proc(_: sim.Early_Spawned, _: sim.With(Main)) {
	for x in 0 ..< 3 do sim.spawn(Rock{at = {f32(x) * 4 - 4, 6}, size = 1})
}

@(on)
join :: proc(joined: sim.Player_Joined) { sim.spawn(PLAYER, sim.Owner{joined.player}) }

@(row) Owned_Row :: struct { entity: sim.Entity, owner: sim.Owner, _: sim.With(Player) }

@(on)
leave :: proc(left: sim.Player_Left, players: []Owned_Row) {
	for row in players do if row.owner.player == left.player do sim.destroy(row.entity)
}
```

- `sim.send(event)` tells everyone. `sim.send_to(entity, event)` runs the handlers for that entity.
- Cheetah sends `sim.Player_Joined`, `sim.Player_Left`, `sim.Early_Spawned`, `sim.Spawned` and `sim.Destroyed` itself.
- To react to a change, use `@(on, field="health")` with a parameter `change: sim.Changed(Player, i32)`. It has the `old`
  and the new `value`.

## Tasks

A task is a procedure that takes time. It's part of the match, so it's rolled back and saved with it.

```odin sim
@(task)
count_waves :: proc(match: ^Match, first: i32) {
	for wave in first ..= 3 {
		sim.wait_seconds(0.5)
		match.round = wave
	}
}

@(on)
start_waves :: proc(_: sim.Spawned, _: sim.With(Main), match: ^Match) {
	match.wave = sim.start(count_waves, match, i32(1))
}
```

- Wait with `sim.wait_seconds`, `sim.wait_ticks` or `sim.await(task)`.
- `sim.cancel(&match.wave)` ends a task, and `sim.is_running(match.wave)` asks whether it runs.
- A task that takes a component ends with its entity. `sim.cancel_tasks(entity)` ends all of an entity's tasks.
- After a wait, components and singletons have their **new** values. Copy what you want to remember into a local variable.

## Scenes and prefabs

The match starts in `Main`. This command adds a cave with a chest, and a cart with another one.

```odin sim
@(scene) Cave :: struct { depth: i32 }

@(prepare)
dig :: proc(cave: Cave, match: ^Match) { // Runs on a thread of its own
	for i in 0 ..< cave.depth do match.gold += i
}

@(on)
fill_cave :: proc(_: sim.Early_Spawned, _: Cave, match: Match) {
	sim.spawn(Chest{gold = match.gold})
}

@(prefab) Cart :: struct { place: sim.Transform, chest: Chest }
@(initial) CART :: Cart{place = {rotation = 1, scale = {1, 1, 1}}, chest = {gold = 5}}

@(command)
open_cave :: proc(depth: i32, _: sim.Sender) { // Anyone may
	sim.load_scene(Cave{depth = clamp(depth, 1, 10)})
	sim.spawn_prefab(Cart, Rock{size = 0.5})
}
```

- `@(prepare)` is for slow work, such as generating a level. The match waits for it, but the window stays responsive. It
  can fill singletons, spawn and send events. Start tasks in the scene's handler of `sim.Early_Spawned` instead.
- `sim.load_scene` gives an entity that stands for the scene. `sim.unload_scene` takes it away, with everything it spawned.
- `sim.switch_scene` loads a scene in place of the loaded ones. `sim.keep_loaded(entity)` lets an entity outlive its scene.
- A prefab's fields are the components it's spawned with. Other prefabs in it are its children.

**Choose a prefab at run time.** `sim.Prefab(Chest)` holds any prefab with a `Chest`, or none, which is `{}`.

```odin sim
@(singleton) Shop :: struct { next: sim.Prefab(Chest) }

@(system)
sell :: proc(shop: ^Shop) {
	if shop.next == {} do return
	sim.spawn_chosen(shop.next, Rock{size = 0.5})
	shop.next = {}
}

@(command)
order :: proc(what: sim.Prefab(Chest), _: sim.Sender, shop: ^Shop) { shop.next = what }
```

In the rules, `sim.prefab(Cart, Chest)` is such a value. In the view it's `match.prefab(a.m, game.Cart, game.Chest)`.

**Level data** can be a constant table, or a file: `#load("level.bin")`.

```odin sim
Tile_Kind :: enum u8 { Grass, Stone }
@(rodata) LEVEL := [?]struct { at: [2]f32, kind: Tile_Kind }{{{0, 0}, .Grass}, {{1, 0}, .Stone}}

stones :: proc() -> (count: i32) {
	for tile in LEVEL do if tile.kind == .Stone do count += 1
	return
}
```

That's the last block of the rules.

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
- `sim.format("%s has %d", name, gold)`, `sim.split`, `sim.parse_i32` and more are in
  [text.odin](../frontend/cheetah/sim/text.odin), with `sim.write_json(value)` and `sim.read_json(text, Type)` for plain structs, lists,
  sets and maps.
- For random numbers, keep a `random: sim.Random` in a singleton: `sim.next_float(&match.random, -1, 1)`.

## Saving, visibility and packages

- **Saving.** `sim.save("key", bytes)` and `sim.load("key")` keep data on the machine that runs the match. The answer comes
  as a `sim.Loaded` event. In a task, `sim.wait_load("key")` waits for it.
- **Results.** `sim.finish_match()` ends the match. The fields tagged `purr:"result"` are its result. The view can still read
  them then, when `match.status(a.m).state` is `.None`.
- **Secrets.** Give an entity a `sim.Visibility{group}`, and only that group's players receive it. `sim.create_group(sim.only(player))`
  makes a group. `sim.restrict` hides a single component.
- **Packages.** `import "cheetah:box2d"`, and so on: `box3d`, `navigation`, `geometry`, `chunks`, `vehicles`, `statemachines`,
  `behaviortrees`, `cornerculling`, `animator`. For another Purr package, `cheetah bind path\to\package` generates the Odin
  side, and says what it had to leave out.

## The view

The view keeps its own data in `State`. `frame` runs once per drawn frame.

```odin view
package view

import "engine:app"
import "cheetah:match"
import "cheetah:sim"
import "gen:commands"
import game "game:sim"
import rl "vendor:raylib"

State :: struct { falls: i32 }

@(export)
cheetah_view :: proc() -> app.View { return app.view(State, start, frame, stop) }

start :: proc(s: ^State, a: ^app.App) {}
stop  :: proc(s: ^State, a: ^app.App) {}

frame :: proc(s: ^State, a: ^app.App) {
	rl.ClearBackground(rl.DARKGREEN)
	middle := a.size / 2

	for rock in match.rows(a.m, game.Rock) {
		rl.DrawCircleV(middle + rock.at * 40, rock.size * 40, rl.GRAY)
	}

	me := sim.NONE
	for player in match.rows(a.m, game.Player) {
		rl.DrawCircleV(middle + player.at * 40, 14, rl.SKYBLUE if player.mine else rl.ORANGE)
		if player.mine do me = player.entity
	}

	for _ in match.events(a.m, game.Fell, .Verified) do s.falls += 1
	rl.DrawText(rl.TextFormat("falls %d", s.falls), 10, 36, 20, rl.WHITE)
	if state, ok := match.singleton(a.m, game.Match); ok {
		rl.DrawText(rl.TextFormat("round %d", state.round), 10, 10, 20, rl.WHITE)
	}

	if match.mouse_pressed(&a.input, .Left) && me != sim.NONE {
		commands.throw_rock(a.m, me, (a.input.mouse - middle) / 40, 1)
	}
}
```

- `match.rows` gives all entities with a component: its fields, the `entity`, and `mine`, if this machine's player owns it.
- `match.get(a.m, player.entity, sim.Owner)` reads another component of an entity.
- **What you read is predicted**, and can turn out wrong. An event can be heard again, or never have happened. Pass
  `.Verified` for what's certain, a little later: for scores, counts and saves.
- Strings and lists from the match are valid until the next frame. Copy what you keep.
- Ask `a.input` for keys and the mouse instead of raylib. Then scripts and tests can play the game too.
- `raylib.play_sound(a, sound)` of `engine:raylib` plays a sound, unless the game was started with `--mute`.

### With SDL3

raylib is the easy way. With SDL3 you decide what the graphics card does, for your own shaders and thousands of sprites. Begin with
`cheetah new .\rocks --graphics sdl3`, whose view has circles and rectangles, or say it in a game's `cheetah.json`: `"graphics": "sdl3"`.

- `sdl3.of(a)` of `engine:sdl3` has the device, the window and the frame's command buffer. Draw into its `target` with
  `vendor:sdl3`. The program opens the window, reads the devices and shows the frame.
- `engine:sdl3` also has textures, sounds, and drawing many sprites at once. [`sdl3.odin`](../engine/sdl3/sdl3.odin) begins with a
  small view to copy.
- `python engine\sdl3\shaders.py <folder of .hlsl files> <folder in assets>` builds shaders for Direct3D 12 and Vulkan. It needs
  Microsoft's `dxc`; players don't. `sdl3.load_pipeline` loads them. While `cheetah dev` runs, built shaders are loaded again if your view
  does so on `a.assets_changed`, as for all assets.
- `SDL3.dll` is put beside the program, and into the package.

[Arena Survivors](../game-sdl3/README.md) is drawn like this, and [once more with raylib](../game-raylib/README.md).

## Tests

A test can call a helper, or start a match and play it. No window opens.

```odin test
package tests

import "core:testing"
import "cheetah:match"
import "gen:commands"
import game "game:sim"

@(test)
a_helper_alone :: proc(t: ^testing.T) { testing.expect_value(t, game.stones(), 1) }

@(test)
a_rock_is_thrown :: proc(t: ^testing.T) {
	m: match.Match
	if why, ok := match.start(&m, match.FOLDER, {"--seed", "7"}); !ok do testing.fail_now(t, why)
	defer match.stop(&m)

	// Hold D for a second: the player goes to the right
	input: match.Input
	match.key_set(&input, .D, true)
	match.run_ticks(&m, 60, &input)
	players := match.rows(&m, game.Player)
	testing.expect(t, len(players) == 1 && players[0].at.x > 4)

	// There are three rocks at the start
	testing.expect(t, commands.throw_rock(&m, players[0].entity, {-8, -8}, 1))
	match.run_ticks(&m, 10)
	testing.expect_value(t, len(match.rows(&m, game.Rock)), 4)

	round, _ := match.singleton(&m, game.Match)
	match.run_ticks(&m, 60)
	later, _ := match.singleton(&m, game.Match)
	testing.expect(t, later.round > round.round && m.problems == 0)
}

@(test)
a_cave_is_opened :: proc(t: ^testing.T) {
	m: match.Match
	if why, ok := match.start(&m, match.FOLDER); !ok do testing.fail_now(t, why)
	defer match.stop(&m)

	match.run_ticks(&m, 2)
	testing.expect(t, commands.open_cave(&m, 5))
	match.run_ticks(&m, 10)
	gold: i32
	for chest in match.rows(&m, game.Chest) do gold += chest.gold
	testing.expect_value(t, gold, 5 + 10) // The cart's, and 0 + 1 + 2 + 3 + 4 of the cave
}
```

Run `cheetah test`, then `cheetah dev`. Click to throw a rock.

- A program runs one match at a time, so the tests run one after another.

- `match.poke(&m, value, entity)` sets a component, to begin a test in a certain situation.
- `match.save_checkpoint(&m, folder, "boss")` and `match.load_checkpoint` begin one in the middle of a game.
- `match.check_desync(&m)` runs every tick twice from then on. What differs is counted in `m.problems`.
- Call `match.keep(&m, 10)` first to record the match. Then `match.recording(&m)` gives the recording, and
  `match.check_recording(&m, data)` plays it and compares every tick.

## Live changes and recordings

`cheetah dev` rebuilds what you save, while you play. The match goes on with the new rules, and the view keeps the fields of
`State` that still exist. If something doesn't compile, the last working build goes on, and the window shows the error.

**Faster changes.** Windows' antivirus reads each new build before the game can load it. In the arena that's a third of a
second of every change to a rule, and most of the short freeze when it arrives. In a PowerShell that runs as administrator,
you can exclude the folder that has your games in it. Nothing in there is scanned any more, so don't download into it:

```powershell
Add-MpPreference -ExclusionPath 'C:\path\to\my\games'
```

**Console.** The backquote key opens it. `help` lists what it knows, and `entities` what's in the match. It also runs your
commands, if they are marked `@(command, dev)`: with that, `open_cave 5` works in the rock game. Tab completes names, and
`bind F6 open_cave 5` puts a line on a key.

**Time travel.** `match.keep(a.m, 10)` keeps the last ten seconds. Then `match.pause`, `match.step`, `match.show` and
`match.continue_from_here` stop the match and go back in it. Your view can have buttons for them.

**Play without a window.** The first line holds D from frame 30 for 60 frames, clicks, and saves a picture. The second
simulates a bad connection between two players and records both. The third checks that both had the same match.

```powershell
cheetah run --hidden --mute --steady --frames 240 --do "30 hold D 60" --do "120 click 640 300" --shot shot.png
cheetah rules --players 2 --latency 100 --loss 5 --frames 3600 --record-match match.rec
cheetah replay match-1.rec match-2.rec
```

## Multiplayer

The rules say nothing about the network. To try them with it, use `cheetah run --together 2`, or two terminals:

```powershell
cheetah run --host 7777
cheetah run --connect 127.0.0.1:7777
```

While you develop, only your own machine can connect, so Windows' firewall has nothing to ask. Add `--lan` to `run`, `dev`, `rules` or
`server --run` for others. A release or a packaged game that hosts is open to the network.

In your view, start multiplayer with `match.request(a.m, .Open)`, `.Join` with a room code, or `.Connect` with an address and
a port: `match.request(a.m, .Connect, "127.0.0.1", 7777)`.

A dedicated server has no player and no window, and runs many matches. Try it with three terminals:

```powershell
cheetah server --run --udp-only --port 7777  # First terminal
cheetah run --connect 127.0.0.1:7777/0       # Second: starts a match, and prints an address for others
cheetah run --connect 127.0.0.1:7777/1234    # Third: that address, with the number of the match
```

In a view, `match.request(a.m, .Connect, "127.0.0.1/0", 7777)` does what the second line does.

## Share your game

`cheetah package` puts an optimized game into `.build/package/<name>/`, ready to be zipped. Its `licenses` folder has the
licences of this frontend, Cheetah, Odin, raylib or SDL3, and of the packages and `vendor` libraries that you import. For anything
else, such as fonts or music, put the files into a `licenses` folder in your game: they get into `licenses/game`. Look at the result before
you share it.

## The `cheetah` command

`cheetah <command> [game folder] [options]`. Without a folder, it's the game you're in. `cheetah help` lists everything, and
`cheetah run --help-game` the options of a running game.

| Command | What it does |
|---|---|
| `new <folder> [title]` | Creates a game. `--graphics sdl3` draws it with SDL3 instead of raylib |
| `dev` | Runs it, and rebuilds when you save |
| `run` | Builds and runs it. `--release` optimizes, `--together 2` starts two players |
| `check` | Checks everything without running it, also whether the view and tests fit the rules |
| `test [name]` | Runs all tests, or one |
| `build` | Builds it. `--release` makes one optimized program |
| `package` | Builds a folder to share. `-o <folder>` says where |
| `server` | Builds a dedicated server. `--run` starts it, `--linux` builds for Linux |
| `rules --frames 3600` | Runs the rules alone, with simulated players and connections |
| `replay <file> [files]` | Plays a recording and checks every tick. Compares several with each other |
| `profile --frames 6000` | Measures the time each system takes |
| `schedule` | Shows what runs together, and why other systems wait |
| `bind <package>` | Generates Odin declarations for a Purr package |
| `lower` | Writes the translated rules to `.build/purr/game.purr` |
| `native` | Builds the C parts, for when you use plain `odin build` |

Useful options of `run` and `dev`: `--status` prints the connection's numbers, `--record <file>` and `--replay <file>`
record and play, `--desync-check` runs each tick twice and compares.

## Editor setup

Run `cheetah check` once, so that the generated files are there. Then name four collections for Odin's language server (ols) or
plain `odin check`. `cheetah` is the folder `frontend/cheetah` of this repository, `engine` its folder `engine`, `game` your game's folder, and
`gen` its `.build/gen`. With plain `odin check`, also pass `-no-entry-point -integer-division-by-zero:zero -ignore-unknown-attributes`.

[limits.md](limits.md) says what doesn't work, and [coverage.md](coverage.md) what Cheetah has and what's here.
