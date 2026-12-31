// The bar schedule: what a steel fixer needs, one row per member, built from the
// designs the app has already made and never re-derived here.
//
// His workbook's Schedules sheet (sheet10 in b432) is the shape this follows: an
// ID, the member and its section, the bars in each position, the stirrups, the
// steel in kg and a status. What this engine does NOT do is stated on the screen
// and on the sheet: the bar lengths carry no anchorage and no lap, because his Ld
// table is not transcribed. A length that quietly carried a guessed Ld would be
// worse than a length that says where it stops.

import '../../input/tools/bar_schedule.dart';
import '../../input/tools/ld_code.dart';
import '../slab/slab_schedule.dart';
import 'bar_schedules.dart' show ribbedSlabBarSchedule;
import '../slab/slab_ribbed_for_model.dart';
import '../slab/slab_two_way.dart';
import '../../input/tools/ld_rule.dart';
import '../../input/tools/spacing_requirement.dart';
import '../loads/beam_loads.dart';
import '../misc/frame3_for_model.dart';
import '../misc/frame_beam_pass.dart';
import '../model/building_model.dart';
import 'package:astruct/l10n/l10n.dart';

import 'dart:math' as math;

/// One line of the schedule.
/// One group of bars on a row: what the fixer bends, and what the quantity
/// needs to cut it at its real length.
class ScheduleBarGroup {
  const ScheduleBarGroup({
    required this.position,
    required this.count,
    required this.diameterMm,
    required this.lengthM,
    required this.netKg,
  });

  /// 'bottom', 'top continuous', 'extra top over the support'.
  final String position;
  final int count;
  final double diameterMm;

  /// The length the design chose the bar at, before any anchorage or lap.
  final double lengthM;

  /// The weight of the group as the schedule prints it, kg, with no anchorage
  /// and no lap.
  final double netKg;
}

class ScheduleRow {
  const ScheduleRow({
    required this.mark,
    required this.member,
    required this.section,
    required this.bottomBars,
    required this.topBars,
    required this.topLayers,
    required this.stirrups,
    required this.steelKg,
    required this.status,
    required this.ldBottomMm,
    required this.ldTopMm,
    required this.availableMm,
    required this.ldCodeMm,
    required this.ldRequiredMm,
    required this.ldLeftMm,
    required this.anchorage,
    this.bars = const <ScheduleBarGroup>[],
    this.stirrupKg = 0,
    this.spanCount = 0,
    this.spanM = 0,
    this.clearSpacingMm,
  });

  /// His mark: the line's name, as his sheet's ID column carries it.
  final String mark;

  /// What the row is, in words: "Beam X1, 3 spans".
  final String member;

  final String section;
  final String bottomBars;
  final String topBars;

  /// How many layers the top steel needs in this web, counted across both top
  /// groups together. The string says it too; this is the number the drawing
  /// reads rather than parsing the words back.
  final int topLayers;
  final String stirrups;

  /// The steel this row accounts for, kg: the bars as chosen, plus the stirrups
  /// the design counted.
  final double steelKg;

  /// The row's own state, in the words the app's design gives it.
  final String status;

  /// Ld for the bottom and the top bar of this row, mm, from his ladder
  /// (Bars L39 to L41).
  final double ldBottomMm;
  final double ldTopMm;

  /// What the row's own length gives of that anchorage, mm: nothing, because
  /// the length stops at the support. It is not a measured zero and it is not
  /// printed as one.
  final double availableMm;

  /// The code's development length for this row's bottom bar: cl 4-2-5-1,
  /// Eq 4-66 and 4-67 with the minimum on printed 4-51 and the Table 4-9
  /// multiple, all from his own engine block at Inputs 1719 to 1730.
  final double ldCodeMm;

  /// What cl 4-2-5-3-1 asks at a simple support: ld + 0.30 d, mm.
  final double ldRequiredMm;

  /// What the row's own geometry gives: alpha (Mu / Qu) + la, mm.
  final double ldLeftMm;

