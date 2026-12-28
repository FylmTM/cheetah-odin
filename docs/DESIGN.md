# How Cheetah runs Odin rules

Your rules serve two purposes. Cheetah compiles the simulation into a library that runs the match.
Odin compiles the same package into your program and tests so they can use its types, constants and helpers.

## From Odin to a match

```mermaid
flowchart TD
    rules["<b>your rules</b>"]
    native["<b>your program and tests</b>"]
    check["Odin's own compiler<br>checks the rules"]
    frontend["compiler/<br>translates what the match uses"]
    purr["<b>.out/purr/game.purr</b><br>and where each piece came from"]
    cheetah["Cheetah's compiler, purr"]
    library["<b>game-1.dll</b>, .dylib or .so<br>the match"]
    program["<b>the program</b>"]

    rules --> check --> frontend --> purr --> cheetah --> library
    rules -- "types and helpers,<br>as ordinary Odin" --> program
    native --> program
    program -- "input, commands" --> library
    library -- "components, events" --> program
```

The [translator](../compiler/source.odin) starts from declarations such as `@(system)` and follows their calls.
It writes the simulation in Purr, Cheetah's language, to `.out/purr/game.purr`. The [build package](../build/rules.odin)
invokes `purr unity` to compile that file into a library. Despite the command name, this step needs no Unity installation.

## Why translate to Purr?

Cheetah needs to know which components each system reads and writes to schedule the work. Its compiler also
generates code for snapshots, visibility, tasks and migration between builds. Translating to Purr lets Cheetah
handle these jobs while Odin checks the source package. Helpers used only by the native program can use
Odin features outside the [simulation subset](LIMITS.md).

**Odin semantics.** Division, remainder, shifts, conversions and narrow integers have different rules in the two
languages. The translator tracks Odin types, including untyped constants, and emits the operations needed to
preserve their meaning. It rejects constructs such as list copies that would share storage. A source map lets
the build tool report Purr diagnostics at the corresponding Odin lines.

**Package bindings.** An Odin declaration describes the signature. Its `purr` attribute tells the translator how to
emit the call. For example, this procedure can only run in a match.

```odin
@(purr = "{0}.Restart()", simulation)
restart :: proc(machine: ^Machine) {sim.only_in_a_match()}
```

`cheetah bind` generates these declarations from a Purr package and reports omissions.
Math functions also work outside the match. The [C wrappers](../packages/native/native.c) expose Cheetah's
header implementations to Odin so native helpers and tests use the same arithmetic as the simulation.

## How the program reads a match

Your program passes device state and elapsed time to `cheetah:match` each frame. Cheetah returns packets
with entity data and events. The [schema](../packages/match/schema.odin) describes the layout of that data.
When you request an Odin type, the reader checks its fields against the schema and caches the mapping.
It then [copies values by offset](../packages/match/decode.odin). A mismatch produces a diagnostic.

## Reloading rules

1. [The build tool](../build/compile.odin) compares the new library with the latest installed one. If the bytes
   differ, it assigns the next number, for example `game-4.dll` after `game-3.dll`.
2. It installs dependencies and the `names-*.json` mapping from Purr names to Odin names before publishing the DLL.
   A custom tool can call `build.files_to_place` and `build.place` separately to coordinate other updates.
3. A running match checks for the next number and migrates its state when it loads the library.
   Call `match.take_build(&m)` to request a check immediately.
4. The build tool keeps the latest 20 libraries so a paused process can catch up in order. If it misses a
   number, restart the program. A new match loads the highest number available.
