/// The building the plates are measured on.
///
/// A paper size measured on one beam is a sample, not a number: a schedule that
/// holds one row and a schedule that holds seventeen take different paper, and
/// only the second one is a building. So the measurement runs on this model,
/// and it is built here once rather than in the tool and again in the test that
/// holds the register to the measurement - two copies of a building drift, and
/// the second copy is the one nobody re-measures.
///
/// The values are the ones the results fixtures set on their own project: a
/// 15 x 12 m grid on 5 m and 6 m bays, five storeys of 3.1 m, 900 m2 of floor,
/// the loads and the grades a Cairo residential building is designed with. The
/// grid and the floors are geometry the engineer enters; nothing here is a
/// default the app fills in for a project that holds none.
library;

import '../../engine/design/column/column_engine.dart';
import '../../engine/design/column/columns_config_of.dart';
import '../../engine/design/loads/beam_loads.dart';
import '../../engine/design/loads/loads_engine.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/input/loads/load_model.dart';
import '../../engine/input/loads/loads_inputs.dart';
import '../../data/reference_project.dart' as reference_data show referenceProject;
import '../../engine/input/project/project.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../engine/input/project/soil_inputs.dart'
    show kSoilBearingKey, kSoilFoundingDepthKey, kSoilUnitWeightKey, setSoilNumber;
import '../../engine/results/lateral_cases.dart';
import '../plate_kernel.dart';

/// The project: the app's own reference project, not a second copy of it.
///
/// This file used to build its own: the same grid, the same loads, the same
/// grades, written out again here. Two copies of one fixture drift, and they
/// did - the app's copy carried the column bracing and this one did not, so
/// every column the plates designed was refused for a bracing the project had
/// stated. One fixture, one home: the plates read the project the app reads.
Project referenceProject() => reference_data.referenceProject();

/// The model the screens design on: geometry and loads from the project, the
/// project itself for the grades, and the sections a design already reached.
///
/// [columnSectionsMm] and [beamWidthMmPerLine] are the design's own numbers for
/// the plan, keyed the way the model keys them. Empty means the design has not
/// run: the plan then refuses each member by name instead of drawing it at a
/// section nobody chose.
BuildingModel referenceBuilding(
  Project p, {
  Map<String, (double, double)> columnSectionsMm = const {},
  Map<String, double> beamWidthMmPerLine = const {},
  // The walls the building has, handed in: the plan editor is where a wall's
  // place comes from, and a fixture that invented one would be measuring a
  // building nobody drew. Null is a building with no wall, which is what the
  // reference building is.
  List<WallNode>? walls,
  // The bay the stair stands in, for a fixture that wants one: the reference
  // building marks no stair, which is the honest fixture for every plate that
  // does not draw one.
  (int, int)? stairBay,
}) {
  final double tSlabM = p.maybeNumber('model', 'slabThicknessM')!;
  final List<double> heights =
      p.numbers('model', 'storeyHeights', const <double>[]);
  final LoadModel loads = LoadModel.of(
    LoadsInputs(
      gConc: p.maybeNumber('loads', 'gConc')!,
      tSlab: tSlabM * 1000,
      finishes: p.maybeNumber('loads', 'finishes')!,
      plaster: p.maybeNumber('loads', 'plaster')!,
      partitions: p.maybeNumber('loads', 'partitions')!,
      extra: p.maybeNumber('loads', 'extra')!,
      roofFinishes: p.maybeNumber('loads', 'roofFinishes')!,
      live: p.maybeNumber('loads', 'live')!,
      roofLive: p.maybeNumber('loads', 'roofLive')!,
    ),
    slabThicknessM: tSlabM,
    // The wall's line load and clear height: the sheet's C43 numbers when the
    // project holds none, which is what `AppState.model` passes.
    wallKnm2: p.maybeNumber('loads', 'wallKnm2') ?? 11.024 / 2.96,
    wallHeightM: p.maybeNumber('loads', 'wallHeightM') ?? 2.96,
  );
  return BuildingModel(
    xSpans: p.numbers('model', 'xSpans', const <double>[]),
    ySpans: p.numbers('model', 'ySpans', const <double>[]),
    floors: p.maybeNumber('model', 'floors')!.round(),
    storeyHeightM: heights.first,
    storeyHeights: heights,
    columnSideM: p.maybeNumber('model', 'columnSideM')!,
    beamWidthM: p.maybeNumber('model', 'beamWidthM')!,
    slabThicknessM: tSlabM,
    loads: loads,
    columnSectionsMm: columnSectionsMm,
    walls: walls,
    inputs: ProjectInputs(project: p),
    stairI: stairBay?.$1,
    stairJ: stairBay?.$2,
  );
}

