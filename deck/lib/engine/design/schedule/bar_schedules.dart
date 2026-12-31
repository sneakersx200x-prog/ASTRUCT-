// One bar schedule per element, every one of them built from the numbers the
// element's own engine already produced. Nothing in this file designs anything:
// it takes the steel, the diameter, the spacing and the count that the engine
// chose, and lays them out in the schedule's six columns.
//
// Where an element's engine has no count to give, the row says so in words
// instead of printing a plausible number. Those rows are listed at the end of
// the set, so a reader can see what is missing rather than assume the set is
// complete.
import 'dart:math' as math;

import '../../input/tools/bar_schedule.dart';
import '../../input/tools/bar_spacing.dart';
import '../loads/beam_loads.dart';
import '../model/building_model.dart';
import '../column/column_engine.dart';
import '../walls/wall_bars.dart';
import '../../input/covers/cover_inputs.dart';
import '../../input/covers/durability_table.dart';
import '../../input/tools/development_length.dart';
import '../stair/stair_detailing.dart';
import '../stair/stair_engine.dart';
import '../stair/stair_space.dart';
import '../foundation/combined_footing_engine.dart';
import '../foundation/footing_engine.dart';
import '../../../l10n/l10n.dart';
import '../../input/project/project.dart';
import '../../input/project/project_inputs.dart';
import '../../input/materials/material_tables.dart'
    show concreteWastePercentFromSheet, steelWastePercentFromSheet;
import '../foundation/pile_cap_engine.dart';
import '../slab/slab_engine.dart';
import '../slab/slab_schedule.dart';
import '../slab/ribbed_slab.dart';
import '../slab/slab_ribbed_for_model.dart';
import '../slab/slab_two_way.dart';
import '../slab/slab_panels_for_model.dart' as slab_panel;
import '../walls/wall_engine.dart';
import '../torsion/torsion_engine.dart';
import '../../input/project/crack_section.dart';

/// The lap the column engine adds to a main bar, mm, from its own mainKg
/// expression: his 1040 mm column lap, which is the larger of the two terms
/// there. Named once so the schedule and the quantity cannot drift.
const double columnLapMm = 1040;

/// The same splice at any diameter. L_d moves with the bar, so the splice does:
/// a column's bars are not all φ16, and a fixed 1040 mm would be the sheet's
/// defect carried over rather than the code's answer.
/// The splice a column bar carries at a casting joint: 1.3 L_d in tension,
/// item ج on printed 4-58, at the project's own grades.
///
/// It was computed at `fy: 400, fcu: 30` written into this file, while the rows
/// beside it read `c.fcu` and `c.fy` from the project: one schedule printed at
/// two grades, and the lap - the number the bar is cut to on site - was the one
/// on the app's. A project at f_cu 25 got a splice computed at 30, which is
/// shorter than the clause asks, and nothing on the sheet said so.
///
/// Null when a grade is not entered: a length computed at a grade nobody stated
/// is the same defect with a different number in it.
double? columnSpliceMm(
  double barMm, {
  required double? fcu,
  required double? fy,
}) {
  if (fcu == null || fy == null) return null;
  return 1.3 *
      developmentLengthMm(
        phiMm: barMm,
        fy: fy,
        fcu: fcu,
        surface: BarSurface.deformed,
      );
}

/// The bend diameter the hook table gives, printed 4-52: 4 phi for steel 240,
/// 6 phi for high-grade steel from 6 to 25 mm, 8 phi at 25 mm and above. All the
/// steel in these schedules is high grade. It is a diameter, so the radius is
/// D/2.
///
/// The rule itself lives in development_length.dart, because the stair module
/// needs it too and drew 4 phi on its own for a while. One function, one answer.
double bendDiameterMm(double phiMm) => bendDiameterFor(phiMm: phiMm);

/// The developed length of one quarter-turn bend along the bar's centreline, at
/// the bend diameter of the table on printed 4-52: a quarter of a turn of radius
/// (D + phi) / 2. Taken as a quarter turn for every hook, which is what a 90
/// degree hook develops and less than a 135 degree one.
double hookBendMm(double phiMm) =>
    math.pi / 2 * (bendDiameterMm(phiMm) / 2 + phiMm / 2);

/// A closed link's cut length, mm: two sides each way inside the cover, plus a
/// 10 d hook at each end (never under 75 mm), plus the quarter turn of each
/// hook. The 10 d tail is the rule the column engine already uses for its
/// stirrup length; the bend is the table on printed 4-52. A cut that leaves the
/// bend out is a link that does not close on its cover.
double closedLinkCutMm({
  required double widthMm,
  required double depthMm,
  required double coverMm,
  required double linkDiaMm,
}) =>
    2 * ((widthMm - 2 * coverMm) + (depthMm - 2 * coverMm)) +
    2 * math.max(10 * linkDiaMm, 75) +
    2 * hookBendMm(linkDiaMm);

// ---------------------------------------------------------------------------
// Slab panel
// ---------------------------------------------------------------------------

/// The slab's own schedule, moved into the shared row type. The numbers are
/// the ones [slabBarSchedule] produces: the drawing, the panel's total and this
/// row set all read the same source.
ElementSchedule slabElementSchedule(
  TwoWayDesign d, {
  String code = '',
  double? fcu,
}) {
  final rows = slabBarSchedule(d, fcu: fcu);
  final id = code;
  return ElementSchedule(
    code: id.isEmpty ? 'S' : id,
    kind: 'Slab',
    basis: trf('per panel, {0} × {1} m, {2} mm thick', [
      sym(d.shortSpan.toStringAsFixed(2)),
      sym(d.longSpan.toStringAsFixed(2)),
      sym(d.thickness.toStringAsFixed(0)),
    ]),
    rows: [
      // This tree's slab rows are a sealed hierarchy: the base carries the mark
      // and the weight, and the bar's own cells live on SlabBarRow. A panel that
      // was not designed has no bar row and contributes no steel, which is the
      // same thing the old flat row said with zeroes.
      for (final r in rows)
        if (r case final SlabBarRow b)
          BarScheduleRow(
            mark: id.isEmpty ? b.mark : '$id-${b.mark}',
            role: b.role,
            diameterMm: b.bar.diameter,
            spacingMm: b.bar.spacingMm,
            shape: switch (b.shape) {
              BarShape.straight => ScheduleShape.straight,
              BarShape.hookedOne => ScheduleShape.hookedOne,
              BarShape.hookedBoth => ScheduleShape.hookedBoth,
            },
            cutMm: b.cutMm,
            count: b.number,
            rule: '${b.rule} (${b.ruleSource})',
          ),
    ],
    notes: const [
      'The top marks are two strips, one at each support the bars serve, so the '
          'count of a top row is the strip count times two.',
    ],
  );
}

// ---------------------------------------------------------------------------
// Ribbed slab panel
// ---------------------------------------------------------------------------

/// One ribbed panel's bars, from the design the panel already carries.
///
/// Nothing is designed here. The rib's steel is [RibSteel]'s required area, the
/// bars per rib are the count the curtailment step already made, the topping's
/// spacing comes from [ToppingSteel]'s required area per metre, and the
/// transverse ribs are [TransverseRib]'s own count and steel. The diameter is
/// the one the engineer typed in the slab page's bar field, and the cut length
/// is the app's one rule for a bar that runs a span, the same rule the two-way
/// slab schedule uses: span + 2 x 0.75 L_d.
///
/// A row the design cannot count is written as uncounted with the reason, never
/// as a zero and never as a number this file made up.
/// One ribbed panel's bars in the schedule's own row type, so the bill, the
/// plate and the table all weigh the same rows.
///
/// This is the source: [ribbedElementSchedule] is this list, printed, and the
/// bill reads it as slab marks. Two lists would be two totals.
List<SlabScheduleRow> ribbedSlabBarSchedule(RibbedPanel panel) {
  final RibbedPanelDesign d = panel.design;
  final RibbedInputs i = panel.inputs;
  final String id = panel.id;
  final double shortMm = i.shortSpanM * 1000;
  final double longMm = i.longSpanM * 1000;
  final double barMm = i.barMm;
  final double barArea = math.pi * barMm * barMm / 4;
  final double pitchMm = d.dimensions.clearSpaceMm + d.dimensions.ribWidthMm;
  // The ribs span the short side and are spread over the long one: the count
  // is read on the side they are spaced along, not the side they carry.
  final int ribs = ribCountAcross(widthMm: longMm, pitchMm: pitchMm);

  final double ld = anchorageLengthMm(barMm: barMm, fcu: i.fcu);
  final double embed = 0.75 * ld;
  double runningCut(double spanMm) => spanMm + 2 * embed;

  BarLine line(double dia, double spacing) => BarLine(
        diameter: dia,
        spacingMm: spacing,
        providedMm2: spacing <= 0 ? 0 : 1000 * (math.pi * dia * dia / 4) / spacing,
      );

  final List<SlabScheduleRow> rows = <SlabScheduleRow>[];
  final RibCurtailment? cur = d.curtailment;
  if (cur == null || ribs == 0) {
    rows.add(SlabNotDesignedRow(
      mark: '$id-RB1',
      requiredMm2: 0,
      providedMm2: 0,
      shortfallMm2: 0,
      reason: cur == null
          ? 'the rib bars are not counted: the design gave no bar count for '
              'this rib'
          : 'the rib bars are not counted: the panel has no complete rib '
              'across its span',
    ));
  } else {
    final int number = cur.barsRequired * ribs;
    rows.add(SlabBarRow(
      mark: '$id-RB1',
      role: 'rib bottom',
      bar: line(barMm, pitchMm),
      shape: BarShape.hookedBoth,
      number: number,
      perStrip: cur.barsRequired,
      strips: ribs,
      cutMm: runningCut(shortMm),
      rule: 'span + 2 x 0.75 Ld; ${cur.barsToSupport} of ${cur.barsRequired} '
          'run to the support',
      ruleSource: 'Bars!I46, L39',
    ));
  }

  // The long direction of a two-way panel: same section, same pitch, and the
  // bar the long direction's moment asks for. Its marks are -LB1 so a two-way
  // panel's schedule cannot be read as a one-way panel's with a different
  // number in it.
  if (!d.oneWay) {
    final RibSteel? longRib = d.longRib;
    final int ribsLong = ribCountAcross(widthMm: shortMm, pitchMm: pitchMm);
    final double areaLong = longRib?.asRequiredMm2 ?? 0;
    final int barsLong =
        areaLong > 0 && areaLong.isFinite ? (areaLong / barArea).ceil() : 0;
    if (barsLong == 0 || ribsLong == 0) {
      rows.add(SlabNotDesignedRow(
        mark: '$id-LB1',
        requiredMm2: areaLong,
        providedMm2: 0,
        shortfallMm2: areaLong,
        reason: 'the long direction\'s rib bars are not counted: the two-way '
            'design gave no bar for them',
      ));
    } else {
      rows.add(SlabBarRow(
        mark: '$id-LB1',
        role: 'rib bottom, long direction',
        bar: line(barMm, pitchMm),
        shape: BarShape.hookedBoth,
        number: barsLong * ribsLong,
        perStrip: barsLong,
        strips: ribsLong,
        cutMm: runningCut(longMm),
        rule: 'span + 2 x 0.75 Ld; the long direction of a two-way panel, from '
            'beta of the table 6-2-2-3 names',
        ruleSource: '6-2-2-3, p.6-15',
      ));
    }
  }

  final ToppingSteel? top = d.topping;
  void meshRow(String mark, String role, double areaPerM, double acrossMm,
      double runMm) {
    final ToppingMesh mesh =
        toppingMeshFor(areaPerM: areaPerM, toppingBarMm: i.toppingBarMm);
    if (!mesh.counted) {
      rows.add(SlabNotDesignedRow(
        mark: mark,
        requiredMm2: areaPerM,
        providedMm2: 0,
        shortfallMm2: areaPerM,
        reason: 'the topping mesh is not counted: ${mesh.refusal}',
      ));
      return;
    }
    final double bar = mesh.barMm!;
    final double spacing = mesh.spacingMm!;
    final int number = (acrossMm / spacing).floor() + 1;
    rows.add(SlabBarRow(
      mark: mark,
      role: role,
      bar: line(bar, spacing),
      shape: BarShape.straight,
      number: number,
      perStrip: number,
      strips: 1,
      cutMm: runningCut(runMm),
      rule: 'T${bar.toStringAsFixed(0)} @ ${spacing.toStringAsFixed(0)} mm from '
          '${areaPerM.toStringAsFixed(0)} mm2/m, capped at '
          '${kSlabMeshMaxSpacingMm.toStringAsFixed(0)} \u2066mm\u2069 \u2066by\u2069 6-2-1-3-4-أ \u2066p.6\u2069-9, \u2066which\u2069 \u2066is\u2069 \u2066the\u2069 \u2066two\u2069-\u2066way\u2069 \u2066slab\u2069 \u2066clause\u2069: \u2066a\u2069 \u2066ribbed\u2069 \u2066slab\u2069 \u2066has\u2069 \u2066no\u2069 \u2066spacing\u2069 \u2066cap\u2069 \u2066of\u2069 \u2066its\u2069 \u2066own\u2069 \u2066in\u2069 6-2-2',
      ruleSource: '6-2-1-3-4-أ, p.6-9 - the two-way slab clause',
    ));
  }

  if (top != null) {
    meshRow('$id-RT1', 'topping, short way',
        top.asRequiredMm2PerM, longMm, shortMm);
    meshRow('$id-RT2', 'topping, long way',
        top.distributionMeshMm2PerM, shortMm, longMm);
  }

  final TransverseRib? trv = d.transverse;
  if (trv != null && trv.count > 0) {
    int barsFor(double area) => area <= 0 ? 0 : (area / barArea).ceil();
    for (final (String mark, String role, double area) in <(String, String, double)>[
      ('$id-TR1', 'transverse rib bottom', trv.bottomSteelMm2),
      ('$id-TR2', 'transverse rib top', trv.topSteelMm2),
    ]) {
      final int per = barsFor(area);
      if (per <= 0) {
        rows.add(SlabNotDesignedRow(
          mark: mark,
          requiredMm2: area,
          providedMm2: 0,
          shortfallMm2: area,
          reason: 'the transverse rib bars are not counted: the design gave '
              '${area.toStringAsFixed(0)} mm2 for them, which is no bar at '
              '${barMm.toStringAsFixed(0)} mm',
        ));
        continue;
      }
      rows.add(SlabBarRow(
        mark: mark,
        role: role,
        bar: line(barMm, 0),
        shape: BarShape.hookedBoth,
        number: per * trv.count,
        perStrip: per,
        strips: trv.count,
        cutMm: runningCut(longMm),
        rule: 'span + 2 x 0.75 Ld; ${trv.count} transverse ribs, '
            '${area.toStringAsFixed(0)} mm2 each',
        ruleSource: 'Bars!I46, L39',
      ));
    }
  }
  return rows;
}

