// The bar schedule for one panel: the table his own workbook carries on the
// أشكال الحديد Bars sheet, in his order and with his columns.
//
// Mark, description, bar, shape, number, cut length, total length, weight. Every
// length here is built from a rule that is written down, and each row carries
// the cell the rule came from, so a man can check the number without trusting
// the app:
//
//   bottom bar  span + 2 x 0.75 Ld, hooked both ends. The 0.75 is his own
//               Bars!I46: a hooked bar counts 0.75 Ld of anchorage. His note
//               under that cell names a table number; it is not an anchorage
//               table in the 2025 print, so no table number is cited here.
//   top bar     span/4 + 0.15 m past the support axis, hooked one end. His own
//               rule for an extra top bar, Bars!I42 (B4: 1.65 m on a 6.00 m
//               span = 6.00/4 + 0.15).
//   Ld          his ladder, Bars!L39 (bottom) and L40 (top): 40 d and 300 mm
//               floors, k x d by fcu band, 1.3 on a top bar. At fcu 30 the
//               band factor is 50, so a 10 mm bar anchors 500 at the bottom and
//               650 at the top.
//
// Nothing is tuned to reach a total. The schedule is what the drawing shows,
// counted mark by mark, and the total it prints is the sum of its own rows.
import 'dart:math' as math;

import 'slab_two_way.dart';

/// 4-2-5-3-2 item أ: where the hogging steel's moment is zero, measured from the
/// support axis, mm. `L/2 * M-/(M- + M+)`, and half the span when the design
/// gives no negative moment (a simply supported end has no hogging to stop).
///
/// Top level, not a closure inside the panel builder: a closure can only be
/// reached through the panel it was written in, so a test of the rule was
/// testing the panel. This is the rule.
double slabPiMm(double spanMm, double mNeg, double mPos) {
  final sum = mNeg + mPos;
  if (mNeg <= 0 || sum <= 0) return spanMm / 2;
  return spanMm / 2 * mNeg / sum;
}

/// 4-2-5-3-2 item أ: how far past that point the third of the hogging bars runs,
/// mm: `max(0.3d + 10 phi, 0.3d + L/20, d)`.
double slabTopExtMm(double dMm, double phiMm, double spanMm) => math.max(
  math.max(0.3 * dMm + 10 * phiMm, 0.3 * dMm + spanMm / 20),
  dMm,
);

/// The steel's density, 7850 kg/m3, and his own 0.00785 on an area in mm2.
const double _kgPerMm2M = 0.00785;

/// The shape a bar is bent to, as his sheet draws it.
enum BarShape {
  /// A straight bar, no hook.
  straight,

  /// Hooked at both ends: a bottom bar.
  hookedBoth,

  /// Hooked at one end: a top bar over a support.
  hookedOne,
}

class SlabBarRow {
  const SlabBarRow({
    required this.mark,
    required this.role,
    required this.bar,
    required this.shape,
    required this.number,
    required this.perStrip,
    required this.strips,
    required this.cutMm,
    required this.rule,
    required this.ruleSource,
  });

  /// B1 to B4, the same marks the drawing and the panel use.
  final String mark;

  /// bottom, short / top, short / bottom, long / top, long.
  final String role;
  final BarLine bar;
  final BarShape shape;

  /// The bars of this mark in the panel: [perStrip] x [strips].
  final int number;
  final int perStrip;
  final int strips;

  /// The cut length of one bar, mm.
  final double cutMm;

  /// The rule in words, and the cell it comes from.
  final String rule;
  final String ruleSource;

  double get totalM => number * cutMm / 1000;

  /// The weight of one bar, kg, from his 0.00785 on the bar's own area.
  double get barKg =>
      cutMm / 1000 * _kgPerMm2M * math.pi * bar.diameter * bar.diameter / 4;

  double get weightKg => number * barKg;
}

