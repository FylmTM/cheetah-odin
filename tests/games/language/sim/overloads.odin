package language

// Which procedure of a group a call in a generic means. Outside of one Odin's checker says it, and there the frontend
// has to come to the same: what it goes by was found by asking Odin about thousands of calls, and these are some of
// them.

ov1 :: proc(a0: Maybe(Pick_Int)) -> int {return 1}
ov2 :: proc(a0: $T0) -> int {return 2}
og0 :: proc {
	ov1,
	ov2,
}

ov3 :: proc($N0: f32) -> int {return 1}
ov4 :: proc($N0: f64) -> int {return 2}
og1 :: proc {
	ov3,
	ov4,
}

ov5 :: proc(a0: Maybe(i32), a1: Maybe(int), a2: f64) -> int {return 1}
ov6 :: proc(a0: $T0, a1: $T1, a2: int) -> int {return 2}
og2 :: proc {
	ov5,
	ov6,
}

ov7 :: proc(a0: i32, a1: $T1) -> int {return 1}
ov8 :: proc(a0: Maybe(i32), a1: Maybe(f32)) -> int {return 2}
og3 :: proc {
	ov7,
	ov8,
}

ov9 :: proc(a0: bool) -> int {return 1}
ov10 :: proc(a0: Maybe(bool)) -> int {return 2}
og4 :: proc {
	ov9,
	ov10,
}

ov11 :: proc(a0: int, a1: i32 = 1) -> int {return 1}
ov12 :: proc(a0: $T0, a1: ..i32) -> int {return 2}
og5 :: proc {
	ov11,
	ov12,
}

ov13 :: proc(a0: f64, a1: map[int]i32, a2: $T2) -> int {return 1}
ov14 :: proc(a0: f32, a1: $T1, $N2: $Z2) -> int {return 2}
og6 :: proc {
	ov13,
	ov14,
}

ov15 :: proc(a0: Maybe(bool), a1: Maybe(i32)) -> int {return 1}
ov16 :: proc(a0: bool, a1: i32) -> int {return 2}
og7 :: proc {
	ov15,
	ov16,
}

ov17 :: proc(a0: i64, a1: f32, a2: $T2) -> int {return 1}
ov18 :: proc(a0: $T0, a1: $T1) -> int {return 2}
og8 :: proc {
	ov17,
	ov18,
}

ov19 :: proc(a0: $T0, a1: []i32) -> int {return 1}
ov20 :: proc(a0: Pick_Struct, a1: [3]i32) -> int {return 2}
og9 :: proc {
	ov19,
	ov20,
}

ov21 :: proc(a0: i64, a1: $T1) -> int {return 1}
ov22 :: proc(a0: i64, a1: Maybe(i32)) -> int {return 2}
og10 :: proc {
	ov21,
	ov22,
}

ov23 :: proc(a0: i32) -> int {return 1}
ov24 :: proc(a0: $T0) -> int {return 2}
og11 :: proc {
	ov23,
	ov24,
}

ov25 :: proc(a0: Maybe(bool), a1: $T1, a2: $T2) -> int {return 1}
ov26 :: proc(a0: Maybe(bool), a1: $T1, a2: f32) -> int {return 2}
og12 :: proc {
	ov25,
	ov26,
}

ov27 :: proc(a0: Pick) -> int {return 1}
ov28 :: proc(a0: Maybe(Pick)) -> int {return 2}
og13 :: proc {
	ov27,
	ov28,
}

ov29 :: proc(a0: Pick_Struct, a1: ^$P1) -> int {return 1}
ov30 :: proc(a0: Maybe(Pick_Struct), a1: ^$P1) -> int {return 2}
og14 :: proc {
	ov29,
	ov30,
}

ov31 :: proc(a0: f32, a1: int, a2: i32, a3: i32) -> int {return 1}
ov32 :: proc(a0: f64, a1: i64, a2: i32, a3: i32) -> int {return 2}
og15 :: proc {
	ov31,
	ov32,
}

ov33 :: proc(a0: i64) -> int {return 1}
ov34 :: proc(a0: $T0) -> int {return 2}
og16 :: proc {
	ov33,
	ov34,
}

ov35 :: proc(a0: Maybe(bool), a1: $T1, a2: i32) -> int {return 1}
ov36 :: proc(a0: bool, a1: $T1, a2: Maybe(i32)) -> int {return 2}
og17 :: proc {
	ov35,
	ov36,
}

ov37 :: proc(a0: $T0, a1: f32) -> int {return 1}
ov38 :: proc(a0: Maybe(f64), a1: i64) -> int {return 2}
og18 :: proc {
	ov37,
	ov38,
}

ov39 :: proc(a0: i64) -> int {return 1}
ov40 :: proc(a0: Pick, a1: Pick, a2: Pick) -> int {return 2}
og19 :: proc {
	ov39,
	ov40,
}

ov41 :: proc(a0: $S0/[]$E0, $N1: f64) -> int {return 1}
ov42 :: proc(a0: []$E0, $N1: f32) -> int {return 2}
og20 :: proc {
	ov41,
	ov42,
}

ov43 :: proc(a0: Maybe(i32)) -> int {return 1}
ov44 :: proc(a0: $T0, a1: f32 = 1, a2: i32 = 1) -> int {return 2}
og21 :: proc {
	ov43,
	ov44,
}

ov45 :: proc(a0: $T0, a1: int) -> int {return 1}
ov46 :: proc(a0: $T0, a1: u8) -> int {return 2}
og22 :: proc {
	ov45,
	ov46,
}

ov47 :: proc(a0: f32, a1: i32) -> int {return 1}
ov48 :: proc($N0: f32, a1: $T1) -> int {return 2}
og23 :: proc {
	ov47,
	ov48,
}

ov49 :: proc(a0: Maybe(int), a1: $T1, a2: u8) -> int {return 1}
ov50 :: proc(a0: int, a1: $T1, a2: $T2) -> int {return 2}
og24 :: proc {
	ov49,
	ov50,
}

ov51 :: proc(a0: $T0) -> int {return 1}
ov52 :: proc(a0: Maybe(bool)) -> int {return 2}
og25 :: proc {
	ov51,
	ov52,
}

ov53 :: proc(a0: i32) -> int {return 1}
ov54 :: proc(a0: f32) -> int {return 2}
og26 :: proc {
	ov53,
	ov54,
}

ov55 :: proc(a0: $T0, a1: Maybe(bool), a2: i32) -> int {return 1}
ov56 :: proc(a0: $T0, a1: $T1, a2: int) -> int {return 2}
og27 :: proc {
	ov55,
	ov56,
}

ov57 :: proc(a0: $T0, a1: i64, a2: $T2) -> int {return 1}
ov58 :: proc(a0: int, a1: int, a2: Maybe(bool)) -> int {return 2}
og28 :: proc {
	ov57,
	ov58,
}

