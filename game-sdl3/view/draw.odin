// What's over the world: text, bars and panels in the window's pixels, drawn in the order in which they come
package view

import "core:math"
import "core:unicode/utf8"
import "cheetah:sdl3"

GLYPH :: [2]f32{6, 8}
SHADOW :: Color{10, 8, 16, 255}

piece :: proc(from: [4]i32, to: [4]f32, color := WHITE) {
	append(&s.scene.over, sdl3.Quad{from, to.xy + to.zw / 2, to.zw / {f32(from.z), f32(from.w)}, 0, color if color.a == 255 else sdl3.faded(color, 1)})
}

quad :: proc(sprite: Sprite, to: [4]f32, color := WHITE, frame := 0) { piece(frame_of(sprite, frame), to, color) }

// Something of the world over it, with its feet at a place in tiles
stand :: proc(sprite: Sprite, at: [2]f32, color := WHITE) {
	from := frame_of(sprite)
	wide := [2]f32{f32(from.z), f32(from.w)} * zoom
	p := on_screen(at)
	piece(from, {math.round(p.x - wide.x / 2), p.y - wide.y, wide.x, wide.y}, color)
}

rect :: proc(to: [4]f32, color: Color) {
	from := frame_of(.white)
	piece({from.x + 1, from.y + 1, from.z - 2, from.w - 2}, to, color) // The middle of it, so its edges can't matter
}

outline :: proc(r: [4]f32, color: Color) {
	rect({r.x, r.y, r.z, ui}, color)
	rect({r.x, r.y + r.w - ui, r.z, ui}, color)
	rect({r.x, r.y + ui, ui, r.w - 2 * ui}, color)
	rect({r.x + r.z - ui, r.y + ui, ui, r.w - 2 * ui}, color)
}

// A bar with a dark frame of `edge` pixels, `full` from 0 to 1
bar :: proc(to: [4]f32, full: f32, color: Color, edge: f32) {
	rect({to.x - edge, to.y - edge, to.z + 2 * edge, to.w + 2 * edge}, {12, 10, 20, 230})
	rect({to.x, to.y, math.round(to.z * clamp(full, 0, 1)), to.w}, color)
}

Align :: enum { Left, Middle, Right }

text_width :: proc(str: string, scale: f32) -> f32 { return f32(utf8.rune_count_in_string(str)) * GLYPH.x * scale }

text :: proc(str: string, at: [2]f32, scale: f32, color := IVORY, align := Align.Left) {
	at := at
	switch align {
	case .Left:
	case .Middle: at.x -= math.round(text_width(str, scale) / 2)
	case .Right: at.x -= text_width(str, scale)
	}
	at = {math.trunc(at.x), math.trunc(at.y)}
	letters(str, at + scale, scale, {SHADOW.r, SHADOW.g, SHADOW.b, color.a}, EVERYWHERE)
	letters(str, at, scale, color, EVERYWHERE)
}

EVERYWHERE :: [4]f32{-1e6, -1e6, 2e6, 2e6}

// `inside`: what of it is seen. Cutting the letters here keeps it all one batch
letters :: proc(str: string, at: [2]f32, scale: f32, color: Color, inside: [4]f32) {
	x := at.x
	for c in str {
		if c != ' ' {
			from := s.art.glyphs[(c if c > ' ' && c <= '~' else '?') - ' ']
			if from, to, seen := cut(from, {x, at.y, GLYPH.x * scale, GLYPH.y * scale}, inside); seen do piece(from, to, color)
		}
		x += GLYPH.x * scale
	}
}

// What of a piece is inside, to the next whole pixel of the art
cut :: proc(from: [4]i32, to, inside: [4]f32) -> (cut_from: [4]i32, cut_to: [4]f32, seen: bool) {
	x0, y0 := max(to.x, inside.x), max(to.y, inside.y)
	x1, y1 := min(to.x + to.z, inside.x + inside.z), min(to.y + to.w, inside.y + inside.w)
	if x1 <= x0 || y1 <= y0 do return
	if x0 == to.x && y0 == to.y && x1 == to.x + to.z && y1 == to.y + to.w do return from, to, true
	per := [2]f32{f32(from.z), f32(from.w)} / to.zw
	left, top := i32(math.round((x0 - to.x) * per.x)), i32(math.round((y0 - to.y) * per.y))
	return {from.x + left, from.y + top, max(1, i32(math.round((x1 - x0) * per.x))), max(1, i32(math.round((y1 - y0) * per.y)))}, {x0, y0, x1 - x0, y1 - y0}, true
}

// A framed panel of any size from a small sprite: its corners as they are, the rest stretched
panel :: proc(sprite: Sprite, to: [4]f32, scale: f32, alpha: u8 = 255) {
	EDGE :: 6
	from := frame_of(sprite)
	source_x, source_y := [4]i32{0, EDGE, from.z - EDGE, from.z}, [4]i32{0, EDGE, from.w - EDGE, from.w}
	target_x, target_y := [4]f32{0, EDGE * scale, to.z - EDGE * scale, to.z}, [4]f32{0, EDGE * scale, to.w - EDGE * scale, to.w}
	for y in 0 ..< 3 do for x in 0 ..< 3 {
		piece(
			{from.x + source_x[x], from.y + source_y[y], source_x[x + 1] - source_x[x], source_y[y + 1] - source_y[y]},
			{to.x + target_x[x], to.y + target_y[y], target_x[x + 1] - target_x[x], target_y[y + 1] - target_y[y]},
			{255, 255, 255, alpha},
		)
	}
}
