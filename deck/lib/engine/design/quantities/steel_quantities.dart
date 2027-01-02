// The steel a building takes: every bar at the length it is cut at, and the
// five things a bill has to show apart.
//
// The schedule prints bars as designed. A bar as built is longer than that:
// it is anchored into its support (cl 4-2-5-3-a, Ld + 0.30 d), it is spliced
// when the stock length cannot reach (cl 4-2-5-4-1, Ld or 1.3 Ld), it carries
// hooks and links, and the order is cut with a waste allowance on top. The old
// schedule said so in a note and left the numbers out, so its total was a
// design total printed where a quantity total was wanted.
//
// This file adds them, and it adds them from the designs' own numbers:
//
//   * main     - the bars the schedule chose, at the lengths it chose them at.
//                The beams' main bars come from `BarSchedule`; the columns'
//                from their own group, net of the lap; the footings' mesh and
//                the cap's mesh from their own designs.
//   * stirrups - the links, from the tie the beam and the column built. The
//                beam's tie used to be outside the schedule's total; it is a
//                field on the beam's design now and is read, not recounted.
//   * laps     - the storey splice of a column (inside the column's own steel
//                and split out here), and any splice a bar needs because the
//                stock length cannot reach it.
//   * anchorage- Ld + 0.30 d at each end that stops, for the beams' bars; the
//                footings' dowels, which are the column's anchorage and are
//                designed on the footing's own page.
//   * waste    - the sheet's allowance, at a written percentage, on the four
//                lines above it and on nothing else.
//
// One rule throughout: a number here is read from the design that produced it
// or computed from that design's own bar. Nothing is estimated, and where a
// number is absent the element is named rather than counted as zero.
import 'dart:math' as math;
import '../../input/materials/material_tables.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/engine/design/quantities/stair_quantities.dart';
import 'package:astruct/engine/design/quantities/concrete_quantities.dart';
import '../../input/tools/bar_schedule.dart'
    show barKgPerM, lapLengthM, stoppedBarExtensionM, BarScheduleRow,
        ElementSchedule;
import '../column/column_engine.dart';
import '../foundation/tie_beam_engine.dart';
import '../foundation/footing_engine.dart';
import '../walls/wall_engine.dart';
import '../schedule/bar_schedules.dart';
import '../foundation/pile_cap_engine.dart';
import '../model/building_model.dart';
import '../schedule/schedule_engine.dart';
import '../slab/slab_schedule.dart' show SlabBarRow;
import '../slab/slab_two_way.dart';

/// The thickness the sheet designs its slab at, mm: `Slabs!U24` = 134.529
/// rounded to the 10 mm above it. It is used for one thing - weighing the same
/// panels at the sheet's thickness so the bill can say how much of the
/// difference is the method and how much is the slab being thinner.
const double kSheetSlabThicknessMm = 140;

/// The five things a reinforcement bill shows apart.
enum SteelItem { main, stirrups, laps, anchorage, waste }

extension SteelItemWords on SteelItem {
  /// The label the bill prints. Already in the page's language.
  String get label => switch (this) {
    SteelItem.main => tr('Main steel'),
    SteelItem.stirrups => tr('Stirrups'),
    SteelItem.laps => tr('Laps'),
    SteelItem.anchorage => tr('Anchorage'),
    SteelItem.waste => tr('Waste'),
  };
}

/// One member's steel, item by item.
class SteelRow {
  const SteelRow({
    required this.element,
    required this.member,
    required this.section,
    required this.kg,
    this.notes = const <String>[],
  });

  /// The family the row belongs to: Beams, Columns, Footings, Pile cap.
  final String element;

  /// The member itself: the beam line, the column group, the footing.
  final String member;

  /// The section it was designed to, in words. A quantity row that does not
  /// name its section cannot be walked back to the drawing that made it.
  final String section;

  /// The weight of each item, kg. An item the member has none of is absent,
  /// which is not the same as zero.
  final Map<SteelItem, double> kg;

  /// What the row has to say about itself: a lap it does not carry, an
  /// anchorage counted on another page.
  final List<String> notes;

  double get totalKg =>
      kg.values.fold<double>(0.0, (a, v) => a + v);

