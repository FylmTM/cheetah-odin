package state_new
Pointed :: struct { new: [5]i32, ring: Ring, u: union { int, ^f32 }, map_: map[int]^f32, list: [dynamic]^f32, all: ^[3]f32, at: ^f32, spot: [3]f32, a: i32 }
Ring :: struct { next: ^Ring, n: int }
Untold :: struct { new: f32, n: int, deep: [dynamic]struct { x: int, what: any } }
Blurred :: struct { new: f32, n: int, one_of: struct #raw_union { number: int, at: ^int } }
Dot :: struct { x: f32, at: ^f32 }
Columns :: struct { new: [5]f32, spot: [3]f32, slice: #soa[]Dot, list: #soa[dynamic]Dot, fixed: #soa[4]Dot, first: #soa^#soa[4]Dot }
Bits :: struct { n: int, b: bit_field u32 { a: int | 6, c: uint | 6 } }
Many :: struct { new: [3]i32, spot: [4]i32, a: i32, many: [^]i32, none: [^]i32, outside: [^]i32 }

Piece :: struct { n: int } // Both packages have one, for a union of the two
