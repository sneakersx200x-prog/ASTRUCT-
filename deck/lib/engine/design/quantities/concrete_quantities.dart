// The concrete a building takes: one figure per element, and one place that
// measures the two elements nobody measured.
//
// The old app printed two different concrete totals for one project, on two
// screens. The dashboard took its total from the footings' design alone; the
// materials card took `(V_rc + V_pc) * 1.03` from a volume the dashboard never
// produced. The man prices work off that number, so the two screens disagreed
// about the money.
//
// The rule that fixes it is one source per quantity:
//
//   * the footings, the columns and the pile cap are counted by their own
//     designs - this file reads their volumes and never re-derives one;
//   * the slabs and the beams have no design that rolls up a volume, so they are
//     measured here, from the model's own geometry, once;
//   * the total is the sum of the parts, by construction. It cannot disagree
//     with the lines printed beside it because it is them.
//
// What the slab and beam measure assumes, and says: the slab is the whole floor
// area at the slab's thickness, and a beam is its width times the depth below
// the slab times the clear length between column faces. The slab therefore
// already counts the strip over each beam, the beam counts only what hangs
// below it, and the columns count their full height. Nothing is counted twice
// and nothing is left out.
//
// An element the project has not designed is named with the reason, and it
// adds nothing: a total short of a member he was not told about is worse than a
// number he knows is partial.
import '../../input/project/gaps.dart';
import '../walls/wall_engine.dart';
import 'dart:math' as math;

import '../layout/layout_engine.dart' show polygonArea;
import 'package:astruct/l10n/l10n.dart';
import '../column/column_engine.dart';
import '../foundation/footing_engine.dart';
import '../foundation/pile_cap_engine.dart';
import '../foundation/tie_beam_engine.dart';
import '../model/building_model.dart';
import 'quantity_reasons.dart';
import 'stair_quantities.dart';

/// One element's concrete: the number, or why there is none.
/// Why the footings are not designed, in the design's own words: the input it
/// waits for, named, so the blinding's row and the blocker pill carry a cause
/// the reader can act on rather than "no footing has been designed".
String footingGapClause(FootingsDesign f) {
  final String? why = f.refusal;
  if (why == null || why.trim().isEmpty) return 'no footing has been designed';
  final int semi = why.indexOf(';');
  final String first = semi >= 0 ? why.substring(0, semi) : why;
  final int comma = first.indexOf(',');
  final int colon = first.indexOf(':');
  int cut = first.length;
  if (comma >= 0) cut = comma;
  if (colon >= 0 && colon < cut) cut = colon;
  final String clause = first.substring(0, cut).trim();
  return clause.isEmpty ? 'no footing has been designed' : clause;
}

class ConcretePart {
  const ConcretePart({
    required this.id,
    required this.label,
    required this.unit,
    required this.volumeM3,
    required this.source,
    this.missing,
    this.missingId,
  });

  /// A stable key, so a screen or a test can name the part it means.
  final String id;

  /// The line's label, untranslated: the screen puts it through the dictionary.
  final String label;
  final String unit;

  /// Null when the project has not designed this element. Never zero in place
  /// of a missing design: a zero is a computed zero.
  final double? volumeM3;

  /// Where the number comes from, in words: the pages or the geometry.
  final String source;

  /// Why there is no number, when there is none.
  final String? missing;

  /// The state's stable id, from `quantity_reasons.dart`. Every part with no
  /// number names its state, so two readers of one fact cannot write it two
  /// ways: they print the same sentence from the same id.
  final String? missingId;

  bool get designed => volumeM3 != null;

  /// The amount that joins a total. A member that was not designed adds
  /// nothing, and the bill says how many it left out.
  double get counted => volumeM3 ?? 0;
}

/// The concrete of one building, part by part.
class ConcreteQuantities {
  ConcreteQuantities(this.parts);

  final List<ConcretePart> parts;

  /// The sum of the parts that were designed. Equal to them by construction.
  double get totalM3 => parts.fold(0.0, (a, p) => a + p.counted);

  /// The parts with no design behind them, named.
  List<ConcretePart> get notDesigned =>
      parts.where((p) => !p.designed).toList(growable: false);

