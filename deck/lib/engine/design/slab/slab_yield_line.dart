// ---------------------------------------------------------------------------
// The two conditions of the yield-line method: cl. 6-2-1-4, printed p.6-10.
//
// "يجوز استخدام طريقة خطوط الكسر في تصميم البلاطات ... ويشترط عند التصميم
// بهذه الطريقة ..." - the method is allowed, and using it requires both of:
//
//   1. the ratio of the section's hogging resistance M'u to its sagging
//      resistance Mu in the same direction lies between 0.75 and 1.5,
//      Eq [6-10]:  M'u / Mu = 0.75 -> 1.5
//   2. the depth of the neutral axis over the effective depth, c/d, does not
//      exceed 0.25.
//
// These are conditions of that method, not a general flexural limit. The
// engine's ordinary flexural limit is c/d = 0.32 at f_y 400 with
// redistribution (k = 0.223232, see k_limits.dart), and it stays the limit for
// the coefficient route. Mixed into one number the two would report a section
// that satisfies the general rule as failing a condition that only applies
// when yield-line design is used, so they are kept as two rows, and both rows
// read "not applicable" when the panel is not designed by that method - not
// "passes", which would claim a check that never ran.
//
// The 0.25 converts exactly: k = 0.8 (c/d)(1 - 0.4 (c/d)) is 0.18 at
// c/d = 0.25, against 0.223232 at 0.32. A section between the two passes the
// ordinary flexural check and fails condition 2.
// ---------------------------------------------------------------------------
library;

import 'dart:math' as math;

/// One condition of the yield-line method, as a row prints it.
class YieldLineCondition {
  const YieldLineCondition({
    required this.clause,
    required this.name,
    required this.value,
    required this.low,
    required this.high,
    required this.applicable,
    required this.holds,
    required this.unit,
    required this.note,
  });

  final String clause;
  final String name;

  /// The computed value. Zero and meaningless when [applicable] is false.
  final double value;
  final double low, high;
  final bool applicable;
  final bool holds;
  final String unit;

  /// What the row says about the number, including where a definition came
  /// from when the page does not give one.
  final String note;

  /// The line a card prints: the condition, the number, and the verdict.
  String get line {
    if (!applicable) {
      return '$name: not applicable - $note';
    }
    final verdict = holds ? 'holds' : 'NOT held';
    return '$name: ${value.toStringAsFixed(3)} $unit against '
        '${low.toStringAsFixed(3)} to ${high.toStringAsFixed(3)}, $verdict '
        '($clause)';
  }
}

/// c/d from the section's k, inverting k = 0.8 (c/d)(1 - 0.4 (c/d)).
///
/// The smaller root is the physical one: the larger root is on the falling
/// branch, past the section that k can describe.
double cOverDFromK(double k) {
  const a = 0.32, b = -0.8;
  final disc = b * b - 4 * a * k;
  if (disc < 0) return double.nan;
  return (-b - math.sqrt(disc)) / (2 * a);
}

/// k from c/d, the same relation the other way.
double kFromCOverD(double cOverD) => 0.8 * cOverD * (1 - 0.4 * cOverD);

/// The two conditions of cl. 6-2-1-4 for one direction of a panel.
///
/// [methodUsed] is the panel's answer to "is this panel designed by yield
/// line?". While the engine designs by coefficients it is false, and both rows
/// say not applicable rather than passing a check that never ran.
List<YieldLineCondition> yieldLineConditions({
  required bool methodUsed,
  required double hoggingMomentKnmPerM,
  required double saggingMomentKnmPerM,
  required double kOfSection,
}) {
  const clause = '6-2-1-4, p.6-10';
  final ratio = saggingMomentKnmPerM == 0
      ? double.nan
      : hoggingMomentKnmPerM / saggingMomentKnmPerM;
  final cOverD = cOverDFromK(kOfSection);

  if (!methodUsed) {
    return const [
      YieldLineCondition(
        clause: clause,
        name: "M'u / Mu",
        value: 0,
        low: 0.75,
        high: 1.5,
        applicable: false,
        holds: false,
        unit: '',
        note: 'the panel is designed by the coefficient route, not by the '
            'yield-line method of 6-2-1-4, so its conditions do not apply',
      ),
      YieldLineCondition(
        clause: clause,
        name: 'c/d',
        value: 0,
        low: 0,
        high: 0.25,
        applicable: false,
        holds: false,
        unit: '',
        note: 'the yield-line method is not used for this panel',
      ),
    ];
  }

  return [
    YieldLineCondition(
      clause: clause,
      name: "M'u / Mu",
      value: ratio,
      low: 0.75,
      high: 1.5,
      applicable: true,
      holds: ratio >= 0.75 && ratio <= 1.5,
      unit: '',
      note: 'Eq [6-10], the section resistance in the same direction',
    ),
    YieldLineCondition(
      clause: clause,
      name: 'c/d',
      value: cOverD,
      low: 0,
      high: 0.25,
      applicable: true,
      holds: cOverD <= 0.25,
      unit: '',
      note: 'k ${kOfSection.toStringAsFixed(6)} at this section, which is '
          'c/d ${cOverD.toStringAsFixed(4)}; the ordinary flexural limit is '
          'c/d 0.32 (k 0.223232) and is not this condition',
    ),
  ];
}
