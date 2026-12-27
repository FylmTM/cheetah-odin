// Everything seen and heard of the match. view.odin has the frame, the camera and the world, scene.odin how the graphics card
// draws that with its lights, draw.odin what's over it, art.odin the sprites and sounds, effects.odin what events show, and
// hud.odin and editor.odin the numbers, cards and tools.
package view

import "core:math"
import "cheetah:app"
import "cheetah:match"
import "cheetah:sdl3"
import "cheetah:sim"
import game "game:sim"
import "gen:commands"

TILE :: 16 // Pixels of the art to a tile
VIEW_RATE :: 8 // Animation frames a second
LOOK_AHEAD :: 0.8 // Tiles that the camera is ahead of who walks
SHAKES :: 0.25 // Seconds

State :: struct {
	art:         Art,
	scene:       Scene,
	clock:       f32, // Seconds seen, which stop with the match
	camera:      [2]f32, // The middle of what's seen, in tiles
	placed:      bool, // The camera has a place to ease from
	shake, shaken: f32, // How strong, in the art's pixels, and seconds left
	plain:       bool, // --plain: no lights, for measuring
	numbers:     bool, // F3
	started:     int, // The match that --auto and --crowd were seen to in, by its number
	auto:        bool,
	crowd:       int,
	cards:       [3]i32, // On offer, and for how many seconds
	cards_for:   f32,
	over_for:    f32,
	effects:     Effects,
	editor:      Editor,
}

// This frame, for all of the view. Each build of it begins with these anew, so what lasts is in State
s: ^State
a: ^app.App
g: ^sdl3.Gpu
m: ^match.Match
size: [2]f32
mouse: [2]f32
zoom: f32 // Screen pixels to one of the art's
ui: f32 // The same, for what's over the world
corner: [2]f32 // Of what's seen, in screen pixels from the arena's
places: [][2]f32 // Every entity's Pos, by its place in the packet
placed: []bool // Whether it has one
players: []match.Row(game.Player)
enemies: []match.Row(game.Enemy)
pillars: []match.Row(game.Pillar)
round: game.Match
hosting: bool // This machine runs the match, and may change any of it directly
first: bool // This is the first player, whom the rules let use the editor's commands (may_edit): the host, or whoever came first to a server
paused, past: bool // Time travel holds the match, and shows a tick that isn't its latest
hud_has_mouse: bool
me: int // Place in `players` of this machine's, else the first; -1 for none

@(export)
cheetah_view :: proc() -> app.View { return app.view(State, start, frame, stop) }

start :: proc(state: ^State, to: ^app.App) {
	s, a, m, g = state, to, to.m, sdl3.of(to)
	s.started = -1
	s.auto = app.flag(a, "--auto")
	s.crowd = app.number(a, "--crowd")
	s.plain = app.flag(a, "--plain")
	load_art(&s.art)
	editor_start(&s.editor, app.flag(a, "--editor"))
}

stop :: proc(state: ^State, to: ^app.App) {
	s, a, m, g = state, to, to.m, sdl3.of(to)
	free_art(&s.art)
	free_scene(&s.scene)
	effects_stop(&s.effects)
	editor_stop(&s.editor)
}

frame :: proc(state: ^State, to: ^app.App) {
	s, a, m, g, size, mouse = state, to, to.m, sdl3.of(to), to.size, to.input.mouse
	if a.assets_changed { free_art(&s.art); load_art(&s.art) }
	else if a.reloaded do read_atlas(&s.art) // This build may know other sprites
	zoom = max(1, math.round(size.y / 240))
	ui = max(1, math.round(size.y / 360))

	places = make([][2]f32, len(m.packet.entities), context.temp_allocator)
	placed = make([]bool, len(m.packet.entities), context.temp_allocator)
	for pos in match.rows(m, game.Pos) do places[pos.place], placed[pos.place] = pos.at, true
	players, enemies, pillars = match.rows(m, game.Player), match.rows(m, game.Enemy), match.rows(m, game.Pillar)
	round = match.singleton(m, game.Match)
	me = 0 if len(players) > 0 else -1
	mine := false
	for p, i in players do if p.mine { me, mine = i, true; break }
	status := match.status(m)
	hosting, first, hud_has_mouse = status.server, status.player == 1, false
	paused, past = false, false
	if s.editor.open {
		t := match.travel(m)
		paused = t.state == .Paused
		past = paused && t.shown != t.last
	}
	dt := 0 if paused else a.dt
	s.clock += dt

	if mine && s.started != int(status.match_number) {
		s.started = int(status.match_number)
		if s.auto do commands.auto_play(m, players[me].entity, true)
		if s.crowd > 0 && hosting {
			tuning := match.singleton(m, game.Tuning)
			tuning.crowd, tuning.immortal = i32(s.crowd), true
			match.poke(m, tuning)
		}
	}
	keys(mine)

	scene_begin(&s.scene)
	effects_hear(&s.effects)
	look(dt)
	see_ground()
	see_crowd()
	see_loot()
	effects_frame(&s.effects, a.dt) // They run out while the match is paused, too
	draw_hud(mine)
	if s.editor.open do editor_frame(&s.editor)
	a.typing = s.editor.open && s.editor.typing != 0
	scene_draw(&s.scene)
}

