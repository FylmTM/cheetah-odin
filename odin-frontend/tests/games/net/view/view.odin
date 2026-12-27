// Nothing to see: it writes down what this machine was told, for tests/net.sh.
package view

import "core:fmt"
import "cheetah:app"
import "cheetah:match"
import "cheetah:sim"
import game "game:sim"

Step :: struct { who: [2]u64, line: i32 }
Heard :: struct { shown, plain, shown_verified, plain_verified: map[Step]int }

State :: struct {
	using heard: Heard,
	frames:      int,
	guesses:     i32, // The most ticks of guesses anybody was seen with
	hands:       int, // The most of them at once
	strangers:   int, // Hands and purses that aren't this player's, seen on any frame
	purses:      int,
	rounds:      int,
	screens:     i32, // Of another player, the most that this machine ever had
	sure, behind: int, // Of guesses in the world the server confirmed, the most, and frames in which that one was behind
	present:     int, // The most players at once
}

@(export)
cheetah_view :: proc() -> app.View { return app.view(State, start, frame, stop) }

start :: proc(s: ^State, a: ^app.App) {}

step :: proc(who: sim.Entity, line: i32) -> Step { return {{who.birth, who.lineage}, line} }

frame :: proc(s: ^State, a: ^app.App) {
	s.frames += 1
	hands := match.rows(a.m, game.Hand)
	purses := match.rows(a.m, game.Purse)
	s.hands = max(s.hands, len(hands)); s.purses = max(s.purses, len(purses))
	for hand in hands do if !hand.mine do s.strangers += 1
	for purse in purses do if !purse.mine do s.strangers += 1
	for player in match.rows(a.m, game.Player) {
		s.guesses = max(s.guesses, player.guessed)
		if !player.mine do s.screens = max(s.screens, player.screens)
	}
	s.present = max(s.present, len(match.rows(a.m, game.Player)))
	for e in match.events(a.m, game.Stepped) do s.shown[step(e.self, e.line)] += 1
	for e in match.events(a.m, game.Stepped_Plain) do s.plain[step(e.self, e.line)] += 1
	for row in match.rows(a.m, game.Player, .Verified) {
		s.sure = max(s.sure, int(row.guessed))
		one, there := match.get(a.m, row.entity, game.Player, .Verified)
		if !there || one != row.component || !match.exists(a.m, row.entity, .Verified) || match.singleton(a.m, game.Match, .Verified).rounds > match.singleton(a.m, game.Match).rounds do s.sure += 1000
	}
	if a.m.confirmed.tick < a.m.packet.tick && a.m.confirmed.in_match do s.behind += 1
	for e in match.events(a.m, game.Stepped, .Verified) do s.shown_verified[step(e.self, e.line)] += 1
	for e in match.events(a.m, game.Stepped_Plain, .Verified) do s.plain_verified[step(e.self, e.line)] += 1
	s.rounds += len(match.events(a.m, game.Round, .Verified))
}

// Both events are sent together, so whoever hears one for certain hears the other
missed :: proc(s: ^State) -> (n: int) {
	for key in s.shown_verified do if key not_in s.plain_verified do n += 1
	for key in s.plain_verified do if key not_in s.shown_verified do n += 1
	return
}
twice :: proc(of: map[Step]int) -> (n: int) { for _, times in of do if times > 1 do n += 1; return }

stop :: proc(s: ^State, a: ^app.App) {
	server := match.status(a.m).server
	fmt.printfln(`NET {{"server": %v, "hands": %d, "purses": %d, "strangers": %d, "guesses": %d, "rounds": %d, "shown": %d, "shown_twice": %d, "plain_twice": %d, "verified": %d, "plain_verified": %d, "verified_twice": %d, "missed": %d, "screens": %d, "present": %d, "repairs": %d, "sure": %d, "behind": %d}}`,
		server, s.hands, s.purses, s.strangers, s.guesses, s.rounds, len(s.shown), twice(s.shown), twice(s.plain), len(s.shown_verified), len(s.plain_verified), twice(s.shown_verified) + twice(s.plain_verified), missed(s), s.screens, s.present, match.status(a.m).repairs, s.sure, s.behind)
	for key, times in s.shown do if times > 1 do fmt.println("AGAIN", key, times)
	for player in match.rows(a.m, game.Player) do fmt.printfln("PLAYER %v at=%d guessed=%d held=%d pressed=%d walks=%d/%d aim=%d names=%d screens=%d told=%d", player.number, player.at, player.guessed, player.held, player.pressed, player.starts, player.stops, player.aim, player.names, player.screens, player.told)
	delete(s.shown); delete(s.plain); delete(s.shown_verified); delete(s.plain_verified)
}
