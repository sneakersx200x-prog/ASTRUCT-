// The steel's modulus of elasticity, from the code rather than from memory.
//
// Read on printed 4-1 (PDF 82), inside figure (4-1), "the idealised
// stress-strain curve of the reinforcement steel": the elastic branch of the
// curve is labelled E_s = 200 kN/mm2, which is 200000 N/mm2. The same page's
// item 2 sends the stress-strain relation of the steel to that figure, so the
// number and the clause that uses it sit on one page.
//
// The clause that defines the modulus (printed 2-23, PDF 51) prints the
// definition and no value, and tables 2-8 and 2-9 on PDF 45 carry the steel's
// grades and elongation and no modulus. A modulus typed from memory would be
// the one number in the crack chain with no page behind it: every member's
// width moves with it, and nothing on the screen would say where it came from.
//
// One constant, because a second copy of 200000 is how two members end up with
// two moduli - the same reason `concrete_modulus.dart` holds the only 4400.
// `test/engine/steel_modulus_test.dart` fails the tree if a second one appears.

/// E_s in N/mm2: figure (4-1) on printed 4-1 (PDF 82), E_s = 200 kN/mm2.
const double kEsMpa = 200000;

/// Where the number came from, for any line that prints it.
const String kEsSourceLine =
    'E_s = 200 kN/mm2 (200000 N/mm2): ECP 203-2025 fig (4-1), p.4-1, PDF 82';
