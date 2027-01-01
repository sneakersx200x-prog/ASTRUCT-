// What paper each plate actually needs, measured on the building it draws.
//
// Run from `deck`: dart run tool/measure_plates.dart
//
// The register carries a paper and a scale per plate. Those are a record of a
// measurement, and a record goes stale: the ones in the register came from a
// stack that drew the plates differently, and a paper that is wrong never
// complains - the sheet prints and reads as finished. This tool is how the
// record is refreshed: it composes each plate the kernel can build at every
// standard size and prints the scale, the fill and the smallest word that size
// gives, so the register can be corrected from the number instead of from
// memory.
//
// The number has to come off the building. The first version of this tool
// measured one beam, one column, one slab and one stair, and those numbers went
// into the register as if they were the plates' - a schedule that holds one row
// and a schedule that holds seventeen take different paper, and only the second
// one is the building. So the building comes first here, and the single-element
// measurements are printed under it as samples, named as samples.
//
// The reference building is the one the results screen, the report and the
// quantities run on: 15 x 12 m on a 5 m / 6 m grid, five storeys of 3.1 m,
// 900 m2 of floor, Cairo. Its span and grid values are the ones the results
// fixtures set on a Project (`xSpans [5, 5, 5]`, `ySpans [6, 6]`), read here as
// the same model those screens get.
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart'
    as engine_bars show barCountFor;
import 'package:astruct/plate_kernel/plate_kernel.dart';

BeamRow beam({String mark = 'B1'}) => BeamRow(
      mark: mark, spanMm: 6000, widthMm: 300, depthMm: 600, coverMm: 40,
      stirrupDiameterMm: 8, stirrupSpacingMm: 150, stirrupLegs: 2,
      bottomBars: const <BeamBarSet>[
        BeamBarSet(mark: '1', diameterMm: 16, count: 4, role: 'bottom'),
      ],
      topBarsSupport: const <BeamBarSet>[
        BeamBarSet(mark: '2', diameterMm: 16, count: 3, role: 'top', lengthMm: 1500),
      ],
      topBarLengthMm: 1500,
    );

const ColumnRow column = ColumnRow(
  mark: 'C1', widthMm: 400, depthMm: 600, coverMm: 40,
  bars: <ColumnBarSet>[
    ColumnBarSet(mark: '1', diameterMm: 16, count: 8, role: 'main'),
  ],
  tieDiameterMm: 8, tieSpacingMm: 200, tieLegs: 3,
);

const SlabRow slab = SlabRow(
  mark: 'S1', shortSpanMm: 4000, longSpanMm: 6000, thicknessMm: 160,
  coverMm: 20,
  bars: <SlabBarLine>[
    SlabBarLine(mark: '1', diameterMm: 12, spacingMm: 150, direction: 'x', role: 'bottom main'),
    SlabBarLine(mark: '2', diameterMm: 12, spacingMm: 150, direction: 'y', role: 'bottom main'),
  ],
);

({StairInput input, StairDetail detail, StairSpaceResult space}) stair() {
  final project = Project(name: 'ST1', modules: {'model': {'storeyHeightM': 3.2}});
  const spaceInput = StairSpaceInput(openingLengthMm: 3900, openingWidthMm: 2400,
      unitsPerFloor: 2, stairWidthMm: 1100, waistMm: 100, finishesMm: 30,
      landingThicknessMm: 100);
  final space = StairSpaceSolver.solve(spaceInput, project: project);
  final input = StairInput(
    goingMm: space.treadMm, riserMm: space.riserMm,
    goingsPerFlight: space.risersPerFlight.first - 1,
    flightWidthM: space.widthMm / 1000, centrelineMm: space.flightRunMm,
    thicknessMm: 100, fcu: 30, fy: 420, coverMm: 25, barMm: 12, bearingMm: 200,
    restraint: StairRestraint.simplySupported, loading: StairLoading.static,
    finishesKnm2: 1.5, liveKnm2: 3.0);
  final detail = StairDetailer.detail(spaceInput: spaceInput, base: input, space: space);
  return (input: input, detail: detail, space: space);
}

