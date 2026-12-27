// The editor over the running game (F1): microui's windows, drawn with the game's own art. Tuning and entities are shown and
// written as the match's schema has them, so a new field is there without a word about it here.
package view

import "core:fmt"
import "core:math"
import "core:os"
import "core:reflect"
import "core:slice"
import "core:strconv"
import "core:strings"
import "core:unicode/utf8"
import "cheetah:match"
import "cheetah:sim"
import game "game:sim"
import "gen:commands"
import mu "vendor:microui"
import rl "vendor:raylib"

KEEP :: 60 // Seconds to scrub back

Tool :: enum { Select, Enemy, Pillar, Remove_Pillar }

Editor :: struct {
	open, keeping:    bool,
	over:             bool, // The mouse is over one of its windows, as of the last frame
	tool:             Tool,
	kind:             game.Kind, // For Tool.Enemy
	count:            i32,
	picked:           sim.Entity,
	tick:             f32, // The slider's
	said:             int, // Lines of the log seen
	laid_for:         [2]f32, // The size of the window its own were laid out for
	notes:            [4][160]u8, // What the editor itself has to say, the newest last
	note_sizes:       [4]int,

	// The number being dragged or typed: only one can be
	typing, dragging: mu.Id,
	moved:            bool,
	seen:             bool, // This frame had it
	layout:           u64, // Of the match, when it was taken: another build's fields are other ones
	drag_x:           i32,
	drag_from:        f64,
	text:             [32]u8,
	text_size:        int,

	ui:               ^mu.Context,
}

editor_start :: proc(e: ^Editor, open: bool) {
	e.count = 10
	e.ui = new(mu.Context)
	mu.init(e.ui)
	// The match may be paused by the editor that this one replaces
	if open || match.travel(m).state == .Paused do editor_toggle(e)
}

editor_stop :: proc(e: ^Editor) { free(e.ui) }

editor_toggle :: proc(e: ^Editor) {
	e.open = !e.open
	e.over = false
	let_go(e)
	if !e.open && match.travel(m).state == .Paused do match.pause(m, false)
}

let_go :: proc(e: ^Editor) { e.typing, e.dragging = 0, 0 }

// For the log window, and for who runs the game from a terminal
note :: proc(line: string) {
	fmt.eprintln(line)
	e := &s.editor
	copy(e.notes[:], e.notes[1:])
	copy(e.note_sizes[:], e.note_sizes[1:])
	last := len(e.notes) - 1
	e.note_sizes[last] = copy(e.notes[last][:], line)
	e.said = -1 // Scroll to it
}

