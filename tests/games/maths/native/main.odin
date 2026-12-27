package main

import "core:fmt"
import maths "../sim"

main :: proc() {
	out: maths.Out
	maths.run_all(&out)
	for line in out.lines do fmt.println(line)
}
