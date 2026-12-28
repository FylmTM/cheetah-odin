// The function that's being written, its scopes and the local names in them.
package compiler

import "core:fmt"
import "core:odin/ast"

Local_Kind :: enum {
	Variable,
	Parameter, // By value: it never changes
	Pointer, // A `^T` parameter, or a local pointer: another name for a place
	Constant,
	Type,
	Procedure, // A parameter of a procedure type, or a procedure declared inside another
	Query,
	Row,
}

Local :: struct {
	name:       string,
	kind:       Local_Kind,
	type:       ^Type,
	text:       string, // Purr, for a variable its name
	place:      Operand,
	offset:     int, // Where it's declared
	file:       ^Source_File,
	row:        ^Row,
	asked:      []bool, // Of a query and its rows: which of their fields something uses
	split:      []string, // Of a row that's a parameter: its fields' names
	decl:       ^Decl, // A procedure's
	read_only:  bool, // A `[]T` parameter that nothing in the procedure writes through
	narrow:     string, // Its text as a Purr int, when it always fits one
	steady:     bool, // A variable that never changes
	live:       bool, // A parameter of a system's: the match's own, which something else can change
	raw:        string, // An input's name in Purr, whose values `text` has in a struct
	raw_used:   bool,
	any_offset: bool,
	itself:     bool, // A singleton's parameter
	born:       int, // A pointer's: how much had been changed when it was made
	made:       int, // Which it is of all that have been declared
}

// The places that have been changed up to the statement that's being lowered, by their texts in Purr, in that order.
// Of two branches, neither sees the other's
Changes :: struct {
	writes: [dynamic]string,
	aside:  [dynamic]string, // Those of the branches beside this one
	whole:  [dynamic]string, // Those that were given another value whole, or could be
	late:   [dynamic]string, // Those before a break, for what's after the loop
	log:    [dynamic]string, // All of them, whichever way they were on
}

Function :: struct {
	decl:                         ^Decl,
	env:                          Env,
	instance:                     ^Instance,
	scopes:                       [dynamic]map[string]^Local,
	names:                        map[string]bool,
	temps:                        int,
	results:                      []^Type,
	named:                        [dynamic]^Local, // The results' variables, when they have names
	targets:                      [dynamic]^Target,
	// One whose values go into a singleton's fields, each by itself: Purr can't copy a grid
	filled:                       ^ast.Comp_Lit,
	assigned:                     Assigned, // What the whole of it assigns to
	effects:                      bool, // It changes something it was given, or the match
	waits:                        bool, // A task
	system:                       string, // What runs it, for errors; "" for a helper
	defers:                       [dynamic]Deferred,
	constant:                     bool, // No procedure at all: the value of a constant
	copied:                       ^ast.Expr, // Is put somewhere, and Purr copies it there
	target:                       ^ast.Node, // What's being changed: a place, and not what's in it
	pin:                          int, // Above 0: a place outlives this statement, so what its indices are now is kept
	generic:                      bool, // Odin's export has the generic procedure, not this instance of it
	holders:                      int,
	held:                         [dynamic]Held,
	raised:                       [dynamic]Raised,
	serial:                       int,
	clauses:                      []^ast.Case_Clause,
	next_clause:                  ^ast.Case_Clause,
	using changes:                Changes, // So far
	made:                         int, // How many names have been declared
	uses:                         [dynamic]Pointer_Use,
	clause_defers, clause_scopes: int, // How many there were when the case began
	clause_types:                 map[string]^Type,
	outside:                      [dynamic]map[string]^Type, // `env.types` before each scope
}

// A scope's constants are what a generic name was around it, so what's known of those goes with it too
push_scope :: proc(c: ^Compiler) {
	append(&c.f.scopes, map[string]^Local{})
	append(&c.f.outside, c.f.env.types)
}

pop_scope :: proc(c: ^Compiler) {
	pop(&c.f.scopes)
	c.f.env.types = pop(&c.f.outside)
}

find_local :: proc(c: ^Compiler, name: string) -> ^Local {
	#reverse for s in c.f.scopes {
		if l, ok := s[name]; ok do return l
	}
	return nil
}

// A name for the Purr function that nothing else in it has
fresh_name :: proc(c: ^Compiler, name: string) -> string {
	base := safe_name(name)
	result := base
	for i := 2; c.f.names[result] || c.taken[result] || global_uses(c, result, true); i += 1 {
		result = fmt.aprintf("%s_%d", base, i)
	}
	c.f.names[result] = true
	c.inside[result] = true
	return result
}

// Whether something at the top of a package could come to have this name in Purr. A procedure that's called by its
// title there leaves its own name to others
global_uses :: proc(c: ^Compiler, name: string, titled := false) -> bool {
	for p in c.ordered {
		if !p.api {
			if d, found := p.scope[name]; found && (!titled || d.kind != .Procedure || global_name(c, d) == name) {
				return true
			}
			for d in p.private {
				if d.name == name && (!titled || d.kind != .Procedure || global_name(c, d) == name) do return true
			}
		}
	}
	return false
}

declare :: proc(c: ^Compiler, l: Local) -> ^Local {
	result := new(Local)
	result^ = l
	result.born = len(c.f.writes)
	c.f.made += 1
	result.made = c.f.made
	c.f.scopes[len(c.f.scopes) - 1][l.name] = result
	return result
}

temp_name :: proc(c: ^Compiler) -> string {
	c.f.temps += 1
	return fmt.aprintf("odin_t%d", c.f.temps)
}