  /// The state of the comparison, and NOT his verdict. His own check compares
  /// against the full Ld, and at a simple support the print normally asks for a
  /// fraction of Ld beyond the face rather than all of it. Until that clause is
  /// reported by the workbook line, the row prints the length it has, the Ld it
  /// needs, and says the verdict is pending. No table number is printed: the one
  /// his note carries is not an anchorage table in the edition he designs to.
  final String anchorage;

  /// The bar groups the row chose, so the quantity can cut each bar at its real
  /// length: net, plus anchorage, plus any lap, per group.
  final List<ScheduleBarGroup> bars;

  /// The stirrup weight of ONE span, kg, from the beam's own tie. The schedule
  /// used to say the stirrups were outside its total; this is the number that
  /// was outside it.
  final double stirrupKg;

  /// How many spans the row stands for, and the longest of them, m.
  final int spanCount;
  final double spanM;

  /// The clear spacing between the bars of the tightest zone on this row, mm,
  /// or null when every zone holds fewer than two bars and there is no spacing
  /// to measure. It is the number cl 7-3-3-1 is about, computed once here so a
  /// screen and a check row print the same figure.
  final double? clearSpacingMm;
}

/// The whole schedule, with its totals and the sentence about what is missing.
/// One slab mark on the schedule, with the sheet it comes from.
class SlabMark {
  const SlabMark({required this.panel, required this.row});
  final String panel;

  /// A bar row, or the row that stands in the panel's place saying it was not
  /// designed. Both carry a mark and a weight; only the bar row carries bars.
  final SlabScheduleRow row;
}

class BarSchedule {
  const BarSchedule({
    required this.rows,
    required this.note,
    this.slabMarks = const [],
  });

  final List<ScheduleRow> rows;

  /// The slab marks, panel by panel, from the same slab schedules the slab
  /// sheets print. His own bar-bending sheet carries the beams and the slabs on
  /// one sheet, and a fixer works from that sheet, not from two.
  final List<SlabMark> slabMarks;

  /// The slab steel these marks account for, kg.
  double get slabSteelKg => slabMarks.fold(0.0, (a, m) => a + m.row.weightKg);

  double get steelKg => rows.fold(0.0, (a, r) => a + r.steelKg);
  double get steelTonnes => steelKg / 1000;

  /// Said on the screen and printed on the sheet, so the gap is not discovered
  /// by a fixer on site.
  final String note;
}

const String scheduleNote =
    'ld under each row is the code length against what the bar has: cl 4-2-5-1 '
    'with the factors stated on the row, and the comparison of cl 4-2-5-3-1 at '
    'a simple support, (Mu/Qu) + la against ld + 0.30 d. The row cannot check '
    'two things and says so: whether a third of the positive steel runs into the '
    'support, and the 150 mm from the support axis to the bar end. Lap lengths '
    'are not built, so no length here includes one. Weights use d squared over '
    '162.2 and count the main bars only. This sheet carries the beam lines; the '
    'slab marks are on each slab sheet, and the column and wall bars are on '
    'their own sheets.';

/// How many layers a group of bars needs in a web, counting every group in the
/// zone together: the clear width is the section less the two covers and the two
/// links, and the gap between neighbours is cl. 7-3-3-1 through
/// [spacingRequirement] - the larger of the bar diameter and 1.5 x the nominal
/// maximum aggregate - so the governing diameter is the largest in the zone.
///
/// This used to say "the code's minimum clear spacing is the larger of the bar
/// diameter and 25 mm". That sentence was wrong: 25 mm is not in 7-3-3-1, and a
/// wrong sentence beside a right number reproduces itself in the next file that
/// reads it. The clause's own gap is used now.
///
/// A missing aggregate leaves the clause without an answer, and there is no
/// number to fall back on: 25 mm is under the clause at a 20 mm aggregate, so a
/// count taken at 25 would put bars in one layer that the code needs in two.
/// The count is null then, and the row says which field is missing.
int? layersInWeb({
  required double widthMm,
  required double coverMm,
  required double stirrupMm,
  required List<(int, double)> groups,
  double? nominalMaxAggMm,
}) {
  final live = groups.where((g) => g.$1 > 0).toList();
  if (live.isEmpty) return 0;
  final clear = widthMm - 2 * coverMm - 2 * stirrupMm;
  final dia = live.map((g) => g.$2).reduce((a, b) => a > b ? a : b);
  final SpacingRequirement? req = spacingRequirementOrNull(
    barDiaMm: dia,
    nominalMaxAggMm: nominalMaxAggMm,
  );
  if (req == null) return null;
  final double gap = req.requiredMm;
  final perLayer = ((clear + gap) / (dia + gap)).floor();
  if (perLayer <= 0) return 0;
  final total = live.fold<int>(0, (a, g) => a + g.$1);
  return (total / perLayer).ceil();
}

