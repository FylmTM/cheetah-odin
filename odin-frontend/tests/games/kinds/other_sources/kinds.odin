// The simulation's types as another version of it had them: ../tests checks that none is read as if it were the match's.
package other

import "cheetah:sim"

Suit :: enum { Clubs, Diamonds, Spades = 7 } // A member of another name
Part :: struct { id: i32, weight: f64, name: string }

Counter :: struct { n: i8 } // Kept in as many bytes in the match
Tag :: struct { n: i32 }    // A field more
Heard :: struct { calls: i32, last: string, sender: sim.Player_Id, list: [dynamic]i32, part: Part, suit: Suit, small: i8, jumps, holds: i32, move: [2]f32, aim: f32 }
More :: struct { field: sim.Grid2(i32), deep: sim.Grid3(u8), random: sim.Random, work: sim.Task, box: sim.Color, level: Level } // A rectangle's four numbers
Level :: distinct i32
Main :: struct {}

Couple :: struct($T: typeid) { two: [2]T }
Own_Couple :: distinct Couple(i32)
Generic :: struct { field: sim.Grid2(i8), set: sim.Set(i16), pair: Couple(i8), ref: sim.Ref(Tag), own: Own_Couple, maybe: Maybe(Couple(Suit)), tiny: Small, score: i32 }
Small :: enum i8 { One, Two } // The same names in the same bytes, for other numbers
Odd :: struct { input_: u8 } // What the match itself calls the field, and narrower