/// The weight of one ribbed panel's steel, kg: the sum of its own rows.
double ribbedPanelSteelKg(RibbedPanel panel) => ribbedSlabBarSchedule(panel)
    .fold<double>(0, (double a, SlabScheduleRow r) => a + r.weightKg);

ElementSchedule ribbedElementSchedule(
  RibbedPanel panel, {
  /// Required: the cover the panel was designed with. The panel's own inputs
  /// carry it, and a default here counted the bars to a cover the design never
  /// used.
  required double coverMm,
  String code = '',
}) {
  final RibbedPanelDesign d = panel.design;
  final RibbedInputs i = panel.inputs;
  final String id = code.isEmpty ? panel.id : code;
  final double pitchMm = d.dimensions.clearSpaceMm + d.dimensions.ribWidthMm;

  // The rows are the panel's own schedule, printed: one list, so the bill and
  // the table cannot disagree about a bar.
  final List<BarScheduleRow> rows = <BarScheduleRow>[];
  for (final SlabScheduleRow r in ribbedSlabBarSchedule(panel)) {
    if (r is SlabBarRow) {
      rows.add(BarScheduleRow(
        mark: id.isEmpty ? r.mark : r.mark.replaceFirst(panel.id, id),
        role: r.role,
        diameterMm: r.bar.diameter,
        spacingMm: r.bar.spacingMm,
        shape: switch (r.shape) {
          BarShape.straight => ScheduleShape.straight,
          BarShape.hookedOne => ScheduleShape.hookedOne,
          BarShape.hookedBoth => ScheduleShape.hookedBoth,
        },
        cutMm: r.cutMm,
        count: r.number,
        rule: '${r.rule} (${r.ruleSource})',
      ));
    } else if (r is SlabNotDesignedRow) {
      rows.add(BarScheduleRow.uncounted(
        mark: r.mark,
        role: '',
        cannotCount: r.reason.isEmpty
            ? 'the design gave no bar for this row'
            : r.reason,
      ));
    }
  }

  return ElementSchedule(
    code: id,
    kind: 'Ribbed slab',
    basis: trf('per panel, {0} × {1} m, {2} mm deep, ribs at {3} mm',
        <String>[
          i.shortSpanM.toStringAsFixed(2),
          i.longSpanM.toStringAsFixed(2),
          i.depthMm.toStringAsFixed(0),
          pitchMm.toStringAsFixed(0),
        ]),
    rows: rows,
    notes: <String>[
      'The topping rows are the panel\'s own bars at the spacing their area '
          'gives; the area each row came from is printed in its rule, per metre.',
      'The cut length is the span plus the hooked embedment at each end - the '
          'same rule the two-way slab schedule uses. The bearing and the end '
          'detail are not read in this app.',
    ],
  );
}

// ---------------------------------------------------------------------------
// Beam
// ---------------------------------------------------------------------------

/// A beam line's schedule, one element per span: the sagging bars, the top bars
/// over the support and the links, all of them the design's own numbers.
///
/// The bar lengths carry the code's end anchorage where it fits the column, and
/// say so where it does not: L_d + 0.30d past the critical section, cl. 4-2-5-3
/// on printed 4-54. The app has no hook detail read yet, so a bar that needs one
/// carries the number and the REVIEW rather than a length longer than its
/// column.
List<ElementSchedule> beamElementSchedules(
  BuildingModel model,
  BeamLine line,
  BeamLineDesign lineDesign, {
  /// The project the beam bars are chosen from. This tree states the beam bar
  /// as a function of the project's inputs and not of a global app state, so
  /// the caller hands it in: a schedule built from a number nobody passed is a
  /// schedule for another building.
  required Project project,
  /// Required: the cover the beam is detailed at - the design's own
  /// `inputs.coverMm`, which every caller passes.
  required double coverMm,

  /// The nominal maximum aggregate, mm, the in-row clear spacing is checked
  /// against: cl. 7-3-3-1 item ب on printed p.7-6 asks for max(phi, 1.5 D)
  /// clear between single bars. Read from the project below, never defaulted:
  /// 20 mm used to stand here, and it was the aggregate screen's starting value
  /// rather than a number this project holds. A project with no aggregate gets
  /// the bar's own diameter and the row says so.
  double? nominalMaxAggMm,

  /// The line's torsion design, when it carries any. Without it the schedule is
  /// the bending and shear steel only - which is what every beam in the app used
  /// to print, because nothing passed a torque to the design at all. The two
  /// torsion marks exist in lib/bar_schedule.dart and no schedule read them.
  TorsionDesign? torsion,
}) {
  // The project's own aggregate, and null when it holds none. The parameter is
  // kept for a caller that holds a size the project does not - a test building
  // one by hand - and it is not a default.
  final double? aggregateMm =
      nominalMaxAggMm ?? project.maybeNumber('cover', 'aggregateSize');
  final d = lineDesign.design;
  final out = <ElementSchedule>[];
  for (var i = 0; i < line.beams.length; i++) {
    final span = line.beams[i].spanM;
    final spanMm = span * 1000;
    final code = '${line.name}-${i + 1}';
    final rows = <BarScheduleRow>[];

    // The rule is a length, and it is 4-2-5-3 item أ, printed 4-54:
    // a bar extends not less than (L_d + 0.30d) measured from the critical
    // section where its maximum stress occurs, and the strap from the bar's end
    // back to the section where it is no longer required is not less than the
    // greater of d and (0.3d + 10 phi).
    //
    // The critical section is the support face. The bars here stop at the
    // support axis, so what a bar has beyond the critical section is half the
    // column. The strap needs the moment diagram - the section where the bar is
    // no longer required - which the app does not carry, so that limb is stated
    // as a gap rather than guessed.
    ({double cut, String note}) anchored(
      double phi,
      double dEff,
      String steel, {
      required bool overSupport,
    }) {
      final ld = developmentLengthMm(
        phiMm: phi,
        fy: 400,
        fcu: 30,
        surface: BarSurface.deformed,
      );
      final need = ld + 0.3 * dEff;
      final strap = math.max(dEff, 0.3 * dEff + 10 * phi);
      final columnMm = lineDesign.inputs.columnWidthM * 1000;
      // A bottom bar ends at the support axis: half the column past the face.
      // A top bar runs the whole span over the support, so it has the span.
      final have = overSupport ? spanMm : columnMm / 2;
      final short = need - have;
      // A hook is the answer someone reaches for first. It is not the answer:
      // alpha 0.75 cuts the bond length, and the bar still has to reach 0.30d
      // past the face, which the detail's half column does not do.
      final hookedNeed = 0.75 * ld + 0.3 * dEff;
      final hookedShort = hookedNeed - have;
      final rule =
          '4-2-5-3 item أ, printed 4-54: L_d + 0.30d = '
          '${need.toStringAsFixed(0)} mm past the critical section at the support face';
      return (
        cut: spanMm,
        note: short > 0
            ? '$steel; the span. $rule, and the detail stops the bar at the axis with '
                  '${have.toStringAsFixed(0)} mm, so it has to run a further '
                  '${short.toStringAsFixed(0)} mm past the axis, ${need.toStringAsFixed(0)} mm '
                  'past the face in all. The L_d behind it is the multiple in the TRANSCRIBED '
                  'table 4-9, which takes eta only and neither alpha nor beta, so applying '
                  'those would shorten the number. A '
                  'hook does not close it: at alpha 0.75 the same rule '
                  'needs ${hookedNeed.toStringAsFixed(0)} mm, still '
                  '${hookedShort.toStringAsFixed(0)} mm more than the detail has. The strap of '
                  '${strap.toStringAsFixed(0)} mm from the bar\'s end to where it is no longer '
                  'required needs the moment diagram the app does not carry. REVIEW'
            : '$steel; the span. $rule, and the bar has ${have.toStringAsFixed(0)} mm: clears it '
                  'by ${(-short).toStringAsFixed(0)} mm. The strap of '
                  '${strap.toStringAsFixed(0)} mm from the bar\'s end to where it is no longer '
                  'required needs the moment diagram the app does not carry: gap',
      );
    }

    // The call comes from the one function that works out its own rows, with
    // the diameters his sheet lists for this layer.
    final bottom = beamBarLayout(
      requiredMm2: d.asPosMm2,
      widthMm: d.widthMm > 0 ? d.widthMm : model.beamWidthM * 1000,
      coverMm: coverMm,
      // The link the design actually produced, not a constant: the links stand
      // inside the cover, so an 8 mm link leaves 184 mm of clear width in a
      // 250 mm web and a 10 mm link leaves 180 - and that 4 mm decides whether
      // a fifth bar stands in the row.
      stirrupMm: d.stirrupBarMm > 0 ? d.stirrupBarMm : hisBeamStirrupMm,
      nominalMaxAggMm: aggregateMm,
      sheetMm: [beamBottomBarMm(ProjectInputs(project: project))],
    );
    rows.add(
      !bottom.counted
          ? BarScheduleRow.uncounted(
              mark: '$code-B1',
              role: 'bottom',
              cannotCount: bottom.cannotCount!,
            )
          : () {
              final a = anchored(
                bottom.diameterMm,
                d.dBottomMm,
                'the design\'s sagging steel, ${d.asPosMm2.toStringAsFixed(0)} mm²',
                overSupport: false,
              );
              return BarScheduleRow(
                mark: '$code-B1',
                role: 'bottom',
                diameterMm: bottom.diameterMm,
                cutMm: a.cut,
                count: bottom.count,
                shape: ScheduleShape.straight,
                rule: '${a.note} ${_layoutNote(bottom)}',
              );
            }(),
    );

    final top = beamBarLayout(
      requiredMm2: d.asNegMm2 > d.asMinMm2 ? d.asNegMm2 : d.asMinMm2,
      widthMm: d.widthMm > 0 ? d.widthMm : model.beamWidthM * 1000,
      coverMm: coverMm,
      stirrupMm: d.stirrupBarMm > 0 ? d.stirrupBarMm : hisBeamStirrupMm,
      nominalMaxAggMm: aggregateMm,
      sheetMm: [beamTopBarMm(ProjectInputs(project: project))],
    );
    rows.add(
      !top.counted
          ? BarScheduleRow.uncounted(
              mark: '$code-T1',
              role: 'top over the support',
              cannotCount: top.cannotCount!,
            )
          : () {
              final a = anchored(
                top.diameterMm,
                d.dTopMm,
                d.asNegMm2 > d.asMinMm2
                    ? 'the design\'s hogging steel, ${d.asNegMm2.toStringAsFixed(0)} mm²'
                    : 'As,min governs at ${d.asMinMm2.toStringAsFixed(0)} mm², the design\'s '
                          'hogging steel being ${d.asNegMm2.toStringAsFixed(0)} mm²',
                overSupport: true,
              );
              return BarScheduleRow(
                mark: '$code-T1',
                role: 'top over the support',
                diameterMm: top.diameterMm,
                cutMm: a.cut,
                count: top.count,
                shape: ScheduleShape.straight,
                rule: '${a.note} ${_layoutNote(top)}',
              );
            }(),
    );

    final spacing = d.stirrupSpacingMm;
    // A link is cut on the section the design holds. Where the design holds no
    // section - no depth, no width - there is nothing to cut a link around, and
    // the model's provisional depth is not that section: it is the number a
    // drawing falls back to, and a link measured on it is a length and a weight
    // for a beam nobody designed. The row goes uncounted and says which.
    final sectionKnown = d.widthMm > 0 && d.depthMm > 0;
    if (spacing > 0 && d.stirrupBarMm > 0 && sectionKnown) {
      final positions = (spanMm / spacing).ceil() + 1;
      // A four-branch web is detailed as two closed links at each position, so
      // the schedule counts link units, not positions: the design gives the
      // branches, and this is how the branches are bought.
      final perPosition = (d.stirrupLegs / 2).ceil();
      final links = positions * perPosition;
      rows.add(
        BarScheduleRow(
          mark: '$code-S1',
          role: 'links',
          diameterMm: d.stirrupBarMm,
          cutMm: closedLinkCutMm(
            widthMm: d.widthMm,
            depthMm: d.depthMm,
            coverMm: coverMm,
            linkDiaMm: d.stirrupBarMm,
          ),
          count: links,
          shape: ScheduleShape.closedLink,
          rule:
              'the design\'s ${d.stirrupLegs.toStringAsFixed(0)} branches '
              'T${d.stirrupBarMm.toStringAsFixed(0)} at ${spacing.toStringAsFixed(0)} mm: span over '
              'spacing plus one gives $positions positions, times $perPosition link unit(s) a '
              'position because a web of ${d.widthMm.toStringAsFixed(0)} mm carries '
              '${d.stirrupLegs.toStringAsFixed(0)} branches as closed links',
        ),
      );
    } else {
      rows.add(
        BarScheduleRow.uncounted(
          mark: '$code-S1',
          role: 'links',
          cannotCount: sectionKnown
              ? 'the shear design produced no link spacing, so there is no link count'
              : 'the beam has no designed section, so there is no link to cut',
        ),
      );
    }

    // The torsion detail, when the line carries any: the closed stirrup with
    // its 135 degree hooks, and the longitudinal bars around the perimeter.
    // Two marks of their own, because a bar added for torsion is checked
    // against a different limit from the bending steel and is not merged into
    // it - and because a schedule that leaves them out draws a beam that cannot
    // carry the torque it was designed for.
    final ts = torsion?.steel;
    if (ts != null && sectionKnown) {
      rows.add(
        BarScheduleRow(
          mark: '$code-S2',
          role: 'torsion links',
          diameterMm: ts.stirrupBarMm,
          spacingMm: ts.spacingMm,
          shape: ScheduleShape.closedLink,
          cutMm: closedLinkCutMm(
            widthMm: d.widthMm,
            depthMm: d.depthMm,
            coverMm: coverMm,
            linkDiaMm: ts.stirrupBarMm,
          ),
          count: ts.stirrupCount.round(),
          rule: trf(
            'torsion: the closed link carries A_str/s of {0} mm2/mm provided '
            'against {1} required, at {2} mm centres',
            [
              sym(ts.providedAstrMm2PerMm.toStringAsFixed(4)),
              sym(ts.asvTotalMm2PerMm.toStringAsFixed(4)),
              sym(ts.spacingMm.toStringAsFixed(0)),
            ],
          ),
        ),
      );
      rows.add(
        BarScheduleRow(
          mark: '$code-T2',
          role: 'torsion bars',
          diameterMm: ts.longBarMm,
          shape: ScheduleShape.straight,
          cutMm: ts.longBarLengthM * 1000,
          count: ts.longBarCount.round(),
          rule: trf(
            'torsion: {0} mm2 of longitudinal steel around the perimeter against '
            '{1} mm2 required, at no more than {2} mm apart',
            [
              sym(ts.providedAslMm2.toStringAsFixed(0)),
              sym(ts.aslMm2.toStringAsFixed(0)),
              sym(ts.perimeterSpacingMm.toStringAsFixed(0)),
            ],
          ),
        ),
      );
    }

    out.add(
      ElementSchedule(
        code: code,
        kind: 'Beam',
        basis: trf('per span, {0} m, on line {1}', [
          sym(span.toStringAsFixed(2)),
          line.name,
        ]),
        rows: rows,
        notes: [
          trf(
            'Link length: two sides each way inside a {0} mm cover, plus a 10 d hook at '
            'each end, the same rule the column engine uses for its stirrups, plus the '
            'quarter turn of each hook at the bend diameter the hook table on printed '
            '4-52 gives for the bar: 6 phi under 25 mm, 8 phi at 25 mm and above.',
            [sym(coverMm.toStringAsFixed(0))],
          ),
          tr(
            'Every bond length here is above the floor the same chapter sets for a deformed '
            'bar in 4-2-5-1, printed 4-51, the greater of 40 phi and 300 mm, so the floor governs no '
            'row on this page. The same page allows a bond length in a flexural member to be '
            'shortened in the ratio of steel required to steel provided, and no such credit '
            'is taken on any row.',
          ),
        ],
      ),
    );
  }
  return out;
}

