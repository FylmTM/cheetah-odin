// Runs the cases of ../sim as an ordinary program: what it prints is what the match has to print.
package main

import language "../sim"
import "core:fmt"

main :: proc() {
	out: language.Out
	language.run_all(&out)
	for line in out.lines do fmt.println(line)
}
