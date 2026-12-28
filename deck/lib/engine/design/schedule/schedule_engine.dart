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
import '../slab/slab_two_way.dart';
import '../../input/tools/ld_rule.dart';
import '../loads/beam_loads.dart';
import '../../input/project/project_inputs.dart';
import '../../input/covers/cover_tables.dart';
import '../../input/project/project.dart';
import '../model/building_model.dart';
import 'package:astruct/l10n/l10n.dart';

import 'dart:math' as math;

/// One line of the schedule.
/// What the row's own numbers are worth.
///
/// `computed` means every number on the row was worked out from inputs the
/// project holds. `notComputed` means one of them was not, and the row says
/// which: a row that carries a number it could not have known is worse than a
/// row that carries none, because the man building reads the row and trusts it.
enum ScheduleVerdict { computed, notComputed }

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
    this.verdict = ScheduleVerdict.computed,
    this.verdictReason = '',
  });

  /// The row's state as a value the code can read, not a sentence a man has to
  /// interpret: the status text is for the reader, this is for the caller.
  final ScheduleVerdict verdict;

  /// Why the row is not computed, in words, when it is not. Empty otherwise.
  final String verdictReason;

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
/// links, and the code's minimum clear spacing is the larger of the bar diameter
/// and 25 mm, so the governing diameter is the largest in the zone.
int layersInWeb({
  required double widthMm,
  required double coverMm,
  required double stirrupMm,
  required List<(int, double)> groups,
}) {
  final live = groups.where((g) => g.$1 > 0).toList();
  if (live.isEmpty) return 0;
  final clear = widthMm - 2 * coverMm - 2 * stirrupMm;
  final dia = live.map((g) => g.$2).reduce((a, b) => a > b ? a : b);
  final gap = dia > 25 ? dia : 25.0;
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

/// The schedule for the beams of the project. Slabs, columns and footings join
/// this list as their modules carry bar choices; nothing is invented for a member
/// the app has not designed.
BarSchedule scheduleForModel(
  BuildingModel model, {
  List<({String id, TwoWayDesign design})> panels = const [],
}) {
  final rows = <ScheduleRow>[];
  final slabMarks = <SlabMark>[
    for (final p in panels)
      for (final r in slabBarSchedule(p.design)) SlabMark(panel: p.id, row: r),
  ];
  // The cover the layers are counted at is the design's own (r.coverMm). Whether
  // that cover has a table behind it is a second question: with no exposure
  // class chosen, the durability cover was never read and the layers are
  // counted on a typed number. The row says so instead of reading as a verdict
  // on the section.
  final CoverReadiness coverState = coverReadiness(model.inputs);
  final bool exposureUnset = coverState.unset.contains('exposure class');
  // The cover the layer count is taken at, and whether it is known at all.
  //
  // It is the drawn cover when the project holds one. When it does not, it is
  // the durability cover for the exposure class - the requirement, read from
  // table 2-21 to 2-23 - and when that cannot be read either, it is NOT KNOWN:
  // the row is not computed, because counting layers on a 25 mm cover nobody
  // entered is how a schedule says a section holds steel that does not fit in
  // it. The old default of 25 mm is the same defect as a reference load model.
  final (double?, String) coverForLayers = _coverForLayers(model.inputs);
  final double? layerCoverMm = coverForLayers.$1;
  final String coverGap = coverForLayers.$2;

  for (final line in model.beamLines) {
    final d = designBeamLineWithLoads(
      model,
      line,
      columnWidthM: model.columnSideM
    );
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
    final bottom = chooseBars(
      requiredMm2: r.asPosMm2,
      lengthM: spanM,
      mark: '${line.name}-B',
      position: 'bottom',
      allowedMm: hisBeamBottomMm,
      maxBars: 12,
    );
    // His sheet splits the top steel in two: a continuous 12 (Inputs C41) that
    // runs the span and carries the minimum, and an extra 16 (C42) over the
    // support that carries the rest of the negative moment. Feeding the whole
    // top demand into the 12 is what stacked three layers into a 250 web.
    final continuous = chooseBars(
      requiredMm2: r.asMinMm2,
      lengthM: spanM,
      mark: '${line.name}-T',
      position: 'top continuous',
      allowedMm: hisBeamTopMm,
      // Eight, the same cap the bottom and the extra groups take. It was six,
      // the count that fits one layer in a 250 web, and a 250x700 line needs
      // seven T12 for its minimum of 731.5 mm2: 6 T12 is 678.6, so nothing fit,
      // chooseBars said so with a zero, and the schedule printed "0 T0 cont +
      // 7 T16 extra" for Y2 and Y3. The row already prints its layer count, so
      // the extra bar is said out loud rather than hidden.
      maxBars: 8,
    );
    final extraRequired = r.asNegMm2 - continuous.areaMm2;
    final extra = extraRequired > 0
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
    // The cover is the one the beam was designed with, not a 25 written here.
    // A 40 mm cover (exposure class 3) takes 30 mm of clear width off the
    // section, and with 25 in this line the row said a group fitted one layer
    // in a web where it did not.
    // No cover, no layer count: a count taken at a cover nobody entered is the
    // number the man building trusts and the section does not hold.
    final int topLayers = layerCoverMm == null
        ? 0
        : layersInWeb(
            widthMm: r.widthMm,
            coverMm: layerCoverMm,
            stirrupMm: hisBeamStirrupMm,
            groups: topGroups,
          );
    final topCount = topGroups.fold<int>(0, (a, g) => a + g.$1);
    final topLabels = extra == null
        ? continuous.label
        : '${continuous.label} + ${extra.label}';
    final topZoneNote = topLayers <= 1
        ? ''
        : '$topCount top bars ($topLabels) need $topLayers layers '
              'in a ${r.widthMm.toStringAsFixed(0)} mm web; ';

    // The stirrup weight is not carried on BeamDesign, so the row counts the
    // bars it can see and says the stirrups are outside its total rather than
    // inventing a number for them.
    final steelKg =
        (bottom.weightKg + continuous.weightKg + (extra?.weightKg ?? 0)) *
        spanCount;
    // A count that will not fit one layer in the web is said in words on the
    // row, the way his sheet widens the count rather than the diameter. The
    // clear width is the section less the two covers and the two stirrups, and
    // bars are spaced at least one diameter plus 25 mm apart.
    String layerNote(BarChoice c) {
      if (c.count == 0) return '';
      if (layerCoverMm == null) return '';
      final clear = r.widthMm - 2 * layerCoverMm - 2 * hisBeamStirrupMm;
      // The code's minimum clear spacing is the larger of the bar diameter and
      // 25 mm, so that is what decides how many sit in one layer. Using
      // diameter plus 25 was stricter than the code and invented a second layer
      // that the section does not need.
      final gap = c.diameterMm > 25 ? c.diameterMm : 25.0;
      final perLayer = ((clear + gap) / (c.diameterMm + gap)).floor();
      // No bar fits at all. This used to return an empty note, so the row read
      // as though the bars were in the section when there was no room for one.
      if (perLayer <= 0) {
        return '${c.count} T${c.diameterMm.toStringAsFixed(0)} do not fit a '
            'single bar in a ${r.widthMm.toStringAsFixed(0)} mm web at a '
            '${layerCoverMm.toStringAsFixed(0)} mm cover '
            '(clear ${clear.toStringAsFixed(0)} mm); ';
      }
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
                topLayers > 1 ? trf(', {0} layers', ['$topLayers']) : '',
              ]),
        topLayers: topLayers,
        // The spacing at the support first, then the maximum allowed, because a
        // fixer sets the tight one first and the loose one between.
        stirrups:
            'T${r.stirrupBarMm.toStringAsFixed(0)}@'
            '${r.stirrupSpacingMm.toStringAsFixed(0)} / '
            '${r.stirrupMaxSpacingMm.toStringAsFixed(0)}',
        steelKg: steelKg,
        verdict: layerCoverMm == null
            ? ScheduleVerdict.notComputed
            : ScheduleVerdict.computed,
        verdictReason: coverGap,
        status:
            '${coverGap.isEmpty ? '' : '$coverGap; '}'
            '${exposureUnset && layerCoverMm != null ? 'the exposure class is not set, so the '
                      '${layerCoverMm.toStringAsFixed(0)} mm cover the layers are '
                      'counted at is the typed one, with no table behind it; ' : ''}'
            '${layerNote(bottom)}$topZoneNote${layerNote(continuous)}'
            '${extra == null ? '' : layerNote(extra)}${r.shearLine}',
        ldBottomMm: ldBottom,
        ldTopMm: ldTop,
        availableMm: available,
        ldCodeMm: ldCode,
        // The requirement the row is judged on: the larger of the two rules,
        // not the code's alone.
        ldRequiredMm: math.max(ldBottom, simple.right),
        ldLeftMm: simple.left,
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

/// The cover the layer count is taken at, and the reason when there is none.
///
/// One rule, two sources: the drawn cover the project holds, or the durability
/// cover read off tables 2-21 to 2-23 for the exposure class. Neither means the
/// layers are not counted - the row carries `notComputed` and says why, rather
/// than counting on a number nobody entered.
(double?, String) _coverForLayers(ProjectInputs inputs) {
  final Project? p = inputs.project;
  final double? drawn = p?.value<num>('cover', 'beam')?.toDouble();
  if (drawn != null && drawn > 0) return (drawn, '');
  final String exposure = (p?.value<String>('cover', 'exposure') ?? '').trim();
  if (exposure.isEmpty) {
    return (
      null,
      'the exposure class is not set, so the cover is not known and the layers '
          'are not counted'
    );
  }
  final String condition = (p?.value<String>('cover', 'durabilityCondition') ?? '').trim();
  final CoverFromTable cover = durabilityCoverFor(
    exposure: exposure,
    conditionId: condition,
  );
  if (cover.mm == null) {
    return (
      null,
      'the cover is not known: the exposure class "$exposure" is set but ${cover.refusal}'
    );
  }
  return (cover.mm, '');
}