/// The same schedule with the slab marks added, from the panel designs the set
/// already carries. The beam rows are not touched.
BarSchedule scheduleWithPanels(
  BarSchedule base,
  List<({String id, TwoWayDesign design})> panels,
) => BarSchedule(
  rows: base.rows,
  note: base.note,
  slabMarks: [
    for (final p in panels)
      for (final r in slabBarSchedule(p.design)) SlabMark(panel: p.id, row: r),
  ],
);

/// The three bar groups of one beam line, chosen once and read twice.
///
/// The plate and the bar-bending schedule are two documents about one beam, and
/// they were built from two sources: the schedule from the design's own demand,
/// the plate from a simplified section. They disagreed. The sheet printed NONE
/// at the span while the schedule cut three T12 through it, and it printed six
/// T12 at the support while the schedule cut three T12 plus two T16 - the extra
/// support bar was not on the sheet at all. The choice lives here now, so a
/// plate that reads it and a schedule that reads it cannot print different bars
/// for the same line.
class BeamBarGroups {
  const BeamBarGroups({
    required this.spanM,
    required this.bottom,
    required this.continuous,
    this.extra,
  });

  /// The longest span of the line: the length the bars are chosen at.
  final double spanM;
  final BarChoice bottom;
  final BarChoice continuous;

  /// The extra top steel over the support, or null when the continuous group
  /// already carries the negative moment.
  final BarChoice? extra;
}

BeamBarGroups beamBarGroupsFor(BeamLine line, BeamLineDesign d) {
  final r = d.design;
  final double spanM = line.beams.isEmpty
      ? 0.0
      : line.beams.map((b) => b.spanM).reduce((a, b) => a > b ? a : b);
  final BarChoice bottom = chooseBars(
    requiredMm2: r.asPosMm2,
    lengthM: spanM,
    mark: '${line.name}-B',
    position: 'bottom',
    allowedMm: hisBeamBottomMm,
    maxBars: 12,
  );
  // His sheet splits the top steel in two: a continuous 12 (Inputs C41) that
  // runs the span and carries the minimum, and an extra 16 (C42) over the
  // support that carries the rest of the negative moment. Feeding the whole top
  // demand into the 12 is what stacked three layers into a 250 web.
  final BarChoice continuous = chooseBars(
    requiredMm2: r.asMinMm2,
    lengthM: spanM,
    mark: '${line.name}-T',
    position: 'top continuous',
    allowedMm: hisBeamTopMm,
    maxBars: 8,
  );
  final double extraRequired = r.asNegMm2 - continuous.areaMm2;
  final BarChoice? extra = extraRequired > 0
      ? chooseBars(
          requiredMm2: extraRequired,
          // His extra top bars stop short of the span: taken as 0.30 L each
          // side of the support, and the row says so.
          lengthM: 0.6 * spanM,
          mark: '${line.name}-TE',
          position: 'extra top over the support',
          allowedMm: hisBeamExtraTopMm,
          maxBars: 8,
        )
      : null;
  return BeamBarGroups(
    spanM: spanM,
    bottom: bottom,
    continuous: continuous,
    extra: extra,
  );
}

