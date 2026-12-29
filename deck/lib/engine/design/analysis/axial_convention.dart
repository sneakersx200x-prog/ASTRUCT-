// Which way an axial force points, written once.
//
// Two conventions meet in this tree and neither is wrong:
//
//   * the ENGINE reports N positive in COMPRESSION. That is the concrete's
//     convention: a column carries compression, its capacity is a compression
//     capacity, and a design that reads a positive number as "the force the
//     section is made for" is the one the codes are written around.
//     `line_solver.dart`, `frame_solver.dart` and `beam_solver.dart` all follow
//     it - the first says so at the top of the file, the other two inherit it.
//
//   * the REFERENCE (test/reference/structural-cases.json) states N positive in
//     TENSION, because the classical formulas the cases were checked against -
//     a tie's N = +P, a strut's N = -P - are written that way in every textbook
//     and in the truss cases C08 and C09.
//
// Two conventions in one tree is not a defect; two conversions is. Before this
// file, a comparison test would have negated the engine's number at its own
// call site, and the next one would have negated it again somewhere else, and
// the sign of a compression member would depend on which test was reading it.
// There is one conversion, here, and every comparison goes through it.

/// The engine's axial force, as the reference states it: tension positive.
///
/// A strut the engine reports at +40 kN (compression) is -40 in the reference;
/// a tie the engine reports at -20 kN is +20 there.
double axialForReference(double engineAxialKN) => -engineAxialKN;

/// The reference's axial force, as the engine states it: compression positive.
double axialFromReference(double referenceAxialKN) => -referenceAxialKN;
