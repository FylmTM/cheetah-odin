// Everything seen and heard of the match. view.odin has the frame, the camera and the world, draw.odin the art, effects.odin
// what events show, hud.odin and editor.odin what's over it.
package view

import "core:math"
import "core:slice"
import "cheetah:app"
import "cheetah:match"
import "cheetah:sim"
import game "game:sim"
import "gen:commands"
import rl "vendor:raylib"

TILE :: 16 // Pixels of the art to a tile
VIEW_RATE :: 8 // Animation frames a second

State :: struct {
	art:     Art,
	clock:   f32, // Seconds seen, which stop with the match
	camera:  [2]f32, // The middle of what's seen, in tiles
	placed:  bool, // The camera has a place to ease from
	numbers: bool, // F3
	started: int, // The match that --auto and --crowd were seen to in, by its number
	auto:    bool,
	crowd:   int,
	effects: Effects,
	editor:  Editor,
}

// This frame, for all of the view. Each build of it begins with these anew, so what lasts is in State
s: ^State
a: ^app.App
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
	s, a, m = state, to, to.m
	s.started = -1
	s.auto = app.flag(a, "--auto")
	s.crowd = app.number(a, "--crowd")
	load_art(&s.art)
	editor_start(&s.editor, app.flag(a, "--editor"))
}

stop :: proc(state: ^State, to: ^app.App) {
	s, a, m = state, to, to.m
	free_art(&s.art)
	editor_stop(&s.editor)
}

frame :: proc(state: ^State, to: ^app.App) {
	s, a, m, size, mouse = state, to, to.m, to.size, to.input.mouse
	if a.assets_changed { free_art(&s.art); load_art(&s.art) }
	else if a.reloaded do read_atlas(&s.art) // This build may know other sprites
	drawn = 0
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

	look(dt)
	effects_hear(&s.effects)
	rl.ClearBackground({17, 15, 26, 255})
	draw_ground()
	draw_crowd()
	draw_flying()
	effects_draw(&s.effects, a.dt) // They run out while the match is paused, too
	draw_hud(mine)
	if s.editor.open do editor_frame(&s.editor)
	a.typing = s.editor.open && s.editor.typing != 0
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
		to := places[players[me].place]
		if !s.placed do s.camera = to
		s.placed = true
		s.camera += (to - s.camera) * (1 - math.exp(-8 * dt))
	}
	half := size / (2 * zoom * TILE)
	for i in 0 ..< 2 {
		low, high := half[i] - 1.5, game.SIZE + 1.5 - half[i]
		s.camera[i] = clamp(s.camera[i], low, high) if low < high else game.SIZE / 2
	}
	middle := s.camera * zoom * TILE + effects_shake(&s.effects) * zoom
	corner = {math.round(middle.x - size.x / 2), math.round(middle.y - size.y / 2)}
}

// Of a place in tiles, the whole pixel on the screen
on_screen :: proc(at: [2]f32) -> [2]f32 { return {math.round(at.x * TILE * zoom) - corner.x, math.round(at.y * TILE * zoom) - corner.y} }
in_world :: proc(at: [2]f32) -> [2]f32 { return (at + corner) / (TILE * zoom) }

// A sprite with the middle of its lower edge at a place in tiles
stand :: proc(sprite: Sprite, at: [2]f32, color := rl.WHITE, left := false, scale: f32 = 1) {
	art := s.art.sprites[sprite].zw * zoom * scale
	p := on_screen(at)
	if p.x + art.x < 0 || p.x - art.x > size.x || p.y < 0 || p.y - art.y > size.y do return
	quad(sprite, {math.round(p.x - art.x / 2), math.round(p.y - art.y), math.round(art.x), math.round(art.y)}, color, left)
}

// ...and with its middle there
float :: proc(sprite: Sprite, at: [2]f32, color := rl.WHITE, turn: f32 = 0) {
	art := s.art.sprites[sprite].zw * zoom
	p := on_screen(at)
	if p.x + art.x < 0 || p.x - art.x > size.x || p.y + art.y < 0 || p.y - art.y > size.y do return
	quad(sprite, {math.round(p.x - art.x / 2), math.round(p.y - art.y / 2), art.x, art.y}, color, turn = turn)
}

// ----------------------------------------------------------------------------------------------------------- the world

// The same number for the same tile, always
hash_of :: proc(x, y: int) -> u32 {
	h := u32(x) * 374761393 + u32(y) * 668265263
	h = (h ~ (h >> 13)) * 1274126177
	return h ~ (h >> 16)
}

