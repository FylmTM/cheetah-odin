// The sprites, the sounds and the colors: all of ../art/gen.py
package view

import "core:os"
import "core:reflect"
import "core:strconv"
import "core:strings"
import "cheetah:app"
import "cheetah:sdl3"

Color :: sdl3.Color

WHITE :: Color{255, 255, 255, 255}
IVORY :: Color{255, 248, 220, 255}
DIM :: Color{148, 158, 186, 255}
NIGHT :: Color{16, 16, 33, 255}
GOLD :: Color{255, 188, 64, 255}
LIGHT :: Color{255, 243, 139, 255}
ORANGE :: Color{223, 120, 58, 255}
RED :: Color{244, 73, 89, 255}
PINK :: Color{255, 147, 130, 255}
GREEN :: Color{58, 212, 119, 255}
BLUE :: Color{73, 189, 255, 255}
ICE :: Color{173, 255, 255, 255}
VIOLET :: Color{192, 114, 239, 255}
BONE :: Color{228, 223, 206, 255}

// All of it, its alpha too
times :: proc(c: Color, by: f32) -> Color { return {u8(f32(c.r) * by), u8(f32(c.g) * by), u8(f32(c.b) * by), u8(f32(c.a) * by)} }

// Named as in assets/atlas.txt, where a number at the end is a frame
Sprite :: enum {
	white, dot, panel, panel_hot, slot,
	floor, wall_top, wall_front, wall_left, wall_right, wall_corner,
	prop_bones, prop_rock, prop_mushroom, pillar, shadow_small, shadow_big, marker,
	hero_blue_idle, hero_blue_walk, hero_blue_down, hero_red_idle, hero_red_walk, hero_red_down,
	hero_green_idle, hero_green_walk, hero_green_down, hero_yellow_idle, hero_yellow_walk, hero_yellow_down,
	bat, slime, skeleton, ghoul, ogre,
	bolt, blade, gem_small, gem_mid, gem_big, heart, spark, puff, ring,
	icon_damage, icon_firerate, icon_multishot, icon_speed, icon_blade, icon_magnet, icon_health, icon_pierce, mini_skull,
}

Sound :: enum { Shoot, Hit, Kill, Pickup, Levelup, Hurt, Down, Gameover, Choose }
SOUNDS := [Sound]struct { file: string, volume: f32 }{
	.Shoot = {"shoot", 0.25}, .Hit = {"hit", 0.25}, .Kill = {"kill", 0.5}, .Pickup = {"pickup", 0.5}, .Levelup = {"levelup", 0.9},
	.Hurt = {"hurt", 0.9}, .Down = {"down", 1}, .Gameover = {"gameover", 1}, .Choose = {"choose", 0.4},
}

Frames :: struct { at: [6][4]i32, count: int } // Places in the atlas

Art :: struct {
	atlas:   sdl3.Texture,
	sprites: [Sprite]Frames,
	glyphs:  ['~' - ' ' + 1][4]i32,
	sounds:  [Sound]sdl3.Sound,
}

load_art :: proc(art: ^Art) {
	art.atlas, _ = sdl3.load_texture(g, app.asset(a, "atlas.png"))
	read_atlas(art)
	for sound, i in SOUNDS do art.sounds[i], _ = sdl3.load_sound(g, app.asset(a, strings.concatenate({"sfx/", sound.file, ".wav"}, context.temp_allocator)))
	load_scene(&s.scene)
}

free_art :: proc(art: ^Art) {
	sdl3.free_texture(g, &art.atlas)
	for &sound in art.sounds do sdl3.free_sound(&sound)
	art^ = {}
}

read_atlas :: proc(art: ^Art) {
	data, err := os.read_entire_file(string(app.asset(a, "atlas.txt")), context.temp_allocator)
	if err != nil { note("assets/atlas.txt can't be read"); return }
	art.sprites, art.glyphs = {}, {}
	text := string(data)
	for line in strings.split_lines_iterator(&text) {
		f := strings.fields(line, context.temp_allocator)
		if len(f) != 5 do continue
		r: [4]i32
		for &v, i in r do v = i32(strconv.parse_int(f[i + 1]) or_else 0)
		name := strings.trim_right(f[0], "0123456789")
		number := strconv.parse_int(f[0][len(name):]) or_else 0
		if name == "glyph" { if number < len(art.glyphs) do art.glyphs[number] = r; continue }
		sprite := reflect.enum_from_name(Sprite, name) or_continue
		to := &art.sprites[sprite]
		if number < len(to.at) do to.at[number], to.count = r, max(to.count, number + 1)
	}
	for frames, sprite in art.sprites do if frames.count == 0 do note(strings.concatenate({"assets/atlas.txt has no ", reflect.enum_string(sprite)}, context.temp_allocator))
}

// Where a frame is in the atlas. They repeat, so any number has one
frame_of :: proc(sprite: Sprite, frame := 0) -> [4]i32 {
	of := &s.art.sprites[sprite]
	return of.at[0] if of.count <= 1 else of.at[frame %% of.count]
}

play :: proc(sound: Sound, pitch: f32 = 1) { sdl3.play_sound(a, &s.art.sounds[sound], SOUNDS[sound].volume, pitch) }
