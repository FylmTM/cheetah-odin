package view

import "core:fmt"
import "core:math"
import "cheetah:match"
import game "game:sim"
import "gen:commands"

UPGRADES := [game.Upgrade]struct { icon: Sprite, name, line: string }{
	.Damage    = {.icon_damage, "Damage", "+3 to every hit"},
	.Rate      = {.icon_firerate, "Fire rate", "Bolts 18% sooner"},
	.Multishot = {.icon_multishot, "Multishot", "One more bolt"},
	.Speed     = {.icon_speed, "Speed", "Walk 10% faster"},
	.Blade     = {.icon_blade, "Blade", "One more around you"},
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
	bar({4 * ui, 4 * ui, size.x - 8 * ui, 5 * ui}, full, BLUE, ui)
	text(fmt.tprintf("LV %d", level), {4 * ui, 15 * ui}, 2 * ui)
	text(clock_text(round.time), {size.x / 2, 15 * ui}, 2 * ui, align = .Middle)
	kills := fmt.tprint(round.kills)
	text(kills, {size.x - 4 * ui, 15 * ui}, 2 * ui, align = .Right)
	quad(.mini_skull, {size.x - 24 * ui - text_width(kills, 2 * ui), 14 * ui, 16 * ui, 16 * ui})

	for p, i in players {
		at := [2]f32{4 * ui, size.y - (f32(len(players) - i) * 20) * ui}
		hero := &HEROES[p.slot % len(HEROES)]
		quad(hero.down if p.down else hero.idle, {at.x, at.y, 16 * ui, 16 * ui})
		bar({at.x + 21 * ui, at.y + 3 * ui, 70 * ui, 10 * ui}, f32(p.health) / f32(max(1, p.health_most)), RED, ui)
		text("DOWN" if p.down else fmt.tprintf("%d/%d", p.health, p.health_most), {at.x + 56 * ui, at.y + 4 * ui}, ui, GOLD if p.down else IVORY, .Middle)
		if p.auto do text("auto", {at.x + 96 * ui, at.y + 4 * ui}, ui, DIM)
	}
	if s.numbers {
		quads := len(s.scene.over) + len(s.scene.lights)
		for layer in s.scene.layers do quads += len(layer)
		lines := [?]string{
			fmt.tprintf("%.0f fps, %d quads, %d lights", 1 / max(a.dt, 0.0001), quads, len(s.scene.lights)),
			fmt.tprintf("ms: match %.2f, view %.2f, draw %.2f, present %.2f", a.times.match, a.times.view, a.times.draw, a.times.present),
			fmt.tprintf("tick %d, %d ahead, %d entities", m.packet.tick, status.ahead_ticks, len(m.packet.entities)),
			fmt.tprintf("ping %d ms, %d resyncs", status.ping_ms, status.resyncs),
			fmt.tprintf("%d B/s in, %d B/s out", status.received_rate, status.sent_rate),
		}
		left := (176 if s.editor.open else 4) * ui // Beside the editor's windows
		for line, i in lines do text(line, {left, (36 + f32(i) * 10) * ui}, ui, DIM)
	}
	if mine && players[me].pending > 0 && !round.over && !paused do draw_cards()
	else do s.cards = -1
	s.over_for = s.over_for + a.dt if round.over else 0
	if round.over do draw_over()
}

clock_text :: proc(seconds: f32) -> string { return fmt.tprintf("%02d:%02d", int(seconds) / 60, int(seconds) % 60) }

// How far something has come in that began `after` seconds and takes so many, slower towards its end
entered :: proc(clock, after, takes: f32) -> f32 { left := 1 - clamp((clock - after) / takes, 0, 1); return 1 - left * left }