ov59 :: proc(a0: Maybe(i32), a1: Maybe(i32)) -> int {return 1}
ov60 :: proc(a0: i32, a1: int) -> int {return 2}
og29 :: proc {
	ov59,
	ov60,
}

ov61 :: proc(a0: $T0, a1: rune) -> int {return 1}
ov62 :: proc(a0: $T0, a1: Maybe(rune)) -> int {return 2}
og30 :: proc {
	ov61,
	ov62,
}

ov63 :: proc(a0: u8, a1: map[int]$E1) -> int {return 1}
ov64 :: proc(a0: rune, a1: map[int]i32) -> int {return 2}
og31 :: proc {
	ov63,
	ov64,
}

ov65 :: proc(a0: string, a1: Maybe(f32)) -> int {return 1}
ov66 :: proc(a0: string, a1: f64) -> int {return 2}
og32 :: proc {
	ov65,
	ov66,
}

ov67 :: proc(a0: $T0, a1: f32) -> int {return 1}
ov68 :: proc(a0: i32, a1: i32) -> int {return 2}
og33 :: proc {
	ov67,
	ov68,
}

ov69 :: proc($N0: bool, a1: $T1) -> int {return 1}
ov70 :: proc(a0: bool, a1: f64) -> int {return 2}
og34 :: proc {
	ov69,
	ov70,
}

ov71 :: proc(a0: f64, a1: $T1) -> int {return 1}
ov72 :: proc(a0: Maybe(i32), a1: Maybe(bool)) -> int {return 2}
og35 :: proc {
	ov71,
	ov72,
}

ov73 :: proc(a0: Maybe(bool), a1: u8, a2: $T2, a3: Maybe(i32)) -> int {return 1}
ov74 :: proc(a0: Maybe(bool), a1: i32, a2: $T2, a3: i32) -> int {return 2}
og36 :: proc {
	ov73,
	ov74,
}

ov75 :: proc(a0: ^i32, a1: map[int]i32) -> int {return 1}
ov76 :: proc(a0: $T0, a1: map[int]i32) -> int {return 2}
og37 :: proc {
	ov75,
	ov76,
}

ov77 :: proc(a0: $T0) -> int {return 1}
ov78 :: proc(a0: i32, a1: i32) -> int {return 2}
og38 :: proc {
	ov77,
	ov78,
}

ov79 :: proc(a0: i32, a1: i64 = 1) -> int {return 1}
ov80 :: proc(a0: f32, a1: i32) -> int {return 2}
og39 :: proc {
	ov79,
	ov80,
}

ov81 :: proc(a0: int, a1: $T1) -> int {return 1}
ov82 :: proc(a0: u8, a1: Maybe(Pick_Struct)) -> int {return 2}
og40 :: proc {
	ov81,
	ov82,
}

ov83 :: proc(a0: f64, a1: Maybe(f64)) -> int {return 1}
ov84 :: proc(a0: u8, a1: i32) -> int {return 2}
og41 :: proc {
	ov83,
	ov84,
}

ov85 :: proc(a0: int, a1: i32) -> int {return 1}
ov86 :: proc(a0: i32, a1: f64) -> int {return 2}
og42 :: proc {
	ov85,
	ov86,
}

ov87 :: proc(a0: ..f32) -> int {return 1}
ov88 :: proc(a0: int) -> int {return 2}
ov89 :: proc(a0: i32) -> int {return 3}
og43 :: proc {
	ov87,
	ov88,
	ov89,
}

ov90 :: proc(a0: [dynamic]i32) -> int {return 1}
ov91 :: proc(a0: $S0/[dynamic]$E0) -> int {return 2}
og44 :: proc {
	ov90,
	ov91,
}

ov92 :: proc(a0: i32, a1: int) -> int {return 1}
ov93 :: proc(a0: $T0, a1: f32) -> int {return 2}
og45 :: proc {
	ov92,
	ov93,
}

ov94 :: proc(a0: i32) -> int {return 1}
ov95 :: proc($N0: i32) -> int {return 2}
og46 :: proc {
	ov94,
	ov95,
}

ov96 :: proc(a0: f64, a1: f64) -> int {return 1}
ov97 :: proc(a0: Maybe(f64), a1: f32) -> int {return 2}
og47 :: proc {
	ov96,
	ov97,
}

ov98 :: proc(a0: Maybe(Pick_Int), a1: $T1) -> int {return 1}
ov99 :: proc(a0: $T0, a1: $T1) -> int {return 2}
og48 :: proc {
	ov98,
	ov99,
}

ov100 :: proc(a0: $T0, a1: f32) -> int {return 1}
ov101 :: proc(a0: Maybe(Pick_Struct), a1: i32) -> int {return 2}
og49 :: proc {
	ov100,
	ov101,
}

ov102 :: proc(a0: f32, a1: i64) -> int {return 1}
ov103 :: proc(a0: int, a1: u8) -> int {return 2}
og50 :: proc {
	ov102,
	ov103,
}

ov104 :: proc(a0: i32, a1: f32) -> int {return 1}
ov105 :: proc(a0: $T0, a1: u8) -> int {return 2}
og51 :: proc {
	ov104,
	ov105,
}

ov106 :: proc(a0: $T0) -> int {return 1}
ov107 :: proc(a0: int, a1: i64, a2: Maybe(i32)) -> int {return 2}
og52 :: proc {
	ov106,
	ov107,
}

ov108 :: proc(a0: $T0, a1: int) -> int {return 1}
ov109 :: proc(a0: i32, a1: rune) -> int {return 2}
og53 :: proc {
	ov108,
	ov109,
}

ov110 :: proc(a0: $T0, a1: $T1, a2: $T2) -> int {return 1}
ov111 :: proc(a0: string, a1: $T1, a2: Maybe(i32)) -> int {return 2}
og54 :: proc {
	ov110,
	ov111,
}

ov112 :: proc(a0: Maybe(i32), a1: i32) -> int {return 1}
ov113 :: proc(a0: $T0, a1: Maybe(int)) -> int {return 2}
og55 :: proc {
	ov112,
	ov113,
}

ov114 :: proc(a0: ..f32) -> int {return 1}
ov115 :: proc(a0: i32, a1: f32 = 1, a2: i32 = 1) -> int {return 2}
ov116 :: proc(a0: Maybe(i32)) -> int {return 3}
og56 :: proc {
	ov114,
	ov115,
	ov116,
}

ov117 :: proc(a0: [$N0]$E0) -> int {return 1}
ov118 :: proc(a0: Maybe([3]i32)) -> int {return 2}
og57 :: proc {
	ov117,
	ov118,
}

