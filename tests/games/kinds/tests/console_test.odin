#+feature dynamic-literals
// The console: a line that's typed is read by the simulation's own names and types.
package tests

import "cheetah:match"
import "cheetah:sim"
import "core:fmt"
import "core:strings"
import "core:testing"
import game "game:sim"
import "gen:commands"

// A console takes no number that its command's own type can't hold
@(test)
console_knows_the_types :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	if !match.has_console(&m) do return // A release
	for line in ([]string{"small_numbers 128 1 1", "small_numbers -129 1 1", "small_numbers 1 65536 1", "small_numbers 1 -1 1", "small_numbers 1 1 300", "SmallNumbers 257 1 1", "small_numbers 1+1 1 1", "tell_line a\x00b", "bind F6 small_numbers 1 70000 1"}) {
		answer, ok := match.console(&m, line)
		testing.expectf(t, !ok, "%q was taken: %s", line, answer)
	}
	answer, _ := match.console(&m, "small_numbers 1 65536 1")
	testing.expect_value(t, answer, "medium is a u16, from 0 to 65535: it can't be 65536")
	match.run_ticks(&m, 3)
	testing.expect_value(t, match.singleton(&m, game.Odd).count, 0)
	for line in ([]string{"small_numbers -128 65535 127", `tell_line "two words"`}) {
		answer2, ok := match.console(&m, line)
		testing.expectf(t, ok, "%q: %s", line, answer2)
	}
	match.run_ticks(&m, 3)
	odd := match.singleton(&m, game.Odd)
	testing.expect_value(t, odd.count, 2)
	testing.expect_value(t, odd.small, -128)
	testing.expect_value(t, odd.medium, 65535)
	testing.expect_value(t, odd.hp, 127)
	testing.expect_value(t, odd.line, "two words")
	list := [dynamic]i16{-300, 5}
	defer delete(list)
	testing.expect(t, commands.small_lists(&m, {-128, 127}, list))
	match.run_ticks(&m, 3)
	odd = match.singleton(&m, game.Odd)
	testing.expect_value(t, odd.small, -128 - 295)
	testing.expect_value(t, odd.near, [2]game.Hp{-128, 127})
}

// Each kind of value that Cheetah's own console knows otherwise, and a command that goes to an entity
@(test)
console_says_what_it_sends :: proc(t: ^testing.T) {
	m: match.Match
	if !begin(t, &m) do return
	defer done(t, &m)
	if !match.has_console(&m) do return
	yes :: proc(t: ^testing.T, m: ^match.Match, line: string, at := #caller_location) -> game.Odd {
		answer, ok := match.console(m, line)
		testing.expectf(t, ok, "%q: %s", line, answer, loc = at)
		match.run_ticks(m, 4)
		return match.singleton(m, game.Odd)
	}
	no :: proc(t: ^testing.T, m: ^match.Match, line, why: string, at := #caller_location) {
		answer, ok := match.console(m, line)
		testing.expectf(t, !ok, "%q was taken: %s", line, answer, loc = at)
		testing.expectf(t, strings.contains(answer, why), "%q: %s", line, answer, loc = at)
	}
	testing.expect_value(t, yes(t, &m, "large_number 18446744073709551615").large, max(u64))
	testing.expect_value(t, yes(t, &m, "LARGENUMBER 9223372036854775808").large, 1 << 63)
	no(t, &m, "large_number -1", "from 0 to 18446744073709551615")
	no(t, &m, "large_number 18446744073709551616", "from 0")
	// By Odin's number of it, in which the first bit is A
	testing.expect_value(t, yes(t, &m, "some_flags 1").far, bit_set[game.Far_Flag]{.A})
	testing.expect_value(
		t,
		yes(t, &m, fmt.tprintf("some_flags %d", transmute(u32)bit_set[game.Far_Flag]{.A, .B, .C})).far,
		bit_set[game.Far_Flag]{.A, .B, .C},
	)
	testing.expect_value(t, yes(t, &m, "some_flags 0").far, bit_set[game.Far_Flag]{})
	no(t, &m, "some_flags 67108864", "far is a")
	testing.expect_value(t, yes(t, &m, "some_vector -5,2147483647").vector, [2]i32{-5, 2147483647})
	no(t, &m, "some_vector 5,2147483648", "out of range")
	no(t, &m, "some_vector 5 6", "Too many")
	no(t, &m, "some_small 5,6", "from game code") // Two small numbers are a list to the match
	// Whatever its name is written like, and whatever is in quotes
	no(t, &m, "SMALLNUMBERS 1 1 300", "from -128 to 127")
	no(t, &m, "Small_Numbers 1 1 300", "from -128 to 127")
	testing.expect_value(t, yes(t, &m, `Tell_Line "say \"so\" \\ now"`).line, `say "so" \ now`)
	no(t, &m, "bind F6 LARGE_NUMBER -1", "from 0")
	// An enum's own names, exactly before in other letters
	testing.expect_value(t, yes(t, &m, "taste event").medium, 7)
	testing.expect_value(t, yes(t, &m, "taste Event").medium, 8)
	testing.expect_value(t, yes(t, &m, "taste good").medium, 9)
	testing.expect_value(t, yes(t, &m, "taste .Good").medium, 9)
	no(t, &m, "taste EVENT", "more than one")
	no(t, &m, "taste bad", "")
	// What's entered comes back as it was written, and does the same again
	yes(t, &m, "large_number 18446744073709551615")
	yes(t, &m, "some_flags 1")
	testing.expect_value(t, match.ask_console(&m, "", .Up), "some_flags 1")
	testing.expect_value(t, match.ask_console(&m, "", .Up), "large_number 18446744073709551615")
	testing.expect_value(t, match.ask_console(&m, "", .Down), "some_flags 1")
	testing.expect_value(t, match.ask_console(&m, "", .Down), "")
	for line in ([]string{`large_number "123`, `large_number 42"`, `tell_line "a`}) {
		no(t, &m, line, "a quote is open")
	}
	no(t, &m, "calc", "a tool of the console's own")
	// Whom it goes to comes last
	target: string
	it: sim.Entity
	for row in match.rows(&m, game.Counter) {
		if row.n > 5 {
			it = row.entity
			target = fmt.tprintf("@%x:%x", row.entity.birth, row.entity.lineage)
		}
	}
	yes(t, &m, fmt.tprintf("mark_it 47 %s", target))
	counter, _ := match.get(&m, it, game.Counter)
	testing.expectf(t, counter.n >= 1047 && counter.n < 1060, "%d", counter.n)
	no(t, &m, fmt.tprintf("MarkIt 300 %s", target), "from -128 to 127")
	// A text that no command can have
	quiet := m.quiet
	m.quiet = true
	testing.expect(t, !commands.tell_line(&m, "a\x00b"))
	testing.expectf(
		t,
		strings.contains(m.messages[len(m.messages) - 1], "zero character"),
		"%s",
		m.messages[len(m.messages) - 1],
	)
	m.problems, m.quiet = 0, quiet
}