// Small ones over players who are hurt and over ogres, and the revive bar. Not darkened, as they have to be read
draw_health_bars :: proc() {
	small :: proc(at: [2]f32, full: f32, color: Color) {
		p := on_screen(at)
		if seen(p, 16 * zoom) do bar({p.x - 8 * zoom, p.y, 16 * zoom, 2 * zoom}, full, color, max(1, math.floor(zoom / 2)))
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
	choices := [3]i32{p.choice0, p.choice1, p.choice2}
	if choices != s.cards do s.cards, s.cards_for = choices, 0 // A new offer comes in anew
	s.cards_for += a.dt
	card := [2]f32{134, 86} * ui
	gap := 6 * ui
	left := math.round((size.x - 3 * card.x - 2 * gap) / 2)
	top := size.y - card.y - 10 * ui
	title := fmt.tprintf("Level up! Choose one, %d more after it", p.pending - 1) if p.pending > 1 else "Level up! Choose one"
	wide := text_width(title, ui) + 16 * ui
	rect({math.round((size.x - wide) / 2), top - 24 * ui, wide, 16 * ui}, {NIGHT.r, NIGHT.g, NIGHT.b, 190})
	text(title, {size.x / 2, top - 20 * ui}, ui, GOLD, .Middle)
	for choice, i in choices {
		if choice < 0 || int(choice) >= len(UPGRADES) do continue
		u := UPGRADES[game.Upgrade(choice)]
		place := [4]f32{left + f32(i) * (card.x + gap), top, card.x, card.y}
		hot := inside(mouse, place) && !s.editor.over
		if hot do hud_has_mouse = true
		came := entered(s.cards_for, f32(i) * 0.06, 0.2)
		alpha := u8(255 * came)
		r := place
		r.y += math.round(40 * (1 - came) - (4 if hot else 0)) * ui
		middle := r.x + r.z / 2
		tint :: proc(c: Color, alpha: u8) -> Color { return {c.r, c.g, c.b, alpha} }
		panel(.panel_hot if hot else .panel, r, ui, alpha)
		text(fmt.tprint(i + 1), {r.x + 8 * ui, r.y + 8 * ui}, ui, tint(GOLD, alpha))
		quad(u.icon, {middle - 16 * ui, r.y + 14 * ui, 32 * ui, 32 * ui}, tint(WHITE, alpha))
		text(u.name, {middle, r.y + 52 * ui}, ui, tint(GOLD if hot else IVORY, alpha), .Middle)
		text(u.line, {middle, r.y + 66 * ui}, ui, tint(DIM, alpha), .Middle)
		if hot && clicked() || pressed(match.Key(int(match.Key.N1) + i)) && s.editor.typing == 0 {
			commands.choose(m, p.entity, i32(i))
			play(.Choose)
		}
	}
}

draw_over :: proc() {
	came := entered(s.over_for, 0.5, 0.4)
	rect({0, 0, size.x, size.y}, {NIGHT.r, NIGHT.g, NIGHT.b, u8(150 * came)})
	if came < 1 do return
	wide, high := 250 * ui, (92 + 20 * f32(len(players))) * ui
	r := [4]f32{math.round((size.x - wide) / 2), math.round((size.y - high) / 2), wide, high}
	panel(.panel, r, ui)
	middle := r.x + r.z / 2
	text("The night wins", {middle, r.y + 14 * ui}, 2 * ui, GOLD, .Middle)
	text(fmt.tprintf("%s survived, %d kills", clock_text(round.time), round.kills), {middle, r.y + 36 * ui}, ui, align = .Middle)
	for p, i in players {
		y := r.y + (54 + 20 * f32(i)) * ui
		hero := &HEROES[p.slot % len(HEROES)]
		quad(hero.idle, {r.x + 16 * ui, y, 16 * ui, 16 * ui})
		text("You" if p.mine else "Bot" if p.auto else "Friend", {r.x + 40 * ui, y + 4 * ui}, ui, hero.color)
		text(fmt.tprintf("level %d", p.level), {r.x + r.z - 70 * ui, y + 4 * ui}, ui, DIM, .Right)
		text(fmt.tprint(p.kills), {r.x + r.z - 16 * ui, y + 4 * ui}, ui, align = .Right)
		quad(.mini_skull, {r.x + r.z - 26 * ui - text_width(fmt.tprint(p.kills), ui), y + 4 * ui, 8 * ui, 8 * ui})
	}
	text("R or click to play again", {middle, r.y + r.w - 24 * ui}, ui, DIM, .Middle)
}
