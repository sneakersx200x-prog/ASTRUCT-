// The bar schedule for one panel: the table his own workbook carries on the
// أشكال الحديد Bars sheet, in his order and with his columns.
//
// Mark, description, bar, shape, number, cut length, total length, weight. Every
// length here is built from a rule that is written down, and each row carries
// the cell the rule came from, so a man can check the number without trusting
// the app:
//
//   bottom bar  span + 2 x a Ld, hooked both ends, where a is the code's own
//               alpha for a hooked tension bar: table (4-7) on printed p.4-52,
//               read through `alphaFor(BarEnd.hookU, tension: true)` and equal
//               to 0.75. His Bars!I46 carries the same 0.75, and his note under
//               that cell names a table number that is not an anchorage table in
//               the 2025 print; the number is cited to the table that does state
//               it, and the two agree. A straight bar would take alpha 1.00 and
//               a longer bar, which is why the factor is read and not written.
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
import './slab_bond_extension.dart';
import './slab_curtailment.dart';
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
    this.coverage,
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

  /// بند ٢ of 6-2-1-2-3 for this bar's ends, where the row can state it: the
  /// bar has to run past the end of its tension zone by the bond length of
  /// 4-2-5. Null on a row whose tension zone is not the span - a top strip's
  /// zone is the moment curve's, which this engine does not plot.
  final SlabTensionZoneCoverage? coverage;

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
  });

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
List<SlabScheduleRow> slabBarSchedule(TwoWayDesign d, {double fcu = 30}) {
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
  final double hookCredit = alphaFor(BarEnd.hookU, tension: true);
  final embedBottom = hookCredit * ldBottom;

  double bottomCut(double spanMm) => spanMm + 2 * embedBottom;

  // His extra-top-bar rule: a quarter of the span inside the panel, plus 0.15 m
  // past the support axis, hooked at that end.
  double topCut(double spanMm) => spanMm / 4 + 150;

  // The top strips are one at each of the two supports the bars serve.
  const topStrips = 2;

  // بند ٣: where the clause permits it, half the main steel is bent up at a
  // fifth of the clear span and runs a quarter of the larger of the two spans
  // into the next one. The bent bars arrive at the support as top steel, so they
  // count towards what the support needs - but the count is all or nothing: the
  // drawn top bars go only where the bent half covers the whole requirement on
  // its own, and otherwise every one of them stays. A part reduction would need
  // a spacing for the area the bent bars leave over, and no page of the code
  // gives one. Where the support needs no top steel the bent bars replace
  // nothing either, and the top bars stay as his sheet draws them.
  final SlabCurtailmentRule? curt = d.curtailment;
  final bool bentUp = curt != null && curt.permitted;
  final int bottomCount = count(longMm, b[0].spacingMm);
  final int bentCount = bentUp ? bottomCount ~/ 2 : 0;
  final double bentAreaMm2PerM = bentCount == 0 ? 0 : b[0].providedMm2 * bentCount / bottomCount;
  final double topRequiredMm2PerM = d.asNegShort;
  // Only where the support actually needs top steel: a requirement of zero from
  // this engine means it computed no top moment for the panel, not that the
  // support needs no steel - the top bars his sheet draws are there for the
  // moment the coefficient table does not give this case. Dropping them on a
  // zero would be a saving on a number nobody computed.
  final bool bentCoversTop =
      bentUp && topRequiredMm2PerM > 0 && bentAreaMm2PerM + 1e-9 >= topRequiredMm2PerM;
  final int topCountFull = count(longMm, b[1].spacingMm) * topStrips;
  final int topCount = bentCoversTop ? 0 : topCountFull;
  final double bentLengthMm = bentUp
      ? (shortMm - 2 * curt.cutPointMm) + 2 * curt.extensionMm
      : 0;

  final rows = <SlabScheduleRow>[
    if (bentCount > 0)
      SlabBarRow(
        mark: 'B1',
        role: 'bottom, short, bent up over the support (item 3)',
        bar: b[0],
        shape: BarShape.hookedBoth,
        perStrip: bentCount,
        strips: 1,
        number: bentCount,
        cutMm: bentLengthMm,
        rule: 'clear span - 2 x span/5 + 2 x (larger of the two spans)/4 '
            '(item 3, p.6-7, read at 400 dpi: bent up, not cut)',
        ruleSource: 'cl 6-2-1-2-3 item 3, printed 6-7',
      ),
    SlabBarRow(
      mark: 'B1',
      role: 'bottom, short',
      bar: b[0],
      shape: BarShape.hookedBoth,
      perStrip: bottomCount - bentCount,
      strips: 1,
      number: bottomCount - bentCount,
      cutMm: bottomCut(shortMm),
      rule: 'span + 2 x ${hookCredit.toStringAsFixed(2)} Ld (alpha, table 4-7 p.4-52)',
      ruleSource: 'Bars!I46, L39',
      coverage: slabTensionZoneCoverage(
        zoneEndMm: shortMm,
        barEndMm: shortMm + embedBottom,
        bondMm: ldBottom,
        hooked: true,
      ),
    ),
    SlabBarRow(
      mark: 'B2',
      role: 'top, short',
      bar: b[1],
      shape: BarShape.hookedOne,
      perStrip: topCount == 0 ? 0 : count(longMm, b[1].spacingMm),
      strips: topStrips,
      number: topCount,
      cutMm: topCut(shortMm),
      rule: bentCoversTop
          ? 'covered by the bent-up bars of item 3 (${bentAreaMm2PerM.toStringAsFixed(0)} '
              'mm2/m at the support against ${topRequiredMm2PerM.toStringAsFixed(0)} required)'
          : 'span/4 + 0.15 m past the support axis',
      ruleSource: bentCoversTop
          ? 'cl 6-2-1-2-3 item 3, printed 6-7'
          : 'Bars!I42, L40',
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
      rule: 'span + 2 x ${hookCredit.toStringAsFixed(2)} Ld (alpha, table 4-7 p.4-52)',
      ruleSource: 'Bars!I46, L39',
      coverage: slabTensionZoneCoverage(
        zoneEndMm: longMm,
        barEndMm: longMm + embedBottom,
        bondMm: ldBottom,
        hooked: true,
      ),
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
      rule: 'span/4 + 0.15 m past the support axis',
      ruleSource: 'Bars!I42, L40',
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
SlabAnchorage? slabAnchorage(TwoWayDesign d, {double fcu = 30}) {
  final b = d.bars;
  if (b.length < 4) return null;
  return SlabAnchorage(
    bottomMm: anchorageLengthMm(barMm: b[0].diameter, fcu: fcu),
    topMm: anchorageLengthMm(barMm: b[1].diameter, fcu: fcu, top: true),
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
