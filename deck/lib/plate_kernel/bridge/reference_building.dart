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
import '../../engine/input/project/storage_keys.dart';

/// The project: grid, storeys, loads, grades, the column's ends.
Project referenceProject() {
  final Project p = Project(name: 'REFERENCE 15x12');
  p.put(StorageKey.modelXSpans, <double>[5, 5, 5]);
  p.put(StorageKey.modelYSpans, <double>[6, 6]);
  p.put(StorageKey.modelFloors, 5);
  p.put(StorageKey.modelStoreyHeights, <double>[3.1, 3.1, 3.1, 3.1, 3.1]);
  p.put(StorageKey.modelColumnSideM, 0.5);
  p.put(StorageKey.modelBeamWidthM, 0.25);
  p.put(StorageKey.modelSlabThicknessM, 0.14);
  // Without the ends the column design has no effective length, and it refuses
  // every column rather than sizing one on an assumed end condition.
  p.put(StorageKey.modelColumnEndCase, 1);
  p.put(StorageKey.loadsGConc, 25.0);
  p.put(StorageKey.loadsFinishes, 1.995);
  p.put(StorageKey.loadsPlaster, 0.4);
  p.put(StorageKey.loadsPartitions, 1.0);
  p.put(StorageKey.loadsExtra, 0.0);
  p.put(StorageKey.loadsRoofFinishes, 2.0);
  p.put(StorageKey.loadsLive, 2.0);
  p.put(StorageKey.loadsRoofLive, 2.0);
  p.put(StorageKey.coverSlab, 20);
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 400);
  // The footings inputs, by name: the numbers the footings screen writes as
  // they are typed, and the design refuses by name without them. The three that
  // live on the soil card are written there, through the one writer: a fixture
  // that filled the footings module's old keys would show this building as a
  // project from an older build on every screen that prints where a number came
  // from.
  setSoilNumber(p, StorageKey.soilBearing, 250);
  setSoilNumber(p, StorageKey.soilFoundingDepth, 1.5);
  p.put(StorageKey.footingsCover, 50);
  p.put(StorageKey.footingsFcu, 30);
  p.put(StorageKey.footingsFy, 400);
  // The soil the fixture stands on. The engine fills in no typical value for
  // this one, so a fixture has to state it: 18 kN/m3 is the sand the reference
  // site is described as, not a default anybody gets.
  setSoilNumber(p, StorageKey.soilUnitWeight, 18.0);
  // The concrete's own weight is the project's own unit weight, not a second
  // number: the loads and the pad are the same concrete.
  p.put(StorageKey.footingsConcreteDensity, 25.0);
  // The dead-to-live split the service load is taken with, from the loads
  // themselves rather than from a number copied off a sheet.
  final LoadsResult? loads = computeLoads(LoadsInputs(
    gConc: 25.0,
    tSlab: 140,
    finishes: 1.995,
    plaster: 0.4,
    partitions: 1.0,
    extra: 0.0,
    roofFinishes: 2.0,
    live: 2.0,
    roofLive: 2.0,
  ));
  // The service ratio is not written: it is computed from these loads by the
  // reader the design uses (`serviceRatioReadOf`). Storing it here made the
  // reference building a project whose design divided by a ratio from the loads
  // it was built with, and stayed at that number when a load moved - which is
  // the defect, in the one fixture that is supposed to be a good project.
  return p;
}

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
  final double tSlabM = p.numberAt(StorageKey.modelSlabThicknessM)!;
  final List<double> heights =
      p.numbersAt(StorageKey.modelStoreyHeights, const <double>[]);
  final LoadModel loads = LoadModel.of(
    LoadsInputs(
      gConc: p.numberAt(StorageKey.loadsGConc)!,
      tSlab: tSlabM * 1000,
      finishes: p.numberAt(StorageKey.loadsFinishes)!,
      plaster: p.numberAt(StorageKey.loadsPlaster)!,
      partitions: p.numberAt(StorageKey.loadsPartitions)!,
      extra: p.numberAt(StorageKey.loadsExtra)!,
      roofFinishes: p.numberAt(StorageKey.loadsRoofFinishes)!,
      live: p.numberAt(StorageKey.loadsLive)!,
      roofLive: p.numberAt(StorageKey.loadsRoofLive)!,
    ),
    slabThicknessM: tSlabM,
    // The wall's line load and clear height: the sheet's C43 numbers when the
    // project holds none, which is what `AppState.model` passes.
    wallKnm2: p.numberAt(StorageKey.loadsWallKnm2) ?? 11.024 / 2.96,
    wallHeightM: p.numberAt(StorageKey.loadsWallHeightM) ?? 2.96,
  );
  return BuildingModel(
    xSpans: p.numbersAt(StorageKey.modelXSpans, const <double>[]),
    ySpans: p.numbersAt(StorageKey.modelYSpans, const <double>[]),
    floors: p.numberAt(StorageKey.modelFloors)!.round(),
    storeyHeightM: heights.first,
    storeyHeights: heights,
    columnSideM: p.numberAt(StorageKey.modelColumnSideM)!,
    beamWidthM: p.numberAt(StorageKey.modelBeamWidthM)!,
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
    fcu: p.get<num>(StorageKey.slabFcu)?.toDouble(),
    fy: p.get<num>(StorageKey.slabFy)?.toDouble(),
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
    fcu: p.get<num>(StorageKey.slabFcu)?.toDouble(),
    fy: p.get<num>(StorageKey.slabFy)?.toDouble(),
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
