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

import '../../input/tools/development_length.dart';
import './slab_two_way.dart';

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

/// One row of a panel's place in the schedule.
///
/// A panel the app could not reinforce has no bars to count, and its place in
/// the table is not a missing row: [SlabNotDesignedRow] stands there with what
/// it needed, what the spacing could give and the shortfall. Before this the
/// refused bars were dropped from the list, the schedule indexed four and got
/// three, and one un-reinforceable panel took the whole schedule down with a
/// RangeError.
sealed class SlabScheduleRow {
  const SlabScheduleRow();

  String get mark;

  /// The steel this row accounts for, kg. Zero for a panel that was not
  /// designed, because no bar of it was chosen.
  double get weightKg;
}

class SlabBarRow extends SlabScheduleRow {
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
  @override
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

  @override
  double get weightKg => number * barKg;
}

/// The place a panel takes in the schedule when it could not be reinforced
/// within the clause's spacing.
class SlabNotDesignedRow extends SlabScheduleRow {
  const SlabNotDesignedRow({
    required this.mark,
    required this.requiredMm2,
    required this.providedMm2,
    required this.shortfallMm2,
    this.reason = '',
  });

  /// Why there is no bar, in words, when the caller knows. Empty for the solid
  /// panel's refusal, which carries its numbers instead.
  final String reason;

  @override
  final String mark;

  /// What the panel's governing bar line needs, mm2/m.
  final double requiredMm2;

  /// The most any bar of the schedule provides at its tightest buildable
  /// spacing, mm2/m.
  final double providedMm2;

  /// What is missing: required - provided.
  final double shortfallMm2;

  @override
  double get weightKg => 0;

  /// The row in one line, for a table cell: not designed, and the three numbers.
  String get note =>
      'not designed: needs ${requiredMm2.toStringAsFixed(0)} mm2/m, '
      'the spacing gives ${providedMm2.toStringAsFixed(0)}, '
      'short ${shortfallMm2.toStringAsFixed(0)}';
}