/// Bars as the section allows: the count the engine itself would draw, from the
/// one rule it keeps - `barCountFor`, `max(2, ceil())`.
///
/// This was a copy of that arithmetic with `.round()` and a floor of one, which
/// under-counts every area that is not a whole number of bars: 3.4 bars is 4 on
/// the drawing and was 3 here. A measuring tool with its own copy of a design
/// rule measures its own arithmetic, not the design.
int barCount(double areaMm2, double barMm) => engine_bars.barCountFor(areaMm2, barMm);

/// Every plate, at every standard size, with the number the register needs.
///
/// A size that cannot hold the plate is printed as refused rather than skipped:
/// the gap between "A2 is too small" and "nobody measured A2" is the difference
/// between a record and a guess.
void report(String plate, List<PlateView> Function(double) build, {String? note}) {
  final results = <String>[];
  // A plate that is not to scale is built at 1:1: its geometry is printed
  // millimetres, and building it at 1:20 multiplies every table by twenty and
  // measures a sheet nobody would draw.
  final bool nts = build(1).any((PlateView v) => v.notToScale);
  final views = build(nts ? 1 : 20);
  for (final size in <PaperSize>[PaperSize.a4, PaperSize.a3, PaperSize.a2, PaperSize.a1, PaperSize.a0]) {
    // The plate is offered every standard scale, rebuilt at each: a generator
    // sizes its words in printed millimetres, so a plate measured only at the
    // scale its views happened to be built at is measured at one scale and
    // reported as if it had no others.
    final r = const LayoutEngine().compose(
      views: views,
      viewsAt: build,
      paper: Paper(size: size),
      block: TitleBlock(project: 'P', title: plate, sheetNo: 'S-XX'),
    );
    // A partial set is not a sheet: the composer places what fits and names
    // what it could not, so a result with refusals has a sheet on it that is
    // missing a view - and a paper measured off that sheet is the paper of a
    // plate nobody drew. The first version of this tool read only `sheets`, and
    // measured the schedule of the slab plan while the plan itself was refused.
    if (r.sheets.isEmpty || r.refusals.isNotEmpty) {
      results.add('${size.code}: refused'
          '${r.refusals.isEmpty ? '' : ' (${r.refusals.first})'}');
      continue;
    }
    final s = r.sheets.first;
    // A size is only an answer if the drawing is inside the frame. The composer
    // reports a sheet for a view larger than its paper, and a scale off a sheet
    // the drawing hangs off is the number this tool exists to not record.
    final BBox frame = s.paper.drawingBox;
    final List<String> outside = <String>[
      for (final PlacedView v in s.views)
        if (v.box.minX < frame.minX - 0.5 ||
            v.box.minY < frame.minY - 0.5 ||
            v.box.maxX > frame.maxX + 0.5 ||
            v.box.maxY > frame.maxY + 0.5)
          '${v.view.label} (${v.box.w.toStringAsFixed(0)}x'
              '${v.box.h.toStringAsFixed(0)})',
    ];
    if (outside.isNotEmpty) {
      results.add('${size.code}: refused - ${outside.join(', ')} does not fit '
          'the ${frame.w.toStringAsFixed(0)}x${frame.h.toStringAsFixed(0)} frame');
      continue;
    }
    double widest = 0, tallest = 0;
    for (final PlacedView v in s.views) {
      if (v.box.w > widest) widest = v.box.w;
      if (v.box.h > tallest) tallest = v.box.h;
    }
    results.add('${size.code}: ${s.scaleLabel} fill ${(s.fillRatio * 100).toStringAsFixed(0)}% '
        'word ${s.smallestPrintedTextMm.toStringAsFixed(2)} mm '
        'drawing ${widest.toStringAsFixed(0)}x${tallest.toStringAsFixed(0)} mm '
        'of ${frame.w.toStringAsFixed(0)}x${frame.h.toStringAsFixed(0)} '
        '${r.sheets.length > 1 ? '(${r.sheets.length} sheets)' : ''}');
  }
  print('$plate (${views.length} views${note == null ? '' : ', $note'})');
  for (final r in results) {
    print('   $r');
  }
}

