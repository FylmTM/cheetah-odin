// Cheetah's console of a development build: a line as someone types it, with a command and its values. The names and values
// are the simulation's own here, and are turned into the match's before Cheetah reads the line.
package match

import "core:fmt"
import "core:strconv"
import "core:strings"

// Whether the running build takes lines for `console`: one for development does, a release doesn't
has_console :: proc(m: ^Match) -> bool {return runs(m) && m.api.console != nil}

// Does what a line says, as someone would type it, and gives the answer: a `dev` command with its values, `give_gold
// 100`, or a tool of Cheetah's: `help`, `entities`, `inspect <row>`, `network`, `hash`, `calc`. For consoles, scripts
// and tests.
console :: proc(m: ^Match, line: string) -> (answer: string, ok: bool) {
	if !has_console(m) do return "a release has no console", false
	text := ask_console(m, line, .Submit)
	if text == "" do return
	return text[1:], text[0] != '!'
}

// What a console of one's own asks while a line is written. `line` is what's before the caret. The answer is there
// until the frame's end (context.temp_allocator).
ask_console :: proc(m: ^Match, line: string, mode: Console_Mode) -> string {
	if !has_console(m) do return ""
	line := line
	// Cheetah would read it until there
	if strings.contains_rune(line, 0) do return "!A line can't have a zero character in it"
	#partial switch mode {
	case .Open:
		m.entered_at = len(m.entered)
	case .Up, .Down:
		// As they were written, and not as the match had them
		m.entered_at = clamp(m.entered_at + (-1 if mode == .Up else 1), 0, len(m.entered))
		return strings.clone(m.entered[m.entered_at], context.temp_allocator) if m.entered_at < len(m.entered) else ""
	case .Submit:
		if said := strings.trim_space(line);
		   said != "" && (len(m.entered) == 0 || m.entered[len(m.entered) - 1] != said) {
			if len(m.entered) >= 100 {
				delete(m.entered[0], m.allocator)
				ordered_remove(&m.entered, 0)
			}
			append(&m.entered, strings.clone(said, m.allocator))
		}
		m.entered_at = len(m.entered)
	}
	if mode == .Submit {
		why: string
		if line, why = with_the_matchs_names(m, line); why != "" do return fmt.tprintf("!%s", why)
	}
	return strings.clone_from_cstring(
		m.api.console(m.handle, strings.clone_to_cstring(line, context.temp_allocator), mode),
		context.temp_allocator,
	)
}

// The line with a command's name and values as the match has them: a command is called as it is in Odin or as it is in
// the match, in `odd_names 1`, `bind F6 odd_names 1` and `help odd_names`
@(private)
with_the_matchs_names :: proc(m: ^Match, line: string) -> (out, why: string) {
	TOOLS := []string{"entities", "inspect", "network", "hash", "calc", "bind", "binds", "unbind"}
	words, whole := console_words(line)
	if !whole do return "", "a quote is open: it needs another at its end"
	if len(words) == 0 do return line, ""
	first := words[0].says
	for tool in TOOLS {
		if strings.equal_fold(first, tool) && typed_command(m, first) != "" {
			return "", fmt.tprintf(
				"%s is a tool of the console's own, so the game's command %s can't be called here: give that another name",
				tool,
				first,
			)
		}
	}
	asks := len(words) > 1 && strings.equal_fold(first, "help")
	at := 1 if asks else 2 if len(words) > 2 && strings.equal_fold(first, "bind") else 0
	name := typed_command(m, words[at].says)
	if name == "" do return line, ""
	before := line[:words[at].from]
	if asks do return fmt.tprintf("%s%s%s", before, name, line[words[at].to:]), ""
	written, wrong := command_for_console(m, name, line, words[at:])
	if wrong != "" do return "", wrong
	return fmt.tprintf("%s%s", before, written), ""
}