// ---------------------------------------------------------------------------
// Column
// ---------------------------------------------------------------------------

/// How many crossties a column section carries at each link position, from the
/// column engine's own rule: one for more than six bars, a second from twelve.
int crosstiesPerPosition(ColumnGroupResult g) =>
    (g.barCount > 6 ? 1 : 0) + (g.barCount >= 12 ? 1 : 0);

/// One column group: its main bars and its links, per column of the group.
/// The column splice row's sentence, as a key with six slots: the bar, the two
/// grades, L_d, the splice and the two laps.
///
/// A constant because the slots are the one thing a reader cannot check on the
/// sheet: the row printed `is {1} mm, so the splice is {2} mm` against an
/// argument list of `[phi, fcu, fy, L_d, splice, two laps]`, so a f16 bar at
/// f_cu 30 printed "L_d at f16, fcu 30 and fy 400 is 30 mm, so the splice is
/// 30 mm and the two laps are 30 mm" - three wrong numbers, in a sentence that
/// read correctly. Held here, a test fills the six slots and reads what came
/// out.
const String kColumnSpliceRule =
    'a LAP splice at each casting joint, two laps a bar: 1.3 L_d from 4-2-5-4-1 item c on '
    'printed 4-58, computed at this group\'s own φ{0}. L_d at φ{0}, fcu {1} and fy {2} is '
    '{3} mm, so the splice is {4} mm and the two laps are {5} mm of bar. The sheet carries '
    'one 1040 mm for every diameter, which is this same rule at φ16 only';

