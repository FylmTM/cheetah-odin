# Arena Survivors, with SDL3

The same game as [game-raylib](../game-raylib/README.md), whose README has the keys and how to play. The rules in `sim/` are identical. Only the
view is another: it draws with SDL3's GPU interface, on Direct3D 12 or Vulkan, and has lights.

![Two players beside a crowd of slimes, in their light](arena.png)

In PowerShell, in this folder, once [Odin and Cheetah are installed](../odin-frontend/docs/guide.md#install):

```powershell
..\odin-frontend\cheetah.cmd dev            # Play, and change it while it runs
..\odin-frontend\cheetah.cmd run --release  # As others get it
..\odin-frontend\cheetah.cmd run --release --bench --crowd 600 --auto  # Measure it
```

`--plain` leaves out the lights. `$env:SDL_GPU_DRIVER = "vulkan"` draws with Vulkan.

| Folder | |
|---|---|
| `sim/`, `tests/` | The rules and their tests. A test checks that they stay the same as in `game-raylib` |
| `view/` | `view.odin` has the frame and the world, `scene.odin` how the graphics card draws it, `draw.odin` what's over it, `art.odin` sprites and sounds, `effects.odin` what events show, `hud.odin` and `editor.odin` the rest |
| `shaders/` | `screen.hlsl` puts the world and its lights together. The one for sprites is in `cheetah:sdl3` |
| `assets/` | What the view loads |
| `art/` | `python art/gen.py` made the sprites and sounds. It needs Pillow |

After a change of a shader, run `python ..\odin-frontend\tools\shaders.py shaders assets\shaders`. A running `cheetah dev` then has it.

## How a frame is drawn

1. The view goes through the match once and puts a 40-byte quad for each sprite and light into lists.
2. All lists go to the graphics card together, in one buffer.
3. Three passes: the lights, as small as the art's pixels. The world. Then both together through `screen.hlsl`, with the numbers and
   cards over them.
