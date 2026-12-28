// See twin_a.odin.
package language
twin_b :: proc() -> int {
	local :: proc() -> int {return 2}
	return local()
}

@(private = "file")
of_file :: proc(x: $T) -> int {return int(x) + 20}
of_file_b :: proc() -> int {return of_file(1)}
