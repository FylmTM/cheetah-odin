package refused

import "cheetah:sim"

// Constants with slices in them, and files

Step :: struct {
	name: string,
	at:   []i32,
}

Plan :: struct {
	name:  string,
	steps: []Step,
}

Growing :: struct {
	steps: []Step,
	list:  [dynamic]i32,
}

One_Or_Other :: union {
	i32,
	f32,
}

Perhaps :: struct {
	steps: []Step,
	last:  One_Or_Other, //! a record can't hold a union
}

PLAN :: Plan {
	name  = "a",
	steps = {{"one", {1, 2}}},
}

GROWING :: Growing{} //! a constant of a simulation can't hold a list or a map
PERHAPS :: Perhaps{}

@(component)
Planned :: struct {
	plan: Plan, //! a Plan has slices in it, and is a constant's alone
}

makes_plan :: proc(n: i32) -> string {
	p := Plan { 	//! only a constant can be one
		name = sim.format("%d", n),
	}
	return p.name
}

changes_plan :: proc() -> string {
	p := PLAN
	p.name = "b" //! this can't be changed here
	return p.name
}

number_file :: proc() -> int {return len(#load("records.odin", []i32))} 	//! can't load a file as []i32
when_loop :: proc($N: int) -> int {
	when N == 3 { 	//! a `when` of this block is chosen by N
		N :: 5
		return N
	} else {
		return 0
	}
}

@(system)
plans :: proc(planned: ^Planned) {
	_ = makes_plan(1)
	_ = changes_plan()
	_ = number_file()
	_ = when_loop(3)
	_ = len(GROWING.list)
	_ = PERHAPS.steps
}