  double kgOf(SteelItem item) => kg[item] ?? 0;
}

/// The same design weighed the way the workbook weighs it, beside the way the
/// bill weighs it.
///
/// The sheet's slab steel is an AREA formula, `Slabs!AU24`:
/// `((BH + BJ) + 0.4 * (BI + BK)) * 0.00785` - the bottom steel in both
/// directions plus 0.4 of the top - and the bill's is a CUT LENGTH: hooks and
/// 0.25 L + 0.15 m past each support. The two are different measures of one
/// panel, and a reader who compares a bill to his sheet has to be told which
/// one he is looking at. So both are printed, side by side, from the same
/// design, with the ratio between them.
class SheetMethodLine {
  const SheetMethodLine({
    required this.element,
    required this.executionKg,
    required this.sheetMethodKg,
    required this.note,
    this.executionAtSheetThicknessKg,
    this.sheetMethodAtSheetThicknessKg,
  });

  final String element;

  /// What the bill carries: the bars at their cut lengths.
  final double executionKg;

  /// The same design by the sheet's own formula, for the same panels.
  final double sheetMethodKg;

  /// What the two are measuring, and where the formula is written.
  final String note;

  /// The execution line over the sheet's line. 1.31 is "a third more steel than
  /// the sheet's formula says", and it is a ratio of two measures, not a
  /// factor applied to anything.
  double get ratio => sheetMethodKg <= 0 ? 0 : executionKg / sheetMethodKg;

  /// The difference, kg: what the two measures disagree by.
  double get differenceKg => executionKg - sheetMethodKg;

  /// The same panels at the sheet's own thickness, cut the bill's way: what the
  /// execution line would be if only the thickness followed the sheet. Null when
  /// the caller did not design the second set.
  ///
  /// It splits one number into the two that make it: [methodDifferenceKg] is
  /// what the length rule adds over the area formula at this thickness, and
  /// [thicknessDifferenceKg] is what the thinner slab costs in steel. A reader
  /// asking "why 3,196 kg" gets both halves instead of one lump.
  final double? executionAtSheetThicknessKg;

  /// The same formula at the sheet's own thickness: what the sheet's figure is
  /// on these panels. With it the whole difference against the sheet splits in
  /// two without a remainder.
  final double? sheetMethodAtSheetThicknessKg;

  /// The method's share: the length rule against the area formula, measured at
  /// the sheet's thickness so the thickness is not counted twice.
  double get methodDifferenceKg {
    final c = executionAtSheetThicknessKg;
    final d = sheetMethodAtSheetThicknessKg;
    if (c == null || d == null) return differenceKg;
    return c - d;
  }

  /// The thickness's share: what cutting the same panels at the sheet's
  /// thickness saves in steel.
  double? get thicknessDifferenceKg {
    final at = executionAtSheetThicknessKg;
    return at == null ? null : executionKg - at;
  }

  /// The whole difference against the sheet's own figure for this family, when
  /// both halves are known: the method's share plus the thickness's.
  double? get sheetDifferenceKg {
    final d = sheetMethodAtSheetThicknessKg;
    return d == null ? null : executionKg - d;
  }
}

/// A family this building has no design for, and why.
class SteelGap {
  const SteelGap(this.element, this.reason);

  /// 'Beams', 'Columns', 'Footings', 'Slabs' - the label a bill prints.
  final String element;

  /// The reason there is no amount, in words.
  final String reason;
}

/// The steel of one building, member by member and item by item.
class SteelQuantities {
  SteelQuantities(
    this.rows, {
    this.missing = const <SteelGap>[],
    this.sheetMethod = const <SheetMethodLine>[],
    this.wastePercent = steelWastePercentFromSheet,
  });

  final List<SteelRow> rows;

  /// The allowance applied to the four measured items, per cent.
  final double wastePercent;

  /// The families this building has no design for, named with the reason.
  final List<SteelGap> missing;

  /// The families the sheet's own formula can be recomputed for, weighed both
  /// ways. One entry today: the slabs.
  final List<SheetMethodLine> sheetMethod;

  /// The weight of one item over the whole building, kg.
  double kgOf(SteelItem item) =>
      rows.fold<double>(0.0, (a, r) => a + r.kgOf(item));