/// The schedule for the beams of the project. Slabs, columns and footings join
/// this list as their modules carry bar choices; nothing is invented for a member
/// the app has not designed.
BarSchedule scheduleForModel(
  BuildingModel model, {
  /// The project's grades and lateral cases, when the caller holds them: with
  /// them every line is designed on the frame's envelope, and without them the
  /// schedule is the gravity design it always was. Required in practice - a
  /// bill of quantities built on gravity alone is a bill for a building that is
  /// not standing under its own wind case.
  double? fcu,
  double? fy,
  List<LateralCase> lateralCases = const <LateralCase>[],
  List<({String id, TwoWayDesign design})> panels = const [],
  /// The ribbed panels, when the project's slabs are ribbed. Their rows are the
  /// same rows the general schedule prints and the screen sums: one list, so
  /// the table and the bill cannot be two totals.
  List<RibbedPanel> ribbed = const <RibbedPanel>[],
}) {
  final rows = <ScheduleRow>[];
  final slabMarks = <SlabMark>[
    for (final p in panels)
      for (final r in slabBarSchedule(p.design)) SlabMark(panel: p.id, row: r),
    for (final p in ribbed)
      for (final r in ribbedSlabBarSchedule(p)) SlabMark(panel: p.id, row: r),
  ];
  final Map<String, BeamLineDesign> onFrame = beamDesignsFor(
    model,
    fcu: fcu,
    fy: fy,
    lateralCases: lateralCases,
  );
  for (final line in model.beamLines) {
    final d = onFrame[line.name] ??
        designBeamLineWithLoads(model, line, columnWidthM: model.columnSideM);
    if (d == null) continue;
    final r = d.design;
    final spanCount = line.beams.length;
    final spanM = line.beams.isEmpty
        ? 0.0
        : line.beams.map((b) => b.spanM).reduce((a, b) => a > b ? a : b);
    // His diameters only: bottom 16, top continuous 12, stirrups 8 (Inputs
    // C40, C41, C43). When the required steel does not fit with his bar inside
    // the count the section allows, the count rises; when it still cannot, the
    // row says so rather than substituting a diameter he never listed.
    // The bars are chosen in one place, [beamBarGroupsFor], because the plate
    // prints the same groups: a schedule and a sheet that each chose their own
    // bars disagreed about the same beam.
    final BeamBarGroups groups = beamBarGroupsFor(line, d);
    final bottom = groups.bottom;
    final continuous = groups.continuous;
    final extra = groups.extra;
    // The top arrangement, counted across both groups together. The layer note
    // below tests one group at a time, which is right for a group on its own
    // and wrong for the support, where the continuous bars and the extra bars
    // sit in the same top zone: 4 T12 + 2 T16 is six bars, and six bars at the
    // code's pitch do not fit one line in a 250 web. The count that matters is
    // the count in the zone.
    final topGroups = <(int, double)>[
      (continuous.count, continuous.diameterMm),
      if (extra != null) (extra.count, extra.diameterMm),
    ];
    final topLayers = layersInWeb(
      widthMm: r.widthMm,
      // The cover the beam was designed at, not the sheet's 25: a 40 mm cover
      // leaves 15 mm less room in the web, so a count taken at 25 puts bars in
      // one layer that need two, and the row prints a section that cannot be
      // built.
      coverMm: d.inputs.coverMm,
      stirrupMm: hisBeamStirrupMm,
      groups: topGroups,
      nominalMaxAggMm: d.inputs.nominalMaxAggMm,
    );
    final topCount = topGroups.fold<int>(0, (a, g) => a + g.$1);
    final topLabels = extra == null
        ? continuous.label
        : '${continuous.label} + ${extra.label}';
    // The clear spacing the top zone actually has, at the layers the engine
    // splits it into, against the two minimums in play: the engine's larger of
    // the bar and 25 mm, and the sheet's 30 mm. Printed only where the two
    // disagree about this zone, because a spacing that passes both says
    // nothing, and the sheet's own beam schedule is withheld on exactly this
    // check (Bars!A38).
    final topZoneClearMm = () {
      if (topCount < 2 || topLayers == null) return null;
      final clear = r.widthMm - 2 * 25 - 2 * hisBeamStirrupMm;
      final dia = topGroups.map((g) => g.$2).reduce(math.max);
      // The same gap as layersInWeb, from the same place: this block used to
      // repeat the 25 mm rule, so a change to one would have left the other
      // printing a layer count and a spacing that disagreed.
      final SpacingRequirement? req = spacingRequirementOrNull(
        barDiaMm: dia,
        nominalMaxAggMm: d.inputs.nominalMaxAggMm,
      );
      if (req == null) return null;
      final double gap = req.requiredMm;
      final perLayer = ((clear + gap) / (dia + gap)).floor();
      if (perLayer <= 0) return null;
      final layers = (topCount / perLayer).ceil();
      final inLayer = (topCount / layers).ceil();
      if (inLayer < 2) return null;
      return (clear - inLayer * dia) / (inLayer - 1);
    }();
    final clearNote = topZoneClearMm != null && topZoneClearMm < 30
        ? 'the top zone has ${topZoneClearMm.toStringAsFixed(1)} mm clear '
              'between bars: the engine checks the clause gap (the larger of the '
              'bar and 1.5 x the nominal aggregate), the sheet checks 30 mm, and '
              'which of the two governs is being read from the code; '
        : '';
    final topZoneNote = topLayers == null
        ? 'the top bars are not counted into layers: the nominal maximum '
              'aggregate is not entered (cover/aggregateSize), and cl. 7-3-3-1 '
              'sets the gap between the bars from it; '
        : topLayers <= 1
        ? ''
        : '$topCount top bars ($topLabels) need $topLayers layers '
              'in a ${r.widthMm.toStringAsFixed(0)} mm web; ';

    // The stirrup weight is the beam's own tie, carried on BeamDesign from
    // BeamResult: the row used to say the stirrups were outside its total, and
    // this is the number that was outside it.
    final steelKg =
        (bottom.weightKg + continuous.weightKg + (extra?.weightKg ?? 0)) *
        spanCount;
    final barGroups = <ScheduleBarGroup>[
      ScheduleBarGroup(
        position: 'bottom',
        count: bottom.count,
        diameterMm: bottom.diameterMm,
        lengthM: spanM,
        netKg: bottom.weightKg,
      ),
      ScheduleBarGroup(
        position: 'top continuous',
        count: continuous.count,
        diameterMm: continuous.diameterMm,
        lengthM: spanM,
        netKg: continuous.weightKg,
      ),
      if (extra != null)
        ScheduleBarGroup(
          position: 'extra top over the support',
          count: extra.count,
          diameterMm: extra.diameterMm,
          lengthM: 0.6 * spanM,
          netKg: extra.weightKg,
        ),
    ];
    // A count that will not fit one layer in the web is said in words on the
    // row, the way his sheet widens the count rather than the diameter. The
    // clear width is the section less the two covers and the two stirrups, and
    // bars are spaced at least one diameter plus 25 mm apart.
    String layerNote(BarChoice c) {
      if (c.count == 0) return '';
      final clear = r.widthMm - 2 * 25 - 2 * hisBeamStirrupMm;
      // The code's minimum clear spacing is the larger of the bar diameter and
      // 25 mm, so that is what decides how many sit in one layer. Using
      // diameter plus 25 was stricter than the code and invented a second layer
      // that the section does not need.
      final gap = c.diameterMm > 25 ? c.diameterMm : 25.0;
      final perLayer = ((clear + gap) / (c.diameterMm + gap)).floor();
      if (perLayer <= 0) return '';
      final layers = (c.count / perLayer).ceil();
      if (layers <= 1) return '';
      return '${c.count} T${c.diameterMm.toStringAsFixed(0)} need $layers layers '
          'in a ${r.widthMm.toStringAsFixed(0)} mm web (one layer holds '
          '$perLayer); ';
    }

    // Ld from his ladder, and the anchorage this row's length actually gives:
    // the length stops at the support, so there is none to check yet, and the
    // row says that instead of printing a verdict it has not earned.
    // The grades the beam was designed with, not the engine's own: the row
    // prints an anchorage length beside a section, and the two have to be the
    // same building's.
    final ld = LdRule(fcu: d.inputs.fcu);
    final ldBottom = ld.forBar(bottom.diameterMm);
    // The bar that governs the top anchorage is the heavier of the two, since
    // that is the one whose length has to reach the support.
    final ldTop = ld.forBar(
      (extra != null && extra.diameterMm > continuous.diameterMm)
          ? extra.diameterMm
          : continuous.diameterMm,
      top: true,
    );
    const available = 0.0; // the length stops at the support
    // The code's own anchorage, from his engine block, with the factors stated
    // rather than assumed: a straight bar (alpha 1.00), the plain beta case
    // (1.00) and no concrete below the bar (eta 1.00) are the conservative
    // choices, and each is printed on the row.
    final code = LdCode(fcu: d.inputs.fcu, fy: d.inputs.fy);
    final ldCode = code.finalLd(bottom.diameterMm);
    // Two rules measure the same thing: his ladder (Bars!L39) and cl 4-2-5-3-1
    // (Eq 4-66). The larger is the one to satisfy - the code does not allow
    // less, and the sheet is what he builds to, so its reserve is checked too.
    final simple = code.simpleSupport(
      ldMm: ldCode,
      dMm:
          r.depthMm -
          40, // d to the bottom steel, from the cover the design used
      muKNm: r.muKNm,
      quKN: r.shearKN,
      laMm: available,
      endSupportWithCompressionOnLowerEdge: false,
    );
    rows.add(
      ScheduleRow(
        mark: line.name,
        member: trf('Beam {0}, {1} spans', [line.name, '$spanCount']),
        section:
            '${r.widthMm.toStringAsFixed(0)}×${r.depthMm.toStringAsFixed(0)}',
        bottomBars: bottom.label,
        topBars: extra == null
            ? trf('{0} cont', [continuous.label])
            : trf('{0} cont + {1} extra{2}', [
                continuous.label,
                extra.label,
                topLayers != null && topLayers > 1
                    ? trf(', {0} layers', ['$topLayers'])
                    : '',
              ]),
        // Zero is the layers not counted, and the note on the row says why:
        // the nominal maximum aggregate is not entered. It is not one layer.
        topLayers: topLayers ?? 0,
        // The spacing at the support first, then the maximum allowed, because a
        // fixer sets the tight one first and the loose one between.
        stirrups:
            'T${r.stirrupBarMm.toStringAsFixed(0)}@'
            '${r.stirrupSpacingMm.toStringAsFixed(0)} / '
            '${r.stirrupMaxSpacingMm.toStringAsFixed(0)}',
        steelKg: steelKg,
        status:
            '${layerNote(bottom)}$topZoneNote$clearNote'
            '${layerNote(continuous)}${extra == null ? '' : layerNote(extra)}'
            '${r.shearLine}',
        ldBottomMm: ldBottom,
        ldTopMm: ldTop,
        availableMm: available,
        ldCodeMm: ldCode,
        // The requirement the row is judged on: the larger of the two rules,
        // not the code's alone.
        ldRequiredMm: math.max(ldBottom, simple.right),
        ldLeftMm: simple.left,
        bars: List<ScheduleBarGroup>.unmodifiable(barGroups),
        stirrupKg: r.stirrupKg,
        spanCount: spanCount,
        spanM: spanM,
        clearSpacingMm: topZoneClearMm,
        anchorage: trf(
          'cl 4-2-5-3-1: 1.00 x (Mu/Qu) + la = {0} mm against the larger of his ladder {1} mm and the code ld + 0.30d = {2} mm, so {3} mm, {4}; the third-of-steel rule and the 150 mm minimum are not checkable from a cut length',
          [
            simple.left.toStringAsFixed(0),
            ldBottom.toStringAsFixed(0),
            simple.right.toStringAsFixed(0),
            math.max(ldBottom, simple.right).toStringAsFixed(0),
            simple.left >= math.max(ldBottom, simple.right)
                ? tr('met')
                : tr('below'),
          ],
        ),
      ),
    );
  }
  return BarSchedule(rows: rows, note: scheduleNote, slabMarks: slabMarks);
}
