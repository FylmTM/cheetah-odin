// Cheetah's sin, cos, exp and so on for f64: musl's sources, as the SDK has them (src/engine/math64). A machine's own C library
// would give other bits. They are one object here, in C++ for its namespaces: several have constants of the same names.
extern "C" {
#include "math64/libm.h"
}

#define PART(name) namespace name { extern "C" {
#define END } }

PART(p1)
#include "math64/__cos.c"
END
PART(p2)
#include "math64/__rem_pio2.c"
END
PART(p3)
#include "math64/__rem_pio2_large.c"
END
PART(p4)
#include "math64/__sin.c"
END
PART(p5)
#include "math64/__tan.c"
END
PART(p6)
#include "math64/acos.c"
END
PART(p7)
#include "math64/asin.c"
END
PART(p8)
#include "math64/atan.c"
END
PART(p9)
#include "math64/atan2.c"
END
PART(p10)
#include "math64/cos.c"
END
PART(p11)
#include "math64/exp.c"
END
PART(p12)
#include "math64/exp2.c"
END
PART(p13)
#include "math64/log.c"
END
PART(p14)
#include "math64/log10.c"
END
PART(p15)
#include "math64/log2.c"
END
PART(p16)
#include "math64/pow.c"
END
PART(p17)
#include "math64/scalbn.c"
END
PART(p18)
#include "math64/sin.c"
END
PART(p19)
#include "math64/tan.c"
END
