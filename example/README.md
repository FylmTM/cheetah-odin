# The example

A floor with a station for each thing that Cheetah can do. It's no game that you could win: it's there to show how each
part is written, and to have it tested.

From the root of this repository:

```powershell
cheetah build example/rules
cheetah odin run example -out:.build/example.exe
```

Walk with WASD, and use a station with E or R. F1 lists all keys. For two players, in two terminals:

```powershell
.build\example.exe --host 7777 --name Ada
.build\example.exe --connect 127.0.0.1:7777 --name Grace
```

## The rules

| | |
|---|---|
| [game.odin](rules/game.odin) | What the stations share: settings, players, input, commands, the end of a match |
| [range.odin](rules/range.odin) | Shooting: rays, lag compensation, events, components that come and go |
| [crates.odin](rules/crates.odin) | Physics with Box2D, sensors, finding what's near |
| [lights.odin](rules/lights.odin) | Tasks that wait, for each other too |
| [cave.odin](rules/cave.odin) | Scenes, and preparing one on another thread |
| [carts.odin](rules/carts.odin) | Prefabs, parents and children, choosing a prefab at run time |
| [paint.odin](rules/paint.odin) | Grids, loops on several threads, saved files |
| [board.odin](rules/board.odin) | Text, lists, maps, sets, JSON, command channels |
| [cards.odin](rules/cards.odin) | Secrets: who's sent what |
| [clock.odin](rules/clock.odin) | Slow motion, fixed steps, the tick before |
| [flock.odin](rules/flock.odin) | Many entities: finding near ones by an index, several threads |
| [guard.odin](rules/guard.odin) | Navigation, sight, a state machine and a behavior tree |
| [meadow.odin](rules/meadow.odin) | A world in chunks, which are made as somebody comes near |

## The program

| | |
|---|---|
| [main.odin](main.odin) | The window, the match, and what's between them |
| [devices.odin](devices.odin) | What raylib knows of keyboard, mouse and gamepad, as Cheetah wants it |
| [draw.odin](draw.odin) | Reads the match and draws it |
| [tools.odin](tools.odin) | A console, time travel, recordings and checkpoints, to copy into your own project |

## The tests

[tests.odin](tests/tests.odin) plays each station without a window:

```powershell
cheetah odin test example/tests -out:.build/example-tests.exe -define:ODIN_TEST_THREADS=1
```