ov119 :: proc(a0: Maybe(int), a1: int, a2: Maybe(int), a3: $T3) -> int {return 1}
ov120 :: proc(a0: Maybe(int), a1: int, a2: int, a3: f64) -> int {return 2}
og58 :: proc {
	ov119,
	ov120,
}

ov121 :: proc(a0: i32, a1: Maybe(i32), a2: string) -> int {return 1}
ov122 :: proc(a0: i32, a1: i32, a2: string) -> int {return 2}
og59 :: proc {
	ov121,
	ov122,
}

ov123 :: proc(a0: []i32) -> int {return 1}
ov124 :: proc(a0: $S0/[]$E0) -> int {return 2}
og60 :: proc {
	ov123,
	ov124,
}

ov125 :: proc(a0: [dynamic]i32) -> int {return 1}
ov126 :: proc(a0: [dynamic]$E0) -> int {return 2}
og61 :: proc {
	ov125,
	ov126,
}

ov127 :: proc(a0: $T0, a1: $T1, a2: [3]i32) -> int {return 1}
ov128 :: proc(a0: Maybe(i32), a1: []$E1, a2: [3]i32) -> int {return 2}
og62 :: proc {
	ov127,
	ov128,
}

ov129 :: proc(a0: $T0, a1: f32 = 1) -> int {return 1}
ov130 :: proc(a0: Maybe(i32), a1: Maybe(i32)) -> int {return 2}
og63 :: proc {
	ov129,
	ov130,
}

ov131 :: proc(a0: $T0) -> int {return 1}
ov132 :: proc(a0: f64) -> int {return 2}
og64 :: proc {
	ov131,
	ov132,
}

ov133 :: proc(a0: int, a1: int, a2: ..i32) -> int {return 1}
ov134 :: proc(a0: int, a1: $T1) -> int {return 2}
og65 :: proc {
	ov133,
	ov134,
}

ov135 :: proc(a0: $T0, a1: [3]$E1) -> int {return 1}
ov136 :: proc(a0: Maybe(Pick_Struct), a1: [3]$E1) -> int {return 2}
og66 :: proc {
	ov135,
	ov136,
}

ov137 :: proc(a0: Maybe(bool), a1: Maybe(i32), a2: $T2) -> int {return 1}
ov138 :: proc(a0: Maybe(bool), a1: $T1, a2: i32) -> int {return 2}
og67 :: proc {
	ov137,
	ov138,
}

ov139 :: proc(a0: map[$K0]$E0) -> int {return 1}
ov140 :: proc(a0: map[int]i32) -> int {return 2}
og68 :: proc {
	ov139,
	ov140,
}

ov141 :: proc(a0: i64, a1: Maybe(int)) -> int {return 1}
ov142 :: proc(a0: int, a1: i64) -> int {return 2}
og69 :: proc {
	ov141,
	ov142,
}

ov143 :: proc(a0: Maybe(i32), a1: [$N1]$E1) -> int {return 1}
ov144 :: proc(a0: Maybe(i32), a1: $S1/[$N1]$E1) -> int {return 2}
og70 :: proc {
	ov143,
	ov144,
}

ov145 :: proc(a0: bool, a1: f32) -> int {return 1}
ov146 :: proc(a0: Maybe(bool), a1: Maybe(i32)) -> int {return 2}
og71 :: proc {
	ov145,
	ov146,
}

ov147 :: proc(a0: $T0, a1: $T1) -> int {return 1}
ov148 :: proc(a0: bool, $N1: $Z1) -> int {return 2}
og72 :: proc {
	ov147,
	ov148,
}

ov149 :: proc($N0: bool, a1: $T1) -> int {return 1}
ov150 :: proc(a0: bool, a1: $S1/[$N1]$E1) -> int {return 2}
og73 :: proc {
	ov149,
	ov150,
}

ov151 :: proc(a0: $S0/[dynamic]$E0) -> int {return 1}
ov152 :: proc(a0: $T0) -> int {return 2}
og74 :: proc {
	ov151,
	ov152,
}

ov153 :: proc(a0: $T0) -> int {return 1}
ov154 :: proc(a0: f32) -> int {return 2}
og75 :: proc {
	ov153,
	ov154,
}

ov155 :: proc($N0: f32) -> int {return 1}
ov156 :: proc(a0: f32) -> int {return 2}
og76 :: proc {
	ov155,
	ov156,
}

ov157 :: proc(a0: int, a1: f32, a2: f64) -> int {return 1}
ov158 :: proc(a0: i64, a1: f64, a2: u8) -> int {return 2}
og77 :: proc {
	ov157,
	ov158,
}

ov159 :: proc(a0: bool, a1: int) -> int {return 1}
ov160 :: proc(a0: Maybe(bool), a1: int) -> int {return 2}
og78 :: proc {
	ov159,
	ov160,
}

ov161 :: proc(a0: Maybe(bool), a1: $T1, a2: i64) -> int {return 1}
ov162 :: proc(a0: $T0, a1: $T1, a2: f32) -> int {return 2}
og79 :: proc {
	ov161,
	ov162,
}

ov163 :: proc(a0: i32) -> int {return 1}
ov164 :: proc(a0: Maybe(rune)) -> int {return 2}
og80 :: proc {
	ov163,
	ov164,
}

ov165 :: proc(a0: u8, a1: int) -> int {return 1}
ov166 :: proc(a0: int, a1: Maybe(rune)) -> int {return 2}
og81 :: proc {
	ov165,
	ov166,
}

ov167 :: proc(a0: $T0, a1: map[int]$E1) -> int {return 1}
ov168 :: proc(a0: $S0/[dynamic]$E0, a1: map[$K1]$E1) -> int {return 2}
og82 :: proc {
	ov167,
	ov168,
}

ov169 :: proc(a0: $T0, a1: i32, a2: i32, a3: f64) -> int {return 1}
ov170 :: proc(a0: Maybe(int), a1: Maybe(i32), a2: Maybe(i32), a3: int) -> int {return 2}
og83 :: proc {
	ov169,
	ov170,
}

ov171 :: proc(a0: $T0) -> int {return 1}
ov172 :: proc(a0: i32) -> int {return 2}
og84 :: proc {
	ov171,
	ov172,
}

ov173 :: proc(a0: i64, a1: int, a2: $T2) -> int {return 1}
ov174 :: proc(a0: Maybe(i32), a1: Maybe(int), a2: Maybe(i32)) -> int {return 2}
og85 :: proc {
	ov173,
	ov174,
}

ov175 :: proc(a0: f32, a1: Maybe(int), a2: i64) -> int {return 1}
ov176 :: proc(a0: Maybe(int), a1: i32, a2: u8) -> int {return 2}
og86 :: proc {
	ov175,
	ov176,
}

ov177 :: proc(a0: $T0, a1: int) -> int {return 1}
ov178 :: proc(a0: []i32, $N1: i32) -> int {return 2}
og87 :: proc {
	ov177,
	ov178,
}