/// The bars of one beam line as the sheet prints them.
///
/// The top face is detailed for `max(asNegMm2, asMinMm2)`, not for the hogging
/// area: a face whose moment needs less than the minimum steel is still drawn
/// at the minimum, so a count taken from `asNegMm2` alone prints fewer bars
/// than the sheet carries. This tool took the hogging area alone, which read
/// the same number on the reference building - hogging governs there - and a
/// different one on any building where the minimum does. The rule is the
/// engine's own (`barCountFor`), the areas are the design's, and the choice of
/// `max` is the engine's at beam_design.dart:747.
({int bottom, int top}) printedBarCounts({
  required double asPosMm2,
  required double asNegMm2,
  required double asMinMm2,
  required double bottomBarMm,
  required double topBarMm,
}) =>
    (
      bottom: barCountFor(asPosMm2, bottomBarMm),
      top: barCountFor(asNegMm2 > asMinMm2 ? asNegMm2 : asMinMm2, topBarMm),
    );

/// Every plate number this tool asks the bridge for. A number typed in the
/// wrong case is not a missing plate, and the bridge's "not in the register"
/// sentence sends the reader looking for a plate instead of for a letter:
/// S-03a was refused that way while the register held S-03A. Each is checked
/// here by exact string before anything is measured.
const List<String> kAskedPlates = <String>[
  'S-00', 'S-01', 'S-02', 'S-03A', 'S-05', 'S-06', 'S-07', 'S-08',
  'S-09', 'S-10', 'S-11', 'S-12',
];