editor_frame :: proc(e: ^Editor) {
	if !e.keeping && m.packet.in_match { match.keep(m, KEEP); e.keeping = true }
	if e.layout != m.layout.hash do let_go(e)
	e.layout, e.seen = m.layout.hash, false
	u := e.ui
	unit := i32(ui)
	// The procedures are this build's, and the memory may be from the last one's
	u.style = &u._style
	u.text_width = proc(font: mu.Font, str: string) -> i32 { return i32(utf8.rune_count_in_string(str)) * i32(GLYPH.x) * i32(uintptr(font)) }
	u.text_height = proc(font: mu.Font) -> i32 { return i32(GLYPH.y) * i32(uintptr(font)) }
	u.draw_frame = proc(ctx: ^mu.Context, r: mu.Rect, color: mu.Color_Type) { mu.draw_rect(ctx, r, ctx.style.colors[color]) }
	u.style.font = mu.Font(uintptr(unit))
	u.style.size = {40 * unit, 8 * unit}
	u.style.padding, u.style.spacing, u.style.indent = 2 * unit, unit, 4 * unit
	u.style.title_height, u.style.scrollbar_size, u.style.thumb_size = 12 * unit, 5 * unit, 4 * unit
	u.style.colors[.WINDOW_BG] = {24, 22, 38, 225}
	u.style.colors[.TITLE_BG] = {58, 50, 92, 255}
	u.style.colors[.BUTTON] = {62, 58, 92, 255}
	u.style.colors[.BUTTON_HOVER] = {84, 78, 124, 255}
	u.style.colors[.BUTTON_FOCUS] = {110, 100, 160, 255}
	u.style.colors[.BASE] = {14, 13, 24, 255}
	u.style.colors[.BASE_HOVER] = {30, 28, 48, 255}
	u.style.colors[.BASE_FOCUS] = {40, 36, 64, 255}
	u.style.colors[.SELECTION_BG] = {90, 80, 150, 255}

	editor_input(u)
	mu.begin(u)
	w, h := i32(size.x), i32(size.y)
	side, top := 172 * unit, 27 * unit
	lay := e.laid_for != size
	e.laid_for = size
	window :: proc(u: ^mu.Context, title: string, r: mu.Rect, lay: bool) -> bool {
		if lay do if c := mu.get_container(u, title); c != nil do c.rect = r
		return mu.begin_window(u, title, r, {.NO_CLOSE, .NO_RESIZE})
	}
	if window(u, "Match", {unit, top, side, 72 * unit}, lay) {
		match_window(e, u)
		mu.end_window(u)
	}
	if window(u, "Tuning", {unit, top + 73 * unit, side, 160 * unit}, lay) {
		if type := match.type_of(m, game.Tuning); type >= 0 do fields(e, u, type, sim.NONE, match.bytes_of(m, type))
		mu.end_window(u)
	}
	if window(u, "Place", {w - side - unit, top, side, 98 * unit}, lay) {
		if first do place_window(e, u)
		else {
			mu.layout_row(u, {-1})
			mu.text(u, "Only the first player can place anything")
			e.tool = .Select
		}
		mu.end_window(u)
	}
	if window(u, "Entity", {w - side - unit, top + 99 * unit, side, h - top - 100 * unit}, lay) {
		entity_window(e, u)
		mu.end_window(u)
	}
	if window(u, "Log", {side + 2 * unit, h - 62 * unit, w - 2 * side - 4 * unit, 61 * unit}, lay) {
		log_window(e, u)
		mu.end_window(u)
	}
	mu.end(u)
	if !e.seen do let_go(e) // Its entity died, or its window went
	e.over = u.next_hover_root != nil || u.focus_id != 0
	in_the_world(e)
	editor_draw(u)
}

editor_input :: proc(u: ^mu.Context) {
	i := a.input
	x, y := i32(i.mouse.x), i32(i.mouse.y)
	mu.input_mouse_move(u, x, y)
	for button, n in ([]mu.Mouse{.LEFT, .RIGHT, .MIDDLE}) {
		its := match.Mouse_Button(n)
		if match.mouse_pressed(&i, its) do mu.input_mouse_down(u, x, y, button)
		else if !match.mouse_down(&i, its) && button in u.mouse_down_bits do mu.input_mouse_up(u, x, y, button)
	}
	// microui knows one Shift and one Ctrl
	for side in ([][2]match.Key{{.Left_Shift, .Right_Shift}, {.Left_Ctrl, .Right_Ctrl}}) {
		if match.key_down(&i, side[1]) do match.key_set(&i, side[0], true, match.key_pressed(&i, side[1]))
	}
	mu.input_scroll(u, 0, i32(i.wheel.y * -24 * ui))
	Pair :: struct { to: mu.Key, from: match.Key }
	for k in ([]Pair{
		{.SHIFT, .Left_Shift}, {.CTRL, .Left_Ctrl}, {.BACKSPACE, .Backspace}, {.DELETE, .Delete}, {.RETURN, .Enter},
		{.LEFT, .Left}, {.RIGHT, .Right}, {.HOME, .Home}, {.END, .End}, {.A, .A},
	}) {
		if match.key_pressed(&i, k.from) do mu.input_key_down(u, k.to)
		else if !match.key_down(&i, k.from) && k.to in u.key_down_bits do mu.input_key_up(u, k.to)
	}
	for c in i.text[:i.text_count] {
		bytes, n := utf8.encode_rune(rune(c))
		mu.input_text(u, string(bytes[:n]))
	}
}

