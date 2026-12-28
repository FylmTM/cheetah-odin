package main

import maths "../sim"
import "core:fmt"

main :: proc() {
	out: maths.Out
	maths.run_all(&out)
	for line in out.lines do fmt.println(line)
}