// A word of a line, as Cheetah has them apart: what's in quotes or in parentheses is one, and \" is a quote in it
@(private)
Word :: struct {
	from, to: int,
	says:     string,
}

@(private)
console_words :: proc(line: string) -> (all: []Word, whole: bool) {
	space :: proc(b: u8) -> bool {return b == ' ' || b >= 9 && b <= 13}
	words := make([dynamic]Word, context.temp_allocator)
	i := 0
	for {
		for i < len(line) && space(line[i]) do i += 1
		if i >= len(line) do return words[:], true
		says := make([dynamic]u8, context.temp_allocator)
		from, depth, quoted := i, 0, false
		for ; i < len(line) && (depth > 0 || quoted || !space(line[i])); i += 1 {
			switch {
			case line[i] == '"':
				quoted = !quoted
				continue
			case quoted:
			case line[i] == '(':
				depth += 1
			case line[i] == ')' && depth > 0:
				depth -= 1
			}
			if line[i] == '\\' && i + 1 < len(line) && (line[i + 1] == '"' || line[i + 1] == '\\') do i += 1
			append(&says, line[i])
		}
		append(&words, Word{from, i, string(says[:])})
		if quoted do return words[:], false
	}
}

// Which command of the match a typed name is, however its letters are: its name in Odin, in the match, or what's behind
// an underscore there. "" when it's none or could be several, which Cheetah says itself
@(private)
typed_command :: proc(m: ^Match, typed: string) -> (name: string) {
	s := &m.layout
	if strings.contains_rune(typed, '.') do return ""
	if own := command_name(s, typed); own in s.names.by_purr do return own
	for c in s.commands {
		if strings.equal_fold(c.name, typed) do return c.name
	}
	for odin, i in s.names.by_odin {
		if strings.equal_fold(odin, typed) {
			for c in s.commands {
				if c.name == s.names.types[i].purr do return c.name
			}
		}
	}
	for c in s.commands {
		for at := strings.index_byte(c.name, '_'); at >= 0 && at + 1 < len(c.name); at += 1 {
			if c.name[at] != '_' || !strings.equal_fold(c.name[at + 1:], typed) do continue
			if name != "" && name != c.name do return ""
			name = c.name
		}
	}
	return
}

// A typed command with its values as Cheetah's console takes them, or what's wrong with one: that knows an i8 as an int
// and would take any, and it has no unsigned numbers of 64 bits. words[0] is the command's name.
@(private)
command_for_console :: proc(m: ^Match, command, line: string, words: []Word) -> (written, why: string) {
	s := &m.layout
	at := type_named(s, command)
	i, known := s.names.by_purr[command]
	as_it_is := fmt.tprintf("%s%s", command, line[words[0].to:])
	if at < 0 || !known do return as_it_is, ""
	name, fields := s.names.types[i], s.types[at].fields
	given := words[1:]
	// One more at the end is the entity that it goes to
	target := len(given) == len(fields) + 1 && strings.has_prefix(given[len(given) - 1].says, "@")
	if len(given) - int(target) != len(fields) do return as_it_is, "" // Cheetah says so itself
	b := strings.builder_make(context.temp_allocator)
	strings.write_string(&b, command)
	for &f, k in fields {
		own := f.name // What Odin calls it
		for odin, purr in name.fields {
			if purr == f.name do own = odin
		}
		word := given[k]
		value, wrong := value_for_console(s, &f, own, name.types[own], word.says)
		if wrong != "" do return "", wrong
		fmt.sbprintf(&b, " %s", value if value != "" else line[word.from:word.to])
	}
	if target do fmt.sbprintf(&b, " %s", line[given[len(given) - 1].from:])
	return strings.to_string(b), ""
}