ElementSchedule columnElementSchedule(
  ColumnGroupResult g, {
  required double? fcu,
  required double? fy,
}) {
  final double? splice = columnSpliceMm(g.barDiaMm, fcu: fcu, fy: fy);
  return ElementSchedule(
  code: g.code,
  kind: 'Column',
  basis: trf('per column, {0} × {1} mm, {2} m of height', [
    sym(g.bMm.toStringAsFixed(0)),
    sym(g.hMm.toStringAsFixed(0)),
    sym(g.groupHeightM.toStringAsFixed(2)),
  ]),
  rows: [
    BarScheduleRow(
      mark: '${g.code}-M',
      role: 'main',
      diameterMm: g.barDiaMm,
      // The sheet computes no column lap: its Lap column (J on Schedules) is a
      // dash in all twelve column rows. The cut is the column height, and the
      // engine's own 1040 mm a bar is a quantity expression, not a clause.
      cutMm: g.groupHeightM * 1000,
      count: g.barCount,
      shape: ScheduleShape.straight,
      rule:
          'the group\'s own bar count and diameter; the height plus the engine\'s '
          '${g.groupHeightM.toStringAsFixed(2)} m height, no lap: the sheet computes no column '
          'lap, its Lap column (J on Schedules) being a dash in all twelve column rows. The '
          'engine\'s own mainKg adds ${columnLapMm.toStringAsFixed(0)} mm a bar from a quantity '
          'expression, not a clause, so this row is under the engine by that much',
    ),
    BarScheduleRow(
      mark: '${g.code}-S',
      role: 'links',
      diameterMm: g.stirrupDiaMm,
      cutMm: g.stirrupLengthM * 1000,
      count: g.stirrupCount,
      shape: ScheduleShape.closedLink,
      rule:
          'the group\'s own link count, cut length and diameter, from its confinement '
          'length and the two spacings',
    ),
    // The sheet computes no column lap - its Lap column (J on Schedules) is a
    // dash in all twelve column rows - but the column is not one storey. Its
    // height in Columns!M10 is h_gf + (floors - 1) x h_fl = 3.5 + 2 x 3.0, so it
    // is continuous over three storeys and cast storey by storey. His schedule
    // computes the splice at every joint: column J of rows 41 to 64 reads 1040
    // mm and the sheet counts two laps a bar. The row reads that cell; when no
    // file is open there is no row here at all, because a proposed length is not
    // his and a silent one is worse.
    // The splice is the code's, and it moves with the bar: 1.3 L_d in tension,
    // item ج on printed 4-58. The sheet carries one 1040 mm for every diameter,
    // which is the code's answer at φ16 and wrong at every other size, so the
    // row computes it per group instead of copying the cell.
    BarScheduleRow(
      mark: '${g.code}-LP',
      role: 'column splice',
      diameterMm: g.barDiaMm,
      cutMm: splice == null ? 0 : 2 * splice,
      count: g.barCount,
      shape: ScheduleShape.straight,
      // A row that stays and says it is not computed, not a row that leaves:
      // the sheet is complete and this bar has no splice on it yet, which is
      // a different thing from a schedule with nothing to say about it.
      rule: splice == null
          ? tr(
              'the splice is not computed: the concrete and the steel grade are '
              'not entered, and 1.3 L_d is read from both',
            )
          : trf(
        kColumnSpliceRule,
        [
          sym(g.barDiaMm.toStringAsFixed(0)),
          sym(fcu!.toStringAsFixed(0)),
          sym(fy!.toStringAsFixed(0)),
          sym((splice / 1.3).toStringAsFixed(0)),
          sym(splice.toStringAsFixed(0)),
          sym((2 * splice).toStringAsFixed(0)),
        ],
      ),
    ),
    // A closed link turns a quarter at each hook, and the engine's stirrup
    // length has no bend in it. The bend is real steel, so it is carried as its
    // own row rather than folded into a cut length the engine owns: the
    // millimetres missing are printed, and the engine is where they belong.
    BarScheduleRow(
      mark: '${g.code}-SB',
      role: 'link bend',
      diameterMm: g.stirrupDiaMm,
      cutMm: 2 * hookBendMm(g.stirrupDiaMm),
      count: g.stirrupCount,
      shape: ScheduleShape.hookedBoth,
      rule:
          'the quarter turn at each hook of the link, at the bend diameter the table on '
          'printed 4-52 gives, which the engine\'s stirrup length leaves out: '
          '${(2 * hookBendMm(g.stirrupDiaMm)).toStringAsFixed(0)} mm a link. This row carries '
          'it so the steel is in the total; the engine is where the length is computed, so '
          'the gap is closed there, not here',
    ),
    // The same class of row as a beam's links: the engine carries crosstie steel
    // as a factor on the link weight, one crosstie for a section of more than six
    // bars and a second from twelve, at 0.6 of a link's length. It is a count, so
    // it is printed as one rather than left inside a weight.
    if (crosstiesPerPosition(g) > 0)
      BarScheduleRow(
        mark: '${g.code}-C',
        role: 'crossties',
        diameterMm: g.stirrupDiaMm,
        // 0.6 of a link for the straight run, plus the 10 d hook the links
        // already use at each end, plus the quarter turn of each hook at the
        // bend diameter the table on printed 4-52 gives.
        cutMm:
            0.6 * g.stirrupLengthM * 1000 +
            2 * math.max(10 * g.stirrupDiaMm, 75) +
            2 * hookBendMm(g.stirrupDiaMm),
        count: g.stirrupCount * crosstiesPerPosition(g),
        shape: ScheduleShape.hookedBoth,
        rule:
            'the engine\'s own crosstie rule: ${crosstiesPerPosition(g)} a position for '
            '${g.barCount} bars, 0.6 of a link\'s length plus a 10 d hook at each end, over '
            'the same ${g.stirrupCount} positions. The hook is the app\'s own link rule, not '
            'a clause read on this branch; the bend diameter is the table on printed 4-52',
      ),
  ],
  notes: [
    trf(
      'The count is one column of this group: {0} bars on one face and {1} on the other, '
      '{2} in all.',
      [
        sym('${g.barsPerFaceB}'),
        sym('${g.barsPerFaceH}'),
        sym('${g.barCount}'),
      ],
    ),
  ],
  );
}
ElementSchedule footingElementSchedule(FootingsConfig c, FootingResult f) {
  // The two grades are what the dowel's development length is read from, and a
  // config without them has no design - the engine refuses it by name. This
  // function used to assume the caller had checked and crash on `c.fy!` when it
  // had not; a schedule that says which input is missing is the same answer the
  // engine gives, and it cannot be mistaken for a design.
  if (c.fy == null || c.fcu == null) {
    return footingsRefusedSchedule(c);
  }
  final minimumSteel =
      f.asB <= f.asMinTotalMm2 + 0.5 && f.asL <= f.asMinTotalMm2 + 0.5;
  // The dowel's embedment into the column is the compression development
  // length, not 12 d: Eq 4-66 at beta 0.45 for a compression bar, and item ج on
  // 4-58 makes a compression lap equal to it.
  // Only called for a design that exists, and a design exists only when the
  // project gave both grades - the engine refuses otherwise.
  final dowelEmbedMm = developmentLengthMm(
    phiMm: c.columnBarMm,
    fy: c.fy!,
    fcu: c.fcu!,
    surface: BarSurface.deformed,
    tension: false,
  );
  final dowelMm =
      (f.thicknessMm - c.coverMm - 2 * c.footingBarMm) + dowelEmbedMm;
  // Which requirement set the thickness. The engine takes the largest of these,
  // in this order, so the name is the one the engine would give: naming it is
  // what tells a reader where to look if he wants to slim the footing.
  final toThickness = c.coverMm + 1.5 * c.footingBarMm;
  final anchorageMm =
      (c.fy! <= 280 ? 35.0 : c.dowelCompressionFactor) * c.columnBarMm +
      toThickness;
  final depthName = f.dPunching >= f.dRequired - 1e-6
      ? 'punching'
      : (f.dShear >= f.dRequired - 1e-6 ? 'one-way shear' : 'flexure');
  final options = <(String, double)>[
    ('the 300 mm floor', 300),
    ('the column section', math.min(f.columnBMm, f.columnHMm)),
    ('the minimum thickness', c.minThicknessMm),
    ('the dowel anchorage', anchorageMm),
    (depthName, f.dRequired + toThickness),
  ];
  var governs = options.first.$1;
  var best = options.first.$2;
  for (final o in options.skip(1)) {
    if (o.$2 > best + 1e-9) {
      best = o.$2;
      governs = o.$1;
    }
  }
  return ElementSchedule(
    code: f.code,
    kind: 'Footing',
    // The key travels with the sentence: a plate in Arabic translates the
    // basis in its own language, and a resolved English string printed on an
    // Arabic sheet is an English sentence on a drawing the site reads in Arabic.
    basis: trf('per footing, {0} × {1} × {2} m, punching {3}', [
      sym(f.sizeBM.toStringAsFixed(2)),
      sym(f.sizeLM.toStringAsFixed(2)),
      sym((f.thicknessMm / 1000).toStringAsFixed(2)),
      sym(f.punchGovernedBy),
    ]),
    basisKey: 'per footing, {0} × {1} × {2} m, punching {3}',
    basisArgs: [
      sym(f.sizeBM.toStringAsFixed(2)),
      sym(f.sizeLM.toStringAsFixed(2)),
      sym((f.thicknessMm / 1000).toStringAsFixed(2)),
      sym(f.punchGovernedBy),
    ],
    rows: [
      // With a band, this row is the two edge zones: the clause moves steel
      // from the edges into the strip, so the edges are what is left, at a
      // wider pitch than the uniform mesh. The row prints what is built, not
      // the average the whole direction works out to.
      BarScheduleRow(
        mark: '${f.code}-B',
        role: f.hasBandB
            ? 'bottom, B direction, outside the band'
            : 'bottom, B direction',
        diameterMm: f.footingBarMm,
        spacingMm: f.hasBandB ? f.bandEdgeSpacingBMm : f.spacingB,
        cutMm: f.barLengthB * 1000,
        count: f.hasBandB ? f.bandEdgeBarsB : f.barsB,
        shape: ScheduleShape.hookedBoth,
        rule: f.hasBandB
            ? 'the bars the band did not take, in the two edge zones: the count is '
                  'the direction\'s total less the band\'s, so the strip and the edges '
                  'add up to the uniform mesh rather than to more than it'
            : 'the engine\'s own bar count and length: the footing width, less the cover, '
                  'plus 12 d at each end',
      ),
      BarScheduleRow(
        mark: '${f.code}-L',
        role: f.hasBandL
            ? 'bottom, L direction, outside the band'
            : 'bottom, L direction',
        diameterMm: f.footingBarMm,
        spacingMm: f.hasBandL ? f.bandEdgeSpacingLMm : f.spacingL,
        cutMm: f.barLengthL * 1000,
        count: f.hasBandL ? f.bandEdgeBarsL : f.barsL,
        shape: ScheduleShape.hookedBoth,
        rule:
            'the engine\'s own bar count and length: the footing length, less the cover, '
            'plus 12 d at each end',
      ),
      // Eq [6-59], printed p.6-70: the short-direction steel is banded, and the
      // central band carries 2B/(A+B) of it. A schedule that lists one spacing
      // for a footing whose middle strip needs two thirds of the steel is a
      // schedule that will be built wrong, so the band is its own row and its
      // own spacing rather than a note under a uniform grid.
      if (f.hasBandB)
        BarScheduleRow(
          mark: '${f.code}-Bm',
          role: 'central band, B direction',
          diameterMm: f.footingBarMm,
          spacingMm: f.bandSpacingBMm,
          cutMm: f.barLengthB * 1000,
          count: f.bandBarsB,
          shape: ScheduleShape.hookedBoth,
          rule: trf(
            'cl 6-7-2-2-5, Eq [6-59], p.6-70: the central band of the short side carries '
            '{0} of the short-direction steel, banded rather than spread '
            'evenly. In the strip that is {1} mm²/m against the {2} mm²/m a '
            'uniform mesh gives there, {3} more; the steel comes out of the '
            'edges, which are over-provided instead.',
            [
              sym('${(f.bandShareB * 100).toStringAsFixed(0)}%'),
              sym(
                (f.bandSteelBMm2 / math.max(f.sizeBM, 1e-9)).toStringAsFixed(0),
              ),
              sym(f.asB.toStringAsFixed(0)),
              sym(
                '${((f.bandSteelBMm2 / math.max(f.sizeBM, 1e-9)) / math.max(f.asB, 1e-9) * 100 - 100).toStringAsFixed(0)}%',
              ),
            ],
          ),
        ),
      if (f.hasBandL)
        BarScheduleRow(
          mark: '${f.code}-Lm',
          role: 'central band, L direction',
          diameterMm: f.footingBarMm,
          spacingMm: f.bandSpacingLMm,
          cutMm: f.barLengthL * 1000,
          count: f.bandBarsL,
          shape: ScheduleShape.hookedBoth,
          rule: trf(
            'cl 6-7-2-2-5, Eq [6-59], p.6-70: the central band of the other side carries '
            '{0} of the L-direction steel: {1} mm²/m in the strip against '
            '{2} mm²/m spread evenly.',
            [
              sym('${(f.bandShareL * 100).toStringAsFixed(0)}%'),
              sym(
                (f.bandSteelLMm2 / math.max(f.sizeLM, 1e-9)).toStringAsFixed(0),
              ),
              sym(f.asL.toStringAsFixed(0)),
            ],
          ),
        ),
      BarScheduleRow(
        mark: '${f.code}-D',
        role: 'dowels',
        diameterMm: c.columnBarMm,
        cutMm: dowelMm,
        count: f.dowelCount,
        shape: ScheduleShape.straight,
        rule:
            'the engine\'s own dowel count and length: the thickness less the cover and two '
            'bar diameters, plus the compression development length into the column '
            '(${dowelEmbedMm.toStringAsFixed(0)} mm at φ${c.columnBarMm.toStringAsFixed(0)}, '
            'where 12 d gave 192). The 640 is the floor 4-2-5-1-ج sets on printed '
            '4-51, 40 φ, not a development length worked out for this bar',
      ),
    ],
    notes: [
      trf(
        'Punching: {0} governs, {1} N/mm² against 4-46-a {2} and 4-46-b {3}.',
        [
          sym(f.punchGovernedBy),
          sym(f.punchQcupNmm2.toStringAsFixed(3)),
          sym(f.punchQaNmm2.toStringAsFixed(3)),
          sym(f.punchQbNmm2.toStringAsFixed(3)),
        ],
      ),
      trf(
        '{0} mm, set by {1}; punching would have needed {2}, one-way shear {3} and '
        'flexure {4}.',
        [
          sym(f.thicknessMm.toStringAsFixed(0)),
          governs,
          sym(f.dPunching.toStringAsFixed(0)),
          sym(f.dShear.toStringAsFixed(0)),
          sym(f.dFlexure.toStringAsFixed(0)),
        ],
      ),
      minimumSteel
          ? trf(
              'The steel is the minimum, {0} mm² each way; bending asked for less.',
              [sym(f.asMinTotalMm2.toStringAsFixed(0))],
            )
          : trf(
              'The steel comes from bending: {0} mm² in B and {1} in L, against the minimum {2}.',
              [
                sym(f.asB.toStringAsFixed(0)),
                sym(f.asL.toStringAsFixed(0)),
                sym(f.asMinTotalMm2.toStringAsFixed(0)),
              ],
            ),
    ],
  );
}

/// A model with no footings in it: the page says so rather than printing a set
/// of numbers that belongs to no building.
ElementSchedule noFootingsInModelSchedule() => ElementSchedule(
  code: 'F—0',
  kind: 'Footing',
  basis: tr('per footing'),
  rows: [
    BarScheduleRow.uncounted(
      mark: 'F—01',
      role: 'all footing bars',
      gap: GapKind.notBuiltYet,
      cannotCount:
          'the model has no column locations for footings yet, so there is nothing to '
          'schedule',
    ),
  ],
);

/// The footings when the project has not given the design what it needs.
///
/// This is the row that replaced the `qAllow: 250` the schedule used to build a
/// config with. Base area is service load over the allowable, so a pad designed
/// on 250 kPa over a 150 kPa soil report is 40 % small in area and carries the
/// depth and the steel of that smaller pad. Nothing is counted here: the row
/// names the input the project is missing, in the words the screen uses, so a
/// reader is told where to enter it instead of being handed a plausible pad.
ElementSchedule footingsRefusedSchedule(
  FootingsConfig config, {
  String? reason,
}) {
  final missing = [
    if (config.qAllow == null) tr('the bearing capacity from the soil report'),
    if (config.fcu == null) tr('the concrete grade f_cu'),
    if (config.fy == null) tr('the steel grade f_y'),
    if (config.serviceRatio == null) tr('the dead-to-live load ratio'),
  ];
  return ElementSchedule(
    code: 'F—0',
    kind: 'Footing',
    gap: GapKind.noProjectInput,
    basis: tr('per footing'),
    rows: [
      BarScheduleRow.uncounted(
        mark: 'F—01',
        role: 'all footing bars',
        gap: GapKind.noProjectInput,
        cannotCount: trf(
          'Not entered: {0}. No footing is scheduled, because a footing is sized '
          'on a number the project does not hold: {1}. The bearing pressure '
          'comes from the soil report and the grades from the project, and '
          'both are entered on the footings screen. A pad printed on a value '
          'nobody entered is a pad for another building, so none is printed.',
          [
            sym(missing.join(' · ')),
            sym(reason ?? 'the design refuses without it'),
          ],
        ),
      ),
    ],
  );
}