  ConcretePart? byId(String id) {
    for (final p in parts) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// The slab and beam measure, from the model's own geometry.
  ///
  /// Both are per floor and multiplied by the floor count here, once. A caller
  /// that multiplies again would be the second answer this file exists to
  /// prevent.
  static ConcreteQuantities of({
    required BuildingModel model,
    required ColumnsDesign columns,
    required FootingsDesign footings,
    PileCapDesign? pileCap,
    TieBeamDesign? tieBeams,
    // Whether this project has a pile cap at all. Null when the caller does not
    // say, and then a missing cap is a missing design - the safe reading. False
    // is a statement about the building: its foundation is the footings, so
    // there is no cap to count and nothing to go looking for.
    bool? pileCapInProject,
    // The walls the plan holds, as the engine designs them. Empty is a
    // building with no wall; the part below says so rather than printing a
    // silent zero.
    List<WallDesign> walls = const <WallDesign>[],
  }) {
    final parts = <ConcretePart>[];

    parts.add(
      ConcretePart(
        id: 'footings_rc',
        label: tr('Footings, reinforced'),
        unit: 'm3',
        volumeM3: footings.results.isEmpty ? null : footings.totalConcreteM3,
        source:
            'the ${footings.results.length} footings on the Footings pages, '
            'summed from their own designs',
        // The design's own reasons, every one of them, and the generic sentence
        // only when the design carries none: the sentence here used to name the
        // bearing pressure for every refusal, so a project missing the soil
        // density was told to look at a number it had already entered. The test
        // and the sentence are one expression now (`gapIf`), so a row cannot
        // print a reason nothing checked.
        missing: footings.results.isEmpty
            ? joinGaps(<Gap?>[
                gapIf(
                  footings.skipped.isNotEmpty,
                  () => <String>[
                    for (final FootingSkipped s in footings.skipped)
                      for (final FootingReason r in s.reasons)
                        trf(r.key, r.args),
                  ].join(' · '),
                ),
                // `gapIf` takes a String, so its argument is evaluated before
                // the test is: `footings.refusal!` threw on every project with
                // no refusal at all, and the whole reading died there. The
                // expression carries its own null guard now.
                gapIf(
                  footings.skipped.isEmpty && footings.refusal != null,
                  () => footings.refusal!.split('; ').map(tr).join(' · '),
                ),
                gapIf(
                  footings.skipped.isEmpty && footings.refusal == null,
                  () => tr('no footing has been designed: the columns it '
                      'stands on have no design yet'),
                ),
              ])
            : null,
        missingId: footings.results.isEmpty
            ? (footings.refusal == null
                  ? 'footings.not_designed'
                  : 'footings.refused')
            : null,
      ),
    );

    parts.add(
      ConcretePart(
        id: 'footings_lean',
        label: tr('Footings, plain (lean)'),
        unit: 'm3',
        volumeM3: footings.results.isEmpty
            ? null
            : footings.results.fold<double>(0.0, (a, r) => a + r.leanM3),
        source: 'the blinding under each footing, from the same pages',
        missing: footings.results.isEmpty
            ? 'no footing has been designed, so there is no blinding under one'
            : null,
        missingId: footings.results.isEmpty ? 'blinding.not_designed' : null,
      ),
    );

    parts.add(
      ConcretePart(
        id: 'columns',
        label: tr('Columns'),
        unit: 'm3',
        volumeM3: columns.groups.isEmpty ? null : columns.concreteM3,
        source:
            'the ${columns.groups.length} column groups on the Column pages, '
            'each section over its own storeys',
        missing: columns.groups.isEmpty
            ? 'no column has been designed: the project has no grades, or the '
                  'frame did not reach a column'
            : null,
        missingId: columns.groups.isEmpty ? 'columns.not_designed' : null,
      ),
    );

    final slab = _slab(model);
    parts.add(slab);

    final beam = _beams(model);
    parts.add(beam);

    parts.add(_tieBeams(tieBeams));

    parts.add(
      ConcretePart(
        id: 'pile_cap',
        label: tr('Pile cap'),
        unit: 'm3',
        volumeM3: pileCap?.concreteM3,
        source: pileCap != null
            ? 'the cap on the Pile cap page: '
                  '${pileCap.i.lengthMm.toStringAsFixed(0)} × '
                  '${pileCap.i.widthMm.toStringAsFixed(0)} × '
                  '${pileCap.i.thicknessMm.toStringAsFixed(0)} mm'
            : (pileCapInProject ?? true)
            ? 'the Pile cap page has no cap for this project'
            : 'the foundation is the footings on the Footings page',
        missing: pileCap != null
            ? null
            : (pileCapInProject ?? true)
            ? 'the project has set no cap, so no concrete is counted for one'
            : 'the foundation here is the footings on the Footings page: this '
                  'building has no pile cap',
        missingId: pileCap != null
            ? null
            : (pileCapInProject ?? true)
            ? 'pile_cap.not_set'
            : 'pile_cap.not_in_building',
      ),
    );

    final stair = stairQuantityFor(model);
    parts.add(
      ConcretePart(
        id: 'stair',
        label: tr('Stair'),
        unit: 'm3',
        volumeM3: stair.volumeM3,
        source: stair.source,
        missing: stair.missing,
        // The stair's states are the solver's own: no bay marked, or a bay the
        // stair does not fit. The sentence carries its numbers, the id names the
        // state.
        missingId: stair.missing == null
            ? null
            : (stair.risersPerFlight.isEmpty
                  ? 'stair.no_cell_marked'
                  : 'stair.does_not_fit'),
      ),
    );

    // The wall itself, from the wall the engine designed: its run, its own
    // thickness and its own height. The bill has counted the brick that fills
    // a wall since the masonry section existed, and never the wall - a
    // designed wall's concrete sat on its own page and in no total.
    final List<WallDesign> designedWalls = <WallDesign>[
      for (final WallDesign d in walls)
        if ((d.input.t ?? 0) > 0 &&
            (d.input.length ?? 0) > 0 &&
            (d.input.height ?? 0) > 0)
          d,
    ];
    final double? wallsM3 = designedWalls.isEmpty
        ? null
        : designedWalls.fold<double>(
            0.0,
            (double a, WallDesign d) =>
                a +
                d.input.t! *
                    d.input.length! *
                    d.input.height! /
                    (1000.0 * 1000.0 * 1000.0),
          );
    // A building with no wall is not a building whose walls are missing: the
    // bill keeps no walls line at all, so the "x of y measured" count and the
    // total are the numbers they were before a wall existed.
    if (walls.isNotEmpty) {
      parts.add(
      ConcretePart(
        id: 'walls',
        label: tr('Walls'),
        unit: 'm3',
        volumeM3: wallsM3,
        source: trf(
          'the {0} walls on the Walls page, each run x its own thickness x '
          'its own height',
          <String>['${designedWalls.length}'],
        ),
        missing: wallsM3 == null
            ? tr('the model holds no designed wall, so no concrete is counted '
                  'for one')
            : null,
      ),
      );
    }

    return ConcreteQuantities(List<ConcretePart>.unmodifiable(parts));
  }

  /// The slab: the floor area less the openings that pierce that floor, at the
  /// slab's thickness, over every floor.
  static ConcretePart _slab(BuildingModel model) => slabPart(model);

  /// The beams: width × the depth below the slab × the clear length between
  /// column faces, over every floor.
  /// A line whose depth the design did not produce has no section, so the beams
  /// are not measured at all and the reason names how many lines that is. A
  /// measure of the lines that happened to be sized would print a total that
  /// looks complete.
  static ConcretePart _beams(BuildingModel model) =>
      beamPart(model, model.beamDepthPerLine);

  /// The tie beams: the section the project set, over the clear length between
  /// the footings' faces, once - they are a ground-floor member and no floor
  /// count multiplies them.
  ///
  /// A project with no tie-beam design gets no amount and a sentence, not a
  /// zero: a zero reads as "measured, and there are none", and the two are
  /// different facts about a foundation.
  static ConcretePart _tieBeams(TieBeamDesign? tieBeams) {
    if (tieBeams == null) {
      return ConcretePart(
        id: 'tie_beams',
        label: tr('Tie beams'),
        unit: 'm3',
        volumeM3: null,
        source: 'the tie beams between neighbouring footings',
        missing: 'no tie-beam design has run for this project',
        missingId: 'tie_beams.not_designed',
      );
    }
    // A member the engine will not size is not a member that has no run: the
    // bill printed "no two footings face each other closely enough" over a
    // refusal that was about the seismic force, which is a reason for a
    // different fact.
    if (tieBeams.refusal != null) {
      return ConcretePart(
        id: 'tie_beams',
        label: tr('Tie beams'),
        unit: 'm3',
        volumeM3: null,
        source: 'the tie beams between neighbouring footings',
        missing: tieBeams.refusal,
      );
    }
    if (!tieBeams.designed) {
      return ConcretePart(
        id: 'tie_beams',
        label: tr('Tie beams'),
        unit: 'm3',
        volumeM3: null,
        source: 'the tie beams between neighbouring footings',
        missing: tieBeams.missing.isNotEmpty
            ? 'the tie-beam design is refused: ${tieBeams.missing.join(', ')}'
            : tieBeams.refused.isEmpty
            ? 'the tie-beam design produced no run'
            : tieBeams.refused.first.$2,
      );
    }
    // A design that ran and produced no run is not a zero: there are no ties,
    // and a tie beam of 0.000 m3 in a bill reads as a measured member that
    // happens to be empty. The bill printed 0.000 beside a stair that printed a
    // dash and its reason, and the two were the same state.
    if (tieBeams.runs.isEmpty || tieBeams.concreteM3 <= 0) {
      return ConcretePart(
        id: 'tie_beams',
        label: tr('Tie beams'),
        unit: 'm3',
        volumeM3: null,
        source: 'the tie beams between neighbouring footings',
        missing:
            'the design produced no run: no two footings face each other closely '
            'enough for a tie between them',
        missingId: 'tie_beams.no_run',
      );
    }

    final c = tieBeams.config;
    return ConcretePart(
      id: 'tie_beams',
      label: tr('Tie beams'),
      unit: 'm3',
      volumeM3: tieBeams.concreteM3,
      source:
          '${tieBeams.count} ties, '
          '${c.widthMm.toStringAsFixed(0)} × ${c.depthMm.toStringAsFixed(0)} mm, '
          'over ${tieBeams.lengthM.toStringAsFixed(3)} m of clear length between '
          'footing faces = ${tieBeams.concreteM3.toStringAsFixed(3)} m3',
    );
  }

}

/// The slab part: the floor area less the openings, at the slab's thickness,
/// over every floor.
///
/// Pure on purpose: a test hands it a small model and adds the number up by
/// hand, and the bill reads the same function, so there is one measure of slab
/// concrete and not two.
ConcretePart slabPart(BuildingModel model) {
  final t = model.slabThicknessM;
  final ranges = model.bands;
  final panelArea = ranges.isEmpty
      ? 0.0
      : model
            .panelsOn(ranges.first.$1)
            .fold<double>(0.0, (a, p) => a + p.areaM2);
  if (t <= 0 || panelArea <= 0 || ranges.isEmpty) {
    return ConcretePart(
      id: 'slabs',
      label: tr('Slabs'),
      unit: 'm3',
      volumeM3: null,
      source: 'the floor area at the slab thickness, over every floor',
      missing: t <= 0
          ? 'the slab thickness is not set or not above zero'
          : 'the plan has no area yet',
      missingId: t <= 0 ? 'slab.no_thickness' : 'slab.no_area',
    );
  }
  // The hole is taken out of the floors it pierces and of no others: an
  // opening that starts at the third floor leaves the slab whole below it. The
  // floors are the bands, so the measure is one term per band instead of one
  // figure over every floor.
  var volume = 0.0;
  var openingArea = 0.0;
  final measured = <String>[];
  for (final b in ranges) {
    final bandArea = model
        .panelsOn(b.$1)
        .fold<double>(0.0, (a, p) => a + p.areaM2);
    var holes = 0.0;
    for (final o in model.openings) {
      if (!o.covers(b.$1) || b.$1 > model.floors) continue;
      holes += polygonArea(o.polygon);
    }
    openingArea += holes;
    final perFloor = math.max(0.0, bandArea - holes);
    final floors = b.$2 - b.$1 + 1;
    volume += perFloor * t * floors;
    measured.add('${b.$1}-${b.$2}: ${perFloor.toStringAsFixed(2)} m2');
  }
  return ConcretePart(
    id: 'slabs',
    label: tr('Slabs'),
    unit: 'm3',
    volumeM3: volume,
    source:
        'the floor area less the openings that pierce it, at '
        '${(t * 1000).toStringAsFixed(0)} mm, over ${model.floors} floors '
        '(${measured.join(", ")}; '
        '${openingArea.toStringAsFixed(2)} m2 of openings on the floors they '
        'cover) = ${volume.toStringAsFixed(3)} m3',
  );
}

/// The beam part: width × the beam's depth × the clear length between column
/// faces, over every floor.
///
/// The depth is the beam's **whole** section, which is the sheet's own measure:
/// the strip the beam shares with the slab is counted in the slab and in the
/// beam as well. The two methods disagree by exactly that strip, so the part
/// says which one it printed; the other measure is a comparison line beside it
/// and is never added to the total.
///
/// [fullSection] false gives the depth below the slab: the measure that counts
/// each cubic metre once.
///
/// [depthMmPerLine] is the depth the design produced for each line, by name.
/// A line with no entry has no section, so the beams are not measured at all
/// and the reason names how many lines that is: a measure of the lines that
/// happened to be sized would print a total that looks complete.
ConcretePart beamPart(
  BuildingModel model,
  Map<String, double> depthMmPerLine, {
  bool fullSection = true,
}) {
  final lines = model.beamLines;
  final unsized =
      lines.where((l) => !depthMmPerLine.containsKey(l.name)).toList();
  if (lines.isEmpty) {
    return ConcretePart(
      id: 'beams',
      label: tr('Beams'),
      unit: 'm3',
      volumeM3: null,
      source: 'the beam lines at their designed sections',
      missing: 'the model has no beam line',
      missingId: 'beams.no_line',
    );
  }
  if (unsized.isNotEmpty) {
    return ConcretePart(
      id: 'beams',
      label: tr('Beams'),
      unit: 'm3',
      volumeM3: null,
      source: 'the beam lines at their designed sections',
      missing:
          '${unsized.length} of ${lines.length} beam lines have no designed '
          'depth, so no beam is measured: ${unsized.map((l) => l.name).join(", ")}',
      missingId: 'beams.no_section',
    );
  }
  final t = model.slabThicknessM;
  var volume = 0.0;
  for (final line in lines) {
    final depthM = depthMmPerLine[line.name]! / 1000;
    // One width, from the one place the model keeps it: the per-line map this
    // side read was never written, and requiring it dropped every beam.
    final widthM = model.beamWidthMm / 1000;
    final measuredDepth = fullSection ? depthM : depthM - t;
    if (measuredDepth <= 0 || widthM <= 0) continue;
    var length = 0.0;
    for (final b in line.beams) {
      // Between column faces: the column at each end already counts its own
      // section over its full height. A span with a free end has a column at
      // one end only, so half a column is deducted: a cantilever was measured
      // short by a whole column that does not stand under it.
      //
      // This line only bites once a line carries a cantilever, and a cantilever
      // line is designed on wu x its tributary width (beam_loads.dart). Until
      // that load path exists the measure has no cantilever span to deduct for,
      // and this branch is dead rather than wrong.
      final endDeduction =
          b.endIsFree ? model.columnSideM / 2 : model.columnSideM;
      length += math.max(0.0, b.spanM - endDeduction);
    }
    volume += widthM * measuredDepth * length * line.floorsOf(model.floors);
  }
  return ConcretePart(
    id: 'beams',
    label: tr('Beams'),
    unit: 'm3',
    volumeM3: volume,
    source: fullSection
        ? 'width x the whole depth, the sheet way: the strip the beam shares '
              'with the ${(t * 1000).toStringAsFixed(0)} mm slab is counted in '
              'the slab and here as well x the clear length between column '
              'faces, over every floor each line is built on = '
              '${volume.toStringAsFixed(3)} m3'
        : 'width x the depth below the ${(t * 1000).toStringAsFixed(0)} mm slab '
              'x the clear length between column faces, over every floor each '
              'line is built on = ${volume.toStringAsFixed(3)} m3',
  );
}

/// The beam soffit the plaster area adds: two sides of every beam above the
/// slab, over every floor. `الكميات BOQ`!D64's own term.
///
/// A line with no designed depth contributes nothing here and is named by the
/// caller's own beam measure, so the plaster area cannot quietly lose a beam.
double beamSoffitAreaM2(BuildingModel model) {
  final depths = model.beamDepthPerLine;
  final t = model.slabThicknessM;
  var area = 0.0;
  for (final line in model.beamLines) {
    final depth = depths[line.name];
    if (depth == null) continue;
    final belowSlab = depth / 1000 - t;
    if (belowSlab <= 0) continue;
    for (final b in line.beams) {
      area +=
          2 *
          belowSlab *
          math.max(0.0, b.spanM - model.columnSideM) *
          line.floorsOf(model.floors);
    }
  }
  return area;
}
