// The governing gravity combination of Table 3-1, on one element's own dead
// and live load.
//
// The table prints more than one ultimate equation, and the design takes the
// largest that applies. The equations themselves live in combination_engine.dart
// - (3-1) to (3-12), with their factors by case type and the conditions each one
// carries - so this file holds no factor of its own: it asks that table for the
// ultimate combinations whose factors touch only dead and live, drops the ones
// whose condition the element's loads do not meet, and takes the largest of
// what is left. A second copy of 1.50 written here would be a second source for
// a number, which is the defect this file exists to close.
//
// Wind and earthquake do not enter this number: they reach an element as a
// force - a shear, a moment, an axial from the frame - and not as kN/m2 on a
// slab. A combination that carries them is evaluated where that force is, in
// the frame, and folding one into an areal load would count it twice.
//
// On the reference building (dead 10.29, live 2.0) the live is under 75 % of the
// dead, so (3-2) applies and governs: 1.50 (D + L) = 18.435 against (3-1)'s
// 17.606 - 4.7 % more load on every slab and beam, in the safe direction.

import 'combination_engine.dart';

/// One ultimate gravity combination: its number in the table, the equation it
/// is, and the load it gives in kN/m2.
class GravityCombination {
  const GravityCombination({
    required this.id,
    required this.equation,
    required this.knm2,
    required this.deadFactor,
    required this.liveFactor,
  });

  /// The clause's own number, `3-1` or `3-2`.
  final String id;

  /// The equation as it is printed, for the row that names it.
  final String equation;

  /// The factored load, kN/m2.
  final double knm2;

  /// The two factors the equation was evaluated with. A caller that has to
  /// factor a second load by the same equation - a beam's own self weight, a
  /// wall's line load - takes them from here rather than writing 1.50 again:
  /// a second copy of a factor is a second source for one number.
  final double deadFactor;
  final double liveFactor;
}

/// Where the combination that governed stands in the printed code, for a row
/// that prints a load: clause 3-2-1-1 on p.3-2, and the equation it took.
///
/// Both equations a gravity load can take are printed on that one page - (3-1)
/// 1.40 D + 1.60 L and (3-2) 1.50 (D + L) - so the page is the same either way
/// and the equation number is what moves.
String combinationSource(GravityCombination g) =>
    '${LoadCombinations.clause} p.${LoadCombinations.page}, eq (${g.id})';

/// The governing gravity combination for [deadKnm2] and [liveKnm2]: the largest
/// of the ultimate combinations whose factors touch only dead and live, with
/// each one's own condition honoured.
///
/// On an ordinary building that is (3-2) 1.50 (D + L) while the live is at most
/// 75 % of the dead, and (3-1) otherwise. The row names the one that was taken,
/// because a design load with no equation beside it is a number nobody can
/// check.
GravityCombination governingGravityCombination({
  required double deadKnm2,
  required double liveKnm2,
}) {
  final List<DesignCombination> equations = LoadCombinations.ultimate(alpha: null);
  var bestId = '3-1';
  var bestLabel = '1.40 D + 1.60 L';
  var bestEquation = '1.40 D + 1.60 L';
  var bestDeadFactor = 1.4;
  var bestLiveFactor = 1.6;
  var best = 1.4 * deadKnm2 + 1.6 * liveKnm2;
  for (final DesignCombination c in equations) {
    if (!c.ultimate || c.isFloor) continue;
    // Computed and printed, not applied: see DesignCombination.inForce.
    if (!c.inForce) continue;
    // Dead and live only: a combination that carries wind, seismic, earth
    // pressure or thermal is evaluated in the frame, on the force it gives.
    if (!c.types.contains(LoadCaseType.dead)) continue;
    if (c.types.difference(
          const <LoadCaseType>{LoadCaseType.dead, LoadCaseType.live},
        ).isNotEmpty) {
      continue;
    }
    // (3-2) applies only while the live is at most 75 % of the dead.
    if (c.needsLiveBelowThreeQuartersOfDead && liveKnm2 > 0.75 * deadKnm2) {
      continue;
    }
    final double v = (c.factors[LoadCaseType.dead] ?? 0) * deadKnm2 +
        (c.factors[LoadCaseType.live] ?? 0) * liveKnm2;
    if (v > best) {
      best = v;
      bestId = c.id;
      bestLabel = c.label;
      bestEquation = c.equation ?? c.label;
      bestDeadFactor = c.factors[LoadCaseType.dead] ?? 0;
      bestLiveFactor = c.factors[LoadCaseType.live] ?? 0;
    }
  }
  return GravityCombination(
    id: bestId,
    equation: bestEquation,
    knm2: best,
    deadFactor: bestDeadFactor,
    liveFactor: bestLiveFactor,
  );
}
