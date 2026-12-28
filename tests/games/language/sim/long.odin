// More cases than Cheetah takes in one chain of ifs
package language

long_switches :: proc(out: ^Out) {
	for n in ([]i32{0, 1, 98, 99, 100, 101, 199, 200, 201, 229, 230, -1}) {
		say(out, "long", long_return(n))
		say(out, "long rest", long_rest(n))
	}
}

long_return :: proc(n: i32) -> i32 {
	switch n {
	case 0:
		return 0
	case 1:
		return 7
	case 2:
		return 14
	case 3:
		return 21
	case 4:
		return 28
	case 5:
		return 4
	case 6:
		return 11
	case 7:
		return 18
	case 8:
		return 25
	case 9:
		return 1
	case 10:
		return 8
	case 11:
		return 15
	case 12:
		return 22
	case 13:
		return 29
	case 14:
		return 5
	case 15:
		return 12
	case 16:
		return 19
	case 17:
		return 26
	case 18:
		return 2
	case 19:
		return 9
	case 20:
		return 16
	case 21:
		return 23
	case 22:
		return 30
	case 23:
		return 6
	case 24:
		return 13
	case 25:
		return 20
	case 26:
		return 27
	case 27:
		return 3
	case 28:
		return 10
	case 29:
		return 17
	case 30:
		return 24
	case 31:
		return 0
	case 32:
		return 7
	case 33:
		return 14
	case 34:
		return 21
	case 35:
		return 28
	case 36:
		return 4
	case 37:
		return 11
	case 38:
		return 18
	case 39:
		return 25
	case 40:
		return 1
	case 41:
		return 8
	case 42:
		return 15
	case 43:
		return 22
	case 44:
		return 29
	case 45:
		return 5
	case 46:
		return 12
	case 47:
		return 19
	case 48:
		return 26
	case 49:
		return 2
	case 50:
		return 9
	case 51:
		return 16
	case 52:
		return 23
	case 53:
		return 30
	case 54:
		return 6
	case 55:
		return 13
	case 56:
		return 20
	case 57:
		return 27
	case 58:
		return 3
	case 59:
		return 10
	case 60:
		return 17
	case 61:
		return 24
	case 62:
		return 0
	case 63:
		return 7
	case 64:
		return 14
	case 65:
		return 21
	case 66:
		return 28
	case 67:
		return 4
	case 68:
		return 11
	case 69:
		return 18
	case 70:
		return 25
	case 71:
		return 1
	case 72:
		return 8
	case 73:
		return 15
	case 74:
		return 22
	case 75:
		return 29
	case 76:
		return 5
	case 77:
		return 12
	case 78:
		return 19
	case 79:
		return 26
	case 80:
		return 2
	case 81:
		return 9
	case 82:
		return 16
	case 83:
		return 23
	case 84:
		return 30
	case 85:
		return 6
	case 86:
		return 13
	case 87:
		return 20
	case 88:
		return 27
	case 89:
		return 3
	case 90:
		return 10
	case 91:
		return 17
	case 92:
		return 24
	case 93:
		return 0
	case 94:
		return 7
	case 95:
		return 14
	case 96:
		return 21
	case 97:
		return 28
	case 98:
		return 4
	case 99:
		return 11
	case 100:
		return 18
	case 101:
		return 25
	case 102:
		return 1
	case 103:
		return 8
	case 104:
		return 15
	case 105:
		return 22
	case 106:
		return 29
	case 107:
		return 5
	case 108:
		return 12
	case 109:
		return 19
	case 110:
		return 26
	case 111:
		return 2
	case 112:
		return 9
	case 113:
		return 16
	case 114:
		return 23
	case 115:
		return 30
	case 116:
		return 6
	case 117:
		return 13
	case 118:
		return 20
	case 119:
		return 27
	case 120:
		return 3
	case 121:
		return 10
	case 122:
		return 17
	case 123:
		return 24
	case 124:
		return 0
	case 125:
		return 7
	case 126:
		return 14
	case 127:
		return 21
	case 128:
		return 28
	case 129:
		return 4
	case 130:
		return 11
	case 131:
		return 18
	case 132:
		return 25
	case 133:
		return 1
	case 134:
		return 8
	case 135:
		return 15
	case 136:
		return 22
	case 137:
		return 29
	case 138:
		return 5
	case 139:
		return 12
	case 140:
		return 19
	case 141:
		return 26
	case 142:
		return 2
	case 143:
		return 9
	case 144:
		return 16
	case 145:
		return 23
	case 146:
		return 30
	case 147:
		return 6
	case 148:
		return 13
	case 149:
		return 20
	case 150:
		return 27
	case 151:
		return 3
	case 152:
		return 10
	case 153:
		return 17
	case 154:
		return 24
	case 155:
		return 0
	case 156:
		return 7
	case 157:
		return 14
	case 158:
		return 21
	case 159:
		return 28
	case 160:
		return 4
	case 161:
		return 11
	case 162:
		return 18
	case 163:
		return 25
	case 164:
		return 1
	case 165:
		return 8
	case 166:
		return 15
	case 167:
		return 22
	case 168:
		return 29
	case 169:
		return 5
	case 170:
		return 12
	case 171:
		return 19
	case 172:
		return 26
	case 173:
		return 2
	case 174:
		return 9
	case 175:
		return 16
	case 176:
		return 23
	case 177:
		return 30
	case 178:
		return 6
	case 179:
		return 13
	case 180:
		return 20
	case 181:
		return 27
	case 182:
		return 3
	case 183:
		return 10
	case 184:
		return 17
	case 185:
		return 24
	case 186:
		return 0
	case 187:
		return 7
	case 188:
		return 14
	case 189:
		return 21
	case 190:
		return 28
	case 191:
		return 4
	case 192:
		return 11
	case 193:
		return 18
	case 194:
		return 25
	case 195:
		return 1
	case 196:
		return 8
	case 197:
		return 15
	case 198:
		return 22
	case 199:
		return 29
	case 200:
		return 5
	case 201:
		return 12
	case 202:
		return 19
	case 203:
		return 26
	case 204:
		return 2
	case 205:
		return 9
	case 206:
		return 16
	case 207:
		return 23
	case 208:
		return 30
	case 209:
		return 6
	case 210:
		return 13
	case 211:
		return 20
	case 212:
		return 27
	case 213:
		return 3
	case 214:
		return 10
	case 215:
		return 17
	case 216:
		return 24
	case 217:
		return 0
	case 218:
		return 7
	case 219:
		return 14
	case 220:
		return 21
	case 221:
		return 28
	case 222:
		return 4
	case 223:
		return 11
	case 224:
		return 18
	case 225:
		return 25
	case 226:
		return 1
	case 227:
		return 8
	case 228:
		return 15
	case 229:
		return 22
	case:
		return -5
	}
}

