# The example

Explore eleven stations and a meadow in a raylib program. Each station has its own rules file and a test you can run without a window.

Follow the [installation instructions](../GUIDE.md#install), then run these commands from the repository root.

```powershell
cheetah build example/rules
cheetah odin run example -out:.build/example.exe
```

Move with **WASD**. Press **Z** for an overview and **F1** for controls. Follow the signs at each station.
Try **F2** to pause, **F3** and **F4** to step through ticks, then **F5** to resume from the displayed tick.

For two players on this computer, run one command per terminal from the repository root.

```powershell
.build\example.exe --host 7777 --name Ada
.build\example.exe --connect 127.0.0.1:7777 --name Grace
```

For a short run without a visible window, use `.build\example.exe --hidden --frames 60`.
The program refuses a number it can't read.

## The rules

| File | What to look for |
|---|---|
| [game.odin](rules/game.odin) | Settings, players, input, commands and match results |
| [range.odin](rules/range.odin) | Raycasts, lag compensation, events, components that come and go |
| [crates.odin](rules/crates.odin) | Box2D physics, sensors and proximity checks |
| [lights.odin](rules/lights.odin) | Tasks that wait for time to pass or for another task to finish |
| [cave.odin](rules/cave.odin) | Loading scenes and preparing them on a worker thread |
| [carts.odin](rules/carts.odin) | Prefabs, parents and children, choosing a prefab at run time |
| [paint.odin](rules/paint.odin) | Grids, parallel loops and [save requests](../README.md#matches-in-your-program). They work in `cheetah run` alone, so in this program **R** stays at “asked for it” |
| [board.odin](rules/board.odin) | Text, lists, maps, sets, JSON, command channels |
| [cards.odin](rules/cards.odin) | Visibility groups and secret commands |
| [clock.odin](rules/clock.odin) | Slow motion, fixed steps and values at the start of a tick |
| [flock.odin](rules/flock.odin) | Indexed searches for nearby entities and parallel updates |
| [guard.odin](rules/guard.odin) | Navigation, sight, a state machine and a behavior tree |
| [meadow.odin](rules/meadow.odin) | Generating chunks as players approach |

## The program

| File | Responsibility |
|---|---|
| [main.odin](main.odin) | Starts the match and runs the frame loop |
| [devices.odin](devices.odin) | Converts raylib keyboard, mouse and gamepad state into `match.Input` |
| [draw.odin](draw.odin) | Reads the match and draws it |
| [tools.odin](tools.odin) | Implements the console, time travel, recordings and checkpoints |

## The tests

[tests.odin](tests/tests.odin) exercises the stations without a window. Run these tests serially because a process can run only one match at a time.

```powershell
cheetah odin test example/tests -out:.build/example-tests.exe -define:ODIN_TEST_THREADS=1
```