draw_ground :: proc() {
	SIZE :: game.SIZE
	first, last := in_world({0, 0}), in_world(size)
	low := [2]int{max(-2, int(math.floor(first.x))), max(-2, int(math.floor(first.y)))}
	high := [2]int{min(SIZE + 1, int(math.floor(last.x))), min(SIZE + 1, int(math.floor(last.y)))}
	tile :: proc(sprite: Sprite, x, y: int) {
		side := zoom * TILE
		quad(sprite, {f32(x) * side - corner.x, f32(y) * side - corner.y, side, side})
	}
	for y in low.y ..= high.y do for x in low.x ..= high.x {
		h := hash_of(x, y)
		across, along := x >= 0 && x < SIZE, y >= 0 && y < SIZE
		switch {
		case across && along: tile(sprite_at(.floor3 if h % 12 == 0 else .floor0, int(h / 12 % 3)), x, y)
		case across && y == -1: tile(.wall_front, x, y)
		case along && x == -1: tile(.wall_left, x, y)
		case along && x == SIZE: tile(.wall_right, x, y)
		case (x == -1 || x == SIZE) && (y == -1 || y == SIZE): tile(.wall_corner, x, y)
		case: tile(.wall_top, x, y)
		}
	}
	for y in max(low.y, 1) ..= min(high.y, SIZE - 2) do for x in max(low.x, 1) ..= min(high.x, SIZE - 2) {
		h := hash_of(x + 977, y + 331)
		if h % 41 == 0 do tile(sprite_at(.prop_bones, int(h / 41 % 3)), x, y)
	}
	for p in pillars do float(.shadow_big, places[p.place])
	for e in enemies do float(.shadow_big if e.kind == .Ogre else .shadow_small, feet(e) - {0, 0.06})
	for p in players do float(.shadow_small, places[p.place] - {0, 0.06})
	for g in match.rows(m, game.Gem) {
		born := f32(g.entity.birth % 64)
		float(GEMS[g.size], places[g.place] - {0, 0.2 + 0.08 * math.sin(s.clock * 4 + born)})
	}
}

GEMS := [game.Gem_Size]Sprite{.Small = .gem_small, .Mid = .gem_mid, .Big = .gem_big, .Heart = .heart}
CROWD := [game.Kind]Sprite{.Bat = .bat0, .Slime = .slime0, .Skeleton = .skeleton0, .Ghoul = .ghoul0, .Ogre = .ogre0}

feet :: proc(e: match.Row(game.Enemy)) -> [2]f32 { return places[e.place] + ({0, 0.35} if e.kind == .Ogre else {}) }

// Pillars, enemies and players, the nearer over the farther
draw_crowd :: proc() {
	Standing :: struct { y: f32, sprite: Sprite, left: bool, color: rl.Color, scale: f32, at: [2]f32 }
	all := make([dynamic]Standing, 0, len(pillars) + len(enemies) + len(players), context.temp_allocator)
	for p in pillars do append(&all, Standing{places[p.place].y, .pillar, false, rl.WHITE, 1, places[p.place] + {0, 0.35}})
	low, high := in_world({0, 0}) - 1, in_world(size) + {1, 3}
	for e in enemies {
		at := feet(e)
		if at.x < low.x || at.y < low.y || at.x > high.x || at.y > high.y do continue
		step := (int(s.clock * VIEW_RATE) + int(e.entity.birth % 4)) % 4
		hit := e.flash > 0
		append(&all, Standing{at.y, sprite_at(CROWD[e.kind], step), e.left, {255, 120, 120, 255} if hit else rl.WHITE, 1.15 if hit else 1, at})
	}
	for p in players {
		if p.hurt > 0 && !p.down && int(p.hurt * 16) % 2 == 1 do continue // Blinks
		first := hero(p.slot)
		sprite := sprite_at(first, int(s.clock * 3) % 2)
		if p.down do sprite = sprite_at(first, 6)
		else if abs(p.move.x) + abs(p.move.y) > 0.1 do sprite = sprite_at(first, 2 + int(s.clock * VIEW_RATE) % 4)
		append(&all, Standing{places[p.place].y, sprite, p.left, rl.WHITE, 1, places[p.place]})
	}
	slice.sort_by(all[:], proc(a, b: Standing) -> bool { return a.y < b.y })
	for t in all do stand(t.sprite, t.at, t.color, t.left, t.scale)
}

draw_flying :: proc() {
	for b in match.rows(m, game.Blade) {
		// The art's four frames point to the four corners: the one that points away from who turns it
		at := places[b.place]
		sprite := Sprite.blade0
		if p := player_of(b.owner); p >= 0 {
			away := at - places[players[p].place]
			sprite = (.blade0 if away.x > 0 else .blade3) if away.y < 0 else (.blade1 if away.x > 0 else .blade2)
		}
		float(sprite, at - {0, 0.3})
	}
	for b in match.rows(m, game.Bolt) {
		turn := math.to_degrees(math.atan2(b.velocity.y, b.velocity.x))
		float(sprite_at(.bolt0, int(s.clock * VIEW_RATE) % 2), places[b.place] - {0, 0.3}, turn = turn)
	}
}

player_of :: proc(entity: sim.Entity) -> int {
	for p, i in players do if p.entity == entity do return i
	return -1
}