// ------------------------------------------------------------------------------------------------------------- windows

match_window :: proc(e: ^Editor, u: ^mu.Context) {
	t := match.travel(m)
	// A button that does nothing now is dim
	does :: proc(u: ^mu.Context, label: string, can: bool) -> bool {
		if can do return .SUBMIT in mu.button(u, label)
		was := u.style.colors[.TEXT]
		u.style.colors[.TEXT] = {110, 108, 130, 255}
		defer u.style.colors[.TEXT] = was
		mu.button(u, label, .NONE, {.ALIGN_CENTER, .NO_INTERACT})
		return false
	}
	went :: proc(done: bool) {
		if done do return
		t := match.travel(m)
		note(match.text_of(t.why[:]) if t.why[0] != 0 else "Time travel couldn't do that now")
	}
	w := i32(37 * ui)
	mu.layout_row(u, {w, w, w, -1})
	if does(u, "Play" if paused else "Pause", .Pause in t.can) do went(match.pause(m, !paused))
	if does(u, "Back", t.can & {.Back, .Pause} != {} && t.shown > t.kept) {
		if !paused do went(match.pause(m))
		went(match.show(m, int(t.shown) - 1))
	}
	if does(u, "Step", (match.Can.Step if paused else .Pause) in t.can) do went(match.step(m) if paused else match.pause(m))
	// Play goes on from the latest tick, this from the one shown: what came after it never was
	if does(u, "From here", .Continue in t.can) do went(match.continue_from_here(m))
	mu.layout_row(u, {-1})
	if t.last <= t.kept || .Pause not_in t.can { mu.text(u, match.text_of(t.why[:]) if t.why[0] != 0 else "nothing kept yet"); return }
	e.tick = f32(t.shown)
	if .CHANGE in mu.slider(u, &e.tick, f32(t.kept), f32(t.last), 1, "tick %.0f") {
		if !paused do went(match.pause(m))
		went(match.show(m, int(e.tick)))
	}
	rate := f32(max(1, t.tick_rate))
	mu.label(u, fmt.tprintf("%.2f s ago, %.0f s kept", f32(t.last - t.shown) / rate, f32(t.last - t.kept) / rate) if paused else "live")
}

place_window :: proc(e: ^Editor, u: ^mu.Context) {
	half := i32(82 * ui)
	tool :: proc(u: ^mu.Context, label: string, on: bool) -> bool {
		was := u.style.colors[.BUTTON]
		if on do u.style.colors[.BUTTON] = {150, 104, 40, 255}
		defer u.style.colors[.BUTTON] = was
		return .SUBMIT in mu.button(u, label)
	}
	mu.layout_row(u, {half, -1})
	if tool(u, "Select", e.tool == .Select) do e.tool = .Select
	for kind in game.Kind {
		if tool(u, reflect.enum_string(kind), e.tool == .Enemy && e.kind == kind) do e.tool, e.kind = .Enemy, kind
	}
	if tool(u, "Pillar", e.tool == .Pillar) do e.tool = .Pillar
	if tool(u, "Remove pillar", e.tool == .Remove_Pillar) do e.tool = .Remove_Pillar
	mu.layout_row(u, {half, -1})
	mu.label(u, "A click makes")
	if count, changed := number(e, u, f64(e.count), true, 1, first); changed do e.count = clamp(i32(clamp(count, 1, 200)), 1, 200)
	mu.layout_row(u, {half, -1})
	if .SUBMIT in mu.button(u, "Clear enemies") && may_place() do commands.clear_enemies(m)
	if .SUBMIT in mu.button(u, "Save level") do save_level()
}

