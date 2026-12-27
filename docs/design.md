# Design

How it works, and why it's made like this. You don't need it to write a game.

## The way from Odin to a match

Your rules are compiled twice: by Cheetah for the match, and by Odin for the view and the tests.

```mermaid
flowchart TD
    rules["<b>sim/*.odin</b><br>your rules"]
    view["<b>view/, tests/</b><br>your view and tests"]
    check["Odin's own compiler<br>checks everything"]
    frontend["frontend/compiler/<br>translates what the match uses"]
    purr["<b>game.purr</b><br>and where each piece came from"]
    cheetah["Cheetah's compiler, purr"]
    library["<b>game.dll</b><br>the match"]
    program["<b>game.exe</b><br>the window"]

    rules --> check --> frontend --> purr --> cheetah --> library
    rules -- "types and helpers,<br>as ordinary Odin" --> program
    view --> program
    program -- "input, commands" --> library
    library -- "components, events" --> program
```

*Purr* is Cheetah's own language. You never write it. `cheetah lower` shows it to you, in `.build/purr/game.purr`.

## Decisions

**Refuse, don't guess.** Purr has other rules than Odin for `/`, `%`, shifts, narrow integers, conversions and shared lists. The
translation knows Odin's types down to untyped constants and writes Purr that does the same. Where it can't, you get an error at your line.

**Only what the match reaches is translated.** It starts at the procedures with an attribute, such as `@(system)`, and follows their calls.
Helpers that only the view uses can do anything that Odin can.

**The API is a list of declarations.** What `cheetah:sim` and the packages have is written in Odin, with an attribute that says what it's
called in Purr. `cheetah bind` writes such a file from a Purr package, and says what it had to leave out:

```odin
@(purr="{0}.Restart()", simulation)
restart :: proc(machine: ^Machine) { sim.only_in_a_match() }
```

**Math is Cheetah's own C on both sides.** So a helper gives the same bits in a match, in the view and in a test.

**Errors point to Odin.** Each piece of Purr remembers the line it came from. Errors from Cheetah's compiler are moved there too.

**The view's types are checked.** A match describes its data. `cheetah:match` compares your Odin types with that once, field by field, and
then copies by offset. A field that doesn't fit is a message with both sides, not a wrong number.

## Why through Purr's text

Cheetah's own frontends for C#, Godot and Unreal do the same: they write Purr with a map of its lines, and `purr unity` builds it. More
direct ways were looked at with Cheetah 0.54.0 and the arena, whose rules take purr about half a second to build after a change:

| Instead | Why not |
|---|---|
| Purr's syntax tree, or its compiler as a library | Our translation takes 10 to 20 ms, purr's reading and writing of C 25, and starting it 13. The rest is the C compiler and the linker. Purr's insides change with nearly every release, its language hardly |
| Rules compiled by Odin, as `extern system` | Saves up to 0.3 s of a change. But they can't take a query, the `World`, `Self` or input, which each of the arena's systems does. Cheetah can't see what they read either, so what's an error at your line now would be a desync |
| That while developing, and Purr for a release | You would test another game than you ship |
| Our own C, or Cheetah's engine without Purr | Snapshots, deltas, visibility, tasks and migration are what purr generates |
| purr without `-O0`, for its precompiled header and engine | A change takes three times as long, as the rule is optimized together with all the code around it |

A single procedure can be native: a Purr package with an `extern` function, and an ordinary one around it for `cheetah bind`, which skips the
`extern` itself. That worked in a test on Windows. `cheetah dev` doesn't build such a package's library.

## Changing a running game

`cheetah dev` builds what you save and swaps it in.

- **New rules:** Cheetah moves the running match to the new types.
- **A new view:** `engine:carry` walks through the old and the new `State` together and copies fields by name.
- **A build that fails or is killed:** the last whole one stays. Libraries are numbered and never written over, and a journal says which
  files belong together, so the next build can finish or drop them.
- **A game that stands still,** as in a debugger: Cheetah goes from its build to the next number and stops at a gap, so the last 20 builds stay.

A changed rule is in the arena after about 0.9 s, 0.65 of it purr. A changed view takes less, and is built beside the rules. If Windows'
antivirus reads the folder, it's 1.2 s: it looks at each new library before anyone can open it.

## Where things are

| Folder | |
|---|---|
| `frontend/cheetah/` | Imported as `cheetah:`. `sim` for rules, `match` to run a match in any program, and Cheetah's packages |
| `frontend/compiler/` | Odin to Purr. `source` and `program` read packages, `types`, `values` and `exact` know Odin's types and constants, the others write Purr |
| `frontend/native/` | Builds Cheetah's C for math, random numbers and text into native programs |
| `frontend/tools/` | `gen_math` writes `cheetah/sim/math_generated.odin`. `bound.sh` compiles every procedure of the packages |
| `engine/` | Imported as `engine:`. `app` has the frame, the console and reloading, `carry` takes a view's state to the next build, `raylib` and `sdl3` open the window and draw. `sdl3/shaders.py` builds shaders |
| `tool/cli/` | The `cheetah` command. `flags.txt` beside it is how Odin builds it |
| `tool/template/` | What `cheetah new` copies: `game`, and the view of `raylib` or `sdl3` |
| `tests/` | [The tests](../tests/README.md) |

`frontend/` uses neither of the others, `engine/` uses only `cheetah:match`, and `tool/` uses both. So a program of another kind can run a match
with `cheetah:match` alone.

**Another graphics library** is a package in `engine/` with an `app.Window`, a line in `tool/cli/engines.odin`, and a folder in
`tool/template/`.