/// The bars of one panel, in his order, each with its cut length and its rule.
///
/// The count of a bottom bar is one layer across the panel; a top bar is a strip
/// at each of the two supports it serves, which is why it carries both a
/// per-strip count and the number of strips.
/// The bars, their cut lengths and the anchorage each one needs.
///
/// The grade is the design's own. It used to default to 30 MPa here and every
/// caller in the app left it out, so the anchorage lengths in the schedule a
/// shop drawing carries were computed at 30 whatever the project's concrete
/// was - the owner's is 25. A number that reaches a printed length is not a
/// helper's default; [fcu] is only for a caller that holds a grade the design
/// does not.
List<SlabScheduleRow> slabBarSchedule(
  TwoWayDesign d, {
  double? fcu,
  /// Where the tension zone ends, from the support face, mm. Given, the top bar
  /// is cut to run past it by the lap of 6-2-5-4, which is what item 2 of
  /// 6-2-1-2-3 asks; not given, the sheet's own quarter-span rule stands and
  /// the row says which rule it was cut to.
  double? tensionZoneEndMm,
}) {
  final double grade = fcu ?? d.fcu;
  // A panel no bar of the schedule can carry gets its place in the table and
  // nothing else: no bars, no cut lengths, no weight.
  final refusal = d.barRefusal;
  if (refusal != null) {
    return [
      SlabNotDesignedRow(
        mark: 'B1-B4',
        requiredMm2: refusal.requiredMm2,
        providedMm2: refusal.maxProvidedMm2,
        shortfallMm2: refusal.shortfallMm2,
      ),
    ];
  }
  final b = d.bars;
  // Four, and b[0..3] is read by name below. That is safe only because the
  // refusal above returns first when any one of the four cannot be chosen, and
  // `bars` drops the refused lines: the guard that keeps these indexes in range
  // lives two functions away, in a caller. If it moves, this is where it breaks,
  // so it is named here rather than left to a RangeError.
  assert(b.length >= 4, 'slabBarSchedule reads b[0..3]: a panel with fewer than '
      'four chosen bars has no schedule, and barRefusal should have refused it');
  final shortMm = d.shortSpan * 1000;
  final longMm = d.longSpan * 1000;

  int count(double lengthMm, double spacingMm) =>
      spacingMm <= 0 ? 0 : (lengthMm / spacingMm).floor() + 1;

  // Ld, from his ladder, on the diameter the app chose.
  final ldBottom = anchorageLengthMm(barMm: b[0].diameter, fcu: grade);
  // The top bars are checked against their own Ld, which the panel prints.
  anchorageLengthMm(barMm: b[1].diameter, fcu: grade, top: true);

  // A hooked bar counts 0.75 Ld, his Bars!I46 - and the hook does not buy the
  // 0.30d that cl 4-2-5-3 item أ (printed 4-54) puts past the critical section.
  // The clause asks for L_d + 0.30d measured from that section; alpha 0.75
  // shortens the bond length to 0.75 L_d and leaves the 0.30d where it was. The
  // beam schedule's anchored() reads the same clause as 0.75 L_d + 0.30d; this
  // row read it as 0.75 L_d and cut the bottom bar 0.30d short at each end,
  // 0.60d over the two ends of one bar.
  final embedBottom = 0.75 * ldBottom + 0.3 * d.dShortMm;

  double bottomCut(double spanMm) => spanMm + 2 * embedBottom;

  // His extra-top-bar rule: a quarter of the span inside the panel, plus 0.15 m
  // past the support axis, hooked at that end.
  //
  // That rule stops the bar at the end of the tension zone by construction:
  // span/4 in, and the zone ends at span/4, so the run past it is zero. Item 2
  // of 6-2-1-2-3, printed 6-7, holds that run to the lap of 6-2-5-4:
  // «...وتمتد بعد نهايتها لمسافة تساوي الطول اللازم للرباط طبقا للبند (٦-٢-٥-٤)».
  // With the zone end entered the bar is cut to it plus the lap; the
  // quarter-span rule is only the answer when nobody entered where it ends.
  final double lapTop = tensionLapMm(
    ldMm: anchorageLengthMm(barMm: b[1].diameter, fcu: grade, top: true),
    lessThanTwiceRequired: false,
    moreThanHalfSpliced: false,
  );
  double topCut(double spanMm) => tensionZoneEndMm == null
      ? spanMm / 4 + 150
      : 150 + tensionZoneEndMm + lapTop;
  final String topRule = tensionZoneEndMm == null
      ? 'span/4 + 0.15 m past the support axis'
      : 'end of tension zone + L_b';
  final String topRuleSource = tensionZoneEndMm == null
      ? 'Bars!I42, L40'
      : '6-2-1-2-3 item 2, p.6-7, with the lap of 6-2-5-4';

  // The top strips are one at each of the two supports the bars serve.
  const topStrips = 2;

  final rows = <SlabScheduleRow>[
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
    SlabBarRow(
      mark: 'B2',
      role: 'top, short',
      bar: b[1],
      shape: BarShape.hookedOne,
      perStrip: count(longMm, b[1].spacingMm),
      strips: topStrips,
      number: count(longMm, b[1].spacingMm) * topStrips,
      cutMm: topCut(shortMm),
      rule: topRule,
      ruleSource: topRuleSource,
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
    SlabBarRow(
      mark: 'B4',
      role: 'top, long',
      bar: b[3],
      shape: BarShape.hookedOne,
      perStrip: count(shortMm, b[3].spacingMm),
      strips: topStrips,
      number: count(shortMm, b[3].spacingMm) * topStrips,
      cutMm: topCut(longMm),
      rule: topRule,
      ruleSource: topRuleSource,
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

/// The anchorage the panel's bars were checked against. Null when the panel was
/// not designed: there are no bars to anchor, and a zero here would read as a
/// bar that needs no anchorage.
SlabAnchorage? slabAnchorage(TwoWayDesign d, {double? fcu}) {
  final double grade = fcu ?? d.fcu;
  final b = d.bars;
  if (b.length < 4) return null;
  return SlabAnchorage(
    bottomMm: anchorageLengthMm(barMm: b[0].diameter, fcu: grade),
    topMm: anchorageLengthMm(barMm: b[1].diameter, fcu: grade, top: true),
  );
}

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

SlabScheduleTotal scheduleTotal(List<SlabScheduleRow> rows, double areaM2) {
  final kg = rows.fold<double>(0, (a, r) => a + r.weightKg);
  return SlabScheduleTotal(
    kg: kg,
    kgPerM2: areaM2 <= 0 ? 0 : kg / areaM2,
    areaM2: areaM2,
  );
}