ov179 :: proc(a0: i32, a1: Maybe(int)) -> int {return 1}
ov180 :: proc(a0: i64, a1: $T1) -> int {return 2}
og88 :: proc {
	ov179,
	ov180,
}

ov181 :: proc(a0: $T0) -> int {return 1}
ov182 :: proc(a0: f64) -> int {return 2}
og89 :: proc {
	ov181,
	ov182,
}

ov183 :: proc(a0: u8, a1: map[int]i32) -> int {return 1}
ov184 :: proc(a0: $T0, a1: map[int]i32) -> int {return 2}
og90 :: proc {
	ov183,
	ov184,
}

ov185 :: proc(a0: ..int) -> int {return 1}
ov186 :: proc(a0: f32, a1: $T1, a2: int = 1) -> int {return 2}
og91 :: proc {
	ov185,
	ov186,
}

ov187 :: proc(a0: i64, a1: $T1, a2: f32) -> int {return 1}
ov188 :: proc(a0: Maybe(i32), a1: $T1, a2: $T2) -> int {return 2}
og92 :: proc {
	ov187,
	ov188,
}

ov189 :: proc(a0: f32, a1: $T1, a2: Maybe(int)) -> int {return 1}
ov190 :: proc(a0: Maybe(f32), a1: Maybe(int), a2: i32) -> int {return 2}
og93 :: proc {
	ov189,
	ov190,
}

ov191 :: proc(a0: rune) -> int {return 1}
ov192 :: proc(a0: int) -> int {return 2}
og94 :: proc {
	ov191,
	ov192,
}

ov193 :: proc(a0: Maybe(int), a1: Maybe(f32)) -> int {return 1}
ov194 :: proc(a0: f64, a1: Maybe(f64)) -> int {return 2}
og95 :: proc {
	ov193,
	ov194,
}

ov195 :: proc(a0: i32, $N1: f64) -> int {return 1}
ov196 :: proc(a0: rune, a1: f64) -> int {return 2}
og96 :: proc {
	ov195,
	ov196,
}

ov197 :: proc(a0: u8, a1: $T1, a2: $T2, a3: Maybe(i32)) -> int {return 1}
ov198 :: proc(a0: f64, a1: Maybe(i32), a2: i32, a3: int) -> int {return 2}
og97 :: proc {
	ov197,
	ov198,
}

ov199 :: proc(a0: $T0, a1: $T1, a2: rune) -> int {return 1}
ov200 :: proc(a0: []i32, a1: $T1, a2: $T2) -> int {return 2}
og98 :: proc {
	ov199,
	ov200,
}

ov201 :: proc(a0: f64, a1: $T1) -> int {return 1}
ov202 :: proc(a0: f64, a1: Maybe(i32)) -> int {return 2}
og99 :: proc {
	ov201,
	ov202,
}

ov203 :: proc(a0: i32, a1: u8) -> int {return 1}
ov204 :: proc(a0: i32, a1: rune) -> int {return 2}
og100 :: proc {
	ov203,
	ov204,
}

ov205 :: proc(a0: $T0) -> int {return 1}
ov206 :: proc(a0: [dynamic]i32) -> int {return 2}
og101 :: proc {
	ov205,
	ov206,
}

ov207 :: proc(a0: f32, a1: map[$K1]$E1) -> int {return 1}
ov208 :: proc(a0: f64, a1: map[$K1]$E1) -> int {return 2}
og102 :: proc {
	ov207,
	ov208,
}

ov209 :: proc(a0: Pick, a1: int = 1) -> int {return 1}
ov210 :: proc(a0: $T0, a1: Maybe(i32)) -> int {return 2}
og103 :: proc {
	ov209,
	ov210,
}

ov211 :: proc(a0: Pick_Union, a1: f32, a2: [3]$E2) -> int {return 1}
ov212 :: proc(a0: int, a1: int, a2: $S2/[$N2]$E2) -> int {return 2}
og104 :: proc {
	ov211,
	ov212,
}

ov213 :: proc(a0: int, a1: int, a2: Maybe([3]i32)) -> int {return 1}
ov214 :: proc(a0: int, a1: Pick_Union, a2: [3]i32) -> int {return 2}
og105 :: proc {
	ov213,
	ov214,
}

ov215 :: proc(a0: $T0) -> int {return 1}
ov216 :: proc($N0: int) -> int {return 2}
og106 :: proc {
	ov215,
	ov216,
}

ov217 :: proc(a0: Maybe(Pick_Struct), $N1: int) -> int {return 1}
ov218 :: proc(a0: $T0, $N1: i32) -> int {return 2}
og107 :: proc {
	ov217,
	ov218,
}

ov219 :: proc(a0: f64, $N1: f64) -> int {return 1}
ov220 :: proc(a0: f64, a1: f32) -> int {return 2}
og108 :: proc {
	ov219,
	ov220,
}

ov221 :: proc(a0: f64, a1: Maybe(int), a2: i32, a3: f32) -> int {return 1}
ov222 :: proc(a0: i64, a1: f64, a2: i32, a3: f32) -> int {return 2}
og109 :: proc {
	ov221,
	ov222,
}

ov223 :: proc(a0: $T0, a1: f32) -> int {return 1}
ov224 :: proc($N0: f32, a1: int) -> int {return 2}
og110 :: proc {
	ov223,
	ov224,
}

ov225 :: proc(a0: $T0) -> int {return 1}
ov226 :: proc(a0: Maybe(i32), a1: Maybe(i32)) -> int {return 2}
og111 :: proc {
	ov225,
	ov226,
}

ov227 :: proc(a0: $T0, a1: Maybe(Pick_Struct)) -> int {return 1}
ov228 :: proc(a0: [dynamic]$E0, a1: $T1) -> int {return 2}
og112 :: proc {
	ov227,
	ov228,
}

ov229 :: proc(a0: Maybe(i32), a1: bool, a2: Maybe(i32)) -> int {return 1}
ov230 :: proc(a0: i32, a1: bool, a2: i32) -> int {return 2}
og113 :: proc {
	ov229,
	ov230,
}

ov231 :: proc($N0: f32) -> int {return 1}
ov232 :: proc(a0: int) -> int {return 2}
og114 :: proc {
	ov231,
	ov232,
}

ov233 :: proc(a0: $T0) -> int {return 1}
ov234 :: proc($N0: f64) -> int {return 2}
og115 :: proc {
	ov233,
	ov234,
}

ov235 :: proc(a0: int) -> int {return 1}
ov236 :: proc(a0: $T0) -> int {return 2}
og116 :: proc {
	ov235,
	ov236,
}

ov237 :: proc(a0: ..f32) -> int {return 1}
ov238 :: proc(a0: int) -> int {return 2}
og117 :: proc {
	ov237,
	ov238,
}

