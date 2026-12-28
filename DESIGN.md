# Design

How it works, and why it's made like this. You don't need it to write rules.

## The way from Odin to a match

Your rules are compiled twice: by Cheetah for the match, and by Odin for your program and its tests.

```mermaid
flowchart TD
    rules["<b>your rules</b>"]
    native["<b>your program and tests</b>"]
    check["Odin's own compiler<br>checks everything"]
    frontend["compiler/<br>translates what the match uses"]
    purr["<b>.build/purr/game.purr</b><br>and where each piece came from"]
    cheetah["Cheetah's compiler, purr"]
    library["<b>game-1.dll</b><br>the match"]
    program["<b>the program</b>"]

    rules --> check --> frontend --> purr --> cheetah --> library
    rules -- "types and helpers,<br>as ordinary Odin" --> program
    native --> program
    program -- "input, commands" --> library
    library -- "components, events" --> program
```

*Purr* is Cheetah's own language. You never write it, but you can read it in `.build/purr/game.purr`.

## Decisions

**Refuse, don't guess.** Purr has other rules than Odin for `/`, `%`, shifts, narrow integers, conversions and shared lists. The
translation knows Odin's types down to untyped constants and writes Purr that does the same. Where it can't, you get an error at your line.

**Only what the match reaches is translated.** It starts at the procedures with an attribute, such as `@(system)`, and follows their calls.
Helpers that only your program uses can do anything that Odin can.

**The API is a list of declarations.** What `cheetah:sim` and the packages have is written in Odin, with an attribute that says what it's
called in Purr. `cheetah bind` writes such a file from a Purr package, and says what it had to leave out:

```odin
@(purr = "{0}.Restart()", simulation)
restart :: proc(machine: ^Machine) {sim.only_in_a_match()}
```

**Maths is Cheetah's own C on both sides.** So a helper gives the same bits in a match, in your program and in a test. In
Cheetah these functions only exist inside of C headers, where nothing can link with them. That's what the C files in
`cheetah/native` are for: each function there has a name that Odin can call, and Cheetah's own code behind it.

**Nothing is assumed about your program.** `cheetah:match` takes the devices as plain data and gives plain data back. It opens
no window, starts no thread, and knows no graphics library.

**Errors point to Odin.** Each piece of Purr remembers the line it came from. Errors from Cheetah's compiler are moved there too.

**Your program's types are checked.** A match describes its data. `cheetah:match` compares your Odin types with that once, field by field, and
then copies by offset. A field that doesn't fit is a message with both sides, not a wrong number.

## Why through Purr's text

Cheetah's own frontends for C#, Godot and Unreal do the same: they write Purr with a map of its lines, and `purr unity` builds it. More
direct ways were looked at with Cheetah 0.54.0 and a game whose rules take purr about half a second to build after a change:

| Instead | Why not |
|---|---|
| Purr's syntax tree, or its compiler as a library | Our translation takes 10 to 20 ms, purr's reading and writing of C 25, and starting it 13. The rest is the C compiler and the linker. Purr's insides change with nearly every release, its language hardly |
| Rules compiled by Odin, as `extern system` | Saves up to 0.3 s of a change. But they can't take a query, the `World`, `Self` or input, which each system of that game does. Cheetah can't see what they read either, so what's an error at your line now would be a desync |
| That while developing, and Purr for a release | You would test another game than you ship |
| Our own C, or Cheetah's engine without Purr | Snapshots, deltas, visibility, tasks and migration are what purr generates |
| purr without `-O0`, for its precompiled header and engine | A change takes three times as long, as the rule is optimized together with all the code around it |

A single procedure can be native: a Purr package with an `extern` function, and an ordinary one around it for `cheetah bind`, which skips the
`extern` itself. That worked in a test on Windows. You build such a package's library yourself.

## New rules in a running match

- **A match looks for the next number.** Libraries are called `game-1.dll`, `game-2.dll` and so on, and are never written
  over. The match that runs `game-3.dll` takes `game-4.dll` once it's there, and Cheetah moves its data to the new types.
- **A library comes last.** What it needs is put there before it, each file whole or not at all. So a build that's killed
  leaves the last whole one, and the next build goes on from there. The same rules again make no new library.
- **A program that stands still,** as in a debugger, goes from its build to the next number later, and stops at a gap. So the
  last 20 builds stay.
- **Names go beside it.** `names-*.json` says what the types and fields in a library are called in Odin. A library knows
  which of these files is its own.

A tool that also builds the program anew can hold a library back until the rest is ready: `build.files_to_place` says what
goes where in which order, and `build.place` does it.

## Where things are

| Folder | |
|---|---|
| `cheetah/` | Imported as `cheetah:`. `sim` for rules, `match` to run a match, `native` for Cheetah's C, and Cheetah's packages, as `cheetah bind` writes them |
| `compiler/` | Odin to Purr. [`source.odin`](compiler/source.odin) begins with what each file does |
| `build/` | The steps from rules to a library, as procedures. It prints nothing. [`rules.odin`](build/rules.odin) begins with how to use it |
| `command/` | The `cheetah` command: arguments in, messages out |
| `example/` | [Everything there is, used once](example/README.md) |
| `tests/` | [The tests](tests/README.md) |

`cheetah/` uses none of the others. `compiler/` uses none either, `build/` uses both, and `command/` uses `build/`.
