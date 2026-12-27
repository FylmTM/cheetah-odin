# Arena Survivors

One to four players hold out against a growing swarm. Weapons shoot by themselves. You walk, pick up gems and choose upgrades. All of it is Odin.
This one is drawn with raylib. [game-sdl3](../game-sdl3/README.md) has the same rules, drawn with SDL3.

![Two players among bats, slimes and skeletons](arena.png)

In PowerShell, in this folder, once [Odin and Cheetah are installed](../odin-frontend/docs/guide.md#install):

```powershell
..\odin-frontend\cheetah.cmd dev               # Play, and change it while it runs
..\odin-frontend\cheetah.cmd run --release     # As others get it
..\odin-frontend\cheetah.cmd run --together 2  # Two programs in one match
..\odin-frontend\cheetah.cmd test
..\odin-frontend\cheetah.cmd package           # Makes .build\package, a folder to give to others
```

| Key | |
|---|---|
| W A S D, arrows, left stick | Walk |
| 1 2 3 or a click | Choose an upgrade |
| P | The computer plays for you. `--auto` begins that way |
| R | Again, when all have fallen |
| B | Adds a player that the computer plays (the first player) |
| F1 | The editor: time travel, placing enemies and pillars, every entity's fields, the tuning, *Save level*. `--editor` opens it |
| F3, F11, Esc | Numbers, the whole screen, end |
| ` | The console, while developing |

| Folder | |
|---|---|
| `sim/` | The rules: `arena.odin` what there is, `rounds` its beginning and end, `players`, `enemies` with the swarm, `gems`, and `level.odin`, which the editor writes |
| `view/` | What's drawn and heard, the numbers on the screen and the editor |
| `tests/` | Its tests |
| `assets/` | What the view loads |
| `art/` | The Python script that made `assets/`. The game doesn't need it |
| `tests/pictures/` | What the editor's session has to look like, which `odin-frontend/tests/game.sh` compares |

## Beside the arena it was ported from

The rules are the same: `odin-frontend/tests/arena.sh` plays both with the same inputs and compares every tick. Around them these are different:

- The level is `sim/level.odin`, which *Save level* writes, and no `level.purr`. Only the machine that runs the match can save, and only if there
  is a pillar and each is inside the arena. A match given with `--match` is saved into its own game.
- The editor names fields as the Odin source does, `player_speed` and not `playerSpeed`. A gem's size is chosen by its name. A number that its
  field can't hold isn't taken.
- On a dedicated server the first player has the tools that the host has: placing, removing, clearing, adding bots. Fields and the tuning
  belong to the server, which nobody edits.
- `--bench` implies `--fast`, leaves out the first 121 frames and says `match_ms` (once `sim_ms`), `view_ms`, `draw_ms`, `present_ms` and
  `frame_ms`. It has no `host` or `quads`. F3 shows the first four too.
- The flags are what every game here takes: `cheetah run --help-game`.