ov239 :: proc(a0: Maybe(i32), a1: $T1, a2: Maybe(f64)) -> int {return 1}
ov240 :: proc(a0: i32, a1: $T1, a2: f32) -> int {return 2}
og118 :: proc {
	ov239,
	ov240,
}

ov241 :: proc(a0: bool, a1: i64, a2: i32, a3: $T3) -> int {return 1}
ov242 :: proc(a0: Maybe(bool), a1: i64, a2: i32, a3: i32) -> int {return 2}
og119 :: proc {
	ov241,
	ov242,
}

ov243 :: proc(a0: ..i64) -> int {return 1}
ov244 :: proc(a0: $T0) -> int {return 2}
ov245 :: proc(a0: i64, a1: $T1, a2: Maybe(i32)) -> int {return 3}
og120 :: proc {
	ov243,
	ov244,
	ov245,
}

ov246 :: proc(a0: Maybe([3]i32), a1: f32, a2: Maybe(f64)) -> int {return 1}
ov247 :: proc(a0: $T0, a1: Maybe(f64), a2: u8) -> int {return 2}
og121 :: proc {
	ov246,
	ov247,
}

ov248 :: proc(a0: [3]i32, a1: [3]i32, a2: Maybe(Pick_Int)) -> int {return 1}
ov249 :: proc(a0: [$N0]$E0, a1: [3]i32, a2: $T2) -> int {return 2}
og122 :: proc {
	ov248,
	ov249,
}

ov250 :: proc(a0: $S0/[]$E0) -> int {return 1}
ov251 :: proc(a0: $T0) -> int {return 2}
og123 :: proc {
	ov250,
	ov251,
}

ov252 :: proc(a0: u8) -> int {return 1}
ov253 :: proc(a0: f32) -> int {return 2}
og124 :: proc {
	ov252,
	ov253,
}

ov254 :: proc(a0: int, a1: Maybe(int), a2: i64, a3: Maybe(i32)) -> int {return 1}
ov255 :: proc(a0: Maybe(i32), a1: f64, a2: Maybe(i32), a3: $T3) -> int {return 2}
og125 :: proc {
	ov254,
	ov255,
}

ov256 :: proc(a0: f32) -> int {return 1}
ov257 :: proc(a0: $T0) -> int {return 2}
og126 :: proc {
	ov256,
	ov257,
}

ov258 :: proc(a0: $T0) -> int {return 1}
ov259 :: proc(a0: f32) -> int {return 2}
og127 :: proc {
	ov258,
	ov259,
}

ov260 :: proc(a0: [dynamic]i32, a1: Maybe(Pick_Struct)) -> int {return 1}
ov261 :: proc(a0: [dynamic]i32, a1: Pick_Struct) -> int {return 2}
og128 :: proc {
	ov260,
	ov261,
}

ov262 :: proc(a0: $T0, a1: i64) -> int {return 1}
ov263 :: proc(a0: $T0, a1: $T1) -> int {return 2}
og129 :: proc {
	ov262,
	ov263,
}

ov264 :: proc(a0: $T0, a1: [$N1]i32, a2: [dynamic]i32) -> int {return 1}
ov265 :: proc(a0: i32, a1: [$N1]$E1, a2: [dynamic]i32) -> int {return 2}
og130 :: proc {
	ov264,
	ov265,
}

ov266 :: proc(a0: [3]i32, a1: Maybe(i32)) -> int {return 1}
ov267 :: proc(a0: $S0/[$N0]$E0, a1: Maybe(i32)) -> int {return 2}
og131 :: proc {
	ov266,
	ov267,
}

ov268 :: proc(a0: $T0, a1: ..int) -> int {return 1}
ov269 :: proc(a0: Maybe(i32)) -> int {return 2}
ov270 :: proc(a0: i32, a1: $T1) -> int {return 3}
og132 :: proc {
	ov268,
	ov269,
	ov270,
}

ov271 :: proc(a0: int, a1: ..f32) -> int {return 1}
ov272 :: proc(a0: int) -> int {return 2}
og133 :: proc {
	ov271,
	ov272,
}

ov273 :: proc(a0: $T0, a1: int) -> int {return 1}
ov274 :: proc(a0: f64, a1: f32) -> int {return 2}
og134 :: proc {
	ov273,
	ov274,
}

ov275 :: proc(a0: $T0, $N1: $Z1) -> int {return 1}
ov276 :: proc($N0: f32, a1: $T1) -> int {return 2}
og135 :: proc {
	ov275,
	ov276,
}

ov277 :: proc(a0: i32, a1: $T1) -> int {return 1}
ov278 :: proc(a0: Maybe(i32), a1: $T1) -> int {return 2}
og136 :: proc {
	ov277,
	ov278,
}

ov279 :: proc(a0: i32, a1: int, a2: $T2) -> int {return 1}
ov280 :: proc(a0: Maybe(rune), a1: $T1, a2: [dynamic]i32) -> int {return 2}
og137 :: proc {
	ov279,
	ov280,
}

ov281 :: proc(a0: Maybe(Pick_Struct), a1: $T1) -> int {return 1}
ov282 :: proc(a0: $T0, a1: $T1) -> int {return 2}
og138 :: proc {
	ov281,
	ov282,
}

ov283 :: proc(a0: Maybe(i32), a1: i64) -> int {return 1}
ov284 :: proc(a0: Maybe(i32), a1: $T1) -> int {return 2}
og139 :: proc {
	ov283,
	ov284,
}

ov285 :: proc(a0: u8, $N1: int) -> int {return 1}
ov286 :: proc(a0: int, $N1: $Z1) -> int {return 2}
og140 :: proc {
	ov285,
	ov286,
}

ov287 :: proc(a0: Maybe(i32), a1: $T1) -> int {return 1}
ov288 :: proc(a0: int) -> int {return 2}
og141 :: proc {
	ov287,
	ov288,
}

ov289 :: proc(a0: ^i32, a1: $S1/[dynamic]$E1) -> int {return 1}
ov290 :: proc(a0: ^$P0, a1: [dynamic]i32) -> int {return 2}
og142 :: proc {
	ov289,
	ov290,
}

ov291 :: proc(a0: [$N0]i32) -> int {return 1}
ov292 :: proc(a0: Maybe([3]i32)) -> int {return 2}
og143 :: proc {
	ov291,
	ov292,
}

ov293 :: proc(a0: Maybe(i32), a1: []i32, a2: [dynamic]i32) -> int {return 1}
ov294 :: proc(a0: $T0, a1: [3]i32, a2: [dynamic]$E2) -> int {return 2}
og144 :: proc {
	ov293,
	ov294,
}

ov295 :: proc(a0: $T0, a1: $T1) -> int {return 1}
ov296 :: proc(a0: ..int) -> int {return 2}
og145 :: proc {
	ov295,
	ov296,
}

