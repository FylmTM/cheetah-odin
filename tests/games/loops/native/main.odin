package main

import loops "../sim"
import "core:fmt"
import "core:os"
import "core:strconv"

// The cases that are asked for: some that stop in a match read what isn't there, and can end this
main :: proc() {
	for text in os.args[1:] {
		i, _ := strconv.parse_int(text)
		fmt.printfln("%d = %d", i, loops.one(i32(i)))
	}
}
