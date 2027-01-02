// The stair's concrete, from the stair the space allows.
//
// The stair used to be the one member the bill did not count. It is not a
// small one: on this building it is a flight over every floor, and the bill
// called the building complete without it.
//
// Nothing here invents a geometry. `stair_space.dart` already lays the stair
// out from the opening it has to live in and the floor-to-floor height, with
// every limit cited (Egyptian unified building law 119/2008, article 104, and
// 2R+T labelled as practice, never as a clause). This file takes that layout
// and measures the concrete in it:
//
//   the waist slab   the sloping length of each flight, over the width, at the
//                    waist
//   the steps        a triangle per going: half the going times the riser, over
//                    the width, once per going
//   the mid landing  the landing between the flights, at its own thickness
//
// The floor landing is the floor slab and the slab part already counts it, so
// it is not added here a second time.
//
// The one figure the layout does not carry is the waist. The stair's design
// owns that thickness and the design is not run on this path, so the waist here
// is the stair module's own input (150 mm) and the row says so. A thickness
// printed as if it were designed is the defect this whole port exists to
// remove.

import 'dart:math' as math;

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/l10n/l10n.dart';

/// What the stair holds, and where each figure came from.
class StairQuantity {
  const StairQuantity({
    required this.volumeM3,
    required this.runs,
    required this.risersPerFlight,
    required this.riserMm,
    required this.treadMm,
    required this.widthMm,
    required this.waistMm,
    required this.slopeDeg,
    required this.flightRunMm,
    required this.midLandingMm,
    required this.perRunM3,
    required this.source,
    required this.missing,
  });

  /// The concrete over every stair run, m3. Null when no stair could be laid
  /// out, with [missing] saying what stopped it.
  final double? volumeM3;

  /// How many stair runs the building has: one per floor, the top one reaching
  /// the roof. That count is this file's assumption and [source] says so.
  final int runs;

  final List<int> risersPerFlight;
  final double riserMm, treadMm, widthMm, waistMm, slopeDeg;
  final double flightRunMm, midLandingMm;

  /// One run, m3.
  final double perRunM3;

  /// Where every figure came from, in one sentence.
  final String source;

  /// What stopped the count, when nothing was counted.
  final String? missing;
}

/// The opening the stair is laid out in: the bay the plan marks, its longer
/// side along the flight. Null when no bay is marked.
StairSpaceInput? stairSpaceInputFor(BuildingModel model) {
  final bay = model.stairBayM;
  if (bay == null) return null;
  final (double x0, double y0, double x1, double y1) = bay;
  final lengthMm = (x1 - x0).abs() * 1000.0;
  final widthMm = (y1 - y0).abs() * 1000.0;
  return StairSpaceInput().copyWith(
    openingLengthMm: lengthMm >= widthMm ? lengthMm : widthMm,
    openingWidthMm: lengthMm >= widthMm ? widthMm : lengthMm,
  );
}

/// The stair's steel, from the stair the bay allows and the design of it.
///
/// The bars are the schedule's own rows - the design decides them, and the
/// anchorage and laps in a row are the row's own cut lengths. Nothing is
/// estimated here: a stair the space refuses, a project with no grade, or a
/// row the schedule could not count all end in a reason, never in a number.
class StairSteel {
  const StairSteel({
    required this.kg,
    required this.runs,
    required this.perRunKg,
    required this.rows,
    required this.source,
    required this.missing,
    this.missingId,
  });

  final double? kg;
  final int runs;

  /// The state's name in the quantity vocabulary, when the sentence above is
  /// one the table holds. The sentence stays the engine's own - a dynamic state
  /// carries its number - and this is what a reader names it by. Null where the
  /// state has no entry: the id is not invented here.
  final String? missingId;
  final double perRunKg;

  /// The bars, mark by mark, as the schedule cut them.
  final List<({String mark, String role, double kg})> rows;

  final String source;
  final String? missing;
}

