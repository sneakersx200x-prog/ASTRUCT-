// The governing gravity combination of Table 3-1, on one element's own dead
// and live load.
//
// The table prints two ultimate equations for an ordinary gravity case:
//
//   (3-1)  1.40 D + 1.60 L
//   (3-2)  1.50 (D + L)
//
// and the design takes the larger of the two. (3-2) is the larger exactly while
// D > L: 1.50 (D + L) > 1.40 D + 1.60 L  <=>  0.10 D > 0.10 L  <=>  D > L. A
// flight of stairs is a heavy element with a light live load on it, so on a
// stair (3-2) governs, and an engine that writes 1.40 D + 1.60 L by hand
// designs every flight on the smaller of the two equations.
//
// The printed sheet still carries (3-1) on the stair row: 1.40 D + 1.60 L,
// written by hand where the sheet's cell was built. On a flight the app is the
// sharper of the two - it takes the governing combination and the sheet does
// not - and the difference is 3.04 % on the reference stair's factored load,
// in the safe direction. A reader who compares the app's row with the sheet's
// is owed that sentence, so it is here and in the test that pins the cell.
//
// This is deliberately two lines of arithmetic and not a call into the
// combination engine: the stair's load is one dead and one live, the engine's
// report is built for a building's worth of cases, and a stair that depends on
// it breaks when that report changes shape. The two equations live here, with
// the inequality that picks between them, and the test beside it.

/// One ultimate gravity combination: its number in the table, the equation it
/// is, and the load it gives in kN/m2.
class GravityCombination {
  const GravityCombination({
    required this.id,
    required this.equation,
    required this.knm2,
  });

  /// The clause's own number, `3-1` or `3-2`.
  final String id;

  /// The equation as it is printed, for the row that names it.
  final String equation;

  /// The factored load, kN/m2.
  final double knm2;
}

/// Table 3-1's governing gravity combination for [deadKnm2] and [liveKnm2].
///
/// The larger of (3-1) and (3-2). They are equal when the dead equals the live,
/// and the tie goes to (3-2): the two give the same number, and the row says
/// which one was taken rather than leaving the reader to work it out.
GravityCombination governingGravityCombination({
  required double deadKnm2,
  required double liveKnm2,
}) {
  final double first = 1.4 * deadKnm2 + 1.6 * liveKnm2;
  final double second = 1.5 * (deadKnm2 + liveKnm2);
  if (second >= first) {
    return GravityCombination(
      id: '3-2',
      equation: '1.50 (D + L)',
      knm2: second,
    );
  }
  return GravityCombination(
    id: '3-1',
    equation: '1.40 D + 1.60 L',
    knm2: first,
  );
}