  /// Every item, in the order a bill prints them.
  Map<SteelItem, double> get byItem => <SteelItem, double>{
    for (final i in SteelItem.values) i: kgOf(i),
  };

  /// The four measured items before the allowance.
  double get measuredKg => rows.fold<double>(
    0.0,
    (a, r) =>
        a +
        r.kgOf(SteelItem.main) +
        r.kgOf(SteelItem.stirrups) +
        r.kgOf(SteelItem.laps) +
        r.kgOf(SteelItem.anchorage),
  );

  /// The whole bill: the measured items and the allowance.
  double get totalKg => measuredKg + kgOf(SteelItem.waste);

  double get totalTonnes => totalKg / 1000;


  /// The rows of one family.
  List<SteelRow> rowsOf(String element) =>
      rows.where((r) => r.element == element).toList(growable: false);

  /// The same rows added up by family instead of by item: what each element's
  /// own schedule comes to. The allowance is that family's share of the four
  /// measured items, so the families add up to the whole bill.
  List<SteelElementTotal> get byElement {
    final order = <String>[];
    final byFamily = <String, List<SteelRow>>{};
    for (final r in rows) {
      // The allowance is not a family: it is a share of each family's measured
      // items, and it is worked out per family below.
      if (r.element == 'Waste') continue;
      if (!byFamily.containsKey(r.element)) order.add(r.element);
      byFamily.putIfAbsent(r.element, () => <SteelRow>[]).add(r);
    }
    return <SteelElementTotal>[
      for (final element in order)
        () {
          final family = byFamily[element]!;
          double sum(SteelItem item) =>
              family.fold<double>(0.0, (a, r) => a + r.kgOf(item));
          final measured = sum(SteelItem.main) +
              sum(SteelItem.stirrups) +
              sum(SteelItem.laps) +
              sum(SteelItem.anchorage);
          return SteelElementTotal(
            element: element,
            mainKg: sum(SteelItem.main),
            stirrupsKg: sum(SteelItem.stirrups),
            lapsKg: sum(SteelItem.laps),
            anchorageKg: sum(SteelItem.anchorage),
            wasteKg: measured * wastePercent / 100,
          );
        }(),
    ];
  }