/// A saved manual cap whose pile-cap module has not supplied both grades.
///
/// This row is distinct from model-generated pile caps, which use the model
/// and soil design path.
ElementSchedule noPileCapGradesSchedule({
  required double? fcu,
  required double? fy,
}) => ElementSchedule(
  code: 'PC-M',
  kind: 'Pile cap',
  gap: GapKind.noProjectInput,
  basis: tr('per cap'),
  rows: [
    BarScheduleRow.uncounted(
      mark: 'PC-M-01',
      role: 'all cap bars',
      gap: GapKind.noProjectInput,
      cannotCount: trf(
        'Not entered: {0}. No manual cap is scheduled: the capacity is q_cup ~ '
        'sqrt(fcu / gamma_c) and the steel is As ~ 1/fy, so a cap without its '
        'grades has no bars to count. Enter them on the pile cap screen.',
        [
          sym(
            [
              if (fcu == null) tr('the concrete grade f_cu'),
              if (fy == null) tr('the steel grade f_y'),
            ].join(' · '),
          ),
        ],
      ),
    ),
  ],
);

/// A project with no walls in it: the page says so rather than printing the
/// four demo walls as if they were his building. The demo rows exist so the
/// walls screen has something to open on; they are not a project's walls.
ElementSchedule noWallsInProjectSchedule() => ElementSchedule(
  code: 'W—0',
  kind: 'Wall',
  basis: tr('per wall'),
  rows: [
    BarScheduleRow.uncounted(
      mark: 'W—01',
      role: 'all wall bars',
      gap: GapKind.notBuiltYet,
      cannotCount: 'there are no walls in the project yet, so there is nothing to schedule',
    ),
  ],
);

// ---------------------------------------------------------------------------
// Pile cap
// ---------------------------------------------------------------------------

/// One cap: the bottom bars the engine counts, and the top mesh it sizes by
/// area but does not choose bars for.
ElementSchedule pileCapElementSchedule(
  PileCapInput i,
  PileCapResult r,
) => ElementSchedule(
  code: 'PC1',
  kind: 'Pile cap',
  gap: GapKind.sampleInput,
  basisKey: 'per cap, {0} × {1} × {2} m, {3} piles',
  basisArgs: [
    sym((i.b / 1000).toStringAsFixed(2)),
    sym((i.l / 1000).toStringAsFixed(2)),
    sym((i.t / 1000).toStringAsFixed(2)),
    sym('${i.pileCount}'),
  ],
  basis: trf('per cap, {0} × {1} × {2} m, {3} piles', [
    sym((i.b / 1000).toStringAsFixed(2)),
    sym((i.l / 1000).toStringAsFixed(2)),
    sym((i.t / 1000).toStringAsFixed(2)),
    sym('${i.pileCount}'),
  ]),
  rows: [
    BarScheduleRow(
      mark: 'PC1-B',
      role: 'bottom, across the cap',
      diameterMm: i.barDia,
      spacingMm: r.barSpacing,
      cutMm: i.b - 2 * i.coverMm,
      count: r.barCount,
      shape: ScheduleShape.straight,
      rule:
          'the engine\'s own bar count and spacing in one direction; the length is the cap face '
          'to face less the cover, with no anchorage added',
    ),
    BarScheduleRow.uncounted(
      mark: 'PC1-T',
      role: 'top mesh',
      gap: GapKind.noBarCall,
      cannotCount: trf(
        'the engine sizes the top mesh by area only, {0} mm²/m, and chooses no bar and no '
        'spacing for it, so there is no count here',
        [sym(r.asTop.toStringAsFixed(0))],
      ),
      cannotCountKey: 'the engine sizes the top mesh by area only, {0} mm²/m, and chooses '
          'no bar and no spacing for it, so there is no count here',
      cannotCountArgs: [sym(r.asTop.toStringAsFixed(0))],
    ),
  ],
  notes: [
    'This cap is the app\'s sample input, not a cap in the building. His file does carry a cap '
        'sheet, and the pile-cap screen reads its length, width, depth and pile count from C7, '
        'C8, C9 and C24; this schedule does not read those cells yet, so these bars are the '
        'engine\'s answer for the sample and do not pass for his cap.',
    'The cap\'s bottom bars are counted in one direction only: the engine sizes one '
        'direction, and a second direction would be a number this file invented.',
    trf(
      'Anchorage: the engine needs {0} mm and has {1} mm, so the bottom bars are straight.',
      [sym(r.ld.toStringAsFixed(0)), sym(r.ldAvailable.toStringAsFixed(0))],
    ),
    // The same check at the code's L_d: a cap bar lies under more than 300 mm of
    // concrete, so eta is 1.30 and the length grows by that factor.
    () {
      // Only reached for a cap whose design exists, and a design exists only
      // when the project gave both grades.
      final ldCode = developmentLengthMm(
        phiMm: i.barDia,
        fy: i.fy!,
        fcu: i.fcu!,
        surface: BarSurface.deformed,
        position: BarPosition.belowThreeHundredMm,
      );
      final short = ldCode - r.ldAvailable;
      return short > 0
          ? trf(
              'At the code L_d the same bar needs {0} mm at eta 1.30 and has {1}: short '
              '{2} mm, so it needs a hook the app has not detailed: REVIEW.',
              [
                sym(ldCode.toStringAsFixed(0)),
                sym(r.ldAvailable.toStringAsFixed(0)),
                sym(short.toStringAsFixed(0)),
              ],
            )
          : trf(
              'At the code L_d the same bar needs {0} mm at eta 1.30 and has {1}, so it '
              'clears it.',
              [
                sym(ldCode.toStringAsFixed(0)),
                sym(r.ldAvailable.toStringAsFixed(0)),
              ],
            );
    }(),
    trf(
      'Clear spacing {0} mm between the bottom bars; crack width {1} against {2}.',
      [
        sym(r.clearSpacing.toStringAsFixed(0)),
        sym(r.wk.toStringAsFixed(3)),
        sym(r.wMax.toStringAsFixed(2)),
      ],
    ),
  ],
);

// ---------------------------------------------------------------------------
// Identical elements
// ---------------------------------------------------------------------------

/// One schedule for elements that are the same element repeated.
///
/// Six panels of 5.00 x 6.00 at different positions are one bar shape and one
/// bar call: five detail sheets for the same bar is five times the steel fixer's
/// reading for no information, and a mark is meant to follow the shape and the
/// steel, not the position on the plan. The merged element keeps the first
/// code, multiplies every count by how many there are, and says how many and
/// which.
///
/// Two elements are the same when every row matches: same role, diameter,
/// spacing, shape and cut, and the same bar call once the code is taken off the
/// mark. A row that differs anywhere keeps the elements apart.
bool sameSchedule(ElementSchedule a, ElementSchedule b) {
  if (a.kind != b.kind || a.rows.length != b.rows.length) return false;
  for (var i = 0; i < a.rows.length; i++) {
    final x = a.rows[i];
    final y = b.rows[i];
    if (x.role != y.role ||
        x.diameterMm != y.diameterMm ||
        x.spacingMm != y.spacingMm ||
        x.shape != y.shape ||
        (x.cutMm - y.cutMm).abs() > 1e-6 ||
        x.count != y.count ||
        x.cannotCount != y.cannotCount) {
      return false;
    }
  }
  return true;
}

/// [group] is never empty. The first element's schedule is the shape; the counts
/// are multiplied by the size of the group.
ElementSchedule mergeIdentical(List<ElementSchedule> group) {
  final first = group.first;
  if (group.length == 1) return first;
  final codes = group.map((e) => e.code).join(', ');
  final n = group.length;
  return ElementSchedule(
    code: first.code,
    kind: first.kind,
    gap: first.gap,
    elements: first.elements * n,
    basis: trf('{0} identical, {1}', [sym('$n'), sym(first.basis)]),
    rows: [
      for (final r in first.rows)
        r.count == 0
            ? r
            : BarScheduleRow(
                mark: r.mark,
                role: r.role,
                diameterMm: r.diameterMm,
                spacingMm: r.spacingMm,
                shape: r.shape,
                cutMm: r.cutMm,
                count: r.count * n,
                rule: r.rule,
                gap: r.gap,
              ),
    ],
    notes: [
      trf(
        'This is one schedule for {0} elements that are the same element: {1}. Their marks differ '
        'because their positions do, not because the bar does, so the count below is the count for '
        'one of them multiplied by {0}',
        [sym('$n'), sym(codes)],
      ),
      ...first.notes,
    ],
  );
}

// ---------------------------------------------------------------------------
// Waste
// ---------------------------------------------------------------------------

/// His allowance, as a row of its own.
///
/// The sheet-based percentages are practice stated as practice, never a code
/// value. They are not applied to any element row - a factor folded into a cut
/// length is invisible, and a reader cannot tell whether a bar is long or the
/// number is inflated. The row states the allowance and what it would be, and
/// the elements stay as they are.
ElementSchedule wasteAllowanceSchedule(double steelKg) => ElementSchedule(
  code: 'WASTE',
  kind: 'Waste allowance',
  basis: tr('the waste allowance, as a row of its own'),
  rows: [
    BarScheduleRow.uncounted(
      mark: 'WASTE-S',
      role: 'steel',
      cannotCount: trf(
        'the steel waste allowance from the sheet\'s practice value, {0}% of the steel in '
        'these rows: {1} kg. It is not a code value and is not folded into any '
        'element row above',
        [
          sym(steelWastePercentFromSheet.toStringAsFixed(0)),
          sym((steelKg * steelWastePercentFromSheet / 100).toStringAsFixed(1)),
        ],
      ),
    ),
    BarScheduleRow.uncounted(
      mark: 'WASTE-C',
      role: 'concrete',
      cannotCount: trf(
        'the concrete waste allowance from the sheet\'s practice value, {0}%. It is not a '
        'code value. No row in this set carries a concrete volume, so there is nothing here for '
        'the percentage to act on',
        [sym(concreteWastePercentFromSheet.toStringAsFixed(0))],
      ),
    ),
  ],
  notes: const [
    'The percentages are practice, stated as practice, and they are shown rather than applied: '
        'no cut length above is inflated by them.',
  ],
);

// ---------------------------------------------------------------------------
// Elements the app cannot count yet
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// One-way slab panel
// ---------------------------------------------------------------------------

