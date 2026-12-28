// What a player sends into the match: commands and the input.
package match

import "cheetah:sim"

// Whether the match has a command by this name: a release has none that are marked `dev`
has_command :: proc(m: ^Match, name: string) -> bool {
	type := type_named(&m.layout, command_name(&m.layout, name))
	for c in m.layout.commands {
		if type >= 0 && c.type == type do return true
	}
	return false
}

// Sends a command by its name, its values in a struct of the same fields: the game's generated `commands` package calls
// this with the right ones. False says why in the messages.
send_command :: proc(m: ^Match, name: string, value: $T, to := sim.NONE, loc := #caller_location) -> bool {
	b := bind(m, T, command_name(&m.layout, name))
	if !can_give(m, b, {.Command}, "send_command", loc) do return false
	value := value
	bytes := give_whole(m, b, &value)
	if unfit(m, "%s wasn't sent", name) do return false
	if m.api.command(m.handle, u32(b.type), to.birth, to.lineage, raw_data(bytes), u32(len(bytes))) do return true
	problem(m, "%s %s", name, m.api.refused(m.handle))
	return false
}

// The input this machine's player sends from the next tick on, until it's set again. The simulation's @(sample)
// procedure starts from it.
set_input :: proc(m: ^Match, input: $T, loc := #caller_location) -> bool {
	b := bind(m, T)
	if !can_give(m, b, {.Input}, "set_input", loc) do return false
	input := input
	bytes := give_whole(m, b, &input)
	if unfit(m, "the input wasn't set") do return false
	if m.api.local_value(m.handle, u32(b.type), 0, 0, raw_data(bytes), u32(len(bytes))) do return true
	problem(m, "the input wasn't set: %s", m.api.refused(m.handle))
	return false
}
