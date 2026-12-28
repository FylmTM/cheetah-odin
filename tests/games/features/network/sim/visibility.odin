// Hiding a private entity from other players.
package features
import "cheetah:sim"

@(on)
private_pawn :: proc(joined: sim.Player_Joined) {
	group := sim.create_group(sim.only(joined.player))
	sim.spawn(Pawn{}, sim.Owner{joined.player}, sim.Visibility{group = group})
}
