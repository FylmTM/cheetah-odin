package carry_library

import "../parts"
import other "../new"

Piece :: struct { n: int, added: bool }
Twin :: struct { x: union { Piece, other.Piece } }

@(export)
case_parts :: proc() -> []parts.Part {
	@(static) all: [1]parts.Part
	all[0] = parts.part("changed twin", Twin, nil, proc(s: ^Twin) -> string {
		if (s.x == Piece{7,false}) do return ""
		if (s.x == other.Piece{7}) do return "state_new.Piece{7}"
		return "unexpected tag or payload"
	})
	return all[:]
}
