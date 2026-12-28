// JSON, bytes and numbers out of text. `report` runs natively too, and has to say the same there.
package more

import "cheetah:sim"

Mode :: enum {
	Casual,
	Ranked,
	Custom = 7,
}

Limits :: struct {
	min, max: i32,
}

Lobby :: struct {
	id, name:    string,
	players:     i32,
	tags:        [dynamic]string,
	max_players: i32 `purr:"json=maxPlayers"`,
	open:        bool,
	rating:      f32,
	created:     i64,
	flags:       u8,
	grade:       rune,
	mode:        Mode,
	limits:      Limits,
	scores:      [3]i32,
	counts:      map[string]i32,
	history:     [dynamic]Limits,
	event:       i32, // A word of Purr's own: the JSON has it as it's called here
	maybe:       Maybe(i32),
	at:          [2]f32,
	by_mode:     map[Mode]i32,
}

@(singleton)
Words :: struct {
	written, again, report, bare, list: string,
	refused, taken:                     i32,
	lobby:                              Lobby,
	back:                               string,
}

TEXT :: ` { "name" : "Lobby \"one\"", "id":"a1", "players": 3 , "tags":["fast","","new\nline"], "maxPlayers":16,"open":true,
	"rating":0.1,"created":-9007199254740993,"flags":255,"grade":"é","mode":"Custom","limits":{"max":5},"scores":[1,2,3],
	"counts":{"a":1,"b":2,"a":3},"history":[{"min":2},{},null],"extra":{"deep":[1,{"x":null},"s",true,false,1e5]},"event":12,"maybe":4,"at":[1.5,2],
	"by_mode":{"Ranked":5}}`

reads :: proc(words: ^Words, text: string) {
	if _, ok := sim.read_json(text, Lobby).?; ok {
		words.taken += 1
	} else {
		words.refused += 1
	}
}

@(system)
json :: proc(words: ^Words, time: sim.Time) {
	if time.tick != 1 do return
	lobby := sim.read_json(TEXT, Lobby).? or_else Lobby{id = "failed"}
	words.written = sim.write_json(lobby)
	if again, ok := sim.read_json(sim.to_bytes(words.written), Lobby).?; ok do words.again = sim.write_json(again)
	// Its own: `words.lobby = lobby` would share the lists
	words.lobby = sim.read_json(words.written, Lobby).? or_else Lobby{}
	bare := sim.read_json("{}", Lobby).? or_else Lobby{id = "failed"}
	words.bare = sim.write_json(bare)
	for text in ([]string{"", "null", "[]", "{", "{\"players\":\"3\"}", "{\"players\":3.5}", "{\"players\":2147483648}", "{\"flags\":256}", "{\"mode\":\"Nope\"}", "{\"id\":\"a\",}"}) {
		reads(words, text)
	}
	for text in ([]string{"{}", "{\"players\":3.0}", "{\"mode\":7}", "{\"what\":[]}"}) do reads(words, text)
	list := sim.read_json("[{\"min\":4},{\"max\":2}]", [dynamic]Limits).? or_else [dynamic]Limits{}
	words.list = sim.write_json(list)
	words.report = report()
	words.back = sim.from_bytes(sim.to_bytes(words.report)).? or_else "no text"
}

// The same in the match and out of it
report :: proc() -> string {
	text := ""
	for s in ([]string{"42", "-2147483648", "2147483648", "", "-", " 1", "1 ", "+1", "1.0", "0x10", "007", "-0", "1_0", "9223372036854775807", "-9223372036854775808", "9223372036854775808", "é"}) {
		a, a_ok := sim.parse_i32(s)
		b, b_ok := sim.parse_i64(s)
		text = sim.format("%s%s:%v %v %v %v;", text, s, a, a_ok, b, b_ok)
	}
	for s in ([]string{"-12.5", ".5", "5.", "1e-3", "2.5E+10", "0003", "", ".", "1e", "1e400", "NaN", "inf", "1f", " 1", "+1", "3.4028235e38", "3.4028236e38", "1e-60", "16777217", "0.1", "1e308", "1.7976931348623157e308"}) {
		a, a_ok := sim.parse_f32(s)
		b, b_ok := sim.parse_f64(s)
		text = sim.format("%s%s:%v %v %v %v;", text, s, a, a_ok, b, b_ok)
	}
	for s in ([]string{"a,b,,c", "", ",", "none", "é,€", ",,a"}) {
		pieces := sim.split(s, ",")
		text = sim.format("%s%d", text, len(pieces))
		for p in pieces do text = sim.format("%s[%s]", text, p)
	}
	text = sim.format(
		"%s %d %d %d",
		text,
		len(sim.split("abc", "")),
		len(sim.split("one--two--", "--")),
		len(sim.split("aaa", "aa")),
	)
	for s in ([]string{" a b\t\n", "", "  ", "é ", "\r\nx"}) do text = sim.format("%s<%s>", text, sim.trim(s))
	for b in ([][3]u8{{0x41, 0x42, 0x43}, {0xE2, 0x82, 0xAC}, {0xC3, 0x41, 0x41}, {0xED, 0xA0, 0x80}, {0xE0, 0x80, 0x80}, {0xFF, 0x20, 0x20}}) {
		bytes: [dynamic]u8
		for i in 0 ..< 3 do append(&bytes, b[i])
		if s, ok := sim.from_bytes(bytes).?; ok {
			text = sim.format("%s{{%s %d}}", text, s, len(sim.to_bytes(s)))
		} else {
			text = sim.format("%s{{no}}", text)
		}
	}
	return text
}
