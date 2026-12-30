// One bar's area and the spacing that carries a design area, in one place.
//
// Rounding a spacing UP widens it and puts LESS steel in the section than the
// design asked for: phi 8 for 452 mm2/m is 111 mm, and 125 provides 402, eleven
// per cent short. So the spacing always rounds DOWN to a grid, and is capped and
// floored rather than rounded towards the cap.
//
// The grid is an argument, not a default. Two grids exist in this app and the
// call site names which one it is on, so no element can inherit a grid by
// accident and there is one place the rounding lives.

/// The grid a bar spacing is set out on.
enum BarGrid {
  /// 25 mm: the schedules and the elements they follow - bar_schedules, slabs,
  /// pile caps, torsion, and the stair engine's main steel.
  setout25(25),

  /// 5 mm: the footing engine's bands, and the stair detailing's secondary
  /// marks (S2, S3, C1, C2, the landing and the supports).
  practice5(5);

  const BarGrid(this.mm);

  /// The grid in millimetres.
  final double mm;
}

/// The area of one bar, mm2.
double barAreaMm2(double dia) => 3.141592653589793 * dia * dia / 4;

/// A number the design was handed that is not a number.
///
/// `(raw / grid).floor()` on a NaN or an Infinity throws
/// `Unsupported operation: Infinity or NaN toInt`. That says nothing to the
/// engineer, and inside a sheet's builder it takes the page with it. The
/// spacing refuses the value instead, with a sentence naming what it was, and
/// the engine that called it turns the sentence into its own refusal - a
/// number the design does not have is a refusal, never a stand-in.
class NotANumber implements Exception {
  const NotANumber(this.what);

  /// What the number was, as the refusal prints it: 'the cover'.
  final String what;

  @override
  String toString() => '$what is not a number';
}

/// [raw] rounded DOWN to [grid]. Never up: a wider spacing carries less steel.
///
/// [what] names the number in the refusal, so the reader is told which field
/// could not be read rather than that the app has stopped.
double roundDownToGrid(double raw, BarGrid grid, {String what = 'the spacing'}) {
  if (!raw.isFinite) throw NotANumber(what);
  return (raw / grid.mm).floor() * grid.mm;
}

/// The narrowest centre-to-centre spacing `spacingFor` will return, in mm.
///
/// Named so `test/slab_bar_diameter_guard_test.dart` reads the same number this
/// file applies, and so the floor's clearance can be computed against the
/// clause instead of described in a comment.
const double kBarSpacingFloorMm = 50;

/// The spacing for [areaMm2] using bars of [dia]: rounded down to [grid],
/// capped at [capMm], floored at 50 mm (the tightest a bar can be set by hand).
double spacingFor(
  double areaMm2,
  double dia, {
  required double capMm,
  required BarGrid grid,
}) {
  if (!areaMm2.isFinite || !dia.isFinite || !capMm.isFinite) {
    throw NotANumber('the steel area');
  }
  if (areaMm2 <= 0) return capMm;
  final rounded =
      roundDownToGrid(1000 * barAreaMm2(dia) / areaMm2, grid, what: 'the spacing');
  final capped = rounded > capMm ? capMm : rounded;
  return capped < kBarSpacingFloorMm ? kBarSpacingFloorMm : capped;
}

/// The area a bar at [spacingMm] provides, mm2/m.
double providedMm2PerM(double dia, double spacingMm) =>
    spacingMm <= 0 ? 0 : 1000 * barAreaMm2(dia) / spacingMm;
