# Cheetah in Odin

Odin support for [Cheetah](https://github.com/PurrNet/Cheetah), and nothing else: a translator from Odin to Purr, a library that runs the match, and
the command `cheetah`. No game and no engine. [README.md](README.md) says what's where, and [DESIGN.md](docs/DESIGN.md) how the parts work together.

Cheetah is very alpha and changes often. Nothing here has to stay compatible: change what's wrong at its source, and delete what it replaces.
The one user that we know is shards-odin, which has this repository as a submodule and calls [build/](build/) from its own tool. Say so when a
change breaks something that it calls.

## Ownership

Agents write and maintain the code. The user is the architect and reviewer.

- Restructure what the task touches without asking, as long as the behavior stays and the tests pass. Say what you restructured.
- Ask first, with a recommendation, before you change what users write: the API of `sim` and `match`, the attributes, the command.
- When the user corrects something, look for the same problem elsewhere and fix it there too.

## How we work

Commits go directly to `main`. No branches, pull requests or releases.

1. Finish the task, say what to look at, and wait for the user's review. Never commit or push before they approve. One approval covers both, for
   what they were shown and nothing after it.
2. For anything larger than a fix, let another model review it before that, without your opinion of it. Check its findings against the code.
3. Then fetch, and rebase on `origin/main`: others push there too, also from the submodule in `../shards-odin`. Leave that checkout alone.
4. Run [all tests](tests/README.md) on the result, and push once they pass. If you have to rebase again, test again.
5. CI runs them on Windows and Linux after the push, and not on macOS. So if step 4 wasn't on a Mac, say so. Look at the result. A red `main` is the next thing to fix.

A commit's first line says what it does for the reader, as in `git log`: "Take new builds sooner, and name systems as Odin does". Below it is a list
if there's more to say.

### Bugs in Cheetah

Expect them, and report them. Don't silently work around one.

1. Make the smallest project that shows it, in plain Purr without Odin, and try it with the newest release.
2. Look for an existing issue on PurrNet/Cheetah. If there's none, draft one and show it to the user. Post it once they agree.
3. If we need a workaround meanwhile, its comment has the issue's number. [LIMITS.md](docs/LIMITS.md) has it too, if users notice.

## Code

- Rules give the same result on every system, so their translation is the same on every system too. In `compiler/`, only comparing paths may depend
  on it.
- Windows, macOS and Linux are equal. Paths and names of files are where they differ, so use what `build/files.odin` has for them.
- Everything that's built or downloaded goes to `.out`. Nothing goes to a folder that projects share.
- What the translator can't do right it refuses, at the line, with what to write instead. It never translates something into other behavior.
- Begin each file with a comment that says what it's for. Other comments only explain why.
- Format what you changed with `odinfmt -w <file>`.

## Documentation

A change isn't done before the docs say it:

- **[FEATURES.md](docs/FEATURES.md)** has every feature, with examples in Odin, Purr and Unity C#, and [README.md](README.md) lists the same ones.
- **[LIMITS.md](docs/LIMITS.md)** has what's refused or surprising, why, and what to write instead.
- **[GUIDE.md](docs/GUIDE.md)** teaches, with code from the example.

Their code is checked by tests, and comes from sources that build: [how to add some](tests/README.md#adding-a-case). Write plainly, and claim
only what a test or a run has shown.

## Verification

While working, run only what can show the problem. The whole suite takes about a minute, so run it once before you hand something over.

```sh
./cheetah odin test tests -debug "-define:ODIN_TEST_NAMES=tests.refused,tests.language"   # Some
./cheetah odin test tests -debug -define:ODIN_TEST_THREADS=0                              # All
```

- A test checks one behavior, and has to fail without the change it's for. Look for one to extend before you add one.
- Say what you couldn't test, such as another system.
- Never take the user's screen, sound or keyboard: start the example with `--hidden`, unless they asked to see it.

## Changing this file

It's for decisions that the code can't show. Fix or delete any line that your change made wrong. Don't add lines on your own: suggest them in your
final message, and add them once the user agrees.