pressed :: proc(k: match.Key) -> bool { return match.key_pressed(&a.input, k) }
clicked :: proc() -> bool { return match.mouse_pressed(&a.input, .Left) }
inside :: proc(at: [2]f32, r: [4]f32) -> bool { return at.x >= r.x && at.y >= r.y && at.x < r.x + r.z && at.y < r.y + r.w }

keys :: proc(mine: bool) {
	if s.editor.open && s.editor.typing != 0 do return // Its own to handle, Esc too
	if pressed(.F1) do editor_toggle(&s.editor)
	if pressed(.F3) do s.numbers = !s.numbers
	if pressed(.F11) do a.fullscreen = !a.fullscreen
	if pressed(.Escape) {
		if s.editor.open do editor_toggle(&s.editor)
		else do a.quit = true
	}
	if paused do return // A command would reach the match later, not the tick that's shown
	if mine && pressed(.P) do commands.auto_play(m, players[me].entity, !players[me].auto)
	if first && pressed(.B) do commands.add_bot(m)
	if pressed(.R) || round.over && clicked() && !s.editor.open do commands.restart(m)
}

// ---------------------------------------------------------------------------------------------------------- the camera

look :: proc(dt: f32) {
	if me >= 0 {
		to := places[players[me].place] + players[me].move * LOOK_AHEAD
		if !s.placed do s.camera = to
		s.placed = true
		s.camera += (to - s.camera) * (1 - math.exp(-8 * dt))
	}
	half := size / (2 * zoom * TILE)
	for i in 0 ..< 2 {
		low, high := half[i] - 2, game.SIZE + 2 - half[i]
		s.camera[i] = clamp(s.camera[i], low, high) if low < high else game.SIZE / 2
	}
	s.shaken = max(0, s.shaken - dt)
	shake := [2]f32{math.sin(s.shaken * 110), math.cos(s.shaken * 135)} * (s.shake * s.shaken / SHAKES)
	corner = rounded(s.camera * zoom * TILE - size / 2) + rounded(shake) * zoom
}

// `strength` in the art's pixels. A stronger one goes on
shake :: proc(strength: f32) { if strength * SHAKES >= s.shake * s.shaken do s.shake, s.shaken = strength, SHAKES }

rounded :: proc(v: [2]f32) -> [2]f32 { return {math.round(v.x), math.round(v.y)} }

// Of a place in tiles, the whole pixel on the screen, which keeps what stands in line with the floor
on_screen :: proc(at: [2]f32) -> [2]f32 { return rounded(at * TILE * zoom) - corner }
in_world :: proc(at: [2]f32) -> [2]f32 { return (at + corner) / (TILE * zoom) }

// ----------------------------------------------------------------------------------------------------------- the world

// The same number for the same tile, always
hash_of :: proc(x, y: int) -> u32 {
	h := u32(x) * 374761393 + u32(y) * 668265263
	h = (h ~ (h >> 13)) * 1274126177
	return h ~ (h >> 16)
}

see_ground :: proc() {
	SIZE :: game.SIZE
	first, last := in_world({0, 0}), in_world(size)
	low := [2]int{max(-2, int(math.floor(first.x))), max(-2, int(math.floor(first.y)))}
	high := [2]int{min(SIZE + 1, int(math.floor(last.x))), min(SIZE + 1, int(math.floor(last.y)))}
	for y in low.y ..= high.y do for x in low.x ..= high.x {
		h := hash_of(x, y)
		across, along := x >= 0 && x < SIZE, y >= 0 && y < SIZE
		sprite, frame := Sprite.wall_top, 0
		switch {
		case across && along: sprite, frame = .floor, int(h / 12 % 3) + (3 if h % 12 == 0 else 0) // One in twelve has something on it
		case across && y == -1: sprite = .wall_front
		case along && x == -1: sprite = .wall_left
		case along && x == SIZE: sprite = .wall_right
		case (x == -1 || x == SIZE) && (y == -1 || y == SIZE): sprite = .wall_corner
		}
		middle := [2]f32{f32(x), f32(y)} + 0.5
		see(sprite, middle, .Floor, frame)
		if x < 1 || y < 1 || x > SIZE - 2 || y > SIZE - 2 do continue
		if h := hash_of(x + 977, y + 331); h % 41 == 0 do see(Sprite(int(Sprite.prop_bones) + int(h / 41 % 3)), middle, .Shadows)
	}
}

