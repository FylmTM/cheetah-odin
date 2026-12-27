package cli

import "core:fmt"
import "core:strings"

// What was said to be wrong since this was cleared, for the window of a running game
told: strings.Builder

tell :: proc(format: string, args: ..any) {
	line := fmt.aprintf(format, ..args)
	fmt.eprintln(line)
	strings.write_string(&told, line)
	strings.write_byte(&told, '\n')
}

complain :: proc(format: string, args: ..any) { tell("cheetah: %s", fmt.aprintf(format, ..args)) }

// Prints what Odin's compiler said. It has the form of ours already.
pass_on :: proc(text: string) {
	s := strings.trim_space(text)
	if s != "" do tell("%s", s)
}