// A value as Cheetah's console takes it, "" for one that's right as it was typed. `type` is the field's in names-*.json.
@(private)
value_for_console :: proc(s: ^Schema, f: ^Field, own, type, typed: string) -> (value, why: string) {
	type := type
	if !strings.contains_any(type, "[{(") do type = type[strings.last_index_byte(type, ':') + 1:]
	if members := enum_members(type); members != nil do return member_for_console(s, f, own, members, typed)
	low, high: i128
	size, shift: uint // Of the match's number when it has the same bits, and where the first of a set stands
	switch type {
	case "i8":
		low, high = i128(min(i8)), i128(max(i8))
	case "i16":
		low, high = i128(min(i16)), i128(max(i16))
	case "u8":
		high = i128(max(u8))
	case "u16":
		high = i128(max(u16))
	case "u32":
		high = i128(max(u32))
	case "u64", "uint":
		high, size = i128(max(u64)), 8
	case:
		// A set, by Odin's number of what's in it: the first bit is its first value, and the match has each at its
		// value's place
		first, count := set_bits(type)
		if count == 0 do return "", ""
		high, size, shift = i128(1) << uint(count) - 1, uint(f.size), uint(first)
	}
	n, whole := strconv.parse_i128(typed)
	if !whole do return "", fmt.tprintf("%s is a %s: write the number itself, not %s", own, type, typed)
	if n < low || n > high {
		return "", fmt.tprintf("%s is a %s, from %d to %d: it can't be %s", own, type, low, high, typed)
	}
	n <<= shift
	// The same bits, as the signed number that the match has
	switch size {
	case 4:
		n = i128(i32(u32(n)))
	case 8:
		n = i128(i64(u64(n)))
	}
	return fmt.tprint(n), ""
}

// An enum's member by its name in Odin, and else however its letters are, if that's one alone. The match can have
// another name for it
@(private)
member_for_console :: proc(
	s: ^Schema,
	f: ^Field,
	own: string,
	members: [][2]string,
	typed: string,
) -> (
	value, why: string,
) {
	name := strings.trim_prefix(typed, ".")
	number := ""
	for member in members {
		if member[0] == name do number = member[1]
	}
	if number == "" {
		for member in members {
			if !strings.equal_fold(member[0], name) do continue
			if number != "" && member[1] != number {
				return "", fmt.tprintf(
					"%s: more than one is called %s but for its letters' case. Write it as in Odin",
					own,
					name,
				)
			}
			number = member[1]
		}
	}
	n := strconv.parse_i64(number) or_else 0
	if number == "" do return "", ""
	for e in s.enums {
		if e.name != f.type do continue
		for v, i in e.values {
			if v == n do return e.members[i], ""
		}
	}
	return "", ""
}

// The first value and the number of bits of `bit_set[<of>;<end>]` or `bit_set[<of>;<end>;<first>]`: none for other types
@(private)
set_bits :: proc(type: string) -> (first, count: int) {
	START :: "bit_set["
	from := strings.index(type, START)
	if from < 0 || strings.contains_any(type[:from], "[(") do return
	parts := strings.split(type[from + len(START):len(type) - 1], ";", context.temp_allocator)
	end := strconv.parse_int(parts[len(parts) - 1], 10) or_else 0
	if n := len(parts); n >= 3 {
		if before, two := strconv.parse_int(parts[n - 2], 10); two do first, end = end, before
	}
	return first, max(end - first, 0)
}

// `game.Suit:int{Clubs=0,Hearts=1}` as {"Clubs", "0"} …, or nil when it's no enum
@(private)
enum_members :: proc(type: string) -> [][2]string {
	open := strings.index_byte(type, '{')
	if open < 0 ||
	   !strings.has_suffix(type, "}") ||
	   strings.contains_any(type[:open], "[(") ||
	   !strings.contains(type[:open], ":") {
		return nil
	}
	result := make([dynamic][2]string, context.temp_allocator)
	for part in strings.split(type[open + 1:len(type) - 1], ",", context.temp_allocator) {
		if at := strings.last_index_byte(part, '='); at > 0 do append(&result, [2]string{part[:at], part[at + 1:]})
	}
	return result[:]
}