  /// The steel of one building, from the designs it has made.
  static SteelQuantities of({
    required BuildingModel model,
    required ColumnsDesign columns,
    required FootingsDesign footings,
    required BarSchedule schedule,
    PileCapDesign? pileCap,
    TieBeamDesign? tieBeams,
    required double fy,
    required int storeys,
    List<({String id, TwoWayDesign design})> panels =
        const <({String id, TwoWayDesign design})>[],
    double? executionAtSheetThicknessKg,
    double? sheetMethodAtSheetThicknessKg,
    // The walls the plan holds, designed: the bars the wall schedule cuts for
    // them. A wall's steel was on the wall's own page and in no total.
    List<WallDesign> walls = const <WallDesign>[],
    double? fcu,
  }) {
    final out = <SteelRow>[];

    // The walls, weighed from the schedule the walls page prints: a bar is its
    // section times its cut length, and steel is 7.85 g a cubic centimetre. A
    // wall's steel was on the wall's own page and in no total, so a document
    // an engineer orders from left out every kilogram of it.
    for (final WallDesign d in walls) {
      final ElementSchedule sch = wallElementSchedule(
        d,
        fcu: fcu ?? 0,
        fy: fy,
      );
      var kg = 0.0;
      for (final BarScheduleRow r in sch.rows) {
        kg +=
            r.count *
            (r.cutMm / 1000.0) *
            (math.pi * r.diameterMm * r.diameterMm / 4.0) *
            7.85e-3;
      }
      out.add(
        SteelRow(
          element: 'Walls',
          member: d.input.id,
          section:
              'the wall ${d.input.id}, '
              '${(d.input.t ?? 0).toStringAsFixed(0)} mm thick over '
              '${((d.input.length ?? 0) / 1000.0).toStringAsFixed(2)} m, '
              '${sch.rows.length} bar marks',
          kg: <SteelItem, double>{SteelItem.main: kg},
        ),
      );
    }
    final missing = <SteelGap>[];

    // --- beams -------------------------------------------------------------
    for (final row in schedule.rows) {
      // The schedule carries one storey of beams: the same bars are fixed on
      // every floor, so the row's own weight is multiplied by the storey count
      // here, once.
      final kg = <SteelItem, double>{SteelItem.main: row.steelKg * storeys};
      final notes = <String>[];

      var anchorage = 0.0;
      var laps = 0.0;
      final ldM = row.ldCodeMm / 1000;
      for (final g in row.bars) {
        if (g.count <= 0 || g.diameterMm <= 0) continue;
        final kgPerM = barKgPerM(g.diameterMm);
        final extension = stoppedBarExtensionM(ldM: ldM, dMm: g.diameterMm);
        // Only a bar that stops is anchored, and only at the end that stops. A
        // bar running through the support is developed by its continuity: the
        // span between centre lines already holds half a support at each end,
        // so adding Ld there counts the same length twice. The row's note has
        // always said 'each end that stops' and the number charged every end of
        // every group - 1,737 kg on the reference building against a rule the
        // sentence did not state.
        final int stoppingEnds = g.position.startsWith('extra') ? 2 : 0;
        anchorage +=
            g.count * stoppingEnds * extension * kgPerM * row.spanCount * storeys;
        // The bar as it is cut: its own length plus the anchorage at both ends.
        final cutM = g.lengthM + 2 * extension;
        if (cutM <= barStockLengthM) continue;
        // A bar longer than the stock is spliced. 1.3 Ld is the case where the
        // section holds less than twice what is required - the condition the
        // clause makes a longer lap - and it is stated on the line rather than
        // chosen quietly.
        final lapM = lapLengthM(
          tension: true,
          memberInAxialTension: false,
          ldTensionM: ldM,
          ldCompressionM: ldM,
          phiMm: g.diameterMm,
          // The tension lap does not read fy: the grade only enters the
          // compression branch of cl 4-2-5-4-1. It is passed so the two cannot
          // disagree if that branch is ever used here.
          fy: fy,
          moreThanHalfSpliced: true,
        );
        if (lapM == null) continue;
        final splices = (cutM / barStockLengthM).ceil() - 1;
        laps += g.count * splices * lapM * kgPerM * row.spanCount * storeys;
      }
      if (anchorage > 0) kg[SteelItem.anchorage] = anchorage;
      if (laps > 0) kg[SteelItem.laps] = laps;
      final stirrups = row.stirrupKg * row.spanCount * storeys;
      if (stirrups > 0) kg[SteelItem.stirrups] = stirrups;

      notes.add(
        'Ld ${row.ldCodeMm.toStringAsFixed(0)} mm + 0.30 d at each end that '
        'stops (cl 4-2-5-3-a); stock ${barStockLengthM.toStringAsFixed(0)} m, '
        'so ${laps > 0 ? "spliced at 1.3 Ld (cl 4-2-5-4-1)" : "no splice"}',
      );
      out.add(
        SteelRow(
          element: 'Beams',
          member: row.mark,
          section: row.section,
          kg: Map<SteelItem, double>.unmodifiable(kg),
          notes: List<String>.unmodifiable(notes),
        ),
      );
    }

    // --- slabs -------------------------------------------------------------
    // Two measures of one panel, and the bill carries the one the man checks
    // against: the sheet's area formula, `Slabs!AU24 = ((BH + BJ) + 0.4 *
    // (BI + BK)) * 0.00785`. The cut lengths the schedule prints - hooks, and
    // 0.25 L + 0.15 m past each support on the top bars - are weighed beside it
    // on [SheetMethodLine] and never join this total: a bill that used them
    // would disagree with the workbook the man compares it to, and both numbers
    // are printed so the gap is a method, not an error.
    final byPanel = <String, List<SlabMark>>{};
    for (final m in schedule.slabMarks) {
      byPanel.putIfAbsent(m.panel, () => <SlabMark>[]).add(m);
    }
    // The sheet's formula, panel by panel, from the panel's own areas.
    final sheetByPanel = <String, double>{};
    for (final p in panels) {
      final d = p.design;
      sheetByPanel[p.id] =
          (d.asPosShort +
              d.asPosLong +
              0.4 * (d.asNegShort + d.asNegLong)) *
          0.00785 *
          d.shortSpan *
          d.longSpan;
    }
    var slabExecutionKg = 0.0;
    for (final m in schedule.slabMarks) {
      slabExecutionKg += m.row.weightKg;
    }
    slabExecutionKg *= storeys;
    var slabSheetKg = 0.0;
    for (final p in panels) {
      slabSheetKg += sheetByPanel[p.id] ?? 0;
    }
    slabSheetKg *= storeys;
    for (final entry in byPanel.entries) {
      TwoWayDesign? design;
      for (final p in panels) {
        if (p.id == entry.key) {
          design = p.design;
          break;
        }
      }
      // The sheet's measure when the panel has been designed, and the marks'
      // own cut lengths only when it has not: a panel with no design has no
      // formula to read, and its bars are still what the schedule cut.
      final sheetKg = (sheetByPanel[entry.key] ?? 0) * storeys;
      final cutKg =
          entry.value.fold<double>(0.0, (a, m) => a + m.row.weightKg) * storeys;
      final kg = sheetKg > 0 ? sheetKg : cutKg;
      if (kg <= 0) continue;
      final longestCut = entry.value.fold<double>(0.0, (a, m) {
        final r = m.row;
        return r is SlabBarRow && r.cutMm > a ? r.cutMm : a;
      });
      out.add(
        SteelRow(
          element: 'Slabs',
          member: entry.key,
          section: design == null
              ? '—'
              : '${(design.thickness * 1000).toStringAsFixed(0)} mm',
          kg: Map<SteelItem, double>.unmodifiable(<SteelItem, double>{
            SteelItem.main: kg,
          }),
          notes: <String>[
            sheetKg > 0
                ? 'the sheet\'s area formula, Slabs!AU24: bottom steel in both '
                      'directions and 0.4 of the top, no hook, no lap'
                : 'bottom and top mesh in both directions, at the schedule\'s '
                      'own cut lengths (the sheet formula needs a designed panel)',
            'cut at the schedule\'s lengths the same panel is '
                '${cutKg.toStringAsFixed(1)} kg, printed beside this line as a '
                'method difference',
            'no splice: the longest cut is ${longestCut.toStringAsFixed(0)} mm, '
                'inside the ${barStockLengthM.toStringAsFixed(0)} m stock',
          ],
        ),
      );
    }

    // --- columns -----------------------------------------------------------
    for (final g in columns.groups) {
      final kg = <SteelItem, double>{
        SteelItem.main: g.mainNetKg,
        if (g.lapKg > 0) SteelItem.laps: g.lapKg,
        if (g.stirrupSteelKg > 0) SteelItem.stirrups: g.stirrupSteelKg,
      };
      out.add(
        SteelRow(
          element: 'Columns',
          member: g.code,
          section:
              '${g.bMm.toStringAsFixed(0)}×${g.hMm.toStringAsFixed(0)}',
          kg: Map<SteelItem, double>.unmodifiable(kg),
          notes: <String>[
            '${g.barCount} T${g.barDiaMm.toStringAsFixed(0)} over '
                '${g.groupHeightM.toStringAsFixed(2)} m, with a '
                '${_lapMmOf(g)} mm lap at the storey above',
            'its anchorage into the footing is the footing\'s dowels, counted '
                'on the footing\'s own row',
          ],
        ),
      );
    }

    // --- footings ----------------------------------------------------------
    for (final f in footings.results) {
      final kg = <SteelItem, double>{
        if (f.kgMesh > 0) SteelItem.main: f.kgMesh,
        if (f.kgDowels > 0) SteelItem.anchorage: f.kgDowels,
      };
      out.add(
        SteelRow(
          element: 'Footings',
          member: f.code,
          section:
              '${f.sizeBM.toStringAsFixed(2)}×${f.sizeLM.toStringAsFixed(2)}'
              '×${f.thicknessMm.toStringAsFixed(0)}',
          kg: Map<SteelItem, double>.unmodifiable(kg),
          notes: const <String>[
            'the mesh is one length each way: no splice',
            'the dowels are the column\'s anchorage, from the footing\'s design',
          ],
        ),
      );
    }

    // --- the pile cap ------------------------------------------------------
    if (pileCap != null) {
      final kg = <SteelItem, double>{
        if (pileCap.steelBottomKg + pileCap.steelTopKg > 0)
          SteelItem.main: pileCap.steelBottomKg + pileCap.steelTopKg,
      };
      out.add(
        SteelRow(
          element: 'Pile cap',
          member: 'Cap',
          section:
              '${pileCap.i.lengthMm.toStringAsFixed(0)}×'
              '${pileCap.i.widthMm.toStringAsFixed(0)}×'
              '${pileCap.i.thicknessMm.toStringAsFixed(0)}',
          kg: Map<SteelItem, double>.unmodifiable(kg),
          notes: const <String>['bottom and top mesh, from the cap\'s design'],
        ),
      );
    }

    // --- the tie beams -----------------------------------------------------
    // The family the sheet calls الجانبية: 622.50 kg in its own row. It is
    // designed on both faces by the tie-beam engine, and its steel is a line of
    // the bill like any other - a family the engine does not design is named,
    // never dropped.
    if (tieBeams != null && !tieBeams.designed) {
      // Refused, and said: the sheet prints 622.50 kg for this family, and a
      // family that disappears from the bill without a word reads as a building
      // with no ties.
      missing.add(
        SteelGap(
          'Tie beams',
          'the tie-beam design is refused: '
              '${[
                if (tieBeams.refusal != null) tieBeams.refusal!,
                ...tieBeams.missing,
                ...tieBeams.refused.map((r) => r.$2),
              ].join(', ')}',
        ),
      );
    }
    if (tieBeams != null && tieBeams.designed) {
      final kg = <SteelItem, double>{
        if (tieBeams.steelKg > 0) SteelItem.main: tieBeams.steelKg,
      };
      out.add(
        SteelRow(
          element: 'Tie beams',
          member: 'Ties',
          section:
              '${(tieBeams.config.widthMm).toStringAsFixed(0)}×'
              '${(tieBeams.config.depthMm).toStringAsFixed(0)}',
          kg: Map<SteelItem, double>.unmodifiable(kg),
          notes: <String>[
            'the bars and links of ${tieBeams.count} ties over '
                '${tieBeams.lengthM.toStringAsFixed(3)} m, designed on both '
                'faces; the sheet\'s own estimate at '
                '${tieBeams.config.sheetSteelRateKgM3.toStringAsFixed(0)} kg/m3 '
                'is ${tieBeams.sheetSteelKg.toStringAsFixed(1)} kg',
          ],
        ),
      );
    }

    if (schedule.rows.isEmpty) {
      missing.add(
        const SteelGap(
          'Beams',
          'no beam line has been designed, so the schedule has no rows',
        ),
      );
    }
    if (columns.groups.isEmpty) {
      missing.add(
        const SteelGap(
          'Columns',
          'no column has been designed, so no column steel is counted',
        ),
      );
    }
    if (footings.results.isEmpty) {
      missing.add(
        const SteelGap(
          'Footings',
          'no footing has been designed, so no footing steel is counted',
        ),
      );
    }
    if (schedule.slabMarks.isEmpty) {
      missing.add(
        const SteelGap(
          'Slabs',
          'no slab panel has been designed, so no slab steel is counted',
        ),
      );
    }

    // The same panels by the sheet's own weight expression, so the bill can
    // print both lines. Only the slabs have a formula to compare against: the
    // sheet's beam, column and footing lines are totals, not expressions, so
    // there is nothing to recompute for them and the bill says so.
    final sheetLines = <SheetMethodLine>[];
    if (slabSheetKg > 0 || slabExecutionKg > 0) {
      sheetLines.add(
        SheetMethodLine(
          element: 'Slabs',
          executionKg: slabExecutionKg,
          sheetMethodKg: slabSheetKg,
          executionAtSheetThicknessKg: executionAtSheetThicknessKg,
          sheetMethodAtSheetThicknessKg: sheetMethodAtSheetThicknessKg,
          note:
              'the execution line is cut lengths: 0.75 Ld hooked at each end of a '
              'bottom bar and 0.25 L + 0.15 m past each support on a top bar; the '
              'sheet line is Slabs!AU24, ((BH+BJ) + 0.4*(BI+BK)) * 0.00785, on the '
              'same panels and the same areas, with no hook and the top steel at '
              '0.4 of the span',
        ),
      );
    }

    // --- the stair -----------------------------------------------------------
    // The stair's own schedule, mark by mark, over one run per floor. Its bars
    // were designed all along and nothing weighed them, so the family was
    // absent from a bill that called the building complete.
    //
    // The sheet's five steel items - slabs, beams, columns, footings, tie beams
    // - carry no stair line, so its total does not hold one. The row says that
    // in words: a number that differs from his sheet without the reason beside
    // it is a number he has to go and check.
    final StairSteel stairSteel = stairSteelFor(model, fy: fy);
    if (stairSteel.kg != null) {
      for (final ({String mark, String role, double kg}) r in stairSteel.rows) {
        out.add(
          SteelRow(
            element: 'Stair',
            member: r.mark,
            section: r.role,
            kg: Map<SteelItem, double>.unmodifiable(<SteelItem, double>{
              SteelItem.main: r.kg * stairSteel.runs,
            }),
          ),
        );
      }
    } else {
      missing.add(
        SteelGap('Stair', stairSteel.missing ?? 'no stair steel is counted'),
      );
    }

    // The allowance is applied once, here, to the four measured items of every
    // row: a percentage added per row and again at the foot would be two
    // allowances for one order.
    final measured = out.fold<double>(
      0.0,
      (a, r) =>
          a +
          r.kgOf(SteelItem.main) +
          r.kgOf(SteelItem.stirrups) +
          r.kgOf(SteelItem.laps) +
          r.kgOf(SteelItem.anchorage),
    );
    if (measured > 0) {
      final waste = measured * steelWastePercentFromSheet / 100;
      out.add(
        SteelRow(
          element: 'Waste',
          member: 'Allowance',
          section: '—',
          kg: Map<SteelItem, double>.unmodifiable(<SteelItem, double>{
            SteelItem.waste: waste,
          }),
          notes: <String>[
            '${steelWastePercentFromSheet.toStringAsFixed(0)} % of the four '
                'measured items, Tables!C81',
          ],
        ),
      );
    }

    return SteelQuantities(
      List<SteelRow>.unmodifiable(out),
      missing: List<SteelGap>.unmodifiable(missing),
      sheetMethod: List<SheetMethodLine>.unmodifiable(sheetLines),
      wastePercent: steelWastePercentFromSheet,
    );
  }
}