/// A one-way panel, scheduled the way the two-way one is: the engine's steel per
/// metre becomes a bar call through the app's own slab chooser, and the lengths
/// are his slab rules, the same cells the two-way schedule cites.
ElementSchedule oneWayPanelSchedule(
  PanelResult r, {
  required double shortSpan,
  required double longSpan,
  String code = '',
  required double fcu,
}) {
  final id = code;
  final prefix = id.isEmpty ? '' : '$id-';
  final shortMm = shortSpan * 1000;
  final longMm = longSpan * 1000;
  final rows = <BarScheduleRow>[];

  // This tree's chooser answers with the bar or with the refusal and its
  // numbers: a panel it cannot bar has no diameter to read, and a row that read
  // one anyway would be a bar nobody chose.
  final bottom = chooseBar(r.asPos);
  final bottomLine = bottom.line;
  if (bottomLine == null) {
    rows.add(
      BarScheduleRow.uncounted(
        mark: '${prefix}B1',
        role: 'bottom, the span direction',
        cannotCount:
            'the slab chooser refuses this panel: it asks '
            '${r.asPos.toStringAsFixed(0)} mm2/m and the largest bar at the '
            'closest spacing provides ${bottom.maxProvidedMm2.toStringAsFixed(0)}',
      ),
    );
  } else {
    final ldBottom = anchorageLengthMm(barMm: bottomLine.diameter, fcu: fcu);
    final embed = 0.75 * ldBottom;
    rows.add(
      BarScheduleRow(
        mark: '${prefix}B1',
        role: 'bottom, the span direction',
        diameterMm: bottomLine.diameter,
        spacingMm: bottomLine.spacingMm,
        cutMm: shortMm + 2 * embed,
        count: (longMm / bottomLine.spacingMm).floor() + 1,
        shape: ScheduleShape.hookedBoth,
        rule:
            'the engine\'s sagging steel turned into bars by the app\'s slab chooser; '
            'span + 2 x 0.75 Ld, hooked (Bars!I46)',
      ),
    );
  }

  if (r.asNeg > 0) {
    final top = chooseBar(r.asNeg);
    final topLine = top.line;
    if (topLine == null) {
      rows.add(
        BarScheduleRow.uncounted(
          mark: '${prefix}T1',
          role: 'top, over the supports',
          cannotCount:
              'the slab chooser refuses this panel: it asks '
              '${r.asNeg.toStringAsFixed(0)} mm2/m and the largest bar at the '
              'closest spacing provides ${top.maxProvidedMm2.toStringAsFixed(0)}',
        ),
      );
    } else {
      rows.add(
        BarScheduleRow(
          mark: '${prefix}T1',
          role: 'top, over the supports',
          diameterMm: topLine.diameter,
          spacingMm: topLine.spacingMm,
          cutMm: shortMm / 4 + 150,
          count: 2 * ((longMm / topLine.spacingMm).floor() + 1),
          shape: ScheduleShape.hookedOne,
          rule:
              'the engine\'s hogging steel; span/4 + 0.15 m past the support axis, two strips '
              '(Bars!I42)',
        ),
      );
    }
  } else {
    rows.add(
      BarScheduleRow.uncounted(
        mark: '${prefix}T1',
        role: 'top, over the supports',
        cannotCount:
            'the one-way engine gives no hogging steel for this panel, so there is no top '
            'bar call to schedule',
      ),
    );
  }

  return ElementSchedule(
    code: id.isEmpty ? 'S' : id,
    kind: 'Slab',
    basis: trf('per panel, {0} × {1} m', [
      sym(shortSpan.toStringAsFixed(2)),
      sym(longSpan.toStringAsFixed(2)),
    ]),
    rows: rows,
    notes: const [
      'The distribution steel across the span direction is not in the engine, so it is not '
          'scheduled here: a count for it would be a rule the app does not have.',
    ],
  );
}

// ---------------------------------------------------------------------------
// Combined footing
// ---------------------------------------------------------------------------

/// The combined footing, from its own engine: the bottom bars and the top bars
/// are counted there, and the transverse steel is sized by area with no bar call.
///
/// [fromCells] is set when the input was read out of his own file, and names the
/// cells it came from. It is null when no file is open, and then the element is
/// the engine's default footing and says SAMPLE INPUT: the two must never look
/// alike, because only one of them is his.
ElementSchedule combinedFootingElementSchedule(
  CombinedFootingDesign d, {
  String? fromCells,
}) {
  final i = d.i;
  final cut = d.lengthMm - 2 * i.coverMm;
  return ElementSchedule(
    code: 'CF1',
    kind: 'Combined footing',
    gap: fromCells == null ? GapKind.sampleInput : null,
    basisKey: 'per footing, {0} × {1} × {2} m',
    basisArgs: [
      sym((i.widthMm / 1000).toStringAsFixed(2)),
      sym((d.lengthMm / 1000).toStringAsFixed(2)),
      sym((i.thicknessMm / 1000).toStringAsFixed(2)),
    ],
    basis: trf('per footing, {0} × {1} × {2} m', [
      sym((i.widthMm / 1000).toStringAsFixed(2)),
      sym((d.lengthMm / 1000).toStringAsFixed(2)),
      sym((i.thicknessMm / 1000).toStringAsFixed(2)),
    ]),
    rows: [
      d.barsLongitudinal > 0 && d.barSpacingMm > 0
          ? BarScheduleRow(
              mark: 'CF1-B',
              role: 'bottom, along the length',
              diameterMm: i.bottomBarMm,
              // The pitch the drawing lays these bars at: the count is the
              // design, and the gap is what is left between half a diameter
              // inside each cover. The engine's own barSpacingMm divides the
              // width less the covers by the gaps, which puts the outermost
              // bars' centres on the cover line - half a diameter outside where
              // the drawing puts them - so the table and the sheet printed two
              // pitches for one mat.
              spacingMm: d.barsLongitudinal <= 1
                  ? 0.0
                  : (i.widthMm - 2 * i.coverMm - i.bottomBarMm) /
                        (d.barsLongitudinal - 1),
              cutMm: cut,
              count: d.barsLongitudinal,
              shape: ScheduleShape.straight,
              rule:
                  'the engine\'s own bar count and spacing; the length is the footing length '
                  'less the cover, with no anchorage added',
            )
          : BarScheduleRow.uncounted(
              mark: 'CF1-B',
              role: 'bottom, along the length',
              cannotCount:
                  'the engine produced no bottom bar count for this footing, so there is '
                  'no layout to schedule',
            ),
      d.barsTop > 0 && d.barSpacingTopMm > 0
          ? BarScheduleRow(
              mark: 'CF1-T',
              role: 'top, along the length',
              diameterMm: i.topBarMm,
              spacingMm: d.barSpacingTopMm,
              cutMm: cut,
              count: d.barsTop,
              shape: ScheduleShape.straight,
              rule:
                  'the engine\'s own top bar count and spacing, designed from the top face; the '
                  'length is the footing length less the cover',
            )
          : BarScheduleRow.uncounted(
              mark: 'CF1-T',
              role: 'top, along the length',
              cannotCount:
                  'the engine produced no top bar count for this footing, so there is no '
                  'layout to schedule',
            ),
      // The sheet states a transverse call, so the table has to state the same
      // one: the engine gives the area per metre and the shared helper turns it
      // into a bar and a spacing, rounding down so it never provides less than
      // the design asked. A row that said "no bar call" beside a sheet that
      // printed one is the table and the drawing disagreeing.
      if (d.asTransverseAdoptedPerM > 0 && i.bottomBarMm > 0)
        BarScheduleRow(
          mark: 'CF1-R',
          role: 'transverse',
          diameterMm: i.bottomBarMm,
          spacingMm: spacingFor(
            d.asTransverseAdoptedPerM,
            i.bottomBarMm,
            capMm: 300,
            grid: BarGrid.setout25,
          ),
          cutMm: i.widthMm - 2 * i.coverMm,
          count:
              (d.lengthMm /
                          spacingFor(
                            d.asTransverseAdoptedPerM,
                            i.bottomBarMm,
                            capMm: 300,
                            grid: BarGrid.setout25,
                          ))
                      .floor() +
                  1,
          shape: ScheduleShape.straight,
          rule:
              'the engine\'s transverse area, '
              '${d.asTransverseAdoptedPerM.toStringAsFixed(0)} mm2/m, set out by the shared '
              'helper on the 25 mm grid and capped at 300; the length is the footing width '
              'less the cover',
        )
      else
        BarScheduleRow.uncounted(
          mark: 'CF1-R',
          role: 'transverse',
          gap: GapKind.noBarCall,
          cannotCount: trf(
            'the engine sizes the transverse steel by area only, {0} mm²/m, and chooses no bar '
            'and no spacing, so there is no count here',
            [sym(d.asTransverseAdoptedPerM.toStringAsFixed(0))],
          ),
        ),
    ],
    notes: [
      'This is the app\'s default combined-footing input, not a footing in the building. His '
          'file carries a combined-footing sheet, and the footing screen reads its stored cells '
          'from C7 to C45; this schedule does not read them yet, so these bars are the engine\'s '
          'answer for the default and do not pass for his footing.',
    ],
  );
}

// ---------------------------------------------------------------------------
// Wall
// ---------------------------------------------------------------------------

/// One wall. The engine gives the steel each face; it chooses no diameter and no
/// spacing, so the row says that instead of printing a bar call the engine never
/// made.
ElementSchedule wallElementSchedule(
  WallDesign w, {
  required double? fcu,
  required double? fy,
}) {
  // The wall's vertical bars lap at the casting joints, and that lap is the
  // column splice of 4-2-5-4-1 item c at the project's grades. Null when a
  // grade is not entered: the row stays and says so.
  double? lapOf(double dia) => columnSpliceMm(dia, fcu: fcu, fy: fy);
  final i = w.input;
  final id = i.id.isEmpty ? 'W' : i.id;
  final lengthMm = i.length ?? 0;
  final heightMm = i.height ?? 0;
  final vDia = w.barDiaMm, vSp = w.barSpacingMm;
  final hDia = w.horizontalBarDiaMm, hSp = w.horizontalBarSpacingMm;
  // Public fields are not promoted, so the tie and the end bars are read into
  // locals the rows can count from.
  final tDia = w.tieDiaMm, tSp = w.tieSpacingMm;
  final eDia = w.endBarDiaMm, eCount = w.endBarCountPerEnd;

  // The engine chooses the bars now (wall_bars.dart), so this schedule reads
  // its calls and never chooses one of its own: a table that picks its own bar
  // is a table the sheet can disagree with, and the sheet is the one a man
  // builds from.
  BarScheduleRow row({
    required String mark,
    required String role,
    required double? dia,
    required double? spacing,
    required double cutMm,
    required double runMm,
    required String what,
    required String note,
    double lapMm = 0,
  }) {
    if (dia == null || spacing == null || spacing <= 0 || runMm <= 0) {
      return BarScheduleRow.uncounted(
        mark: mark,
        role: role,
        gap: GapKind.noBarCall,
        cannotCount: note,
      );
    }
    // The bars the sheet draws, counted by the sheet's own rule: the first bar
    // a cover and half a diameter in, the last the same distance from the far
    // end. ceil(run/spacing)+1 counted one bar more than the drawing holds on
    // the S-12 plate (35 against 33), and the cut length was the run itself
    // with no cover taken off it.
    final perFace = wallBarCount(
      lengthMm: runMm,
      coverMm: w.coverMm,
      diaMm: dia,
      spacingMm: spacing,
    );
    return BarScheduleRow(
      mark: mark,
      role: role,
      diameterMm: dia,
      spacingMm: spacing,
      cutMm: cutMm + lapMm,
      count: 2 * perFace,
      shape: ScheduleShape.straight,
      rule: trf(
        'the wall engine\'s own call: phi {0} at {1} mm, {2} bars a face over '
        'the {3} m {4}, both faces; {5}',
        [
          sym(dia.toStringAsFixed(0)),
          sym(spacing.toStringAsFixed(0)),
          sym('$perFace'),
          sym((runMm / 1000).toStringAsFixed(2)),
          what,
          note,
        ],
      ),
    );
  }

  return ElementSchedule(
    code: id,
    kind: 'Wall',
    basisKey: 'per wall, {0} mm thick, {1} m long, {2} m high',
    basisArgs: [
      sym((i.t ?? 0).toStringAsFixed(0)),
      sym((lengthMm / 1000).toStringAsFixed(2)),
      sym((heightMm / 1000).toStringAsFixed(2)),
    ],
    basis: trf('per wall, {0} mm thick, {1} m long, {2} m high', [
      sym((i.t ?? 0).toStringAsFixed(0)),
      sym((lengthMm / 1000).toStringAsFixed(2)),
      sym((heightMm / 1000).toStringAsFixed(2)),
    ]),
    rows: [
      row(
        mark: '$id-V',
        role: 'vertical, each face',
        dia: vDia,
        spacing: vSp,
        cutMm: heightMm - 2 * w.coverMm,
        // A wall on a typical floor is cast in lifts - no structural wall goes
        // up from foundation to roof in one pour - so its vertical bar carries a
        // splice at the casting joint: 1.3 L_d, item c on printed 4-58. A sheet
        // that says TYPICAL FLOOR and cuts the bar at the storey height less the
        // covers is a sheet the bar is cut wrong from.
        lapMm: vDia == null ? 0 : 2 * (lapOf(vDia) ?? 0),
        runMm: lengthMm,
        what: 'length',
        note: vDia == null
            ? 'the engine placed no vertical bar; the wall sheet carries the '
                'reason and its numbers'
            : lapOf(vDia) == null
            ? 'the splice is not computed: the concrete and the steel grade are '
                'not entered, and 1.3 L_d is read from both'
            : 'the engine\'s own call against the '
                '${w.asPerFace == null ? 'area' : '${w.asPerFace!.toStringAsFixed(0)} mm2'} '
                'it requires a face; two laps a bar at the casting joints, '
                '1.3 L_d = ${lapOf(vDia)!.toStringAsFixed(0)} mm a lap '
                '(4-2-5-4-1 item c, printed 4-58), and the joint level is the '
                'site\'s',
      ),
      // 6-8-3-3-3: the concentrated bars at the ends, as the wall holds them.
      // They are a bundle at each end, not a spacing, so the row is built here
      // rather than through the spacing counter - a bundle printed at a spacing
      // would be counted as a curtain.
      if (eDia != null && (eCount ?? 0) > 0)
        BarScheduleRow(
          mark: '$id-E',
          // The row counts the bars of the wall, both ends together: the label
          // said "each end" beside a doubled count, and a count beside the
          // wrong end is a number a reader has to re-derive.
          role: 'concentrated, both ends',
          diameterMm: eDia,
          spacingMm: 0,
          cutMm: heightMm - 2 * w.coverMm + (lapOf(eDia) ?? 0),
          count: 2 * eCount!,
          shape: ScheduleShape.straight,
          rule: trf(
            '{0} phi {1} at each of the two ends, {2} bars in all, a splice '
            '1.3 L_d = {3} mm at the casting joints; 6-8-3-3-3 items a to c, '
            'printed p.6-91, and the ties of item d per 6-8-2-3-2',
            [
              sym('$eCount'),
              sym(eDia.toStringAsFixed(0)),
              sym('${2 * eCount}'),
              sym((lapOf(eDia) ?? 0).toStringAsFixed(0)),
            ],
          ),
        ),
      // 6-8-3-3-2 (ج): the ties, once the vertical steel is over 1 %.
      if (tDia != null && tSp != null)
        BarScheduleRow(
          mark: '$id-T',
          role: 'ties, both faces',
          diameterMm: tDia,
          spacingMm: tSp,
          cutMm: 2 * (i.t ?? 0) + 4 * w.coverMm,
          count: 2 * ((heightMm / tSp).floor() + 1),
          shape: ScheduleShape.closedLink,
          rule: trf(
            'phi {0} closed ties at {1} mm both ways, {2} up the {3} m height, '
            'both faces: 8 mm or 0.25 d_b whichever is larger, four points a '
            'square metre - 6-8-3-3-2 item c, printed p.6-91',
            [
              sym(tDia.toStringAsFixed(0)),
              sym(tSp.toStringAsFixed(0)),
              sym('${(heightMm / tSp).floor() + 1}'),
              sym((heightMm / 1000).toStringAsFixed(2)),
            ],
          ),
        ),
      row(
        mark: '$id-H',
        role: 'horizontal, each face',
        dia: hDia,
        spacing: hSp,
        cutMm: lengthMm - 2 * w.coverMm,
        runMm: heightMm,
        what: 'height',
        note: hDia == null
            ? 'the engine placed no horizontal bar; the wall sheet carries the '
                'reason and its numbers'
            : 'the engine\'s own call against the horizontal area it requires',
      ),
    ],
  );
}