entity_window :: proc(e: ^Editor, u: ^mu.Context) {
	place := place_of(e.picked)
	if place < 0 {
		mu.layout_row(u, {-1})
		mu.text(u, "With Select, click something in the world" if e.picked == sim.NONE else "It's gone. Click another")
		return
	}
	for type in m.layout.components {
		bytes := match.bytes_of(m, type, place)
		if bytes == nil do continue
		if .ACTIVE in mu.header(u, m.layout.types[type].name, {.EXPANDED}) do fields(e, u, type, e.picked, bytes)
	}
}

log_window :: proc(e: ^Editor, u: ^mu.Context) {
	mu.layout_row(u, {-1}, i32(GLYPH.y * ui))
	for line in m.messages do mu.text(u, line)
	for &line, i in e.notes do if e.note_sizes[i] > 0 do mu.text(u, string(line[:e.note_sizes[i]]))
	if e.said != len(m.messages) {
		e.said = len(m.messages)
		mu.get_current_container(u).scroll.y = 1 << 20 // microui stops it at the end
	}
}

// A command goes to the match's next tick, so not from a tick that's gone by
may_place :: proc() -> bool {
	if past do note("This tick is past: press Play or From here first")
	return !past
}

// -------------------------------------------------------------------------------------------------------------- fields

// A row for each field of a component or singleton, to change where it's made of numbers or a bool or an enum
fields :: proc(e: ^Editor, u: ^mu.Context, type: int, of: sim.Entity, bytes: []u8) {
	for f, place in m.layout.types[type].fields {
		if f.offset + f.size > len(bytes) do return
		mu.push_id_uintptr(u, uintptr(type * 256 + place))
		defer mu.pop_id(u)
		new: [64]u8
		if f.size > len(new) do continue
		copy(new[:], bytes[f.offset:][:f.size])
		changed := false
		if f.dim > 1 && (f.kind == "float" || f.kind == "int") {
			// Several share the row, so the name gets less of it
			widths := [5]i32{0 = i32(50 * ui)}
			for &w in widths[1:] do w = i32(114 * ui) / i32(f.dim) - u.style.spacing
			mu.layout_row(u, widths[:1 + min(f.dim, 4)])
		} else do mu.layout_row(u, {i32(100 * ui), -1})
		mu.label(u, f.name)
		switch f.kind {
		case "float":
			for &v, i in slice.reinterpret([]f32, new[:f.size]) {
				if x, c := number(e, u, f64(v), false, u64(i)); c do v, changed = f32(x), true
			}
		case "int":
			for &v, i in slice.reinterpret([]i32, new[:f.size]) {
				if x, c := number(e, u, f64(v), true, u64(i)); c do v, changed = i32(clamp(x, -1 << 31, 1 << 31 - 1)), true
			}
		case "bool":
			if .SUBMIT in mu.button(u, "yes" if new[0] != 0 else "no") do new[0], changed = 0 if new[0] != 0 else 1, true
		case "enum":
			v := (^i32)(&new)
			at, known := -1, false
			members: match.Enum
			for x in m.layout.enums do if x.name == f.type do members = x
			for value, i in members.values do if value == i64(v^) do at, known = i, f.size == 4
			if .SUBMIT in mu.button(u, members.members[at] if known else "?") && known {
				v^, changed = i32(members.values[(at + 1) % len(members.values)]), true
			}
		case "entity":
			to := (^sim.Entity)(&new)^
			if to == sim.NONE do mu.label(u, "none")
			else if .SUBMIT in mu.button(u, fmt.tprintf("#%d", to.birth)) { e.picked = to; let_go(e) }
		case: mu.label(u, f.type)
		}
		if changed && hosting && !match.poke_field(m, type, f, of, &new) do note(match.refused(m))
	}
}