ov297 :: proc(a0: f32, a1: int, a2: $T2) -> int {return 1}
ov298 :: proc(a0: $T0) -> int {return 2}
og146 :: proc {
	ov297,
	ov298,
}

ov299 :: proc(a0: f32, a1: [$N1]i32, a2: Pick_Struct) -> int {return 1}
ov300 :: proc(a0: Pick_Union, a1: [$N1]$E1, a2: Maybe(Pick_Struct)) -> int {return 2}
og147 :: proc {
	ov299,
	ov300,
}

ov301 :: proc(a0: Maybe([3]i32), a1: int, $N2: f64) -> int {return 1}
ov302 :: proc(a0: $S0/[$N0]$E0, a1: f32, $N2: f32) -> int {return 2}
og148 :: proc {
	ov301,
	ov302,
}

ov303 :: proc(a0: Maybe(int), a1: $T1) -> int {return 1}
ov304 :: proc(a0: Maybe(i32), a1: f64) -> int {return 2}
og149 :: proc {
	ov303,
	ov304,
}

ov305 :: proc(a0: []i32, a1: $T1, a2: $T2) -> int {return 1}
ov306 :: proc(a0: [3]i32, a1: ^i32, a2: i32) -> int {return 2}
og150 :: proc {
	ov305,
	ov306,
}

ov307 :: proc(a0: u8, a1: i32, a2: i32) -> int {return 1}
ov308 :: proc(a0: Maybe(i32), a1: i32, a2: Maybe(i32)) -> int {return 2}
og151 :: proc {
	ov307,
	ov308,
}

ov309 :: proc($N0: bool, a1: $T1) -> int {return 1}
ov310 :: proc(a0: $T0, a1: $T1) -> int {return 2}
og152 :: proc {
	ov309,
	ov310,
}

ov311 :: proc(a0: [3]i32) -> int {return 1}
ov312 :: proc(a0: Maybe([3]i32)) -> int {return 2}
og153 :: proc {
	ov311,
	ov312,
}

ov313 :: proc(a0: bool, a1: $T1, a2: i32) -> int {return 1}
ov314 :: proc(a0: $T0, a1: Maybe(bool), a2: u8) -> int {return 2}
og154 :: proc {
	ov313,
	ov314,
}

ov315 :: proc($N0: bool, a1: Maybe(f64), a2: []i32) -> int {return 1}
ov316 :: proc($N0: bool, a1: $T1, a2: [3]i32) -> int {return 2}
og155 :: proc {
	ov315,
	ov316,
}

ov317 :: proc(a0: int) -> int {return 1}
ov318 :: proc(a0: $T0) -> int {return 2}
og156 :: proc {
	ov317,
	ov318,
}

ov319 :: proc(a0: [dynamic]$E0, a1: Maybe([3]i32)) -> int {return 1}
ov320 :: proc(a0: [dynamic]$E0, a1: [3]$E1) -> int {return 2}
og157 :: proc {
	ov319,
	ov320,
}

ov321 :: proc(a0: ..i64) -> int {return 1}
ov322 :: proc(a0: ..f32) -> int {return 2}
ov323 :: proc(a0: $T0) -> int {return 3}
og158 :: proc {
	ov321,
	ov322,
	ov323,
}

ov324 :: proc(a0: i32, a1: i32) -> int {return 1}
ov325 :: proc($N0: int, a1: i32) -> int {return 2}
og159 :: proc {
	ov324,
	ov325,
}

ov326 :: proc(a0: i32, a1: $T1, a2: $T2) -> int {return 1}
ov327 :: proc(a0: $T0, a1: i32, a2: Maybe(f64)) -> int {return 2}
og160 :: proc {
	ov326,
	ov327,
}

ov328 :: proc(a0: []$E0) -> int {return 1}
ov329 :: proc(a0: []i32) -> int {return 2}
og161 :: proc {
	ov328,
	ov329,
}

ov330 :: proc(a0: Maybe(i32), a1: $T1, a2: f64) -> int {return 1}
ov331 :: proc(a0: Maybe(int), a1: i32, a2: f64) -> int {return 2}
og162 :: proc {
	ov330,
	ov331,
}

ov332 :: proc(a0: u8, a1: u8, a2: f32, a3: i32) -> int {return 1}
ov333 :: proc(a0: $T0, a1: $T1, a2: f64, a3: $T3) -> int {return 2}
og163 :: proc {
	ov332,
	ov333,
}

ov334 :: proc(a0: []i32, a1: u8, a2: Pick) -> int {return 1}
ov335 :: proc(a0: []i32, a1: u8, a2: $T2) -> int {return 2}
og164 :: proc {
	ov334,
	ov335,
}

ov336 :: proc(a0: $T0, a1: $T1) -> int {return 1}
ov337 :: proc(a0: [dynamic]$E0, $N1: int) -> int {return 2}
og165 :: proc {
	ov336,
	ov337,
}

ov338 :: proc(a0: $T0) -> int {return 1}
ov339 :: proc(a0: $T0, a1: i64, a2: ..f32) -> int {return 2}
og166 :: proc {
	ov338,
	ov339,
}

ov340 :: proc(a0: Maybe(f64), a1: Pick_Union, a2: f32) -> int {return 1}
ov341 :: proc(a0: Maybe(f64), a1: $T1, a2: i32) -> int {return 2}
og167 :: proc {
	ov340,
	ov341,
}

ov342 :: proc(a0: $T0, a1: $T1, a2: $T2, a3: Maybe(f32)) -> int {return 1}
ov343 :: proc(a0: bool, a1: string, a2: $T2, a3: f64) -> int {return 2}
og168 :: proc {
	ov342,
	ov343,
}

ov344 :: proc(a0: i32, a1: f64) -> int {return 1}
ov345 :: proc(a0: int, a1: f32) -> int {return 2}
og169 :: proc {
	ov344,
	ov345,
}

Pick :: enum {
	A,
	B,
}

Pick_Union :: union {
	int,
	bool,
}

Pick_Struct :: struct {
	x: i32,
}

Pick_Int :: distinct i32

