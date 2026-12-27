package view

import "core:fmt"
import "core:math"
import "cheetah:match"
import game "game:sim"
import "gen:commands"
import rl "vendor:raylib"

GOLD :: rl.Color{255, 205, 90, 255}
DIM :: rl.Color{170, 175, 200, 255}
RED :: rl.Color{225, 60, 75, 255}
GREEN :: rl.Color{95, 210, 110, 255}

UPGRADES := [game.Upgrade]struct { icon: Sprite, name, line: string }{
	.Damage    = {.icon_damage, "Damage", "+3 to every hit"},
	.Rate      = {.icon_rate, "Fire rate", "Bolts 18% sooner"},
	.Multishot = {.icon_multishot, "Multishot", "One more bolt"},
	.Speed     = {.icon_speed, "Speed", "Walk 10% faster"},
	.Blade     = {.icon_blade, "Blade", "One more blade"},
	.Magnet    = {.icon_magnet, "Magnet", "Pull gems farther"},
	.Health    = {.icon_health, "Health", "+25, and heals 50"},
	.Pierce    = {.icon_pierce, "Pierce", "Bolts go through"},
}

draw_hud :: proc(mine: bool) {
	draw_health_bars()
	status := match.status(m)
	if !m.packet.in_match {
		text("Connecting..." if status.state == .Connecting else "In no match", size / 2, 2 * ui, align = .Middle)
		text(match.text_of(status.message_bytes[:]), size / 2 + {0, 24 * ui}, ui, DIM, .Middle)
		return
	}
	level, full := i32(1), f32(0)
	if me >= 0 do level, full = players[me].level, f32(players[me].xp) / f32(max(1, players[me].xp_next))
	bar({ui, ui, size.x - 2 * ui, 7 * ui}, full, {80, 160, 255, 255}, ui)
	text(fmt.tprintf("LV %d", level), {4 * ui, 12 * ui}, math.ceil(1.5 * ui))
	text(clock_text(round.time), {size.x / 2, 13 * ui}, 3 * math.ceil(ui / 2), align = .Middle)
	text(fmt.tprintf("%d kills", round.kills), {size.x - 4 * ui, 12 * ui}, ui, align = .Right)

	for p, i in players {
		at := [2]f32{4 * ui, size.y - (f32(len(players) - i) * 22 + 2) * ui}
		quad(sprite_at(hero(p.slot), 6 if p.down else 0), {at.x, at.y, 16 * ui, 16 * ui})
		bar({at.x + 20 * ui, at.y + 4 * ui, 70 * ui, 8 * ui}, f32(p.health) / f32(max(1, p.health_most)), RED, ui)
		text("DOWN" if p.down else fmt.tprintf("%d/%d", p.health, p.health_most), {at.x + 55 * ui, at.y + 4 * ui}, ui, align = .Middle)
		if p.auto do text("auto", {at.x + 95 * ui, at.y + 4 * ui}, ui, DIM)
	}
	if s.numbers {
		lines := [?]string{
			fmt.tprintf("%.0f fps, %d quads", 1 / max(a.dt, 0.0001), drawn),
			fmt.tprintf("ms: match %.2f, view %.2f, draw %.2f", a.times.match, a.times.view, a.times.draw),
			fmt.tprintf("tick %d, %d ahead, %d entities", m.packet.tick, status.ahead_ticks, len(m.packet.entities)),
			fmt.tprintf("ping %d ms, %d resyncs", status.ping_ms, status.resyncs),
			fmt.tprintf("%d B/s in, %d B/s out", status.received_rate, status.sent_rate),
		}
		left := (176 if s.editor.open else 4) * ui // Beside the editor's windows
		for line, i in lines do text(line, {left, (34 + f32(i) * 10) * ui}, ui, DIM)
	}
	if mine && players[me].pending > 0 && !round.over && !paused do draw_cards()
	if round.over do draw_over()
}

clock_text :: proc(seconds: f32) -> string { return fmt.tprintf("%02d:%02d", int(seconds) / 60, int(seconds) % 60) }

// Small ones over players who are hurt and over ogres, and the revive bar
draw_health_bars :: proc() {
	small :: proc(at: [2]f32, full: f32, color: rl.Color) {
		p := on_screen(at)
		bar({p.x - 8 * zoom, p.y, 16 * zoom, 2 * zoom}, full, color, zoom / 2 if zoom >= 2 else 1)
	}
	for p in players {
		at := places[p.place]
		if p.down do small(at - {0, 0.9}, p.revive, GOLD)
		else if p.health < p.health_most do small(at - {0, 1.3}, f32(p.health) / f32(max(1, p.health_most)), GREEN)
	}
	for e in enemies do if e.kind == .Ogre && e.health < e.health_most {
		small(places[e.place] - {0, 1.9}, f32(e.health) / f32(max(1, e.health_most)), RED)
	}
}

draw_cards :: proc() {
	p := players[me]
	card := [2]f32{112, 72} * ui
	gap := 6 * ui
	left := math.round((size.x - 3 * card.x - 2 * gap) / 2)
	top := size.y - card.y - 10 * ui
	text(fmt.tprintf("Level up! Choose one of %d", p.pending) if p.pending > 1 else "Level up! Choose one", {size.x / 2, top - 12 * ui}, ui, GOLD, .Middle)
	for choice, i in ([3]i32{p.choice0, p.choice1, p.choice2}) {
		if choice < 0 || int(choice) >= len(UPGRADES) do continue
		u := UPGRADES[game.Upgrade(choice)]
		r := [4]f32{left + f32(i) * (card.x + gap), top, card.x, card.y}
		hot := inside(mouse, r) && !s.editor.over
		if hot do hud_has_mouse = true
		panel(.panel_hot if hot else .panel, r, ui)
		quad(u.icon, {r.x + r.z / 2 - 16 * ui, r.y + 7 * ui, 32 * ui, 32 * ui})
		text(u.name, {r.x + r.z / 2, r.y + 42 * ui}, ui, GOLD if hot else rl.WHITE, .Middle)
		text(u.line, {r.x + r.z / 2, r.y + 55 * ui}, ui, DIM, .Middle)
		text(fmt.tprint(i + 1), {r.x + 8 * ui, r.y + 7 * ui}, ui, GOLD)
		if hot && clicked() || pressed(match.Key(int(match.Key.N1) + i)) && s.editor.typing == 0 do commands.choose(m, p.entity, i32(i))
	}
}

draw_over :: proc() {
	rect({0, 0, size.x, size.y}, {10, 6, 16, 130})
	wide, high := 230 * ui, 96 * ui
	r := [4]f32{math.round((size.x - wide) / 2), math.round((size.y - high) / 2), wide, high}
	panel(.panel_hot, r, ui)
	middle := r.x + r.z / 2
	text("The night wins", {middle, r.y + 12 * ui}, 2 * ui, GOLD, .Middle)
	text(fmt.tprintf("%s survived, %d kills", clock_text(round.time), round.kills), {middle, r.y + 44 * ui}, ui, align = .Middle)
	text("R or click to play again", {middle, r.y + 70 * ui}, ui, DIM, .Middle)
}
