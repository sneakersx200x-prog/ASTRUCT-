// The concrete's tensile strength, as one function with its clause.
//
// f_ctr = 0.6 sqrt(fcu) for fy <= 500 (eq [4-71-b], p.4-61). It sat inside the
// slab deflection check, and the crack width check reached back into that
// check for it - an input reading a design. The formula is shared, so it is a
// tool, and it lives with the tools.

import 'dart:math' as math;

double fctrNmm2({required double fcu, required double fy}) =>
    (fy <= 500 ? 0.6 : 0.37) * math.sqrt(fcu);
