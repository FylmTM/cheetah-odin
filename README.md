# Cheetah in Odin

> [!WARNING]
> **This is vibe-coded experimental slop, for now.** AI agents wrote all of it: the code, the tests, and this warning. Expect rough
> edges. Nobody promises support, stability, or that it still builds tomorrow.
>
> - **Unofficial.** Not made or endorsed by PurrNet, who make [Cheetah](https://github.com/PurrNet/Cheetah).
> - **Windows only**, tested on one machine, with Odin dev-2026-12 and Cheetah 0.54.0.

Write multiplayer games in [Odin](https://odin-lang.org). Your rules are ordinary Odin code. Cheetah runs them as a match, with prediction
and rollback, so no rule has to know about the network.

![Arena Survivors, the game in this repository, drawn with SDL3](game-sdl3/arena.png)

```odin
@(component) Player :: struct {
	at:    [2]f32 `purr:"position"`,
	coins: i32,
}

@(input) Controls :: struct { move: [2]f32 }

@(system)
move :: proc(time: sim.Time, controls: Controls, player: ^Player) {
	player.at = sim.clamp(player.at + controls.move * SPEED * time.dt, -FIELD, FIELD)
}
```

That's from the small game that `cheetah new` gives you. Change `SPEED` while it runs, save, and the running match has it.

## Start

1. [Install](docs/guide.md#install) Odin and Cheetah's SDK.
2. Play the arena, in PowerShell:
   ```powershell
   cd game-sdl3
   ..\cheetah.cmd dev
   ```
3. [Make your own game](docs/guide.md#your-first-game).

## What's here

| | |
|---|---|
| [Guide](docs/guide.md) | How to write a game |
| [Coverage](docs/coverage.md) | Which of Cheetah's features work from Odin |
| [Limits](docs/limits.md) | What doesn't work, and what to do instead |
| [Design](docs/design.md) | How it works, and where things are |
| `cheetah.cmd` | The `cheetah` command. It builds itself the first time |
| `frontend/` | The translation from Odin to Cheetah's language, and the packages for rules: `cheetah:sim`, `cheetah:match`, `cheetah:box2d` … |
| `engine/` | The program around a match: its window, live changes, and drawing with raylib or SDL3. Imported as `engine:app` … |
| `tool/` | The sources of the command, and what `cheetah new` copies |
| [`tests/`](tests/README.md) | The tests of all of it |
| [`game-raylib/`](game-raylib/README.md) | Arena Survivors, a co-op game for one to four players, drawn with raylib |
| [`game-sdl3/`](game-sdl3/README.md) | The same game drawn with SDL3 on the graphics card, with lights |

## License

[MIT](LICENSE). Some files are from Cheetah or made after its code: [NOTICE.md](NOTICE.md) lists them, with its license.