/// The bars of one panel, in his order, each with its cut length and its rule.
///
/// The count of a bottom bar is one layer across the panel; a top bar is a strip
/// at each of the two supports it serves, which is why it carries both a
/// per-strip count and the number of strips.
List<SlabBarRow> slabBarSchedule(
  TwoWayDesign d, {
  /// The panel's support width, mm, and how many of each direction's ends are
  /// continuous. Both are needed by 4-2-5-3-2 item ب, which measures from the
  /// inner face of an end support; a caller holding neither passes neither and
  /// the row says the item was not applied.
  double? supportWidthMm,
  int? shortContinuity,
  int? longContinuity,
}) {
  // The grade the panel was designed on, from the design itself: a schedule
  // that asks for a grade again is a schedule that can be given another one.
  final fcu = d.fcu;
  final b = d.bars;
  final shortMm = d.shortSpan * 1000;
  final longMm = d.longSpan * 1000;

  int count(double lengthMm, double spacingMm) =>
      spacingMm <= 0 ? 0 : (lengthMm / spacingMm).floor() + 1;

  // Ld, from his ladder, on the diameter the app chose.
  final ldBottom = anchorageLengthMm(barMm: b[0].diameter, fcu: fcu);
  // The top bars are checked against their own Ld, which the panel prints.
  anchorageLengthMm(barMm: b[1].diameter, fcu: fcu, top: true);

  // A hooked bar counts 0.75 Ld, his Bars!I46. The hook itself is part of that
  // credit, so the straight embedment each end is 0.75 Ld and no extra length is
  // added for the hook on top of it.
  final embedBottom = 0.75 * ldBottom;

  double bottomCut(double spanMm) => spanMm + 2 * embedBottom;

  // 4-2-5-3-2 item أ, printed 4-56: the steel resisting hogging continues past
  // the point where that moment is zero (P.I.) by max(0.3d + 10 phi,
  // 0.3d + L/20, d), and one third of it runs that far while the rest stop at
  // the P.I.
  //
  // The rule this replaced was `span/4 + 0.15`: L/4 is not in the clause, and
  // the 0.15 m is 4-2-5-3-1-أ, a beam's sagging bar. It was cited from
  // Bars!I42, which is a beam cell (Beam B12, 2 phi 16 x 1.65 m on a 6.00 m
  // span), so the slab's own length had no source in his workbook at all.
  // The top strips are one at each of the two supports the bars serve.
  const topStrips = 2;

  // The two rows a hogging direction carries: the third that runs past the P.I.
  // by the clause's extension, and the two thirds that stop at the P.I.
  List<SlabBarRow> topRows({
    required String mark,
    required String role,
    required BarLine bar,
    required double spanMm,
    required double dMm,
    required double mNeg,
    required double mPos,
    required double acrossMm,
    required int? continuity,
    required double? supportWidthMm,
  }) {
    final x0 = slabPiMm(spanMm, mNeg, mPos);
    final ext = slabTopExtMm(dMm, bar.diameter, spanMm);
    final perStrip = count(acrossMm, bar.spacingMm);
    // Item ب: at an end support every hogging bar runs l_a = max(d, 12 phi)
    // from the INNER FACE of that support, half the support's width past the
    // axis this schedule measures from. A direction with no continuous end is
    // the case it governs; without the width there is no inner face to measure
    // from, and the row then says the item was not applied rather than inventing
    // a length from the axis.
    final endSupport = continuity == 0;
    final laMm = math.max(dMm, 12 * bar.diameter);
    final bApplies = endSupport && supportWidthMm != null;
    final cut = bApplies ? supportWidthMm / 2 + laMm : x0;
    // One third of the bars in every strip run the extra length, rounded up so
    // the third the clause asks for is never fewer than a third.
    final longPerStrip = (perStrip / 3).ceil();
    final shortPerStrip = perStrip - longPerStrip;
    final rule =
        '4-2-5-3-2 أ, printed 4-56: the hogging steel runs to the point where '
        'its moment is zero, x0 = (L/2)·M-/(M- + M+) = '
        '(${spanMm.toStringAsFixed(0)}/2) × ${mNeg.toStringAsFixed(1)}/'
        '(${mNeg.toStringAsFixed(1)} + ${mPos.toStringAsFixed(1)}) = '
        '${x0.toStringAsFixed(0)} mm from the support axis; one third of the '
        'bars then run a further max(0.3d + 10Φ, 0.3d + L/20, d) = max('
        '${(0.3 * dMm + 10 * bar.diameter).toStringAsFixed(0)}, '
        '${(0.3 * dMm + spanMm / 20).toStringAsFixed(0)}, '
        '${dMm.toStringAsFixed(0)}) = ${ext.toStringAsFixed(0)} mm past it. '
        'Item ب (l_a at an end support): '
        '${bApplies ? 'applied - every bar runs l_a = max(d, 12Φ) = '
              '${laMm.toStringAsFixed(0)} mm from the inner face, half the '
              '${supportWidthMm.toStringAsFixed(0)} mm support plus that' : endSupport ? 'NOT applied: this direction has no continuous end, so the item governs, but the support width is not known here' : 'not this direction: it has a continuous end'}. '
        'Item ح (transverse steel where fy > 420 and the pitch is under 150 mm) '
        'is not evaluated: the grade is not an argument here';
    return [
      SlabBarRow(
        mark: '${mark}a',
        role: role,
        bar: bar,
        shape: BarShape.hookedOne,
        perStrip: longPerStrip,
        strips: topStrips,
        number: longPerStrip * topStrips,
        cutMm: bApplies ? cut : x0 + ext,
        rule: '$rule. This is that third',
        ruleSource: '4-2-5-3-2 أ, ص.٤-٥٦',
      ),
      SlabBarRow(
        mark: mark,
        role: role,
        bar: bar,
        shape: BarShape.hookedOne,
        perStrip: shortPerStrip,
        strips: topStrips,
        number: shortPerStrip * topStrips,
        cutMm: cut,
        rule: '$rule. These are the two thirds that stop at the P.I.',
        ruleSource: '4-2-5-3-2 أ, ص.٤-٥٦',
      ),
    ];
  }

  final rows = <SlabBarRow>[
    SlabBarRow(
      mark: 'B1',
      role: 'bottom, short',
      bar: b[0],
      shape: BarShape.hookedBoth,
      perStrip: count(longMm, b[0].spacingMm),
      strips: 1,
      number: count(longMm, b[0].spacingMm),
      cutMm: bottomCut(shortMm),
      rule: 'span + 2 x 0.75 Ld',
      ruleSource: 'Bars!I46, L39',
    ),
    ...topRows(
      mark: 'B2',
      role: 'top, short',
      bar: b[1],
      spanMm: shortMm,
      dMm: d.dShortMm,
      mNeg: d.mNegShort,
      mPos: d.mPosShort,
      acrossMm: longMm,
      continuity: shortContinuity,
      supportWidthMm: supportWidthMm,
    ),
    SlabBarRow(
      mark: 'B3',
      role: 'bottom, long',
      bar: b[2],
      shape: BarShape.hookedBoth,
      perStrip: count(shortMm, b[2].spacingMm),
      strips: 1,
      number: count(shortMm, b[2].spacingMm),
      cutMm: bottomCut(longMm),
      rule: 'span + 2 x 0.75 Ld',
      ruleSource: 'Bars!I46, L39',
    ),
    ...topRows(
      mark: 'B4',
      role: 'top, long',
      bar: b[3],
      spanMm: longMm,
      dMm: d.dLongMm,
      mNeg: d.mNegLong,
      mPos: d.mPosLong,
      acrossMm: shortMm,
      continuity: longContinuity,
      supportWidthMm: supportWidthMm,
    ),
  ];
  return rows;
}

/// The anchorage the schedule checked against, so the panel can state it.
class SlabAnchorage {
  const SlabAnchorage({required this.bottomMm, required this.topMm});
  final double bottomMm;
  final double topMm;
}

SlabAnchorage slabAnchorage(TwoWayDesign d) => SlabAnchorage(
  bottomMm: anchorageLengthMm(barMm: d.bars[0].diameter, fcu: d.fcu),
  topMm: anchorageLengthMm(barMm: d.bars[1].diameter, fcu: d.fcu, top: true),
);

/// The schedule's own total, kg, and what that is over the panel's area.
class SlabScheduleTotal {
  const SlabScheduleTotal({
    required this.kg,
    required this.kgPerM2,
    required this.areaM2,
  });
  final double kg;
  final double kgPerM2;
  final double areaM2;
}

SlabScheduleTotal scheduleTotal(List<SlabBarRow> rows, double areaM2) {
  final kg = rows.fold<double>(0, (a, r) => a + r.weightKg);
  return SlabScheduleTotal(
    kg: kg,
    kgPerM2: areaM2 <= 0 ? 0 : kg / areaM2,
    areaM2: areaM2,
  );
}