// A number to drag left and right, or to click and type. `key`: which of its row's. The caller keeps the value. What's the
// match's own can be changed only on the machine that runs it
number :: proc(e: ^Editor, u: ^mu.Context, value: f64, whole: bool, key: u64, free := hosting) -> (new: f64, changed: bool) {
	key := key
	id := mu.get_id(u, &key, size_of(key))
	r := mu.layout_next(u)
	if !free {
		mu.draw_control_text(u, as_text(value), r, .TEXT, {.ALIGN_RIGHT})
		return value, false
	}
	if e.typing == id || e.dragging == id do e.seen = true
	if e.typing == id {
		done := mu.textbox_raw(u, e.text[:], &e.text_size, id, r)
		if .SUBMIT not_in done && u.focus_id == id && !pressed(.Escape) do return value, false
		e.typing = 0
		mu.set_focus(u, 0)
		typed, ok := strconv.parse_f64(string(e.text[:e.text_size]))
		if pressed(.Escape) do return value, false
		if !ok || !(abs(typed) <= f64(max(f32))) { note(fmt.tprintf("%s isn't a number for this", string(e.text[:e.text_size]))); return value, false } // NaN isn't either
		return typed, typed != value
	}
	new = value
	mu.update_control(u, id, r)
	if .LEFT in u.mouse_pressed_bits && u.focus_id == id {
		e.dragging, e.moved, e.drag_x, e.drag_from = id, false, u.mouse_pos.x, value
		e.seen = true
	}
	if e.dragging == id {
		by := f64(u.mouse_pos.x - e.drag_x)
		if abs(by) > 3 do e.moved = true
		if e.moved {
			step := max(0.1, abs(e.drag_from) * 0.01) if whole else max(0.01, abs(e.drag_from) * 0.005)
			new = e.drag_from + by * step
			new = math.round(new) if whole else math.round(new * 1000) / 1000
		}
		if .LEFT not_in u.mouse_down_bits {
			e.dragging = 0
			if !e.moved {
				e.typing = id
				e.text_size = len(fmt.bprint(e.text[:], as_text(value)))
				mu.set_focus(u, id)
				u.textbox_state.id = u64(id)
				u.textbox_state.selection = {e.text_size, 0} // All of it, so typing replaces it
			}
		}
	}
	mu.draw_control_frame(u, id, r, .BASE)
	mu.draw_control_text(u, as_text(new), r, .TEXT, {.ALIGN_RIGHT})
	return new, new != value
}

// Three decimals at most, and none that say nothing. Also what a level is written with
as_text :: proc(v: f64) -> string {
	t := fmt.tprintf("%.3f", v)
	t = strings.trim_right(strings.trim_right(t, "0"), ".")
	return "0" if t == "-0" || t == "" else t
}

// ------------------------------------------------------------------------------------------------------ in the world

in_the_world :: proc(e: ^Editor) {
	at := in_world(mouse)
	if place := place_of(e.picked); place >= 0 {
		p := on_screen(places[place])
		side := 20 * zoom
		outline({p.x - side / 2, p.y - side * 0.85, side, side}, GOLD)
	}
	if e.over || hud_has_mouse || !inside(at, {0, 0, game.SIZE, game.SIZE}) do return
	SEEN :: rl.Color{255, 255, 255, 140}
	switch e.tool {
	case .Select:
		near := nearest(at)
		if near < 0 do return
		p := on_screen(places[near])
		outline({p.x - 9 * zoom, p.y - 15 * zoom, 18 * zoom, 18 * zoom}, SEEN)
		if clicked() { e.picked = m.packet.entities[near].entity; let_go(e) }
	case .Enemy:
		stand(CROWD[e.kind], at + {0, 0.35}, SEEN)
		if clicked() && may_place() do commands.place_enemies(m, i32(e.kind), at, e.count)
	case .Pillar:
		spot := [2]f32{math.round(at.x * 2) / 2, math.round(at.y * 2) / 2}
		stand(.pillar, spot + {0, 0.35}, SEEN)
		if clicked() && may_place() do commands.place_pillar(m, spot)
	case .Remove_Pillar:
		for p in pillars {
			if sim.distance(places[p.place], at) >= game.REMOVE_REACH do continue
			stand(.pillar, places[p.place] + {0, 0.35}, {255, 90, 90, 255})
			if clicked() && may_place() do commands.remove_pillar(m, at)
			break
		}
	}
}

