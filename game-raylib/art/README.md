# Arena Survivors' art

`gen.py` draws every sprite and makes every sound of the game. You don't need it to build or play: its results are in `game-raylib/assets`.

```
python gen.py
```

It needs Python 3 and Pillow (tested with 3.12 and 13.0). It writes `atlas.png`, `atlas.txt` and the eight sounds to `game-raylib/assets`, after
checking them. The same script always gives the same files. In `game-raylib/.build/art` it leaves the rest:

| | |
|---|---|
| `preview.png` | The sprites in a scene |
| `contact.png` | Every sprite, larger |
| `font.png`, `lettering.png` | The font's letters, small and enlarged |
| `sprites/` | Each sprite in its own file, without the letters |

## The files

- `atlas.txt` has a line for each sprite: name, x, y, width, height, from the top left. Each sprite has a border of one more pixel around it,
  which that doesn't count. Draw with nearest sampling and straight alpha.
- Characters face right. The two panels are nine-slices with 8 pixel borders.
- The font has 6×8 pixel letters for ASCII 32 to 126.
- Sounds are 44.1 kHz mono, 16 bit, with their peak at -9 dBFS.

## Add a sprite

1. Give its name and size, beside the others: `group('relic', 16, 16)`.
2. Draw it, for example in `loot()`: `a = Art(16, 16)`, then `a.stamp(6, 6, 'yy yY')`. Each letter is a color of `colors`, a dot leaves the pixel out.
3. `a.save('relic', True)` saves it with a dark outline.
4. Name it in `Sprite` in `game-raylib/view/draw.odin`, and run the script.
