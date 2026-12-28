package main

import language "../sim"
import "core:fmt"

main :: proc() {
	out: language.Out
	language.run_all(&out)
	for line in out.lines do fmt.println(line)
}