// Among the packet's entities, or -1
place_of :: proc(of: sim.Entity) -> int {
	if of != sim.NONE do for x, i in m.packet.entities do if x.entity == of do return i
	return -1
}

// The entity whose body is nearest to a place, within reach of it
nearest :: proc(at: [2]f32) -> int {
	near, best := -1, f32(1)
	for place, i in places {
		if !placed[i] do continue
		away := place - {0, 0.4} - at
		if far := away.x * away.x + away.y * away.y; far < best do near, best = i, far
	}
	return near
}

save_level :: proc() {
	if len(pillars) == 0 { note("Not saved: a level needs a pillar"); return }
	if a.folder == "" { note("Not saved: this is the packaged game, without its sources"); return }
	if !hosting { note("Not saved: another machine runs this match"); return }
	at := make([][2]f32, len(pillars), context.temp_allocator)
	for p, i in pillars {
		at[i] = places[p.place]
		if !inside(at[i], {0, 0, game.SIZE, game.SIZE}) { note(fmt.tprintf("Not saved: a pillar stands at %s, %s, outside of the arena", as_text(f64(at[i].x)), as_text(f64(at[i].y)))); return }
	}
	path := fmt.tprintf("%s/sim/level.odin", a.folder)
	err := os.write_entire_file(path, level_text(at))
	note(fmt.tprintf("Saved %d pillars to %s", len(at), path) if err == nil else fmt.tprintf("Couldn't write %s: %v", path, err))
}

// The pillars as they stand, as the source file that the match starts from
level_text :: proc(at: [][2]f32) -> string {
	b := strings.builder_make(context.temp_allocator)
	strings.write_string(&b, "// Written by the editor (\"Save level\"), and read as the match starts: where the pillars stand.\npackage game\n\n@(rodata)\nPILLARS := [?][2]f32{\n")
	for p, i in at {
		strings.write_string(&b, "\t" if i % 4 == 0 else " ")
		fmt.sbprintf(&b, "{{%s, %s}},", as_text(f64(p.x)), as_text(f64(p.y)))
		if i % 4 == 3 || i == len(at) - 1 do strings.write_string(&b, "\n")
	}
	strings.write_string(&b, "}\n")
	return strings.to_string(b)
}

// ------------------------------------------------------------------------------------------------------------- drawing

editor_draw :: proc(u: ^mu.Context) {
	of_rect :: proc(r: mu.Rect) -> [4]f32 { return {f32(r.x), f32(r.y), f32(r.w), f32(r.h)} }
	clip := EVERYWHERE
	command: ^mu.Command
	for variant in mu.next_command_iterator(u, &command) {
		switch c in variant {
		case ^mu.Command_Jump:
		case ^mu.Command_Clip: clip = of_rect(c.rect)
		case ^mu.Command_Rect: rect(of_rect(c.rect), rl.Color{c.color.r, c.color.g, c.color.b, c.color.a})
		case ^mu.Command_Text:
			letters(c.str, {f32(c.pos.x), f32(c.pos.y)}, f32(uintptr(c.font)), {c.color.r, c.color.g, c.color.b, c.color.a}, clip)
		case ^mu.Command_Icon:
			r := of_rect(c.rect)
			sign := "-" if c.id == .EXPANDED else "+" if c.id == .COLLAPSED else ""
			letters(sign, {math.round(r.x + (r.z - GLYPH.x * ui) / 2), math.round(r.y + (r.w - GLYPH.y * ui) / 2)}, ui, rl.WHITE, clip)
		}
	}
}
