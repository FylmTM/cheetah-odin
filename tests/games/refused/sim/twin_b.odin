// twin_a.odin and twin_b.odin are equal up to one line. The pointer that changes in one mustn't count for the other.
package refused

@(private = "file")
raise :: proc(a, b: ^int) {
	p := a //! a pointer in a simulation names one place for good
	p = b
	p^ += 1
}

raise_b :: proc() -> int {
	one, two := 1, 2
	raise(&one, &two)
	return one
}
