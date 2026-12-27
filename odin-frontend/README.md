# The Odin frontend

This folder has all it takes to write a [Cheetah](https://github.com/PurrNet/Cheetah) game in Odin: the `cheetah` command, the packages that
games import, and the translation from Odin to Purr, Cheetah's own language.

```powershell
cheetah new C:\games\coins "Coins"
cd C:\games\coins
cheetah dev
```

`cheetah.cmd` in this folder is the command, and builds itself the first time. The [guide](docs/guide.md#install) says what to install.

- **[Guide](docs/guide.md)**: how to write a game
- **[Coverage](docs/coverage.md)**: which of Cheetah's features work
- **[Limits](docs/limits.md)**: what doesn't, and what to do instead
- **[Design](docs/design.md)**: how it's made
- **Arena Survivors**: a whole game made with it, drawn with [raylib](../game-raylib/README.md) and with [SDL3](../game-sdl3/README.md)

## Tests

In Git Bash, with Python 3 and clang on the PATH:

```
bash tests/all.sh            # builds the command and runs everything, some minutes
bash tests/all.sh --long     # and the arena without optimization
```

Logs are in `.build/logs`. Each test also runs by itself, such as `bash tests/net.sh`, once `bash dev-build.sh` has built the command.

| Test | What it shows |
|---|---|
| `language` | Odin code gives the same 2349 lines of results in a match and as ordinary Odin |
| `roles` | Systems, events, tasks, scenes, prefabs, saved data: what a match says, line by line |
| `kinds` | Every kind of value, commands, input, time travel, checkpoints, wrong types |
| `more` | JSON, several inputs, the console, results, preparation |
| `refused` | What a match can't do is an error at its line, with the expected text |
| `loops` | 43 loops that change what they go through do what Odin does, or stop where Odin would read freed memory |
| `maths` | All 431 math functions give the same bits natively and in a match |
| `packages` | Cheetah's packages. Games of cars, animators, scenes and regions give the same numbers in Purr and in Odin |
| `carry` | A view's state goes from one build's types to another's |
| `dev` | A game changes while it runs |
| `cli` | The command as a newcomer uses it, each setting, a package of somebody else, a dedicated server with two players |
| `host` | Builds that are cut off or run at once, strange names, packages, recordings |
| `net` | Several programs over a bad network record the same match, and nobody is sent another's secrets |
| `arena` | The arena's rules play the same as the original in Purr: eight matches of 10,000 ticks, tick by tick. Eleven deliberate mistakes are each noticed |
| `raylib` | The raylib arena's own tests, a session in its editor compared with pictures, two programs in one match, its package |
| `sdl3` | The same for the SDL3 arena. Its view, sprites and shaders change while it runs, and Direct3D 12 and Vulkan draw the same picture |
| `guide` | The code in the guide builds and passes its tests, and the docs' links and counts are right |
| `small` | A small game runs without a window |

`kinds`, `more` and `small` are games in `tests/games`, without a script of their own: `.build/cheetah.exe test tests/games/kinds`.

After a change of Cheetah's version: `cheetah bind <package>` writes the packages' declarations again, and `bash tools/bound.sh` compiles each
of their procedures once.