/// One family's steel, item by item, from the rows that belong to it.
///
/// The bill prints five items over the whole building, which a man cannot match
/// against the bar schedules page by page. This is the same rows added up the
/// other way: one line per family, with the same items in it, so the beam
/// schedule's total can be found in the bill. The families add up to the five
/// items because they are the same rows, not a second measure of them.
class SteelElementTotal {
  const SteelElementTotal({
    required this.element,
    required this.mainKg,
    required this.stirrupsKg,
    required this.lapsKg,
    required this.anchorageKg,
    required this.wasteKg,
  });

  final String element;
  final double mainKg;
  final double stirrupsKg;
  final double lapsKg;
  final double anchorageKg;
  final double wasteKg;

  /// The four measured items of this family, before the allowance.
  double get measuredKg => mainKg + stirrupsKg + lapsKg + anchorageKg;

  double get totalKg => measuredKg + wasteKg;

  double kgOf(SteelItem item) => switch (item) {
    SteelItem.main => mainKg,
    SteelItem.stirrups => stirrupsKg,
    SteelItem.laps => lapsKg,
    SteelItem.anchorage => anchorageKg,
    SteelItem.waste => wasteKg,
  };
}

/// The storey lap this group's bar is cut at, mm, read back from the group's
/// own numbers: the lap weight it carries over the bars that carry it. The
/// engine computes the lap from phi and f_cu; this only prints it.
int _lapMmOf(ColumnGroupResult g) {
  final double kgPerM = g.barDiaMm * g.barDiaMm / 162.2;
  if (g.barCount <= 0 || kgPerM <= 0 || g.lapKg <= 0) return 0;
  return (g.lapKg / (g.barCount * kgPerM) * 1000).round();
}
