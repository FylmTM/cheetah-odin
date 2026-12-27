package language
twin_b :: proc() -> int { local :: proc() -> int { return 2 }; return local() }