/// An element the app does not design yet, named so its absence is on the page
/// and not in a reader's assumption. [sheetTab] is where his workbook designs
/// it: naming it is what tells a reader the gap is the app's, not a feature the
/// product never had.
ElementSchedule notDesignedElementSchedule(
  String kind,
  String code, {
  required String note,
  GapKind gap = GapKind.notBuiltYet,
}) => ElementSchedule(
  code: code,
  kind: kind,
  gap: gap,
  basis: tr('per element'),
  rows: [
    BarScheduleRow.uncounted(
      mark: '$code-1',
      role: 'all bars',
      gap: gap,
      cannotCount: note,
    ),
  ],
);

/// The stair the app holds, designed and detailed, ready for the schedule.
///
/// The stair is its own module: it takes the room it has to live in and the
/// flight's materials, solves the space, designs each flight and details the
/// worst one. This is that one call, so the schedule reads the same numbers the
/// stair's own screens and drawings read.
/// What the project says the stair's landing sits on.
///
/// The project holds it, the screen writes it, and there is no default: a
/// project that has not answered comes back as [LandingSupport.notStated] and
/// the stair is refused by name. The reading lives here once so the schedule
/// and the single-stair call cannot disagree about the same project.
LandingSupport landingSupportOf(Project project) {
  final Object? v = project.modules['stair']?['landingSupport'];
  if (v is! String) return LandingSupport.notStated;
  for (final LandingSupport s in LandingSupport.values) {
    if (s.name == v) return s;
  }
  return LandingSupport.notStated;
}

StairDetail? stairDetailForSchedule({
  required Project project,
  required double fcu,
  required double fy,
  /// The room the stair has: the bay the plan marks, as
  /// [stairSpaceInputFor] reads it. Null is the module's default opening,
  /// which is the room of no building - a caller that has a model passes the
  /// bay, or the drawing it gets is a stair for another room.
  StairSpaceInput? spaceInput,
}) {
  // This tree's stair space is solved from the opening it has to live in, and
  // the floor-to-floor comes from the project. There is no floor height to pass
  // here any more: the space input carries the room and the project carries the
  // storey.
  // No bay, no stair. Null used to be the module's default 3.60 m opening, and
  // that default was not a value for a field: it was an element invented from
  // nothing. A building whose plan marks no bay was detailed a stair, counted
  // 682.70 kg of steel for it and printed a crack width of 0.000 mm, while the
  // results page said "no stair is on the plan" three rows above the crack.
  if (spaceInput == null) return null;
  final space = spaceInput;
  // The cover is the project's, raised by the code: the stair is a slab-shaped
  // member inside the building and reads the slab field. No cover typed, no
  // stair - the caller says so instead of detailing one on the app's default.
  final double? cover = stairCoverMmFor(project);
  if (cover == null) return null;
  final base = StairInput(
    fcu: fcu,
    fy: fy,
    coverMm: cover,
    // The exposure class, جدول ٤-١١, as the axis the stair's crack row reads.
    // Left out, the stair refused its crack check for a section the project had
    // chosen - a refusal that names the user for a field nobody had dropped.
    exposureSection: projectExposureSection(project),
    landingSupport: landingSupportOf(project),
  );
  return StairDetailer.detail(
    spaceInput: space,
    base: base,
    space: StairSpaceSolver.solve(space, project: project),
  );
}

/// The stair's element for this building: the model's storey height, the app's
/// own concrete, and the cover module's slab cover, all in one call so the rows
/// and the notes that describe them cannot be built from different numbers.
/// The stair's element for this building.
///
/// The grade is passed in, not defaulted. It used to default to 30/400 while
/// the beams and columns of the same BBS were designed on the project's own
/// grade, so one set counted two concretes and its own note admitted it («no
/// fcu is read from the project file yet»). The caller now hands it the same
/// values it hands the beams.
/// The stair's schedule for this building, or null when the plan marks no bay
/// for it.
///
/// Null is no stair: the bay is the reference, and the stair module alone is
/// inputs, not an element. The room used to default to the module's 3.60 m
/// opening, so a building with no stair in its plan got a schedule of bars for
/// a stair it does not have.
ElementSchedule? stairScheduleForBuilding({
  required Project project,
  required double fcu,
  required double fy,
  StairSpaceInput? spaceInput,
}) {
  if (spaceInput == null) return null;
  final space = spaceInput;
  final double? cover = slabCoverMmFor(project);
  if (cover == null) {
    return ElementSchedule(
      code: 'ST1',
      kind: 'Stair',
      gap: GapKind.notBuiltYet,
      basis: trf('per stair, {0} m floor to floor', [
        sym(((StairSpaceSolver.solve(space, project: project).storeyHeightMm ?? 0) / 1000)
            .toStringAsFixed(2)),
      ]),
      rows: [
        BarScheduleRow.uncounted(
          mark: 'ST1-1',
          role: 'all bars',
          gap: GapKind.notBuiltYet,
          cannotCount: trf(
            'the stair cannot be counted because this project has not typed a slab cover: the cover is the number the stair is detailed to, and Table 4-13 raises a typed number, it does not replace one nobody entered',
            const [],
          ),
        ),
      ],
      notes: const [],
    );
  }
  final base = StairInput(
    fcu: fcu,
    fy: fy,
    coverMm: cover,
    // The exposure class, جدول ٤-١١, as the axis the stair's crack row reads.
    // Left out, the stair refused its crack check for a section the project had
    // chosen - a refusal that names the user for a field nobody had dropped.
    exposureSection: projectExposureSection(project),
    landingSupport: landingSupportOf(project),
  );
  final solved = StairSpaceSolver.solve(space, project: project);
  // The stair is the one element whose design starts with whether it fits the
  // room it has. When the space refuses it there are no flights to design, and
  // the schedule says which input refused it instead of printing bars for a
  // stair the drawing cannot hold.
  if (!solved.fits) {
    return ElementSchedule(
      code: 'ST1',
      kind: 'Stair',
      gap: GapKind.notBuiltYet,
      basis: trf('per stair, {0} m floor to floor', [
        sym(((solved.storeyHeightMm ?? 0) / 1000).toStringAsFixed(2)),
      ]),
      rows: [
        BarScheduleRow.uncounted(
          mark: 'ST1-1',
          role: 'all bars',
          gap: GapKind.notBuiltYet,
          cannotCount: trf(
            'the stair has no design to count because its space refuses it: {0}. The floor to floor is this building\'s own {1} m; the opening is the stair module\'s own {2} m, and no stair opening is read from the project yet, so the missing input is the opening, not the steel',
            [
              sym(solved.verdict),
              sym(((solved.storeyHeightMm ?? 0) / 1000).toStringAsFixed(2)),
              sym((space.openingLengthMm / 1000).toStringAsFixed(2)),
            ],
          ),
        ),
      ],
      notes: [
        trf(
          'The cover this stair is built to is {0} mm: raised to Table 4-13 p.4-72 in the walls-and-solid-slabs column for exposure section {1} of Table 4-11, and never below the fire cover at {2} hours. It is measured to the outside of the links.',
          [
            sym(cover.toStringAsFixed(0)),
            sym('${projectExposureSection(project)?.number ?? 0}'),
            sym(CoverInputs.firePeriodHours.toStringAsFixed(0)),
          ],
        ),
        trf(
          'fcu {0} and fy {1} are this project\'s grades, the same two the beams and columns of this set are designed on.',
          [sym(fcu.toStringAsFixed(0)), sym(fy.toStringAsFixed(0))],
        ),
      ],
    );
  }
  final d = StairDetailer.detail(spaceInput: space, base: base, space: solved);
  // A stair the space fits but the inputs refuse is the same kind of answer as
  // one the space refuses: no bars, and the reason said in the schedule rather
  // than an empty list of rows that reads as "no steel in this stair". The
  // landing's support is the first thing that arrives this way, and a bill that
  // counted a stair designed on a support nobody declared would be counting
  // another building.
  if (d.refused) {
    return ElementSchedule(
      code: 'ST1',
      kind: 'Stair',
      gap: GapKind.notBuiltYet,
      basis: trf('per stair, {0} m floor to floor', [
        sym(((solved.storeyHeightMm ?? 0) / 1000).toStringAsFixed(2)),
      ]),
      rows: [
        BarScheduleRow.uncounted(
          mark: 'ST1-1',
          role: 'all bars',
          gap: GapKind.notBuiltYet,
          cannotCount: sym(d.refusal!),
        ),
      ],
      notes: const [],
    );
  }
  return stairElementSchedule(d, space: space, base: base);
}

/// The cover the slab-shaped members of this building are built to, mm: the
/// project's typed slab cover raised to جدول (٤-١٣) ص.٤-٧٢ in the
/// walls-and-solid-slabs column, by the same function the slab design reads, so
/// the printed cover and the designed cover cannot differ.
///
/// Null when the project has not typed a cover. What stood here was
/// `const CoverInputs()` - the app's own default object, exposure class
/// carbonation, durability unset - and it printed 25 mm with a note saying fire
/// governed. On a project whose section 2 asks for more, that is a cover the
/// site builds to and the design never chose.
double? slabCoverMmFor(Project project) =>
    slab_panel.slabCoverMm(ProjectInputs(project: project));