StairSteel stairSteelFor(BuildingModel model, {required double fy}) {
  final StairSpaceInput? input = stairSpaceInputFor(model);
  if (input == null) {
    return const StairSteel(
      kg: null,
      runs: 0,
      perRunKg: 0,
      rows: <({String mark, String role, double kg})>[],
      source: '',
      missing: 'no stair bay is marked',
      missingId: 'stair.no_cell_marked',
    );
  }
  final Project? project = model.inputs.project;
  final double? fcu = model.inputs.maybeNumber('slab', 'fcu');
  if (project == null || fcu == null) {
    return const StairSteel(
      kg: null,
      runs: 0,
      perRunKg: 0,
      rows: <({String mark, String role, double kg})>[],
      source: '',
      missing: 'the project holds no concrete grade for the stair',
      missingId: 'stair.no_grades',
    );
  }
  final ElementSchedule? schedule = stairScheduleForBuilding(
    project: project,
    fcu: fcu,
    fy: fy,
    spaceInput: input,
  );
  if (schedule == null) {
    return const StairSteel(
      kg: null,
      runs: 0,
      perRunKg: 0,
      rows: <({String mark, String role, double kg})>[],
      source: '',
      missing: 'no stair is on the plan: the bay a stair stands in is marked on '
          'the plan page, and the stair is detailed inside it',
    );
  }
  final List<({String mark, String role, double kg})> rows =
      <({String mark, String role, double kg})>[
        for (final BarScheduleRow r in schedule.rows)
          (mark: r.mark, role: r.role, kg: r.weightKg),
      ];
  final double perRun = rows.fold<double>(0.0, (double a, r) => a + r.kg);
  if (perRun <= 0) {
    // The schedule's own sentence, word for word. It names the input that
    // refused the stair - 'the support at the landing level, a beam or a wall'
    // - and a reader told which input to enter can enter it. A generic 'not
    // designed' beside the dash tells him nothing he can act on, and the
    // engine already wrote the sentence this line would be overwriting.
    final String named = schedule.rows
        .map((BarScheduleRow r) => r.cannotCount)
        .firstWhere((String s) => s.trim().isNotEmpty, orElse: () => '');
    return StairSteel(
      kg: null,
      runs: 0,
      perRunKg: 0,
      rows: rows,
      source: '',
      missing: named.isNotEmpty
          ? named
          : schedule.gap != null
          ? tr('the stair is not designed: the schedule says why on its rows')
          : tr('the schedule cut no bar for the stair'),
    );
  }
  final int runs = model.floors;
  return StairSteel(
    kg: perRun * runs,
    runs: runs,
    perRunKg: perRun,
    rows: rows,
    source: trf(
      'the stair schedule ({0} rows) on the bay the plan marks, one run per floor, {1} runs. The floor landing bottom steel is the floor slab, counted in the slabs; the mid landing is counted both ways and the nosing bar is one per step',
      <String>['${rows.length}', '$runs'],
    ),
    missing: null,
  );
}

