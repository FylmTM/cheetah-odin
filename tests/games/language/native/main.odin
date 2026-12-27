package main

import "core:fmt"
import language "../sim"

main :: proc() {
	out: language.Out
	language.run_all(&out)
	for line in out.lines do fmt.println(line)
}