/// The cover a stair is detailed to: the greatest of what the project typed,
/// the fire row for its period, and the environment row for the condition it
/// chose.
///
/// It is read from the exposure class, not from a slab. A stair is a member
/// with a fire rating and an environment of its own; asking it to wait for a
/// slab to exist made the page refuse on a project whose cover the tables
/// could answer - and a stair stands in a building that may have no slab
/// entered at all.
///
/// Null only when nothing states a cover: no typed value, no fire period, no
/// condition. A table that does not apply is absent, not a zero.
({double? mm, String table}) stairCoverFor(Project project) {
  final num? typed = project.value<num>('cover', 'slab');
  final double fire = designFireMm(ProjectInputs(project: project), 'slab');
  final String prestressed =
      project.value<String>('cover', 'prestressed') ?? 'no';
  final double durability =
      projectDurabilityCondition(project)?.coverMm(
        prestressed: prestressed == 'yes' || prestressed == 'true',
      ) ??
      0;
  final double floor = fire > durability ? fire : durability;
  final double typedMm = typed?.toDouble() ?? 0;
  final DurabilityCondition? condition = projectDurabilityCondition(project);
  // The table the governing number came from, as the print numbers it. The
  // environment row and the fire row are different pages: a card that cites
  // the fire table for a number the environment set sends the reader to a page
  // where that number does not appear.
  final String table = durability >= fire && durability > 0 && condition != null
      ? '(${condition.exposure.table}) p.${condition.exposure.page}'
      : (fire > 0 ? '2-25' : '');
  // Nothing states a cover in the project's own cover module. The page has
  // drawn a stair here since before this rule existed, and the drawing is not
  // this change's to take away: the number the master used is kept as the
  // floor, and the tables only ever raise it.
  if (typed == null && floor <= 0) {
    return (mm: slabCoverMmFor(project), table: '');
  }
  return (mm: typedMm > floor ? typedMm : floor, table: table);
}

/// The cover a stair is detailed to, without the table it came from.
double? stairCoverMmFor(Project project) => stairCoverFor(project).mm;

/// The stair, in the same six columns as every other element: the marks the
/// stair engine returns, each with its own cut length and count, and the checks
/// that failed printed as notes rather than dropped.
ElementSchedule stairElementSchedule(
  StairDetail d, {
  StairSpaceInput space = const StairSpaceInput(),
  required StairInput base,
  String code = 'ST1',
}) {
  final rows = <BarScheduleRow>[
    for (final m in d.marks)
      BarScheduleRow(
        mark: '$code-${m.mark}',
        role: m.role,
        position: m.position,
        diameterMm: m.diameterMm,
        spacingMm: m.spacingMm,
        cutMm: m.cutLengthMm,
        count: m.count,
        shape: switch (m.shape) {
          'crank' => ScheduleShape.cranked,
          _ => ScheduleShape.straight,
        },
        rule: trf("the stair engine's own mark: {0}", [m.source]),
      ),
  ];
  final failing = d.checks.where((c) => !c.passes).toList();
  return ElementSchedule(
    code: code,
    kind: 'Stair',
    basis: trf(
      'per stair, {0} flights, {1} m floor to floor, {2} mm riser and {3} mm going',
      [
        sym('${d.flights.length}'),
        sym(((d.space.storeyHeightMm ?? 0) / 1000).toStringAsFixed(2)),
        sym(base.riserMm.toStringAsFixed(0)),
        sym(base.goingMm.toStringAsFixed(0)),
      ],
    ),
    basisKey:
        'per stair, {0} flights, {1} m floor to floor, {2} mm riser and {3} mm going',
    basisArgs: [
      sym('${d.flights.length}'),
      sym(((d.space.storeyHeightMm ?? 0) / 1000).toStringAsFixed(2)),
      sym(base.riserMm.toStringAsFixed(0)),
      sym(base.goingMm.toStringAsFixed(0)),
    ],
    rows: rows,
    notes: [
      // The cover is the project's number raised by the code, so the line
      // names the two clauses that set it and not a phrase about defaults: a
      // section stated means جدول (٤-١٣) was read, and no section means it was
      // not, which is a different sentence.
      if (base.exposureSection != null)
        trf(
          'The cover this stair is built to is {0} mm: raised to Table 4-13 p.4-72 in the walls-and-solid-slabs column for exposure section {1} of Table 4-11, and never below the fire cover at {2} hours. It is measured to the outside of the links.',
          [
            sym(d.coverMm.toStringAsFixed(0)),
            sym('${base.exposureSection!.number}'),
            sym(CoverInputs.firePeriodHours.toStringAsFixed(0)),
          ],
        )
      else
        trf(
          'The cover this stair is built to is {0} mm, and no exposure section of Table 4-11 is stated for this project: Table 4-13 was not read, and the number is the greater of what was typed and the fire cover at {1} hours. It is measured to the outside of the links.',
          [
            sym(d.coverMm.toStringAsFixed(0)),
            sym(CoverInputs.firePeriodHours.toStringAsFixed(0)),
          ],
        ),
      trf(
        'fcu {0} and fy {1} are this project\'s grades: the same two the beams, columns and slabs of this set are designed on, not a stair default.',
        [sym(base.fcu!.toStringAsFixed(0)), sym(base.fy!.toStringAsFixed(0))],
      ),
      trf(
        'The stair is the app\'s own stair input: {0} m floor to floor, a {1} m opening, {2} mm riser and {3} mm going, fcu {4} and fy {5}, phi {6} at {7} mm cover. It is not read from the project file yet, so these are the module\'s own numbers and not a stair typed from this building.',
        [
          sym(((d.space.storeyHeightMm ?? 0) / 1000).toStringAsFixed(2)),
          sym((space.openingLengthMm / 1000).toStringAsFixed(2)),
          sym(base.riserMm.toStringAsFixed(0)),
          sym(base.goingMm.toStringAsFixed(0)),
          sym(base.fcu!.toStringAsFixed(0)),
          sym(base.fy!.toStringAsFixed(0)),
          sym(d.barDiaMm.toStringAsFixed(0)),
          sym(d.coverMm.toStringAsFixed(0)),
        ],
      ),
      for (final c in failing)
        trf('REVIEW: {0} - {1}', [sym(c.name), sym(c.detail)]),
      for (final n in d.notes)
        trf("the stair engine's own note: {0}", [sym(n)]),
    ],
  );
}

// ---------------------------------------------------------------------------
// The call a drawing writes
// ---------------------------------------------------------------------------

/// The bars of one element as a drawing writes them: the count and the
/// diameter of each group, and the links' diameter and spacing.
///
/// It is read off the schedule's own rows, never computed a second time. A
/// drawing that works out its own call and a table that works out another is
/// two answers to one question, and the site cuts to whichever it read first.
class DrawnCalls {
  const DrawnCalls({
    required this.bottomLabel,
    required this.topLabel,
    required this.linkLabel,
    required this.bottomCount,
    required this.topCount,
    required this.bottomDiaMm,
    required this.topDiaMm,
    required this.linkDiaMm,
    required this.linkSpacingMm,
    required this.linkRowScheduled,
  });

  final String bottomLabel, topLabel, linkLabel;
  final int bottomCount, topCount;
  final double bottomDiaMm, topDiaMm, linkDiaMm;

  /// The links' spacing, or null when the element has no links row that
  /// counted.
  ///
  /// It was a `double` fed by `links?.spacingMm ?? 0`, and zero is a spacing a
  /// reader believes: nothing in the drawing said the row was missing rather
  /// than drawn at nought. A call that carries no links says so, and the only
  /// way to say it is to keep the absence absent.
  final double? linkSpacingMm;

  /// Whether the schedule has a links row for this element at all, whether or
  /// not that row could be counted.
  ///
  /// Two different things arrive here as an absent number, and a reader who is
  /// told only "not counted" cannot tell whether to look for a missing row or
  /// for a missing input on a row that exists. They get a sentence each.
  final bool linkRowScheduled;

  /// What the drawing writes for the links' spacing: the number, or the
  /// sentence that says which of the two absences this is. Never a nought
  /// standing in for a row that does not exist.
  String get linkSpacingText {
    if (linkSpacingMm != null) return linkSpacingMm!.toStringAsFixed(0);
    return linkRowScheduled
        ? 'LINKS IN THE SCHEDULE, NOT COUNTED'
        : 'NO LINKS IN THE SCHEDULE';
  }
}

/// The call for a beam element, from its own rows. A row that carries no number
/// prints as NOT BUILT YET rather than as an empty label.
DrawnCalls drawnBeamCalls(ElementSchedule e) {
  BarScheduleRow? find(String suffix) {
    for (final r in e.rows) {
      if (r.mark.endsWith(suffix)) return r;
    }
    return null;
  }

  final bottom = find('-B1');
  final top = find('-T1');
  final links = find('-S1');
  String label(BarScheduleRow? r) => r == null
      ? 'NOT SCHEDULED'
      : (r.counted
            ? '${r.count}Ø${r.diameterMm.toStringAsFixed(0)}'
            : 'NOT BUILT YET');
  return DrawnCalls(
    bottomLabel: label(bottom),
    topLabel: label(top),
    linkLabel: links == null
        ? 'NOT SCHEDULED'
        : (links.counted
              ? 'Ø${links.diameterMm.toStringAsFixed(0)}@${links.spacingMm.toStringAsFixed(0)}'
              : 'NOT BUILT YET'),
    bottomCount: bottom?.count ?? 0,
    topCount: top?.count ?? 0,
    bottomDiaMm: bottom?.diameterMm ?? 0,
    topDiaMm: top?.diameterMm ?? 0,
    linkDiaMm: links?.diameterMm ?? 0,
    linkSpacingMm: links == null || !links.counted ? null : links.spacingMm,
    linkRowScheduled: links != null,
  );
}

/// The same for a column group: the main bars of one column and its links.
DrawnCalls drawnColumnCalls(ElementSchedule e) {
  BarScheduleRow? find(String suffix) {
    for (final r in e.rows) {
      if (r.mark.endsWith(suffix)) return r;
    }
    return null;
  }

  final main = find('-M');
  final links = find('-S');
  String label(BarScheduleRow? r) => r == null
      ? 'NOT SCHEDULED'
      : (r.counted
            ? '${r.count}Ø${r.diameterMm.toStringAsFixed(0)}'
            : 'NOT BUILT YET');
  return DrawnCalls(
    bottomLabel: label(main),
    topLabel: '',
    linkLabel: links == null
        ? 'NOT SCHEDULED'
        : (links.counted
              ? 'Ø${links.diameterMm.toStringAsFixed(0)}'
              : 'NOT BUILT YET'),
    bottomCount: main?.count ?? 0,
    topCount: 0,
    bottomDiaMm: main?.diameterMm ?? 0,
    topDiaMm: 0,
    linkDiaMm: links?.diameterMm ?? 0,
    linkSpacingMm: links == null || !links.counted ? null : links.spacingMm,
    linkRowScheduled: links != null,
  );
}

/// The rows a call stands in, and the reason a larger diameter was used when
/// the sheet's own could not be laid out. Printed on the row, so the sheet says
/// what it did instead of leaving a number to be discovered.
String _layoutNote(BeamBarLayout l) {
  final rows = l.rows == 1
      ? 'one row of ${l.perRow}'
      : '${l.rows} rows of ${l.perRow}';
  // Which limb of 7-3-3-1 set the requirement, and on what. The clause asks for
  // the greater of the bar's diameter and 1.5 times the nominal maximum
  // aggregate; a project that states no aggregate is checked on the diameter
  // alone, and the row says that instead of naming an aggregate the project
  // never entered.
  final against = l.nominalMaxAggMm > 0
      ? 'the ${l.requiredClearMm.toStringAsFixed(0)} mm cl. 7-3-3-1 asks for at a '
            '${l.nominalMaxAggMm.toStringAsFixed(0)} mm aggregate'
      : 'the ${l.requiredClearMm.toStringAsFixed(0)} mm cl. 7-3-3-1 asks for at '
            'this bar, the project stating no aggregate size, so the 1.5 D limb '
            'is not applied';
  final at =
      'the ${l.stirrupMm.toStringAsFixed(0)} mm link leaves room for $rows, '
      '${l.actualClearMm.toStringAsFixed(0)} mm clear in the fullest row against $against';
  return l.escalated == null ? '$at.' : '$at. ${l.escalated}.';
}
