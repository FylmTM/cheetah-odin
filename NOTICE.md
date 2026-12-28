# Parts from Cheetah

This project uses the [MIT license](LICENSE). It includes material from
[Cheetah 0.55.0](https://github.com/PurrNet/Cheetah/tree/v0.55.0).
[Cheetah's MIT license](#cheetahs-license) appears below.

## Copied or adapted files

| Here | In Cheetah |
|---|---|
| `tests/games/cars/original/cars.purr` | `packages/vehicles/test/cars.purr` |
| `tests/games/shards/original/shards.purr` | `compiler/tests/e2e/shards.purr` |
| `tests/games/animated/sim/clips/*.clip` | `packages/animator/test/clips/` |
| Parts of `tests/games/animated/original/animated.purr` | `packages/animator/test/game.purr` |
| The JSON text in `tests/games/more/sim/words.odin` and `tests/games/more/tests/more_test.odin` | `compiler/tests/e2e/json.purr` |
| The declarations at the end of `packages/native/native.c` | `engine/include/purr/page.h`, `heap.h`, `list.h`, `time.h` |
| `packages/native/utf8.manifest` | `compiler/cli/purr.manifest` |
| Examples in `tests/games/features/*/purr` and `unity`, which FEATURES.md shows | `docs/pages/`, `compiler/tests/e2e/`, `packages/*/` |

## Odin ports and bindings

| Here | In Cheetah |
|---|---|
| `tests/games/cars/sim/cars.odin`, `tests/games/shards/sim/shards.odin`, `tests/games/animated/sim/animated.odin` | The files above |
| `tests/games/more/sim/words.odin`: the lobby and its cases | `compiler/tests/e2e/json.purr` |
| Shared structs and constants in `packages/match/embed.odin`, `packages/match/packet.odin` and `packages/match/input.odin` | `platform/include/purr/embed.h`, `engine/include/purr/devices.h`, `embed_game.h` |
| `packages/{animator,behaviortrees,box2d,box3d,chunks,cornerculling,geometry,navigation,statemachines,vehicles}/` | The declarations and comments of `packages/*/*.purr`, by `cheetah bind` |
| `packages/sim/math.odin`, `packages/native/native.c`, `tests/games/maths/sim/generated.odin` | Function bindings and tests for `engine/include/purr/math.h` and `random.h` |

Cheetah's SDK supplies the Box2D and Box3D libraries. This repository includes their Odin bindings.

## Cheetah's license

Copyright 2025-2026 Romer Intelligence. Originally developed by Pebbles Games Consultancy Corporation and Riten SARL as PurrNet.

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the “Software”), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED “AS IS”, WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