overloads_0 :: proc(out: ^Out, $N: int) {
	v32 := i32(1)
	vb := true
	vi := 5
	arr: [3]i32
	dyn: [dynamic]i32
	ptr := &v32
	mp: map[int]i32
	st: Pick_Struct
	vd: Pick_Int
	say(out, "og0(vd)", og0(vd))
	say(out, "og1(5.5)", og1(5.5))
	say(out, "og2(1, vi, 1)", og2(1, vi, 1))
	say(out, "og3(v32, 2.5)", og3(v32, 2.5))
	say(out, "og4(true)", og4(true))
	say(out, "og5(2.5)", og5(2.5))
	say(out, "og6(5.5, mp, i32(3))", og6(5.5, mp, i32(3)))
	say(out, "og7(vb, 1)", og7(vb, 1))
	say(out, "og8(f32(1), int(1))", og8(f32(1), int(1)))
	say(out, "og9(st, (1,2,3))", og9(st, {1, 2, 3}))
	say(out, "og10(1, v32)", og10(1, v32))
	say(out, "og11(v32)", og11(v32))
	say(out, "og12(vb, v32, 1)", og12(vb, v32, 1))
	say(out, "og13(E.A)", og13(Pick.A))
	say(out, "og14(st, ptr)", og14(st, ptr))
	say(out, "og15(1, 1, v32, v32)", og15(1, 1, v32, v32))
	say(out, "og16(int(1))", og16(int(1)))
	say(out, "og17(true, v32, 1)", og17(true, v32, 1))
	say(out, "og18(2.5, 1)", og18(2.5, 1))
	say(out, "og19(i64(1))", og19(i64(1)))
	say(out, "og20(dyn[:], 5.5)", og20(dyn[:], 5.5))
	say(out, "og21(i64(1), f32(1))", og21(i64(1), f32(1)))
	say(out, "og22(v32, 1)", og22(v32, 1))
	say(out, "og23(5.5, v32)", og23(5.5, v32))
	say(out, "og24(vi, 's', 1)", og24(vi, "s", 1))
	say(out, "og25(vb)", og25(vb))
	say(out, "og26(3)", og26(3))
	say(out, "og27(true, true, 1)", og27(true, true, 1))
	say(out, "og28(vi, 1, vb)", og28(vi, 1, vb))
	say(out, "og29(v32, 1)", og29(v32, 1))
	say(out, "og30(mp, 'a')", og30(mp, 'a'))
	say(out, "og31('a', mp)", og31('a', mp))
	say(out, "og32('s', 2.5)", og32("s", 2.5))
	say(out, "og33(v32, 1)", og33(v32, 1))
	_ = vb
	_ = vd
	_ = vi
	_ = st
	_ = ptr
	_ = arr
	_ = dyn
	_ = mp
}

overloads_1 :: proc(out: ^Out, $N: int) {
	v32 := i32(1)
	vb := true
	vi := 5
	arr: [3]i32
	dyn: [dynamic]i32
	ptr := &v32
	mp: map[int]i32
	st: Pick_Struct
	vd: Pick_Int
	say(out, "og34(true, 5.5)", og34(true, 5.5))
	say(out, "og35(1, vb)", og35(1, vb))
	say(out, "og36(vb, 1, v32, v32)", og36(vb, 1, v32, v32))
	say(out, "og37(ptr, mp)", og37(ptr, mp))
	say(out, "og38(int(1))", og38(int(1)))
	say(out, "og39(i32(1), i64(1))", og39(i32(1), i64(1)))
	say(out, "og40('a', st)", og40('a', st))
	say(out, "og41(2.0, 2.0)", og41(2.0, 2.0))
	say(out, "og42(1, 1)", og42(1, 1))
	say(out, "og43(i32(1))", og43(i32(1)))
	say(out, "og44(dyn)", og44(dyn))
	say(out, "og45(v32, 1)", og45(v32, 1))
	say(out, "og46(i32(3))", og46(i32(3)))
	say(out, "og47(2.5, 2.5)", og47(2.5, 2.5))
	say(out, "og48(vd, dyn)", og48(vd, dyn))
	say(out, "og49(st, 'a')", og49(st, 'a'))
	say(out, "og50(1, 1)", og50(1, 1))
	say(out, "og51(v32, 'a')", og51(v32, 'a'))
	say(out, "og52(f32(1))", og52(f32(1)))
	say(out, "og53('a', 'a')", og53('a', 'a'))
	say(out, "og54('s', v32, v32)", og54("s", v32, v32))
	say(out, "og55(v32, 1)", og55(v32, 1))
	say(out, "og56(2.5)", og56(2.5))
	say(out, "og57(arr)", og57(arr))
	say(out, "og58(vi, 1, vi, 1)", og58(vi, 1, vi, 1))
	say(out, "og59(v32, v32, 's')", og59(v32, v32, "s"))
	say(out, "og60(dyn[:])", og60(dyn[:]))
	say(out, "og61(dyn)", og61(dyn))
	say(out, "og62(v32, dyn[:], arr)", og62(v32, dyn[:], arr))
	say(out, "og63(2.5, f32(1))", og63(2.5, f32(1)))
	say(out, "og64(2.5)", og64(2.5))
	say(out, "og65(1, i32(1))", og65(1, i32(1)))
	say(out, "og66(st, arr)", og66(st, arr))
	say(out, "og67(vb, v32, v32)", og67(vb, v32, v32))
	_ = vb
	_ = vd
	_ = vi
	_ = st
	_ = ptr
	_ = arr
	_ = dyn
	_ = mp
}

overloads_2 :: proc(out: ^Out, $N: int) {
	v32 := i32(1)
	vb := true
	vi := 5
	arr: [3]i32
	dyn: [dynamic]i32
	ptr := &v32
	mp: map[int]i32
	st: Pick_Struct
	vd: Pick_Int
	say(out, "og68(mp)", og68(mp))
	say(out, "og69(1, 1)", og69(1, 1))
	say(out, "og70(v32, arr)", og70(v32, arr))
	say(out, "og71(vb, 1)", og71(vb, 1))
	say(out, "og72(true, i32(3))", og72(true, i32(3)))
	say(out, "og73(true, arr)", og73(true, arr))
	say(out, "og74(dyn)", og74(dyn))
	say(out, "og75(1)", og75(1))
	say(out, "og76(3)", og76(3))
	say(out, "og77(1, 1, 1)", og77(1, 1, 1))
	say(out, "og78(true, vi)", og78(true, vi))
	say(out, "og79(true, vi, 1)", og79(true, vi, 1))
	say(out, "og80('a')", og80('a'))
	say(out, "og81('a', 'a')", og81('a', 'a'))
	say(out, "og82(dyn, mp)", og82(dyn, mp))
	say(out, "og83(vi, v32, v32, 1)", og83(vi, v32, v32, 1))
	say(out, "og84(3)", og84(3))
	say(out, "og85(1, vi, v32)", og85(1, vi, v32))
	say(out, "og86(1, 1, 1)", og86(1, 1, 1))
	say(out, "og87(dyn[:], 3)", og87(dyn[:], 3))
	say(out, "og88(1, 1)", og88(1, 1))
	say(out, "og89(2.0)", og89(2.0))
	say(out, "og90('a', mp)", og90('a', mp))
	say(out, "og91(int(1))", og91(int(1)))
	say(out, "og92(1, v32, 2.5)", og92(1, v32, 2.5))
	say(out, "og93(2.5, vi, 1)", og93(2.5, vi, 1))
	say(out, "og94(1)", og94(1))
	say(out, "og95(1, 2.5)", og95(1, 2.5))
	say(out, "og96('a', 5.5)", og96('a', 5.5))
	say(out, "og97(1, v32, v32, 1)", og97(1, v32, v32, 1))
	say(out, "og98(dyn[:], vd, 1)", og98(dyn[:], vd, 1))
	say(out, "og99(2.5, v32)", og99(2.5, v32))
	say(out, "og100(1, 'a')", og100(1, 'a'))
	say(out, "og101(dyn)", og101(dyn))
	_ = vb
	_ = vd
	_ = vi
	_ = st
	_ = ptr
	_ = arr
	_ = dyn
	_ = mp
}

