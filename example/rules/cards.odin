// Secrets: what a player isn't sent can't be found in their machine's memory either
package rules

import "cheetah:sim"

// On an entity of its own, which only its player is sent
@(component)
Card :: struct {
	value:   i32,
	group:   sim.Visibility_Group,
	seen_by: sim.Audience,
}

// On the player, whom everybody sees, and only this component is hidden: see `join` in game.odin
@(component)
Purse :: struct {
	coins: i32,
}

@(on)
deal :: proc(joined: sim.Player_Joined, game: ^Game) {
	if joined.scene != sim.NONE do return
	mine := sim.only(joined.player)
	group := sim.create_group(mine)
	sim.spawn(Card{sim.next_int(&game.random, 1, 14), group, mine}, sim.Owner{joined.player}, sim.Visibility{group})
}

@(row)
Card_Row :: struct {
	entity: sim.Entity,
	card:   Card,
	owner:  sim.Owner,
}

@(on)
turn_card :: proc(used: Used, cards: []Card_Row, players: []Player_Row, world: ^sim.World) {
	if used.station != .Cards do return
	for row in cards {
		if row.owner.player == used.player {
			if card, ok := sim.edit(world, row.entity, Card); ok {
				shown := false
				for other in players {
					if other.owner.player != used.player && sim.audience_has(card.seen_by, other.owner.player) {
						shown = true
					}
				}
				card.seen_by = sim.only(used.player) if shown || used.again else sim.everyone()
				sim.set_group(card.group, card.seen_by)
			}
		}
	}
}

// Shows it to one more, or to one less. `secret`: nobody but the match's machine is sent this command
@(command, channel = Channel.Whispers, secret)
show_card :: proc(whom: sim.Player_Id, show: bool = true, card: ^Card, _: sim.Owned) {
	if show {
		sim.audience_add(&card.seen_by, whom)
	} else {
		sim.audience_remove(&card.seen_by, whom)
	}
	sim.set_group(card.group, card.seen_by)
}

// The first two players share this one, and it's hidden from all while the match is slow
@(singleton)
Shared :: struct {
	group: sim.Visibility_Group,
}

@(component)
Secret :: struct {
	text: string,
}

@(on)
make_secret :: proc(_: sim.Early_Spawned, _: sim.With(Main), shared: ^Shared) {
	shared.group = sim.create_group(sim.these({sim.player(0), sim.player(1)}))
	seen := sim.Visibility{shared.group}
	sim.restrict(&seen, shared.group, Secret)
	sim.spawn(Secret{"only the first two know"}, seen)
}

@(on)
hide_secret :: proc(slowed: Slowed, shared: Shared) {
	sim.set_group(shared.group, sim.nobody() if slowed.to < 1 else sim.these({sim.player(0), sim.player(1)}))
}

@(on)
card_gone :: proc(_: sim.Destroyed, card: Card) {sim.destroy_group(card.group)}
