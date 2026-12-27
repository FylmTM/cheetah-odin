package carry_library

import "../parts"
import other "../new"

Piece :: struct { n: int }
Twin :: struct { x: union { Piece, other.Piece } }

@(export)
case_parts :: proc() -> []parts.Part {
	@(static) all: [1]parts.Part
	all[0] = parts.part("changed twin", Twin, proc(s: ^Twin) { s.x = Piece{7} }, nil)
	return all[:]
}
