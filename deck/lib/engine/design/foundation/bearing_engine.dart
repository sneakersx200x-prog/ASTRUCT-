// The bearing check of 4-2-4, read off ص.4-49.
//
// The clause prints two numbers and one shape:
//   4-2-4-1: «يجب ألا يزيد الحد التصميمي الأقصى لحمل الارتكاز على 0.67 A1 f_cu/gamma_c»
//   item 1:  a bearing surface larger than the loaded area multiplies that by
//            sqrt(A2/A1), «على ألا يزيد هذا المعامل على اثنين»
//   item 2:  A2 is the base of the largest pyramid inside the member, sides at
//            1 vertical to 2 horizontal, A1 the top face
//
// gamma_c is printed in the formula and its value is not printed on that page,
// so it is an argument here and not a constant: a caller that has not read it
// has not got the number. 1.5 is what chapter 4 uses elsewhere, and it is not
// assumed here.
//
// No Flutter import belongs under lib/engine.
import 'package:astruct/l10n/l10n.dart';
import '../../results/check.dart';
import '../../results/source_ref.dart';

/// The coefficient 4-2-4-1 prints: 0.67, on ص.4-49.
const double kBearingCoefficient = 0.67;

/// The ceiling on the confinement factor: «على ألا يزيد هذا المعامل على اثنين»
/// — 4-2-4-1 item 1, ص.4-49.
const double kBearingConfinementCap = 2.0;

/// The spread of item 2: «وله ميل جانبي بنسبة 1 رأسي إلى 2 أفقي» — ص.4-49, so a
/// depth d spreads the loaded area by 2d on every side.
const double kBearingSpreadPerDepth = 2.0;

/// The confinement factor sqrt(A2/A1), capped at 2.
///
/// A2 smaller than A1 is not the clause's case and cannot lift the capacity, so
/// the factor never falls below 1: the clause multiplies the bearing resistance,
/// it does not divide it.
double bearingConfinement({required double a1Mm2, double? a2Mm2}) {
  if (a2Mm2 == null || a2Mm2 <= a1Mm2) return 1.0;
  final factor = (a2Mm2 / a1Mm2) > 0 ? _sqrt(a2Mm2 / a1Mm2) : 1.0;
  return factor > kBearingConfinementCap ? kBearingConfinementCap : factor;
}

/// The design bearing resistance, in N — 4-2-4-1 and its item 1.
double bearingResistance({
  required double fcuNPerMm2,
  required double gammaC,
  required double a1Mm2,
  double? a2Mm2,
}) =>
    kBearingCoefficient *
    a1Mm2 *
    (fcuNPerMm2 / gammaC) *
    bearingConfinement(a1Mm2: a1Mm2, a2Mm2: a2Mm2);

/// A2 from the shape of item 2: the loaded area grown by the 1:2 spread down the
/// depth, and never more than the surface that actually resists the bearing.
double bearingA2FromSpread({
  required double widthMm,
  required double lengthMm,
  required double depthMm,
  double? resistingSurfaceMm2,
}) {
  final spread = kBearingSpreadPerDepth * depthMm;
  final a2 = (widthMm + 2 * spread) * (lengthMm + 2 * spread);
  if (resistingSurfaceMm2 != null && resistingSurfaceMm2 < a2) {
    return resistingSurfaceMm2;
  }
  return a2;
}

/// One bearing check, as a row.
Check bearingCheck({
  required double fcuNPerMm2,
  required double gammaC,
  required double a1Mm2,
  required double demandN,
  double? a2Mm2,
}) {
  final resistance = bearingResistance(
    fcuNPerMm2: fcuNPerMm2,
    gammaC: gammaC,
    a1Mm2: a1Mm2,
    a2Mm2: a2Mm2,
  );
  return Check(
    // The id the row carries on the checks tab: a row with no id is a row the
    // reader cannot name, and twelve footings printed three of them each.
    id: 'bearing',
    nameKey: 'Bearing under the loaded area',
    value: demandN,
    limit: resistance,
    unit: 'N',
    verdict: demandN > resistance ? CheckVerdict.fail : CheckVerdict.pass,
    // A ceiling: the demand is held to at most the resistance. Without the flag
    // the row read as a floor, and its utilisation came out as resistance over
    // demand - a footing 5.5 times safe printed 555 % as the worst number on
    // the board.
    atMost: true,
    source: const SourceRef.code('4-2-4-1', page: '4-49'),
    noteEn:
        '0.67 A1 f_cu/gamma_c, times sqrt(A2/A1) capped at 2; gamma_c is the '
        'caller\'s reading, the page prints the symbol and not the value',
    // The Arabic is the dictionary's, asked with the same sentence. What stood
    // here was an English sentence in the Arabic field - not a translation that
    // missed, a line that never asked - and it was worded differently from the
    // English one above ("caller's reading," against "caller's reading:"), so
    // even a test comparing the two fields would have passed it.
    noteAr: arf(
      '0.67 A1 f_cu/gamma_c, times sqrt(A2/A1) capped at 2; gamma_c is the '
      'caller\'s reading, the page prints the symbol and not the value',
      const <String>[],
    ),
  );
}

double _sqrt(double v) {
  // dart:math would do, and the engine already imports it elsewhere; a local
  // Newton step keeps this file with no import beyond the two result types.
  if (v <= 0) return 0;
  var x = v;
  for (var i = 0; i < 40; i++) {
    x = 0.5 * (x + v / x);
  }
  return x;
}
