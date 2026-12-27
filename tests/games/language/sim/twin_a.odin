package language
twin_a :: proc() -> int { local :: proc() -> int { return 1 }; return local() }
@(private="file") of_file :: proc(x: $T) -> int { return int(x) + 10 }
of_file_a :: proc() -> int { return of_file(1) }