overloads_3 :: proc(out: ^Out, $N: int) {
	v32 := i32(1)
	vb := true
	vi := 5
	arr: [3]i32
	dyn: [dynamic]i32
	ptr := &v32
	mp: map[int]i32
	st: Pick_Struct
	vd: Pick_Int
	say(out, "og102(5.5, mp)", og102(5.5, mp))
	say(out, "og103(E.A, 1)", og103(Pick.A, 1))
	say(out, "og104(1, 1, arr)", og104(1, 1, arr))
	say(out, "og105('a', 1, arr)", og105('a', 1, arr))
	say(out, "og106(i32(3))", og106(i32(3)))
	say(out, "og107(st, i32(3))", og107(st, i32(3)))
	say(out, "og108(5.5, 5.5)", og108(5.5, 5.5))
	say(out, "og109(1, 1, v32, 1)", og109(1, 1, v32, 1))
	say(out, "og110(5.5, 3)", og110(5.5, 3))
	say(out, "og111(E.A)", og111(Pick.A))
	say(out, "og112(dyn, st)", og112(dyn, st))
	say(out, "og113(v32, true, v32)", og113(v32, true, v32))
	say(out, "og114(3)", og114(3))
	say(out, "og115(5.5)", og115(5.5))
	say(out, "og116(1)", og116(1))
	say(out, "og117(f32(1))", og117(f32(1)))
	say(out, "og118(v32, v32, 2.5)", og118(v32, v32, 2.5))
	say(out, "og119(true, 1, v32, v32)", og119(true, 1, v32, v32))
	say(out, "og120(2.5)", og120(2.5))
	say(out, "og121(arr, 2.0, 2.0)", og121(arr, 2.0, 2.0))
	say(out, "og122(arr, (1,2,3), vd)", og122(arr, {1, 2, 3}, vd))
	say(out, "og123(dyn[:])", og123(dyn[:]))
	say(out, "og124(2.0)", og124(2.0))
	say(out, "og125(1, 1, 1, v32)", og125(1, 1, 1, v32))
	say(out, "og126(5.5)", og126(5.5))
	say(out, "og127(f32(1))", og127(f32(1)))
	say(out, "og128(dyn, st)", og128(dyn, st))
	say(out, "og129(vb, 1)", og129(vb, 1))
	say(out, "og130('a', arr, dyn)", og130('a', arr, dyn))
	say(out, "og131(arr, v32)", og131(arr, v32))
	say(out, "og132(2.5, int(1))", og132(2.5, int(1)))
	say(out, "og133(int(1))", og133(int(1)))
	say(out, "og134(5.5, 2.0)", og134(5.5, 2.0))
	say(out, "og135(3, i32(3))", og135(3, i32(3)))
	_ = vb
	_ = vd
	_ = vi
	_ = st
	_ = ptr
	_ = arr
	_ = dyn
	_ = mp
}

overloads_4 :: proc(out: ^Out, $N: int) {
	v32 := i32(1)
	vb := true
	vi := 5
	arr: [3]i32
	dyn: [dynamic]i32
	ptr := &v32
	mp: map[int]i32
	st: Pick_Struct
	vd: Pick_Int
	say(out, "og136(v32, i32(3))", og136(v32, i32(3)))
	say(out, "og137('a', 3, dyn)", og137('a', 3, dyn))
	say(out, "og138(st, st)", og138(st, st))
	say(out, "og139(1, 1)", og139(1, 1))
	say(out, "og140('a', i32(3))", og140('a', i32(3)))
	say(out, "og141(1, E.A)", og141(1, Pick.A))
	say(out, "og142(ptr, dyn)", og142(ptr, dyn))
	say(out, "og143(arr)", og143(arr))
	say(out, "og144(v32, (1,2,3), dyn)", og144(v32, {1, 2, 3}, dyn))
	say(out, "og145(2.5, int(1))", og145(2.5, int(1)))
	say(out, "og146(E.A)", og146(Pick.A))
	say(out, "og147(1, arr, st)", og147(1, arr, st))
	say(out, "og148(arr, 3, 5.5)", og148(arr, 3, 5.5))
	say(out, "og149(1, 2.5)", og149(1, 2.5))
	say(out, "og150((1,2,3), ptr, i32(3))", og150({1, 2, 3}, ptr, i32(3)))
	say(out, "og151(1, v32, v32)", og151(1, v32, v32))
	say(out, "og152(true, 1)", og152(true, 1))
	say(out, "og153(arr)", og153(arr))
	say(out, "og154(vb, vb, 1)", og154(vb, vb, 1))
	say(out, "og155(true, 2.0, (1,2,3))", og155(true, 2.0, {1, 2, 3}))
	say(out, "og156('a')", og156('a'))
	say(out, "og157(dyn, arr)", og157(dyn, arr))
	say(out, "og158(E.A)", og158(Pick.A))
	say(out, "og159(i32(3), v32)", og159(i32(3), v32))
	say(out, "og160(v32, 1, 2.5)", og160(v32, 1, 2.5))
	say(out, "og161(dyn[:])", og161(dyn[:]))
	say(out, "og162(1, v32, 1)", og162(1, v32, 1))
	say(out, "og163(1, 1, 1, v32)", og163(1, 1, 1, v32))
	say(out, "og164((1,2,3), 'a', E.A)", og164({1, 2, 3}, 'a', Pick.A))
	say(out, "og165(dyn, 3)", og165(dyn, 3))
	say(out, "og166(i32(1))", og166(i32(1)))
	say(out, "og167(2.0, 1, 2.0)", og167(2.0, 1, 2.0))
	say(out, "og168(true, 's', true, 2.5)", og168(true, "s", true, 2.5))
	say(out, "og169(2.0, 5.5)", og169(2.0, 5.5))
	_ = vb
	_ = vd
	_ = vi
	_ = st
	_ = ptr
	_ = arr
	_ = dyn
	_ = mp
}

overloads :: proc(out: ^Out) {
	overloads_0(out, 1)
	overloads_1(out, 1)
	overloads_2(out, 1)
	overloads_3(out, 1)
	overloads_4(out, 1)
}
