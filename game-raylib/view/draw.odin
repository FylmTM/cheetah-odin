// The art: sprites, text and panels, all of one texture, which raylib batches by itself
package view

import "core:math"
import "core:os"
import "core:reflect"
import "core:strconv"
import "core:strings"
import "cheetah:app"
import "cheetah:raylib"
import rl "vendor:raylib"

// Named as in assets/atlas.txt. Frames of one animation stand together
Sprite :: enum {
	white, panel, panel_hot, cursor,
	floor0, floor1, floor2, floor3, floor4, floor5,
	wall_top, wall_front, wall_left, wall_right, wall_corner,
	prop_bones, prop_rock, prop_mushroom, pillar, shadow_small, shadow_big,
	player0_idle0, player0_idle1, player0_walk0, player0_walk1, player0_walk2, player0_walk3, player0_down,
	player1_idle0, player1_idle1, player1_walk0, player1_walk1, player1_walk2, player1_walk3, player1_down,
	player2_idle0, player2_idle1, player2_walk0, player2_walk1, player2_walk2, player2_walk3, player2_down,
	player3_idle0, player3_idle1, player3_walk0, player3_walk1, player3_walk2, player3_walk3, player3_down,
	bat0, bat1, bat2, bat3, slime0, slime1, slime2, slime3, skeleton0, skeleton1, skeleton2, skeleton3,
	ghoul0, ghoul1, ghoul2, ghoul3, ogre0, ogre1, ogre2, ogre3,
	bolt0, bolt1, blade0, blade1, blade2, blade3,
	gem_small, gem_mid, gem_big, heart,
	spark0, spark1, spark2, puff0, puff1, puff2, puff3, ring0, ring1, ring2, ring3,
	icon_damage, icon_rate, icon_multishot, icon_speed, icon_blade, icon_magnet, icon_health, icon_pierce,
}

Sound :: enum { Shoot, Hit, Kill, Pickup, Levelup, Hurt, Down, Gameover }
SOUND_FILES := [Sound]string{
	.Shoot = "shoot", .Hit = "hit", .Kill = "kill", .Pickup = "pickup", .Levelup = "levelup", .Hurt = "hurt", .Down = "down", .Gameover = "gameover",
}
VOICES :: 4 // Of each sound at once

Art :: struct {
	texture: rl.Texture2D,
	sprites: [Sprite][4]f32,
	glyphs:  ['~' - ' ' + 1][4]f32,
	sounds:  [Sound][VOICES]rl.Sound,
	voice:   [Sound]int, // Whose turn it is
}

GLYPH :: [2]f32{6, 8}

drawn: int // Quads so far, this frame

load_art :: proc(art: ^Art) {
	art.texture = rl.LoadTexture(app.asset(a, "atlas.png")) // Nearest filtering is raylib's default
	read_atlas(art)
	if a.mute do return
	for file, sound in SOUND_FILES {
		voices := &art.sounds[sound]
		voices[0] = rl.LoadSound(app.asset(a, strings.concatenate({"sfx/", file, ".wav"}, context.temp_allocator)))
		for &voice in voices[1:] do voice = rl.LoadSoundAlias(voices[0])
	}
}

free_art :: proc(art: ^Art) {
	rl.UnloadTexture(art.texture)
	if !a.mute do for &voices in art.sounds {
		for voice in voices[1:] do rl.UnloadSoundAlias(voice)
		rl.UnloadSound(voices[0])
	}
	art^ = {}
}

read_atlas :: proc(art: ^Art) {
	data, err := os.read_entire_file(string(app.asset(a, "atlas.txt")), context.temp_allocator)
	if err != nil { note("assets/atlas.txt can't be read"); return }
	text := string(data)
	for line in strings.split_lines_iterator(&text) {
		f := strings.fields(line, context.temp_allocator)
		if len(f) != 5 do continue
		r: [4]f32
		for &v, i in r do v = strconv.parse_f32(f[i + 1]) or_else 0
		if strings.has_prefix(f[0], "glyph_") {
			code := strconv.parse_int(f[0][6:]) or_else 0
			if code >= ' ' && code <= '~' do art.glyphs[code - ' '] = r
		} else if sprite, found := reflect.enum_from_name(Sprite, f[0]); found do art.sprites[sprite] = r
	}
	for r, sprite in art.sprites do if r == {} do note(strings.concatenate({"assets/atlas.txt has no ", reflect.enum_string(sprite)}, context.temp_allocator))
}

play :: proc(sound: Sound, volume, pitch: f32) {
	art := &s.art
	raylib.play_sound(a, art.sounds[sound][art.voice[sound]], volume, pitch)
	art.voice[sound] = (art.voice[sound] + 1) % VOICES
}

