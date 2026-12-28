// Who gets to know of an entity. What a player isn't sent can't be found in their machine's memory either.
package sim

@(purr = "Audience")
Audience :: struct {
	_: i32,
}

@(purr = "VisibilityGroup")
Visibility_Group :: struct {
	_: u64,
}

// Whom an entity is sent to. Whom it isn't sent to can't find it in their machine's memory either.
@(purr = "Visibility", component)
Visibility :: struct {
	group: Visibility_Group,
}

@(purr = "Audience.All", simulation, reads)
everyone :: proc() -> Audience {only_in_a_match()}
@(purr = "Audience.None", simulation, reads)
nobody :: proc() -> Audience {only_in_a_match()}
@(purr = "Audience.Only({0})", simulation, reads)
only :: proc(player: Player_Id) -> Audience {only_in_a_match()}
@(purr = "Audience.From({0})", simulation, reads)
these :: proc(players: []Player_Id) -> Audience {only_in_a_match()}
@(purr = "{0}.Add({1})", simulation)
audience_add :: proc(audience: ^Audience, player: Player_Id) {only_in_a_match()}
@(purr = "{0}.Remove({1})", simulation)
audience_remove :: proc(audience: ^Audience, player: Player_Id) {only_in_a_match()}
@(purr = "{0}.Contains({1})", simulation, reads)
audience_has :: proc(audience: Audience, player: Player_Id) -> bool {only_in_a_match()}
@(purr = "Visibility.CreateGroup({0})", simulation)
create_group :: proc(audience: Audience) -> Visibility_Group {only_in_a_match()}
@(purr = "Visibility.Set({0}, {1})", simulation)
set_group :: proc(group: Visibility_Group, audience: Audience) {only_in_a_match()}
// What still has the group is hidden from everyone then.
@(purr = "Visibility.DestroyGroup({0})", simulation)
destroy_group :: proc(group: Visibility_Group) {only_in_a_match()}
// One component of the entity for this audience alone.
restrict :: proc {
	restrict_to,
	restrict_group,
}

@(purr = "{0}.Set<{C}>({1})", simulation)
restrict_to :: proc(visibility: ^Visibility, audience: Audience, $C: typeid) {only_in_a_match()}
@(purr = "{0}.Set<{C}>({1})", simulation)
restrict_group :: proc(visibility: ^Visibility, group: Visibility_Group, $C: typeid) {only_in_a_match()}