/// The same building with the sections its designs reached, which is what a
/// plan is drawn from: a column on a plan needs the size the design gave it,
/// and a beam needs the width the design chose. Without them the plan refuses
/// each member by name - which is the right answer for a building nobody
/// designed, and the wrong one for a building that has been.
///
/// The numbers are the engines' own: [modelColumnDesign] for the columns, and
/// [designBeamLineWithLoads] for each line's width. Nothing is chosen here.
BuildingModel plannedReferenceBuilding(Project p) {
  final BuildingModel model = referenceBuilding(p);
  final ColumnsConfig config = columnsConfigOf(
    model: model,
    project: p,
    fcu: p.value<num>('slab', 'fcu')?.toDouble(),
    fy: p.value<num>('slab', 'fy')?.toDouble(),
  );
  final ColumnsDesign columns =
      modelColumnDesign(model, lateralCasesOf(p, model: model).cases, config);

  // The section of each column, matched to the model's node by the design's own
  // row code ('C8-G1'), never by position: a plan whose columns took their
  // sizes from the row above them would draw the right number on the wrong
  // column.
  final Map<String, (double, double)> sections = <String, (double, double)>{};
  for (final ColumnNode c in model.columns) {
    for (final ColumnGroupResult g in columns.groups) {
      if (!g.active || g.bMm <= 0 || g.hMm <= 0) continue;
      if (!g.code.startsWith('${c.id}-')) continue;
      sections[c.id] = (g.bMm, g.hMm);
      break;
    }
  }

  final Map<String, double> widths = <String, double>{};
  for (final BeamLine line in model.beamLines) {
    final BeamLineDesign? design = designBeamLineWithLoads(model, line);
    if (design == null) continue;
    widths[line.name] = design.design.widthMm;
  }

  return referenceBuilding(
    p,
    columnSectionsMm: sections,
  );
}

/// The bars as the section allows: the area the design chose over the area of
/// one bar of the diameter the inputs name.
///
/// Rounded up, not to nearest. A count printed on a construction drawing is
/// steel that gets built, and `round()` dropped a whole bar whenever the
/// fraction was under a half: over 281 requirements from 200 to 3000 mm2 it
/// printed short in half of them, worst case 33 per cent under. A bar too many
/// costs money; a bar too few is a section that does not carry its moment.
///
/// A requirement of zero still prints one bar: the floor stays, because a row
/// that names no steel at all is a row the bender cannot read. Callers that can
/// distinguish "none required" from "the minimum" pass the minimum here - the
/// beams rows do, and the star says so.
int barCountFor(double areaMm2, double barMm) {
  final double one = 3.141592653589793 * barMm * barMm / 4;
  if (one <= 0) return 1;
  final int n = (areaMm2 / one).ceil();
  return n < 1 ? 1 : n;
}

/// The columns the design reached, one row per column per storey group.
///
/// The section on a row is the one the design settled on and the count is its
/// steel percentage over one bar's area - nothing is chosen here. A design that
/// refused names its reason in [refusals] and returns no rows, because a column
/// sized on a stand-in section is a column nobody checked.
List<ColumnRow> columnRowsForModel(
  BuildingModel model,
  Project p, {
  List<String>? refusals,
}) {
  final ColumnsConfig config = columnsConfigOf(
    model: model,
    project: p,
    fcu: p.value<num>('slab', 'fcu')?.toDouble(),
    fy: p.value<num>('slab', 'fy')?.toDouble(),
  );
  final ColumnsDesign design =
      modelColumnDesign(model, lateralCasesOf(p, model: model).cases, config);
  if (design.refusal != null) {
    refusals?.add(design.refusal!);
    return const <ColumnRow>[];
  }
  if (design.convergenceRefusal != null) {
    refusals?.add(design.convergenceRefusal!);
  }
  return <ColumnRow>[
    for (final ColumnGroupResult g in design.groups)
      if (g.active && g.bMm > 0 && g.hMm > 0)
        ColumnRow(
          mark: g.code,
          widthMm: g.bMm,
          depthMm: g.hMm,
          coverMm: config.coverMm,
          bars: <ColumnBarSet>[
            ColumnBarSet(
              mark: '1',
              diameterMm: g.barDiaMm,
              // The engine's own count: the design lays the cage out and
              // carries the count and the area it provides. Counting again from
              // the percentage printed 5Ø16 where the design says 4Ø16.
              count: g.barCount,
              role: 'main',
            ),
          ],
          tieDiameterMm: g.stirrupDiaMm,
          tieSpacingMm: g.stirrupMidMm,
          tieLegs: 3,
        ),
  ];
}
