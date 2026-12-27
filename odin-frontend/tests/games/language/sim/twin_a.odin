package language
twin_a :: proc() -> int { local :: proc() -> int { return 1 }; return local() }