void main() {
  for (final String n in kAskedPlates) {
    if (PlateRegister.byNumber(n) == null) {
      throw StateError(
        'measure_plates asks for $n and the register does not carry it: the '
        'numbers in this tool must match the register exactly, letter case '
        'included',
      );
    }
  }
  const bridge = PlateBridge();
  final Project project = referenceProject();
  // The name the bridge stamps on every block: the project's own, never a blank.
  final String projectName = project.name;
  // The bay the app's own project stands its stair in: `AppState.openProject`
  // reaches the model with stairI = 0, stairJ = 0, and the app prints that
  // stair on S-10 and its bars on S-12. A fixture that marks no bay is a
  // building nobody built, and this tool reported the missing stair as a
  // refusal of the building's for a day.
  final BuildingModel building =
      referenceBuilding(project, stairBay: (0, 0));

  print('REFERENCE BUILDING: 15 x 12 m, ${building.floors} storeys of '
      '${building.storeyHeightM} m, '
      '${(15 * 12 * building.floors).toStringAsFixed(0)} m2, '
      '${building.beamLines.length} beam lines, '
      '${building.columns.length} columns');
  print('');

  // The beams, from the model: one row per span, the design's own section.
  final List<String> refusals = <String>[];
  // The width the design gave each line, kept for the plan: a beam drawn on a
  // plan at a width the design did not choose is a beam of the wrong size.
  final Map<String, double> beamWidths = <String, double>{};
  final List<BeamRow> beamRows = beamRowsFromModel(
    building,
    refusals: refusals,
    reason: (BeamLine line) =>
        beamLineRefusalKey(building, line) ?? 'the design gave no section',
    section: (BeamLine line) {
      final BeamLineDesign? design = designBeamLineWithLoads(building, line);
      if (design == null) return null;
      beamWidths[line.name] = design.design.widthMm;
      return BeamSection(
        widthMm: design.design.widthMm,
        depthMm: design.design.depthMm,
        coverMm: design.inputs.coverMm,
        bottomBarMm: design.inputs.bottomBarMm,
        bottomCount: printedBarCounts(
          asPosMm2: design.design.asPosMm2,
          asNegMm2: design.design.asNegMm2,
          asMinMm2: design.design.asMinMm2,
          bottomBarMm: design.inputs.bottomBarMm,
          topBarMm: design.inputs.topBarMm,
        ).bottom,
        topBarMm: design.inputs.topBarMm,
        topCount: printedBarCounts(
          asPosMm2: design.design.asPosMm2,
          asNegMm2: design.design.asNegMm2,
          asMinMm2: design.design.asMinMm2,
          bottomBarMm: design.inputs.bottomBarMm,
          topBarMm: design.inputs.topBarMm,
        ).top,
        stirrupMm: design.design.stirrupBarMm,
        stirrupSpacingMm: design.design.stirrupSpacingMm,
        stirrupLegs: design.design.stirrupLegs.toInt(),
      );
    },
  );
  print('S-08 rows from the model: ${beamRows.length} spans, '
      '${refusals.length} refused');
  for (final String r in refusals) {
    print('   refused: $r');
  }
  if (beamRows.isNotEmpty) {
    final BridgeResult built =
        bridge.beamSheet(project: projectName, rows: beamRows, sheetNo: 'S-08');
    if (!built.ok) {
      print('S-08: the bridge refused the building: ${built.message}');
    } else {
      // One sheet per section: every one is measured, because every one is
      // printed and sent to site on its own.
      for (final BridgePlate plate in built.plates) {
        report('${plate.block.sheetNo} BEAM DETAILS',
            plate.viewsAt,
            note: '${beamRows.length} rows in the schedule, the building');
      }
    }
  }

  // The footings, detail and schedule: one detail sheet carrying every pad
  // size at 1:20, and the schedule on its own sheet, not to scale.
  final List<String> footingRefusals = <String>[];
  final List<FootingPlateInput> footingInputs =
      footingInputsForModel(building, project, refusals: footingRefusals);
  for (final String r in footingRefusals) {
    print('   refused: $r');
  }
  if (footingInputs.isNotEmpty) {
    final BridgeResult built =
        bridge.footingSheet(project: projectName, footings: footingInputs, sheetNo: 'S-03A');
    if (!built.ok) {
      print('S-03A: the bridge refused the building: ${built.message}');
    } else {
      for (final BridgePlate plate in built.plates) {
        report('${plate.block.sheetNo} FOOTING DETAILS', plate.viewsAt,
            note: '${footingInputs.length} pads, the building');
      }
    }
  }

  // The walls: a sample wall, because the reference building's model carries
  // none and the design needs coefficients the app does not hold yet. The
  // numbers below are the sample's, not a building's.
  final List<String> wallRefusals = <String>[];
  // The sample building carries the wall coefficients the app does not hold
  // yet, so the sample is honest about where its numbers came from: they are
  // this file's, not a building's.
  final Project wallSample = Project(name: 'WALL SAMPLE', modules: <String, Map<String, dynamic>>{
    'slab': <String, dynamic>{'fcu': 30, 'fy': 400},
    'walls': <String, dynamic>{
      'ka': 1.0,
      'cbd': 1.0,
      'verticalBarMm': 12,
      'verticalSpacingMm': 200,
      'horizontalBarMm': 10,
      'horizontalSpacingMm': 200,
      'rhoPct': 0.4,
    },
  });
  final List<WallPlateInput> walls = wallPlateInputsFor(
    walls: const <WallNode>[
      WallNode(
          id: 'W1', x0: 0, y0: 6, x1: 5, y1: 6, thicknessM: 0.25, heightM: 3.1),
      WallNode(
          id: 'W2', x0: 5, y0: 0, x1: 5, y1: 6, thicknessM: 0.25, heightM: 3.1),
    ],
    inputs: wallsInputsOf(wallSample, plannedReferenceBuilding(project)),
    refusals: wallRefusals,
  );
  for (final String r in wallRefusals) {
    print('   refused: $r');
  }
  if (walls.isNotEmpty) {
    final BridgeResult built =
        bridge.wallSheet(project: projectName, walls: walls, sheetNo: 'S-11');
    if (!built.ok) {
      print('S-11: the bridge refused: ${built.message}');
    } else {
      report('S-11 WALL DETAILS', built.plates.first.viewsAt,
          note: '${walls.length} walls, a sample');
    }
  }

  // The cover, from the register's own index.
  final BridgeResult cover = bridge.coverSheet(project: project, sheetNo: 'S-00');
  if (!cover.ok) {
    print('S-00: the bridge refused: ${cover.message}');
  } else {
    report('S-00 COVER', cover.plates.first.viewsAt, note: 'the set index');
  }

  // The general notes, from the project's own numbers.
  final List<String> notes = <String>[
    'All dimensions are in millimetres unless a note says otherwise.',
    if (project.value<num>('slab', 'fcu') != null)
      'Concrete: fcu = ${project.value<num>('slab', 'fcu')} MPa.',
    if (project.value<num>('slab', 'fy') != null)
      'Reinforcement: fy = ${project.value<num>('slab', 'fy')} MPa.',
    'Do not scale from the drawing: every dimension printed is the dimension '
        'the design used.',
    'Bar marks on the drawings are the marks of the general bar schedule.',
  ];
  final BridgeResult notesPlate =
      bridge.notesSheet(project: projectName, sheetNo: 'S-01', notes: notes);
  if (!notesPlate.ok) {
    print('S-01: the bridge refused: ${notesPlate.message}');
  } else {
    report('S-01 NOTES', notesPlate.plates.first.viewsAt,
        note: '${notes.length} notes');
  }

  // The foundation plan: the grid, the columns and the pad under each one.
  final List<String> foundRefusals = <String>[];
  final GeneralPlanInput? found = foundationPlanFromModel(
    plannedReferenceBuilding(project),
    project,
    title: 'FOUNDATION PLAN',
    refusals: foundRefusals,
  );
  for (final String r in foundRefusals) {
    print('   refused: $r');
  }
  if (found != null) {
    final BridgeResult built = bridge.generalPlanSheet(project: projectName,
      plan: found,
      sheetNo: 'S-02',
      title: 'FOUNDATION PLAN',
    );
    if (!built.ok) {
      print('S-02: the bridge refused the building: ${built.message}');
    } else {
      report('S-02 FOUNDATION PLAN', built.plates.first.viewsAt,
          note: '${found.footings.length} pads, the building');
    }
  }

  // The beam plan: the grid, the columns and every beam line with its mark.
  final List<String> beamPlanRefusals = <String>[];
  final GeneralPlanInput? beamPlan = generalPlanFromModel(
    plannedReferenceBuilding(project),
    title: 'BEAM PLAN',
    refusals: beamPlanRefusals,
  );
  for (final String r in beamPlanRefusals) {
    print('   refused: $r');
  }
  if (beamPlan != null) {
    final BridgeResult built = bridge.generalPlanSheet(project: projectName,
      plan: beamPlan,
      sheetNo: 'S-07',
      title: 'BEAM PLAN',
    );
    if (!built.ok) {
      print('S-07: the bridge refused the building: ${built.message}');
    } else {
      report('S-07 BEAM PLAN', built.plates.first.viewsAt,
          note: '${beamPlan.beams.length} beams, the building');
    }
  }

  // The columns the design reached, on the building's own model.
  final List<String> columnRefusals = <String>[];
  final List<ColumnRow> columnRows =
      columnRowsForModel(building, project, refusals: columnRefusals);
  for (final String r in columnRefusals) {
    print('   refused: $r');
  }
  if (columnRows.isNotEmpty) {
    final BridgeResult built =
        bridge.columnSheet(project: projectName, rows: columnRows, sheetNo: 'S-06');
    if (!built.ok) {
      print('S-06: the bridge refused the building: ${built.message}');
    } else {
      report('S-06 COLUMN DETAILS', built.plates.first.viewsAt,
          note: '${columnRows.length} column groups, the building');
    }
  }

  // The column plan: the grid with the columns on it, and their schedule.
  final List<String> columnPlanRefusals = <String>[];
  final GeneralPlanInput? columnPlan = generalPlanFromModel(
    plannedReferenceBuilding(project),
    title: 'COLUMN PLAN',
    refusals: columnPlanRefusals,
  );
  if (columnPlan == null) {
    print('S-05 COLUMN PLAN: not measurable on this building');
    for (final String r in columnPlanRefusals) {
      print('   refused: $r');
    }
  } else {
    final BridgeResult built = bridge.columnPlanSheet(project: projectName,
      plan: columnPlan,
      rows: columnRows,
      sheetNo: 'S-05',
    );
    if (!built.ok) {
      print('S-05 COLUMN PLAN: the bridge refused: ${built.message}');
    } else {
      report('S-05 COLUMN PLAN', built.plates.first.viewsAt,
          note: '${columnRows.length} column groups, the building');
    }
  }

  // The general bar schedule: every bar in the building, not to scale.
  final List<String> barRefusals = <String>[];
  final List<BarRow> barRows = barRowsForModel(building, project, refusals: barRefusals);
  for (final String r in barRefusals) {
    print('   refused: $r');
  }
  if (barRows.isNotEmpty) {
    final BridgeResult built =
        bridge.generalScheduleSheet(project: projectName, rows: barRows, sheetNo: 'S-12');
    if (!built.ok) {
      print('S-12: the bridge refused the building: ${built.message}');
    } else {
      report('S-12 GENERAL BAR SCHEDULE', built.plates.first.viewsAt,
          note: '${barRows.length} bars, not to scale');
    }
  }

  // The general arrangement, from the model's grid and members.
  final List<String> planRefusals = <String>[];
  final GeneralPlanInput? plan = generalPlanFromModel(
    plannedReferenceBuilding(project),
    title: 'GENERAL ARRANGEMENT',
    refusals: planRefusals,
  );
  if (plan == null) {
    print('S-07 BEAM PLAN: not measurable on this building');
    for (final String r in planRefusals) {
      print('   refused: $r');
    }
  } else {
    // The plan's own sheet is S-07, the beam plan: the register has no
    // general-arrangement sheet, and a plate measured under a number the
    // register does not hold is a number for a sheet that does not exist.
    final BridgeResult ga = bridge.generalPlanSheet(project: projectName,
        plan: plan, sheetNo: 'S-07', title: 'Beam plan');
    if (!ga.ok) {
      print('S-07 BEAM PLAN: the bridge refused: ${ga.message}');
    } else {
      report('S-07 BEAM PLAN', ga.plates.first.viewsAt,
          note: '${plan.columns.length} columns, ${plan.beams.length} beams, '
              '${plan.panels.length} panels, the building');
    }
    for (final String r in planRefusals) {
      print('   refused: $r');
    }
  }
  print('');

  // The slabs, designed panel by panel from the model.
  final SlabPanels panels = slabPanelsForModel(building);
  print('S-09 slabs from the design: ${panels.panels.length} panels, '
      'missing: ${panels.missing.isEmpty ? 'none' : panels.missing.join(', ')}, '
      'refused: ${panels.refused.length}');
  for (final SlabPanel p in panels.panels) {
    print('   ${p.id}: ${p.shortSpanM} x ${p.longSpanM} m, '
        'thickness ${p.design.thickness.toStringAsFixed(0)} mm, '
        'bottom ${p.design.asPosShort.toStringAsFixed(0)} mm2/m');
  }
  // The slab plan: every panel on one plan, and its schedule.
  final List<String> slabRefusals = <String>[];
  final List<SlabRow> slabRows = slabRowsFromModel(building, refusals: slabRefusals);
  for (final String r in slabRefusals) {
    print('   refused: $r');
  }
  final List<String> slabPlanRefusals = <String>[];
  final GeneralPlanInput? slabPlan = generalPlanFromModel(
    plannedReferenceBuilding(project),
    title: 'SLAB PLAN',
    refusals: slabPlanRefusals,
  );
  if (slabPlan == null || slabRows.isEmpty) {
    print('S-09 SLAB PLAN: not measurable on this building');
    for (final String r in slabPlanRefusals) {
      print('   refused: $r');
    }
  } else {
    final BridgeResult built = bridge.slabPlanSheet(project: projectName,
      plan: slabPlan,
      rows: slabRows,
      sheetNo: 'S-09',
    );
    if (!built.ok) {
      print('S-09 SLAB PLAN: the bridge refused: ${built.message}');
    } else {
      report('S-09 SLAB PLAN', built.plates.first.viewsAt,
          note: '${slabRows.length} panels, the building');
    }
  }

  // Samples: one element each. These are what the register holds today, printed
  // beside the building so the difference is in one output rather than in a
  // memory of an earlier run.
  print('--- samples: one element each, not the building ---');
  final s = stair();
  report('S-08 BEAM DETAILS',
      bridge.beamSheet(project: projectName, rows: <BeamRow>[beam()], sheetNo: 'S-08').plates.first.viewsAt,
      note: '1 row, a sample');
  report('S-06 COLUMN DETAILS',
      bridge.columnSheet(project: projectName, rows: const <ColumnRow>[column], sheetNo: 'S-06').plates.first.viewsAt,
      note: '1 column, a sample');
  report('S-09 SLAB PLATE',
      bridge.slabPlate(project: projectName, row: slab, sheetNo: 'S-09').plates.first.viewsAt,
      note: '1 panel, a sample');
  report('S-10 STAIR',
      (_) => StairPlate(mark: 'ST1', input: s.input, detail: s.detail,
          space: s.space, projectName: 'ST1').views(),
      note: '1 stair, a sample');
}
