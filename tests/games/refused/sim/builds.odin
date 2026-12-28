// What isn't the same in every build: the match is translated once, and the view that shares these is built with other
// flags
package refused

import "cheetah:sim"
import "core:time"

when ODIN_OPTIMIZATION_MODE == .Speed { 	//! BONUS is by ODIN_OPTIMIZATION_MODE here
	BONUS :: 30
} else {
	BONUS :: 5
}

FAST :: ODIN_DEBUG == false
when FAST { 	//! quick is by ODIN_DEBUG here
	quick :: proc() -> i32 {return 1}
} else {
	quick :: proc() -> i32 {return 2}
}

when #config(EXTRA, false) {
	@(system)
	extra :: proc(time: sim.Time) {}
}

when #config(EXTRA, true) { 	//! extra_two is by #config here
	@(system)
	extra_two :: proc(time: sim.Time) {}
}

when time.IS_SUPPORTED { 	//! CLOCK is by time.IS_SUPPORTED here
	CLOCK :: 1
}

@(system)
uses_builds :: proc() {_ = i32(BONUS) + quick() + CLOCK}
@(system)
uses_system :: proc() {
	n := 0
	when ODIN_OS == .Windows do n += 1 //! ODIN_OS isn't the same in every build
	when size_of(int) == 8 do n += 1
}

SIZED :: [8 when ODIN_DEBUG else 4]u8
Holder :: struct {
	inner: SIZED,
}

@(system)
uses_size :: proc() {
	n := 0
	when size_of(Holder) == 8 do n += 1 //! ODIN_DEBUG isn't the same in every build
	when size_of(sim.Entity) == 8 do n += 1
}

@(system)
uses_own :: proc() {
	OWN :: ODIN_DEBUG //! ODIN_DEBUG isn't the same in every build
	when OWN do _ = 1
}

@(system)
uses_ternary :: proc() {
	m := 3 when FAST else 4 //! ODIN_DEBUG isn't the same in every build
	_ = m
}

// The view's own can be of any build
when ODIN_DEBUG {
	only_native :: proc() -> string {
		return "debug"
	}
} else {
	only_native :: proc() -> string {
		return "release"
	}
}

// A parameter or a field of a flag's name isn't the flag, and doesn't hide it from what's declared outside
Flagged :: struct {
	FAST: int,
}

Speeds :: enum {
	FAST,
	Slow,
}

MORE :: FAST
when FAST { 	//! TIMES is by ODIN_DEBUG here
	TIMES :: 1
} else {
	TIMES :: 2
}

hidden_flag :: proc(FAST: bool) -> int {
	when MORE { 	//! ODIN_DEBUG isn't the same in every build
		return TIMES
	} else {
		return 3
	}
}

hidden_flag_too :: proc(FAST: bool) -> int {return TIMES}
@(system)
flags_and_fields :: proc() {
	n := hidden_flag(true) + hidden_flag_too(true)
	when size_of(Flagged) == 8 do n += 1
	when int(Speeds.FAST) == 0 do n += 1
	_ = n
}

// What a type depends on, asked for by way of a constant, a variable or a procedure
TYPED: [2 when ODIN_DEBUG else 1]int : {}
typed_variable: [2 when ODIN_DEBUG else 1]int
typed_result :: proc() -> [2 when ODIN_DEBUG else 1]int {return {}}
SET: [#config(COUNT, 1)]int : {}
@(system)
asks_0 :: proc() {
	when len(TYPED) == 1 do _ = 1 //! ODIN_DEBUG isn't the same in every build
}

@(system)
asks_1 :: proc() {
	when len(typed_variable) == 1 do _ = 1 //! ODIN_DEBUG isn't the same in every build
}

@(system)
asks_2 :: proc() {
	when len(typed_result()) == 1 do _ = 1 //! ODIN_DEBUG isn't the same in every build
}

@(system)
asks_3 :: proc() {
	when len(SET) == 1 do _ = 1 //! #config isn't the same in every build
}

// Names that only look like a flag
asked_flag :: proc($FAST: bool) -> int {
	M :: int(FAST)
	when FAST {
		return M
	} else {
		return 1 when FAST else 2
	}
}

Label :: enum {
	FAST,
	Other = FAST,
}

@(system)
like_a_flag :: proc() {
	inner :: proc(FAST: int) -> int {return FAST}
	labelled :: Flagged {
		FAST = 1,
	}
	n := asked_flag(true) + asked_flag(false) + inner(1) + labelled.FAST
	when size_of(Flagged{FAST = 1}) == 8 do n += 1
	when int(Label.Other) == 0 do n += 1
	_ = n
}
