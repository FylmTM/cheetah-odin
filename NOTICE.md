# Parts from Cheetah

This project is under the [MIT license](LICENSE). Some of its files contain or are made from code of
[Cheetah](https://github.com/PurrNet/Cheetah), which has the MIT license [below](#cheetahs-license).

**Copied, some with small changes**

| Here | In Cheetah |
|---|---|
| `tests/games/cars/original/cars.purr` | `packages/vehicles/test/cars.purr` |
| `tests/games/shards/original/shards.purr` | `compiler/tests/e2e/shards.purr` |
| `tests/games/animated/sim/clips/*.clip` | `packages/animator/test/clips/` |
| Parts of `tests/games/animated/original/animated.purr` | `packages/animator/test/game.purr` |
| The JSON text in `tests/games/more/sim/words.odin` and `tests/games/more/tests/more_test.odin` | `compiler/tests/e2e/json.purr` |
| Declarations in `frontend/native/written.c` | `engine/include/purr/page.h`, `heap.h`, `list.h`, `time.h` |
| `frontend/native/utf8.manifest`, and `utf8.res` made from it | `compiler/cli/purr.manifest` |

**Written after it in Odin**

| Here | In Cheetah |
|---|---|
| `tests/games/cars/sim/cars.odin`, `tests/games/shards/sim/shards.odin`, `tests/games/animated/sim/animated.odin` | The files above |
| `tests/games/more/sim/words.odin`: the lobby and its cases | `compiler/tests/e2e/json.purr` |
| The structs and constants of `frontend/cheetah/match/match.odin` and `packet.odin` that Cheetah's library shares | `platform/include/purr/embed.h`, `engine/include/purr/devices.h`, `embed_game.h` |
| `frontend/cheetah/{animator,behaviortrees,box2d,box3d,chunks,cornerculling,geometry,navigation,statemachines,vehicles}/` | The declarations and comments of `packages/*/*.purr`, by `cheetah bind` |
| `frontend/cheetah/sim/math_generated.odin`, `frontend/native/math_generated.c`, `frontend/native/random.c`, `tests/games/maths/sim/generated.odin` | The functions of `engine/include/purr/math.h` and `random.h`, called by these |

`engine/raylib/parts.txt` has the notices of the libraries inside [raylib](https://github.com/raysan5/raylib), for packaged games.

Box2D and Box3D themselves aren't in this repository: they come with Cheetah's SDK, as do the other libraries it uses. A game made with
`cheetah package` has the licenses of what's in it in its `licenses` folder.

## Cheetah's license

Copyright 2025-2026 Romer Intelligence. Originally developed by Pebbles Games Consultancy Corporation and Riten SARL as PurrNet.

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the “Software”), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED “AS IS”, WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