sprite_at :: proc(first: Sprite, step: int) -> Sprite { return Sprite(int(first) + step) }
hero :: proc(slot: i32) -> Sprite { return sprite_at(.player0_idle0, int(slot % 4) * (int(Sprite.player1_idle0) - int(Sprite.player0_idle0))) }

quad :: proc(sprite: Sprite, to: [4]f32, color := rl.WHITE, left := false, turn: f32 = 0) {
	from := s.art.sprites[sprite]
	if left do from.z = -from.z
	piece(from, to, color, turn)
}

// `turn`: degrees clockwise around its middle
piece :: proc(from, to: [4]f32, color := rl.WHITE, turn: f32 = 0) {
	drawn += 1
	half := to.zw / 2 if turn != 0 else {} // raylib turns around the point given as `to`'s place
	rl.DrawTexturePro(s.art.texture, transmute(rl.Rectangle)from, {to.x + half.x, to.y + half.y, to.z, to.w}, half, turn, color)
}

rect :: proc(to: [4]f32, color: rl.Color) {
	from := s.art.sprites[.white]
	piece({from.x + 1, from.y + 1, 2, 2}, to, color) // The middle of it, so its edges can't matter
}

outline :: proc(r: [4]f32, color: rl.Color) {
	rect({r.x, r.y, r.z, ui}, color)
	rect({r.x, r.y + r.w - ui, r.z, ui}, color)
	rect({r.x, r.y + ui, ui, r.w - 2 * ui}, color)
	rect({r.x + r.z - ui, r.y + ui, ui, r.w - 2 * ui}, color)
}

// A bar with a dark frame of `edge` pixels, `full` from 0 to 1
bar :: proc(to: [4]f32, full: f32, color: rl.Color, edge: f32 = 1) {
	rect({to.x - edge, to.y - edge, to.z + 2 * edge, to.w + 2 * edge}, {12, 10, 20, 230})
	rect({to.x, to.y, math.round(to.z * clamp(full, 0, 1)), to.w}, color)
}

Align :: enum { Left, Middle, Right }

text_width :: proc(str: string, scale: f32) -> f32 { return f32(strings.rune_count(str)) * GLYPH.x * scale }

text :: proc(str: string, at: [2]f32, scale: f32, color := rl.WHITE, align := Align.Left) {
	at := at
	switch align {
	case .Left:
	case .Middle: at.x -= math.round(text_width(str, scale) / 2)
	case .Right: at.x -= text_width(str, scale)
	}
	letters(str, at + scale, scale, {10, 8, 16, color.a}, EVERYWHERE)
	letters(str, at, scale, color, EVERYWHERE)
}

EVERYWHERE :: [4]f32{-1e6, -1e6, 2e6, 2e6}

// `inside`: what of it is seen. Cutting the letters here keeps it all one batch
letters :: proc(str: string, at: [2]f32, scale: f32, color: rl.Color, inside: [4]f32) {
	x := at.x
	for c in str {
		if c != ' ' {
			from := s.art.glyphs[(c if c > ' ' && c <= '~' else '?') - ' ']
			if from, to, seen := cut(from, {x, at.y, GLYPH.x * scale, GLYPH.y * scale}, inside); seen do piece(from, to, color)
		}
		x += GLYPH.x * scale
	}
}

// What of an unturned, unmirrored piece is inside
cut :: proc(from, to, inside: [4]f32) -> (cut_from, cut_to: [4]f32, seen: bool) {
	x0, y0 := max(to.x, inside.x), max(to.y, inside.y)
	x1, y1 := min(to.x + to.z, inside.x + inside.z), min(to.y + to.w, inside.y + inside.w)
	if x1 <= x0 || y1 <= y0 do return
	per := from.zw / to.zw
	return {from.x + (x0 - to.x) * per.x, from.y + (y0 - to.y) * per.y, (x1 - x0) * per.x, (y1 - y0) * per.y}, {x0, y0, x1 - x0, y1 - y0}, true
}

// A framed panel of any size from a small sprite: its corners as they are, the rest stretched
panel :: proc(sprite: Sprite, to: [4]f32, scale: f32) {
	EDGE :: 6
	from := s.art.sprites[sprite]
	source_x, source_y := [4]f32{0, EDGE, from.z - EDGE, from.z}, [4]f32{0, EDGE, from.w - EDGE, from.w}
	target_x, target_y := [4]f32{0, EDGE * scale, to.z - EDGE * scale, to.z}, [4]f32{0, EDGE * scale, to.w - EDGE * scale, to.w}
	for y in 0 ..< 3 do for x in 0 ..< 3 {
		piece(
			{from.x + source_x[x], from.y + source_y[y], source_x[x + 1] - source_x[x], source_y[y + 1] - source_y[y]},
			{to.x + target_x[x], to.y + target_y[y], target_x[x + 1] - target_x[x], target_y[y + 1] - target_y[y]},
		)
	}
}
