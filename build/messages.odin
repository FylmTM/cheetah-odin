// What was wrong, gathered from every step: this package's own complaints, and what Odin and Cheetah's compiler say.
// The latter speaks of lines in Purr, which are turned into the Odin ones that they come from.
package build

import "../compiler"
import "core:fmt"
import "core:strconv"
import "core:strings"

Severity :: enum {
	Error,
	Warning,
	Note,
}

// What a compiler said: Odin, Cheetah's or this one. The places are always those in the Odin sources
Message :: struct {
	file:         string, // "" if it's about none
	line, column: int,
	severity:     Severity,
	text:         string,
	note:         string, // More lines: the source, a hint
}

// As Odin prints its own: a place that editors and terminals can follow
message_text :: proc(m: Message) -> string {
	b: strings.Builder
	if m.file != "" do fmt.sbprintf(&b, "%s(%d:%d) ", m.file, m.line, m.column)
	if m.file != "" || m.severity == .Warning do fmt.sbprintf(&b, "%v: ", m.severity)
	strings.write_string(&b, m.text)
	if m.note != "" {
		note := m.note
		for l in strings.split_lines_iterator(&note) do fmt.sbprintf(&b, "\n\t%s", l)
	}
	return strings.to_string(b)
}

@(private)
complain :: proc(r: ^Rules, format: string, args: ..any) {
	append(&r.messages, Message{text = fmt.aprintf(format, ..args)})
}

@(private)
error_in :: proc(r: ^Rules, file: string, line, column: int, format: string, args: ..any) {
	append(&r.messages, Message{file = file, line = line, column = column, text = fmt.aprintf(format, ..args)})
}

// More about the last message
@(private)
note :: proc(r: ^Rules, format: string, args: ..any) {
	m := &r.messages[len(r.messages) - 1]
	text := fmt.aprintf(format, ..args)
	m.note = text if m.note == "" else fmt.aprintf("%s\n%s", m.note, text)
}

// Takes what Odin's compiler printed apart
@(private)
take_messages :: proc(r: ^Rules, text: string) {
	rest := text
	began := len(r.messages)
	for l in strings.split_lines_iterator(&rest) {
		if strings.trim_space(l) == "" do continue
		if m, ok := placed_message(l); ok {
			append(&r.messages, m)
			continue
		}
		if (l[0] == '\t' || l[0] == ' ') && len(r.messages) > began {
			note(r, "%s", strings.trim_right_space(l[1:]))
			continue
		}
		complain(r, "%s", strings.trim_space(l))
	}
}

// C:/game/rules.odin(12:3) Error: ...
@(private)
placed_message :: proc(line: string) -> (m: Message, ok: bool) {
	close := strings.index(line, ") ")
	if close < 0 do return
	open := strings.last_index_byte(line[:close], '(')
	colon := strings.last_index_byte(line[:close], ':')
	if open <= 0 || colon < open do return
	m.line = strconv.parse_int(line[open + 1:colon], 10) or_return
	m.column = strconv.parse_int(line[colon + 1:close], 10) or_return
	m.file = slashes(line[:open])
	m.text = strings.trim_space(line[close + 2:])
	if strings.has_prefix(m.text, "Warning: ") do m.severity, m.text = .Warning, m.text[len("Warning: "):]
	m.text = strings.trim_prefix(m.text, "Error: ")
	return m, true
}

@(private)
take_errors :: proc(r: ^Rules, c: ^compiler.Compiler) {
	for e in c.errors {
		error_in(r, e.pos.file, e.pos.line, e.pos.column, "%s", e.text)
		source_line(r, c, e.pos)
		if e.note != "" do note(r, "%s", e.note)
	}
}

@(private)
source_line :: proc(r: ^Rules, c: ^compiler.Compiler, pos: compiler.Pos) {
	f := compiler.source_of(c, pos)
	if f == nil do return
	src := f.tree.src
	for i := 1; true; i += 1 {
		l := strings.split_lines_iterator(&src) or_break
		if i != pos.line do continue
		// A long line around the place, as Odin shows it
		from := max(0, pos.column - 60) if len(l) > 120 else 0
		to := min(len(l), from + 120)
		text := strings.trim_space(l[from:to])
		note(r, "%s%s%s", "... " if from > 0 else "", text, " ..." if to < len(l) else "")
		return
	}
}

// Style advice about Purr that nobody wrote says nothing about the Odin it came from
@(private = "file")
STYLE := []string {
	"is never used",
	"never written",
	"is unused",
	"is never read",
	"never changes",
	"is never sent",
	"isn't used",
	"is always",
	"never spawned",
	"does nothing",
	"unreachable",
	"never runs",
	"never heard",
	"nothing sends",
	"is only written",
}

// Takes what Cheetah's compiler printed apart. The map beside the source has given its messages their Odin lines
// already. Not ok when it failed
@(private)
take_purr :: proc(r: ^Rules, ran: Ran, ran_in := "") -> bool {
	began, errors := len(r.messages), 0
	skipping := false
	said := make(map[string]bool, context.temp_allocator) // It says one more than once, for each procedure that has it
	rest := ran.err
	for l in strings.split_lines_iterator(&rest) {
		t := strings.trim_space(l)
		if t == "" do continue
		is_error, is_warning := strings.index(l, "): error: "), strings.index(l, "): warning: ")
		if at := max(is_error, is_warning); at > 0 {
			open := strings.last_index_byte(l[:at], '(')
			message := l[at + len("): error: " if is_error > 0 else "): warning: "):]
			skipping = said[l]
			if is_error < 0 {
				for s in STYLE {
					if strings.contains(message, s) do skipping = true
				}
			}
			if skipping do continue
			said[l] = true
			place := l[open + 1:at]
			comma := strings.index_any(place, ",:")
			line, _ := strconv.parse_int(place[:comma] if comma > 0 else place, 10)
			column, _ := strconv.parse_int(place[comma + 1:], 10)
			file := slashes(l[:open])
			if !strings.contains(file, ":") && !strings.has_prefix(file, "/") {
				file = absolute(join(ran_in if ran_in != "" else r.out, file))
			}
			error_in(r, file, line, column, "Cheetah: %s", message)
			if is_error > 0 {
				errors += 1
			} else {
				r.messages[len(r.messages) - 1].severity = .Warning
			}
			continue
		}
		if strings.contains(l, "game.purr:") && strings.contains(l, ": warning: ") {
			skipping = true
			continue
		}
		// Of a line that comes from none in Odin
		if strings.contains(l, "game.purr:") && strings.contains(l, ": error: ") {
			skipping = false
			errors += 1
			complain(r, "%s", t)
			continue
		}
		if strings.has_prefix(t, "purr: ") {
			skipping = false
			if strings.contains(t, "error") || strings.contains(t, "fail") || strings.contains(t, "can't") {
				complain(r, "%s", t)
				errors += 1
			}
			continue
		}
		if skipping || len(r.messages) == began do continue
		// The source, and hints below it
		bar := strings.index_byte(t, '|')
		if bar == 0 do continue
		if bar > 0 {
			if _, number := strconv.parse_int(strings.trim_space(t[:bar])); number {
				note(r, "%s", strings.trim_space(t[bar + 1:]))
				continue
			}
		}
		note(r, "%s", strings.trim_prefix(strings.trim_space(t[1:]), "note: ") if strings.has_prefix(t, "= ") else t)
	}
	if ran.code != 0 && errors == 0 {
		complain(r, "Cheetah's compiler ended with %d: %s", ran.code, strings.trim_space(ran.err))
	}
	return ran.code == 0
}
