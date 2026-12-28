// What a program outside of the match can't read or call: each line marked `//! text` is refused with that text, and no
// other
package view

import "cheetah:match"
import "cheetah:sim"
import "cheetah:vehicles"
import game "game:sim"

Own_Match :: struct {
	round: i32,
}

reads :: proc(m: ^match.Match) {
	_ = match.rows(m, game.Match) //! match.rows reads a component, and Match is a singleton
	Other :: game.Match
	_ = match.rows(m, Other) //! and Other is a singleton
	_ = match.singleton(m, Own_Match) //! and Own_Match is nothing that a match has
	Own :: sim.Owner
	_ = match.singleton(m, Own) //! and Own is a component
	_ = match.rows(m, type_of(game.Match{})) //! match.rows reads a component
	_ = match.rows(m, [2]f32) //! match.rows reads a component
	_ = match.rows(m, ^game.Player) //! is nothing that a match has
	// Two with the same fields aren't taken for each other
	Mark :: game.Mark
	_ = match.singleton(m, Mark)
	_ = match.rows(m, game.Coin)
	// Not in the program
	when false {
		_ = match.rows(m, game.Match)
	}
}

writes :: proc(m: ^match.Match) {
	other: game.Match
	match.set_input(m, other) //! match.set_input reads the input, and Match is a singleton
	made :: proc() -> game.Match {return {}}
	_ = match.set_input(m, made()) //! match.set_input reads the input, and Match is a singleton
	_ = match.set_input(m, made_too()) //! and Player is a component
	_ = match.set_input(m, i32(1)) //! and i32 is nothing that a match has
	p := &other.round
	_ = match.set_input(m, p) //! &other.round is nothing that a match has
}

made_too :: proc() -> (game.Player, bool) #optional_ok {return {}, true}

calls :: proc() {
	sim.destroy(sim.NONE) //! sim.destroy runs only in a match
	kill := sim.destroy //! sim.destroy runs only in a match
	kill(sim.NONE)
	game.end_it() //! game.end_it runs only in a match: it calls sim.destroy
	game.only_declares()
	game.declares_and_calls() //! game.declares_and_calls runs only in a match
	_ = game.made_there().at //! game.made_there runs only in a match
	car: vehicles.Vehicle
	vehicles.set_engine_force(&car, 4) //! vehicles.set_engine_force runs only in a match
}

main :: proc() {
	m: match.Match
	reads(&m)
	writes(&m)
	calls()
	look(&m)
}

Shown :: match.Match
every :: match.rows