/// The stair as this building has it, or the reason there is no number.
///
/// The bay is the one the plan marks (`stairI`/`stairJ`); with no bay marked
/// there is no stair to measure and the row says so instead of printing a
/// stair the app placed.
StairQuantity stairQuantityFor(BuildingModel model) {
  final bay = model.stairBayM;
  if (bay == null) {
    return StairQuantity(
      volumeM3: null,
      runs: 0,
      risersPerFlight: const <int>[],
      riserMm: 0,
      treadMm: 0,
      widthMm: 0,
      waistMm: 0,
      slopeDeg: 0,
      flightRunMm: 0,
      midLandingMm: 0,
      perRunM3: 0,
      source: '',
      missing: tr(
        'no stair bay is marked on the plan: the stair is his, and with no bay '
        'marked there is nothing to measure',
      ),
    );
  }

  final (double x0, double y0, double x1, double y1) = bay;
  final lengthMm = (x1 - x0).abs() * 1000.0;
  final widthMm = (y1 - y0).abs() * 1000.0;
  // The flight runs along the longer side of the bay, which is how the space
  // solver reads its two opening figures.
  final along = lengthMm >= widthMm ? lengthMm : widthMm;
  final across = lengthMm >= widthMm ? widthMm : lengthMm;

  final input = stairSpaceInputFor(model)!;

  // The solver reads the floor-to-floor from the project. The bill is built
  // from the model, and the model carries that height, so it is handed over in
  // a project of its own rather than the stair reading a second copy of it.
  final project = Project(
    name: 'stair',
    modules: <String, Map<String, dynamic>>{
      'model': <String, dynamic>{'storeyHeightM': model.storeyHeightM},
    },
  );
  final solved = StairSpaceSolver.solve(input, project: project);

  if (!solved.fits) {
    return StairQuantity(
      volumeM3: null,
      runs: 0,
      risersPerFlight: solved.risersPerFlight,
      riserMm: solved.riserMm,
      treadMm: solved.treadMm,
      widthMm: solved.widthMm,
      waistMm: input.waistMm,
      slopeDeg: solved.slopeDeg,
      flightRunMm: solved.flightRunMm,
      midLandingMm: solved.midLandingMm,
      perRunM3: 0,
      source: '',
      missing: solved.verdict,
    );
  }

  final width = solved.widthMm / 1000.0;
  final waist = input.waistMm / 1000.0;
  final riser = solved.riserMm / 1000.0;
  final tread = solved.treadMm / 1000.0;
  final landing = solved.midLandingMm / 1000.0;
  final landingThickness = solved.landingThicknessMm / 1000.0;
  final slopeRad = solved.slopeDeg * 3.1415926535897932 / 180.0;
  final cosSlope = math.cos(slopeRad);

  var perRun = 0.0;
  for (final risers in solved.risersPerFlight) {
    // Each flight carries its own goings: the two flights of a dog-leg differ by
    // one riser, and measuring both at the first flight's run counted a going
    // the second flight does not have.
    final goings = risers > 1 ? risers - 1 : 1;
    final flightRun = goings * tread;
    // The waist slab: its sloping length is the flight's run over the cosine of
    // the slope, because the slab is measured along the incline it lies on.
    final slopeLength = cosSlope.abs() < 1e-9 ? flightRun : flightRun / cosSlope;
    perRun += slopeLength * width * waist;
    // The steps: each going adds half a going times the riser, over the width.
    perRun += goings * 0.5 * tread * riser * width;
  }
  // The landing between the flights, at its own thickness.
  perRun += landing * width * landingThickness;

  // One run per floor: the flight that leads up from that floor, the last one
  // reaching the roof.
  final runs = model.floors;

  return StairQuantity(
    volumeM3: perRun * runs,
    runs: runs,
    risersPerFlight: solved.risersPerFlight,
    riserMm: solved.riserMm,
    treadMm: solved.treadMm,
    widthMm: solved.widthMm,
    waistMm: input.waistMm,
    slopeDeg: solved.slopeDeg,
    flightRunMm: solved.flightRunMm,
    midLandingMm: solved.midLandingMm,
    perRunM3: perRun,
    source: trf(
      'the stair from the marked bay ({0} × {1} mm): {2} risers of {3} mm on a {4} mm going at {5}°, a {6} mm landing and {7} mm width, one run per floor, {8} runs. The {9} mm waist is the module input, not a design',
      <String>[
        along.toStringAsFixed(0),
        across.toStringAsFixed(0),
        '${solved.risersTotal}',
        solved.riserMm.toStringAsFixed(0),
        solved.treadMm.toStringAsFixed(0),
        solved.slopeDeg.toStringAsFixed(1),
        solved.midLandingMm.toStringAsFixed(0),
        solved.widthMm.toStringAsFixed(0),
        '$runs',
        input.waistMm.toStringAsFixed(0),
      ],
    ),
    missing: null,
  );
}
