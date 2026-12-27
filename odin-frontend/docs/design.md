# Design

How the frontend works, and why it's made like this. You don't need it to write a game.

## The way from Odin to a match

Your rules are compiled twice: by Cheetah for the match, and by Odin for the view and the tests.

```mermaid
flowchart TD
    rules["<b>sim/*.odin</b><br>your rules"]
    view["<b>view/, tests/</b><br>your view and tests"]
    check["Odin's own compiler<br>checks everything"]
    frontend["compiler/<br>translates what the match uses"]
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

## Changing a running game

`cheetah dev` builds what you save and swaps it in.

- **New rules:** Cheetah moves the running match to the new types.
- **A new view:** `cheetah:carry` walks through the old and the new `State` together and copies fields by name.
- **A build that fails or is killed:** the last whole one stays. Libraries are numbered and never written over, and a journal says which
  files belong together, so the next build can finish or drop them.

## Where things are

| Folder | |
|---|---|
| `cheetah/` | What games import: `sim` for rules, `match` to run a match, `app` for the frame, `raylib` and `sdl3` for the window, `carry` for live changes, and Cheetah's packages |
| `compiler/` | Odin to Purr. `source` and `program` read packages, `types`, `values` and `exact` know Odin's types and constants, the others write Purr |
| `cli/` | The `cheetah` command |
| `native/` | Builds Cheetah's C for math, random numbers and text into native programs |
| `template/` | What `cheetah new` copies |
| `tests/` | [The tests](../README.md#tests) |
| `tools/` | `shaders.py` builds shaders for SDL3. `gen_math` writes `cheetah/sim/math_generated.odin`. `bound.sh` compiles every procedure of the packages |
