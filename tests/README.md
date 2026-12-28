# Tests

[Install Odin; the SDK downloads automatically](../docs/GUIDE.md#install). Run the suite from the repository root.

```sh
cheetah odin test tests -debug -define:ODIN_TEST_THREADS=0
```

`0` uses every core. The first run takes longer, as it downloads the SDK and compiles Cheetah's engine. To run some of the tests, name them:

```sh
cheetah odin test tests -debug "-define:ODIN_TEST_NAMES=tests.docs,tests.features"
```

[GitHub Actions](../.github/workflows/tests.yml) runs the suite on Windows and Linux. macOS is only tested by
whoever has a Mac, as GitHub's machines for it are often taken. On Linux the test `example`
needs a display, and `xvfb-run -a` in front of the command gives it one. Where no window can be opened at all, as on GitHub's
Windows machine, `CHEETAH_NO_WINDOW=yes` leaves out starting the example's program. The test `features` needs .NET 8 or newer to check
the C#. Without it, it says so and checks the rest.

Most tests build small games under `games/`. Look in each game's `.out` folder for generated code and binaries.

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
| `launcher` | Starts the command several times at once from another folder, by the system's launcher and with changed sources |
| `options` | Checks what the build options mean, and that a build without any adds none to Cheetah's and takes the engine that comes with the SDK |
| `engine_kept` | Checks that Cheetah's engine is compiled once and not for each game, and again when it doesn't go with the SDK |
| `places` | Checks how a build installs its files: the library comes last, and unchanged files stay as they are |
| `number_that_runs` | Checks that a match has the number of the build that runs, also when a newer one gets there at that moment |
| `letters` | Tests Unicode paths and reloading after several builds |
| `many_files` | Builds a package with more filenames than fit on one command line |
| `example` | Checks API coverage in the [example](../example/README.md), runs its tests and launches it hidden |
| `docs` | Checks local links, versions and example excerpts. Builds the guide's game, runs its test and runs its build tool |
| `features` | Builds the examples of [FEATURES.md](../docs/FEATURES.md) in Odin, Purr and Unity C#, and checks that the page shows them as they are |
| `limits` | Checks that each line which [LIMITS.md](../docs/LIMITS.md) calls refused is one that `refused` or `misread` sees refused |
| `overview` | Checks that the README's tables and [FEATURES.md](../docs/FEATURES.md) have the same features in the same state |
| `sources_in_order` | Checks that each source file says what it's for and that packages import only what they may |

## Adding a case

| To test | Add it to |
|---|---|
| Odin code that should behave the same in a match | `say(out, "<case>", value)` beside similar code in `games/language/sim`, and the new count of its part in `games/language/parts.txt` |
| Code that rules can't contain | `games/refused/sim`, or `games/refused_commands/sim` for what a command sends |
| Code that Odin accepts and Cheetah's compiler refuses | `games/rejected/sim` |
| A native read that doesn't fit the match | `games/misread/native` |
| An example for FEATURES.md or LIMITS.md | `games/features`, a folder for each part, with the same code in `sim`, `purr` and `unity` |
| A call of `cheetah:match` | `games/kinds/tests`. The files there are split by topic |

In the refused, rejected and misread games, end the line that should fail with `//! expected message fragment`.
On a line of its own, the marker applies to the preceding line. For several errors on one line, write
`//! one //! two`. An error without a marker fails the test, as does a marker without its error.

## Updating Cheetah

1. Change `SDK` in [build/tools.odin](../build/tools.odin), and the three checksums in [build/sdk.odin](../build/sdk.odin).
   `gh release view v<version> -R PurrNet/Cheetah --json assets` lists them.
2. Change the version in the [README](../README.md) and in [NOTICE.md](../NOTICE.md). The test `docs` looks for them.
3. Run the suite. `bound` says which packages have changed. Regenerate each by name, for example `cheetah bind box2d`.
4. See whether the issues that [LIMITS.md](../docs/LIMITS.md) links to are fixed.
