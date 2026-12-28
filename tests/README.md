# Tests

[Install Odin and the SDK](../GUIDE.md#install). Run the suite from the repository root in PowerShell.

```powershell
.\cheetah.cmd odin test tests -debug -out:.build/tests.exe
```

To select tests, append `"-define:ODIN_TEST_NAMES=tests.net,tests.kinds"`. To limit concurrency, append
`-define:ODIN_TEST_THREADS=4`. For example, to check just the documentation, run

```powershell
.\cheetah.cmd odin test tests -debug -out:.build/tests.exe -define:ODIN_TEST_NAMES=tests.docs
```

Most tests build fixtures under `games/`. Look in each fixture's `.build` folder for generated code and binaries.

| Test | What it shows |
|---|---|
| `language` | Compares output from native Odin and the same code in a match |
| `maths` | Compares math results bit for bit between native Odin and a match |
| `loops` | Checks loops that mutate collections against native output or an expected runtime error |
| `roles` | Checks expected output for systems, events, tasks, scenes, prefabs and saved data |
| `refused` | Checks diagnostics from the translator and Cheetah's compiler against marked lines |
| `misread` | Checks diagnostics for invalid match access from native Odin |
| `kinds` | Exercises data conversion, commands, input, time travel, checkpoints and type mismatches |
| `recordings` | Reads whole and truncated recordings byte by byte |
| `more` | Tests JSON, multiple input types, console commands, results and scene preparation, including an optimized build |
| `packages` | Compares output from Cheetah packages with expected values |
| `cars`, `animated`, `scenes`, `regions` | Compare numeric output from equivalent Purr and Odin games |
| `bound` | Regenerates SDK bindings for comparison and compiles calls to the bound procedures |
| `own_package` | Generates and uses bindings for a custom Purr package |
| `net` | Checks prediction, rollback and recordings across three local processes with simulated network delays |
| `secrets` | Checks which players receive hidden state as players join and leave |
| `dedicated` | Creates a match on a dedicated server and joins a second player by match number |
| `command` | Exercises the command line and checks error messages |
| `settings` | Checks the Purr generated for each setting |
| `updated` | Builds the command with both launchers and lets it rebuild itself after a source change |
| `options` | Checks which build options keep `dev` declarations |
| `places` | Checks how a build installs its files: the library comes last, and unchanged files stay as they are |
| `letters` | Tests Unicode paths and reloading after several builds |
| `many_files` | Builds a package with more filenames than fit on one command line |
| `example` | Checks API coverage in the [example](../example/README.md), runs its tests and launches it hidden |
| `docs` | Checks local links, versions, test names and example excerpts. Builds the guide's game, runs its test and runs its build tool |
| `sources_in_order` | Checks that each source file says what it's for and that packages import only what they may |

## Adding a case

| To test | Add it to |
|---|---|
| Odin code that should behave the same in a match | `say(out, "<case>", value)` beside similar code in `games/language/sim`, and the new count of its part in `games/language/parts.txt` |
| Code that rules can't contain | `games/refused/sim`, or `games/refused_commands/sim` for what a command sends |
| Code that Odin accepts and Cheetah's compiler refuses | `games/rejected/sim` |
| A native read that doesn't fit the match | `games/misread/native` |
| A call of `cheetah:match` | `games/kinds/tests`. The files there are split by topic |

In the refused, rejected and misread games, end the line that should fail with `//! expected message fragment`.
On a line of its own, the marker applies to the preceding line. For several errors on one line, write
`//! one //! two`. An error without a marker fails the test, as does a marker without its error.

## After an SDK update

Use `bound` to identify changed packages. Regenerate each affected binding by name, for example `cheetah bind box2d`.
