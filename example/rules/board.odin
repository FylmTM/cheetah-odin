// Text, lists, maps, sets and JSON
package rules

import "cheetah:sim"

LINES :: 6

Line :: struct {
	by, text: string,
	mood:     Mood,
}

Mood :: enum {
	Plain,
	Loud,
	Asking,
}

@(singleton)
Board :: struct {
	lines:   [dynamic]Line,
	words:   map[string]i32, // Loops visit the keys in the order they came
	writers: sim.Set(string),
	top:     [dynamic]Counted,
	sum:     f64,
	json:    string, // All of it
}

Counted :: struct {
	word:  string,
	times: i32 `purr:"json=n"`,
}

// What `#load` reads is part of the rules
@(rodata)
FIRST := #load("board.json", string)

@(on)
hang_up :: proc(_: sim.Early_Spawned, _: sim.With(Main), board: ^Board) {
	if first, ok := sim.read_json(FIRST, [dynamic]Line).?; ok {
		for line in first do add_line(board, line.by, line.text)
	}
}

// Channels are in order in themselves, and don't wait for each other
Channel :: enum {
	Talk,
	Whispers,
}

@(command, channel = Channel.Talk)
write :: proc(text: string, player: ^Player, _: sim.Owned, board: ^Board) {
	// "/ink 3" and "/shade 0.5" change the player's color
	switch {
	case sim.starts_with(text, "/ink "):
		if ink, ok := sim.parse_i32(sim.substring(text, 5, 3)); ok {
			player.number, player.color = clamp(ink, 0, INKS - 1), COLORS[clamp(ink, 0, INKS - 1)]
		}
	case sim.starts_with(text, "/shade "):
		if shade, ok := sim.parse_f32(sim.substring(text, 7, 5)); ok do player.color.a = clamp(shade, 0.2, 1)
	case text != "":
		add_line(board, player.name, sim.substring(text, 0, 40))
	}
}

add_line :: proc(board: ^Board, by, text: string) {
	mood := Mood.Asking if sim.ends_with(text, "?") else .Loud if sim.contains(text, "!") else .Plain
	append(&board.lines, Line{by = by, text = sim.to_upper(text) if mood == .Loud else text, mood = mood})
	if len(board.lines) > LINES do ordered_remove(&board.lines, 0)
	sim.set_add(&board.writers, by)

	plain := sim.replace(sim.to_lower(text), ",", " ")
	for word in sim.split(plain, " ") {
		if whole, is := sim.parse_i64(word); is {
			board.sum += f64(whole)
			continue
		}
		if part, is := sim.parse_f64(word); is {
			board.sum += part
			continue
		}
		if sim.char_count(word) > 2 do board.words[word] += 1
	}
	clear(&board.top)
	for word, times in board.words do append(&board.top, Counted{word, times})
	// Those that are alike stay in order
	sim.sort(&board.top, proc(a, b: Counted) -> bool {return a.times > b.times})
	resize(&board.top, min(len(board.top), 3))
	board.json = sim.write_json(board.top)
}

// Counts in characters, where Odin's len and indices count bytes
initials :: proc(name: string) -> string {
	space := sim.index_of(name, " ")
	if space < 0 do return sim.format("%c", sim.char_at(name, 0))
	return sim.format("%c%c", sim.char_at(name, 0), sim.char_at(name, space + 1))
}

@(command, dev)
wipe :: proc(_: sim.Sender, board: ^Board) {
	if sim.set_has(board.writers, "nobody") do sim.set_remove(&board.writers, "nobody")
	if sim.set_len(board.writers) > 0 do sim.set_clear(&board.writers)
	kept := sim.to_bytes(board.json) // What sim.save takes
	board^ = {}
	board.json = sim.from_bytes(kept).? or_else ""
}