KINDS := [game.Kind]struct { sprite: Sprite, blood: Color, big: bool, rise: f32 }{
	.Bat = {.bat, VIOLET, false, 0}, .Slime = {.slime, GREEN, false, 0}, .Skeleton = {.skeleton, BONE, false, 0}, .Ghoul = {.ghoul, VIOLET, false, 0},
	.Ogre = {.ogre, RED, true, 0.35}, // So large that its place is in its middle
}
GEMS := [game.Gem_Size]struct { sprite: Sprite, color: Color }{.Small = {.gem_small, BLUE}, .Mid = {.gem_mid, GREEN}, .Big = {.gem_big, RED}, .Heart = {.heart, PINK}}
HEROES := [?]struct { idle, walk, down: Sprite, color: Color }{
	{.hero_blue_idle, .hero_blue_walk, .hero_blue_down, BLUE}, {.hero_red_idle, .hero_red_walk, .hero_red_down, RED},
	{.hero_green_idle, .hero_green_walk, .hero_green_down, GREEN}, {.hero_yellow_idle, .hero_yellow_walk, .hero_yellow_down, GOLD},
}

// Pillars, enemies and players, with their shadows and lights
see_crowd :: proc() {
	for p in pillars {
		at := places[p.place]
		see(.shadow_big, at, .Shadows)
		see(.pillar, at + {0, 0.35}, .Standing)
		flicker := 0.15 * math.sin(s.clock * 7 + f32(p.entity.birth % 1024)) * math.sin(s.clock * 3.1)
		glow(at - {0, 1.2}, 3.4 + flicker, times(ORANGE, 0.9))
	}
	step := int(s.clock * VIEW_RATE)
	for e in enemies {
		look := &KINDS[e.kind]
		feet := places[e.place] + {0, look.rise}
		if !seen(on_screen(feet), 64 * zoom) do continue
		frame := step + int(e.entity.birth % 4)
		see(.shadow_big if look.big else .shadow_small, feet - {0, 0.06}, .Shadows)
		see(look.sprite, feet, .Standing, frame, left = e.left)
		if e.flash > 0 do see(look.sprite, feet, .Standing, frame, left = e.left, glowing = true)
	}
	for p, i in players {
		at := places[p.place]
		hero := &HEROES[p.slot % len(HEROES)]
		if i == me && p.mine do see(.marker, at, .Above, lift = 1.45 + 0.06 * math.sin(s.clock * 5), color = GOLD) // To be found in a crowd
		if p.down do glow(at, 2.5, times(hero.color, 0.4))
		else do glow(at, 7, {170, 135, 85, 255})
		see(.shadow_small, at - {0, 0.06}, .Shadows)
		if p.hurt > 0 && !p.down && int(p.hurt * 16) % 2 == 1 do continue // Blinks
		walks := abs(p.move.x) + abs(p.move.y) > 0.1
		if p.down do see(hero.down, at, .Standing, left = p.left)
		else if walks do see(hero.walk, at, .Standing, step, left = p.left)
		else do see(hero.idle, at, .Standing, int(s.clock * 3), left = p.left)
	}
}

// Gems, bolts and blades
see_loot :: proc() {
	FLIGHT :: 0.3 // Above the feet that places are of
	for gem in match.rows(m, game.Gem) {
		at, look := places[gem.place], &GEMS[gem.size]
		see(look.sprite, at, .Lying, lift = 0.2 + 0.08 * math.sin(s.clock * 4 + f32(gem.entity.birth % 64)))
		glow(at, 0.8, times(look.color, 0.35))
	}
	for b in match.rows(m, game.Bolt) {
		see(.bolt, places[b.place], .Flying, int(s.clock * VIEW_RATE), lift = FLIGHT, turn = math.atan2(b.velocity.y, b.velocity.x))
		glow(places[b.place], 1.6, times(BLUE, 0.25))
	}
	for b in match.rows(m, game.Blade) {
		p := player_of(b.owner)
		if p < 0 do continue
		// The art's four frames point to the four corners: the one that points away from who turns it
		away := places[b.place] - places[players[p].place]
		see(.blade, places[b.place], .Flying, (0 if away.x > 0 else 3) if away.y < 0 else (1 if away.x > 0 else 2), lift = FLIGHT)
		glow(places[b.place], 1.3, times(ICE, 0.3))
	}
}

player_of :: proc(entity: sim.Entity) -> int {
	for p, i in players do if p.entity == entity do return i
	return -1
}
