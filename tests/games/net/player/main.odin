// A player of ../sim without a window, for tests/net.odin: it walks as a script says and writes down what it was told.
//
//	player --match <folder> --frames <n> [--record <file>] [--host <port> | --connect <address:port>] and what else match.start takes
package player

import "cheetah:match"
import "cheetah:sim"
import "core:fmt"
import "core:os"
import "core:strconv"
import "core:time"
import game "game:sim"

Step :: struct {
	who:  [2]u64,
	line: i32,
}

State :: struct {
	shown, plain, shown_verified, plain_verified: map[Step]int, // How often each was heard
	guesses:                                      i32, // The most ticks of guesses anybody was seen with
	hands:                                        int, // The most of them at once
	purses:                                       int,
	strangers:                                    int, // Hands and purses that aren't this player's, seen on any frame
	screens:                                      i32, // Of another player, the most that this machine ever had
	// Of guesses in the world the server confirmed, the most, and frames in which that one was behind
	sure, behind:                                 int,
	present:                                      int, // The most players at once
}

// Frames in which a key is held
WALKS := [?][2]int{{30, 70}, {90, 115}, {210, 240}, {300, 350}, {400, 460}, {520, 560}}
PRESS :: 130

main :: proc() {
	folder, record := "", ""
	frames := 0
	given := make([dynamic]string)
	for i := 1; i < len(os.args); i += 1 {
		switch os.args[i] {
		case "--match":
			i += 1
			folder = os.args[i]
		case "--record":
			i += 1
			record = os.args[i]
		case "--frames":
			i += 1
			frames, _ = strconv.parse_int(os.args[i])
		case:
			append(&given, os.args[i])
		}
	}
	match.only_this_machine(whatever = true)
	m: match.Match
	if why, ok := match.start(&m, folder, given[:], "net"); !ok {
		fmt.eprintln(why)
		os.exit(1)
	}
	match.check_desync(&m)
	if record != "" do match.keep(&m, 1)
	s: State
	last := time.tick_now()
	in_match := 0 // Frames
	for began := last; in_match < frames; {
		free_all(context.temp_allocator)
		input: match.Input
		for w in WALKS {
			if in_match >= w[0] && in_match < w[1] do match.key_set(&input, .D, true, in_match == w[0])
		}
		if in_match == PRESS do match.key_set(&input, .Space, true, true)
		now := time.tick_now()
		match.frame(&m, min(f32(time.duration_seconds(time.tick_diff(last, now))), 0.25), &input)
		last = now
		if m.packet.in_match {
			in_match += 1
			// On a dedicated server: what others join this match by
			if in_match == 60 {
				status := match.status(&m)
				fmt.println("room", match.text_of(status.room_bytes[:]))
			}
			look(&s, &m)
		} else if in_match > 0 || time.tick_since(began) > 30 * time.Second {
			fmt.eprintln("no match:", match.status(&m))
			os.exit(1)
		}
		time.sleep(max(0, 16 * time.Millisecond - time.tick_since(now)))
	}
	tell(&s, &m)
	if record != "" {
		data := match.recording(&m)
		if data == nil || os.write_entire_file(record, data) != nil {
			fmt.println("NOT RECORDED")
			os.exit(3)
		}
	}
	problems := m.problems
	match.stop(&m)
	if problems > 0 do os.exit(4)
}

look :: proc(s: ^State, m: ^match.Match) {
	step :: proc(who: sim.Entity, line: i32) -> Step {return {{who.birth, who.lineage}, line}}
	hands, purses, players := match.rows(m, game.Hand), match.rows(m, game.Purse), match.rows(m, game.Player)
	s.hands, s.purses, s.present = max(s.hands, len(hands)), max(s.purses, len(purses)), max(s.present, len(players))
	for hand in hands {
		if !hand.mine do s.strangers += 1
	}
	for purse in purses {
		if !purse.mine do s.strangers += 1
	}
	for player in players {
		s.guesses = max(s.guesses, player.guessed)
		if !player.mine do s.screens = max(s.screens, player.screens)
	}
	for e in match.events(m, game.Stepped) do s.shown[step(e.self, e.line)] += 1
	for e in match.events(m, game.Stepped_Plain) do s.plain[step(e.self, e.line)] += 1
	for row in match.rows(m, game.Player, .Verified) {
		s.sure = max(s.sure, int(row.guessed))
		one, there := match.get(m, row.entity, game.Player, .Verified)
		if !there ||
		   one != row.component ||
		   !match.exists(m, row.entity, .Verified) ||
		   match.singleton(m, game.Match, .Verified).rounds > match.singleton(m, game.Match).rounds {
			s.sure += 1000
		}
	}
	if m.confirmed.tick < m.packet.tick && m.confirmed.in_match do s.behind += 1
	for e in match.events(m, game.Stepped, .Verified) do s.shown_verified[step(e.self, e.line)] += 1
	for e in match.events(m, game.Stepped_Plain, .Verified) do s.plain_verified[step(e.self, e.line)] += 1
}

// Lines of a name and a number
tell :: proc(s: ^State, m: ^match.Match) {
	twice :: proc(of: map[Step]int) -> (n: int) {
		for _, times in of {
			if times > 1 do n += 1
		}
		return
	}
	missed := 0 // Both events are sent together, so whoever hears one for certain hears the other
	for key in s.shown_verified {
		if key not_in s.plain_verified do missed += 1
	}
	for key in s.plain_verified {
		if key not_in s.shown_verified do missed += 1
	}
	status := match.status(m)
	say :: proc(name: string, n: int) {fmt.println(name, n)}
	say("hands", s.hands)
	say("purses", s.purses)
	say("strangers", s.strangers)
	say("guesses", int(s.guesses))
	say("present", s.present)
	say("shown", len(s.shown))
	say("shown_twice", twice(s.shown))
	say("plain_twice", twice(s.plain))
	say("verified", len(s.shown_verified))
	say("plain_verified", len(s.plain_verified))
	say("verified_twice", twice(s.shown_verified) + twice(s.plain_verified))
	say("missed", missed)
	say("screens", int(s.screens))
	say("sure", s.sure)
	say("behind", s.behind)
	say("ran_again", int(status.again_ticks))
	say("resyncs", int(status.resyncs))
	say("world_resends", int(status.world_resends))
	say("repairs", int(status.repairs))
	say("disconnects", int(status.disconnects))
	for p in match.rows(m, game.Player) {
		n := transmute(i32)p.number
		of :: proc(n: i32, name: string, value: i32) {fmt.printfln("%d.%s %d", n, name, value)}
		of(n, "guessed", p.guessed)
		of(n, "held", p.held)
		of(n, "pressed", p.pressed)
		of(n, "starts", p.starts)
		of(n, "stops", p.stops)
		of(n, "aim", p.aim)
		of(n, "names", p.names)
		of(n, "told", p.told)
	}
	say("left", len(match.rows(m, game.Player)))
}