// Falls through where one chain ends, and the last cases change what is asked
long_rest :: proc(of: i32) -> (r: i32) {
	n := of
	switch n {
	case 0:
		r += 0
		n = 1
	case 1:
		r += 1
		n = 2
	case 2:
		r += 2
		n = 3
	case 3:
		r += 3
		n = 4
	case 4:
		r += 4
		n = 5
	case 5:
		r += 5
		n = 6
	case 6:
		r += 6
		n = 7
	case 7:
		r += 7
		n = 8
	case 8:
		r += 8
		n = 9
	case 9:
		r += 9
		n = 10
	case 10:
		r += 10
		n = 11
	case 11:
		r += 11
		n = 12
	case 12:
		r += 12
		n = 13
	case 13:
		r += 13
		n = 14
	case 14:
		r += 14
		n = 15
	case 15:
		r += 15
		n = 16
	case 16:
		r += 16
		n = 17
	case 17:
		r += 17
		n = 18
	case 18:
		r += 18
		n = 19
	case 19:
		r += 19
		n = 20
	case 20:
		r += 20
		n = 21
	case 21:
		r += 21
		n = 22
	case 22:
		r += 22
		n = 23
	case 23:
		r += 23
		n = 24
	case 24:
		r += 24
		n = 25
	case 25:
		r += 25
		n = 26
	case 26:
		r += 26
		n = 27
	case 27:
		r += 27
		n = 28
	case 28:
		r += 28
		n = 29
	case 29:
		r += 29
		n = 30
	case 30:
		r += 30
		n = 31
	case 31:
		r += 31
		n = 32
	case 32:
		r += 32
		n = 33
	case 33:
		r += 33
		n = 34
	case 34:
		r += 34
		n = 35
	case 35:
		r += 35
		n = 36
	case 36:
		r += 36
		n = 37
	case 37:
		r += 37
		n = 38
	case 38:
		r += 38
		n = 39
	case 39:
		r += 39
		n = 40
	case 40:
		r += 40
		n = 41
	case 41:
		r += 41
		n = 42
	case 42:
		r += 42
		n = 43
	case 43:
		r += 43
		n = 44
	case 44:
		r += 44
		n = 45
	case 45:
		r += 45
		n = 46
	case 46:
		r += 46
		n = 47
	case 47:
		r += 47
		n = 48
	case 48:
		r += 48
		n = 49
	case 49:
		r += 49
		n = 50
	case 50:
		r += 50
		n = 51
	case 51:
		r += 51
		n = 52
	case 52:
		r += 52
		n = 53
	case 53:
		r += 53
		n = 54
	case 54:
		r += 54
		n = 55
	case 55:
		r += 55
		n = 56
	case 56:
		r += 56
		n = 57
	case 57:
		r += 57
		n = 58
	case 58:
		r += 58
		n = 59
	case 59:
		r += 59
		n = 60
	case 60:
		r += 60
		n = 61
	case 61:
		r += 61
		n = 62
	case 62:
		r += 62
		n = 63
	case 63:
		r += 63
		n = 64
	case 64:
		r += 64
		n = 65
	case 65:
		r += 65
		n = 66
	case 66:
		r += 66
		n = 67
	case 67:
		r += 67
		n = 68
	case 68:
		r += 68
		n = 69
	case 69:
		r += 69
		n = 70
	case 70:
		r += 70
		n = 71
	case 71:
		r += 71
		n = 72
	case 72:
		r += 72
		n = 73
	case 73:
		r += 73
		n = 74
	case 74:
		r += 74
		n = 75
	case 75:
		r += 75
		n = 76
	case 76:
		r += 76
		n = 77
	case 77:
		r += 77
		n = 78
	case 78:
		r += 78
		n = 79
	case 79:
		r += 79
		n = 80
	case 80:
		r += 80
		n = 81
	case 81:
		r += 81
		n = 82
	case 82:
		r += 82
		n = 83
	case 83:
		r += 83
		n = 84
	case 84:
		r += 84
		n = 85
	case 85:
		r += 85
		n = 86
	case 86:
		r += 86
		n = 87
	case 87:
		r += 87
		n = 88
	case 88:
		r += 88
		n = 89
	case 89:
		r += 89
		n = 90
	case 90:
		r += 90
		n = 91
	case 91:
		r += 91
		n = 92
	case 92:
		r += 92
		n = 93
	case 93:
		r += 93
		n = 94
	case 94:
		r += 94
		n = 95
	case 95:
		r += 95
		n = 96
	case 96:
		r += 96
		n = 97
	case 97:
		r += 97
		n = 98
	case 98:
		r += 98
		n = 99
	case 99:
		r += 99
		n = 100
		fallthrough
	case 100:
		r += 100
		n = 101
	case 101:
		r += 101
		n = 102
	case 102:
		r += 102
		n = 103
	case 103:
		r += 103
		n = 104
	case 104:
		r += 104
		n = 105
	case 105:
		r += 105
		n = 106
	case 106:
		r += 106
		n = 107
	case 107:
		r += 107
		n = 108
	case 108:
		r += 108
		n = 109
	case 109:
		r += 109
		n = 110
	case 110:
		r += 110
		n = 111
	case 111:
		r += 111
		n = 112
	case 112:
		r += 112
		n = 113
	case 113:
		r += 113
		n = 114
	case 114:
		r += 114
		n = 115
	case 115:
		r += 115
		n = 116
	case 116:
		r += 116
		n = 117
	case 117:
		r += 117
		n = 118
	case 118:
		r += 118
		n = 119
	case 119:
		r += 119
		n = 120
	case 120:
		r += 120
		n = 121
	case 121:
		r += 121
		n = 122
	case 122:
		r += 122
		n = 123
	case 123:
		r += 123
		n = 124
	case 124:
		r += 124
		n = 125
	case 125:
		r += 125
		n = 126
	case 126:
		r += 126
		n = 127
	case 127:
		r += 127
		n = 128
	case 128:
		r += 128
		n = 129
	case 129:
		r += 129
		n = 130
	case 130:
		r += 130
		n = 131
	case 131:
		r += 131
		n = 132
	case 132:
		r += 132
		n = 133
	case 133:
		r += 133
		n = 134
	case 134:
		r += 134
		n = 135
	case 135:
		r += 135
		n = 136
	case 136:
		r += 136
		n = 137
	case 137:
		r += 137
		n = 138
	case 138:
		r += 138
		n = 139
	case 139:
		r += 139
		n = 140
	case 140:
		r += 140
		n = 141
	case 141:
		r += 141
		n = 142
	case 142:
		r += 142
		n = 143
	case 143:
		r += 143
		n = 144
	case 144:
		r += 144
		n = 145
	case 145:
		r += 145
		n = 146
	case 146:
		r += 146
		n = 147
	case 147:
		r += 147
		n = 148
	case 148:
		r += 148
		n = 149
	case 149:
		r += 149
		n = 150
	case 150:
		r += 150
		n = 151
	case 151:
		r += 151
		n = 152
	case 152:
		r += 152
		n = 153
	case 153:
		r += 153
		n = 154
	case 154:
		r += 154
		n = 155
	case 155:
		r += 155
		n = 156
	case 156:
		r += 156
		n = 157
	case 157:
		r += 157
		n = 158
	case 158:
		r += 158
		n = 159
	case 159:
		r += 159
		n = 160
	case 160:
		r += 160
		n = 161
	case 161:
		r += 161
		n = 162
	case 162:
		r += 162
		n = 163
	case 163:
		r += 163
		n = 164
	case 164:
		r += 164
		n = 165
	case 165:
		r += 165
		n = 166
	case 166:
		r += 166
		n = 167
	case 167:
		r += 167
		n = 168
	case 168:
		r += 168
		n = 169
	case 169:
		r += 169
		n = 170
	case 170:
		r += 170
		n = 171
	case 171:
		r += 171
		n = 172
	case 172:
		r += 172
		n = 173
	case 173:
		r += 173
		n = 174
	case 174:
		r += 174
		n = 175
	case 175:
		r += 175
		n = 176
	case 176:
		r += 176
		n = 177
	case 177:
		r += 177
		n = 178
	case 178:
		r += 178
		n = 179
	case 179:
		r += 179
		n = 180
	case 180:
		r += 180
		n = 181
	case 181:
		r += 181
		n = 182
	case 182:
		r += 182
		n = 183
	case 183:
		r += 183
		n = 184
	case 184:
		r += 184
		n = 185
	case 185:
		r += 185
		n = 186
	case 186:
		r += 186
		n = 187
	case 187:
		r += 187
		n = 188
	case 188:
		r += 188
		n = 189
	case 189:
		r += 189
		n = 190
	case 190:
		r += 190
		n = 191
	case 191:
		r += 191
		n = 192
	case 192:
		r += 192
		n = 193
	case 193:
		r += 193
		n = 194
	case 194:
		r += 194
		n = 195
	case 195:
		r += 195
		n = 196
	case 196:
		r += 196
		n = 197
	case 197:
		r += 197
		n = 198
	case 198:
		r += 198
		n = 199
	case 199:
		r += 199
		n = 200
		fallthrough
	case 200:
		r += 200
		n = 201
		fallthrough
	case 201:
		r += 201
		n = 202
	case 202:
		r += 202
		n = 203
	case 203:
		r += 203
		n = 204
	case 204:
		r += 204
		n = 205
	case 205:
		r += 205
		n = 206
	case 206:
		r += 206
		n = 207
	case 207:
		r += 207
		n = 208
	case 208:
		r += 208
		n = 209
	case 209:
		r += 209
		n = 210
	case 210:
		r += 210
		n = 211
	case 211:
		r += 211
		n = 212
	case 212:
		r += 212
		n = 213
	case 213:
		r += 213
		n = 214
	case 214:
		r += 214
		n = 215
	case 215:
		r += 215
		n = 216
	case 216:
		r += 216
		n = 217
	case 217:
		r += 217
		n = 218
	case 218:
		r += 218
		n = 219
	case 219:
		r += 219
		n = 220
	case 220:
		r += 220
		n = 221
	case 221:
		r += 221
		n = 222
	case 222:
		r += 222
		n = 223
	case 223:
		r += 223
		n = 224
	case 224:
		r += 224
		n = 225
	case 225:
		r += 225
		n = 226
	case 226:
		r += 226
		n = 227
	case 227:
		r += 227
		n = 228
	case 228:
		r += 228
		n = 229
	case 229:
		r += 229
		n = 230
		fallthrough
	case:
		r -= 1000
	}
	return r * 1000 + n
}
