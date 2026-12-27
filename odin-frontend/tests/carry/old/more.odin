package state_old
Pointed :: struct { a: i32, spot: [3]f32, at: ^f32, all: ^[3]f32, list: [dynamic]^f32, map_: map[int]^f32, u: union { int, ^f32 }, ring: Ring }
Ring :: struct { next: ^Ring, n: int }
Untold :: struct { n: int, deep: [dynamic]struct { x: int, what: any } }
Blurred :: struct { n: int, one_of: struct #raw_union { number: int, at: ^int } }
Dot :: struct { x: f32, at: ^f32 }
Columns :: struct { spot: [3]f32, slice: #soa[]Dot, list: #soa[dynamic]Dot, fixed: #soa[4]Dot, first: #soa^#soa[4]Dot }
Bits :: struct { b: bit_field u32 { a: int | 5, c: uint | 7 }, n: int }
Many :: struct { a: i32, spot: [4]i32, many: [^]i32, none: [^]i32, outside: [^]i32 }

Piece :: struct { n: int } // Both packages have one, for a union of the two
