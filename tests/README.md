# Tests

From the root of this repository, with Odin and Cheetah's SDK [installed](../GUIDE.md#install):

```powershell
.\cheetah.cmd odin test tests -debug -out:.build/tests.exe
```

That runs all of them, in about a minute. `-define:ODIN_TEST_NAMES=tests.net,tests.kinds` runs some, and
`-define:ODIN_TEST_THREADS=4` fewer at a time. Each builds and runs rules in `games/`, and leaves what it made in their
`.build`.

| Test | What it shows |
|---|---|
| `language` | Odin code gives the same results in a match and as ordinary Odin |
| `maths` | All 431 functions of `sim` for maths give the same bits natively and in a match |
| `loops` | Loops that change what they go through do what Odin does, or stop where Odin would read freed memory |
| `roles` | Systems, events, tasks, scenes, prefabs, saved data: what a match says, line by line |
| `refused` | What a match can't do is an error at its line, with the expected text |
| `misread` | So is what native code can't do with a match |
| `kinds` | Every kind of value between a match and a program, commands, input, time travel, checkpoints, wrong types |
| `more` | JSON, several inputs, the console, results, preparing scenes. Once more optimized |
| `packages` | Cheetah's packages do what's known of them |
| `cars`, `animated`, `scenes`, `regions` | The same game in Purr and in Odin gives the same numbers |
| `bound` | `cheetah/box2d` and the others are what `cheetah bind` writes, and each of their procedures compiles in a match |
| `own_package` | Binding a package of somebody else, and using it |
| `net` | Three programs over a bad network guess, correct themselves and record the same match |
| `secrets` | Nobody is sent what's hidden from them, whenever they come and go |
| `dedicated` | A server without a player makes a match, which a second player joins by its number |
| `command` | The `cheetah` command as a newcomer uses it, and what it says to mistakes |
| `settings` | Each setting reaches Cheetah |
| `letters` | A folder with letters from everywhere, and new rules in a match that stood still |
| `many_files` | Rules of more files than a command line can name |
| `example` | [The example](../example/README.md) uses all that there is, its own tests pass, and its program runs |
| `docs` | The game in the guide builds and passes its test, the other code there is the example's, and links lead somewhere |

**In `games/refused`, `rejected` and `misread`** a line ends with the error that it has to give: `//! part of its text`. Alone on a
line, it's about the line before.

After a change of Cheetah's version, `bound` fails for each package that has changed: run `cheetah bind` for it.
