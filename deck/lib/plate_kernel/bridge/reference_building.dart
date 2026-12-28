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

import '../../engine/design/model/building_model.dart';
import '../../engine/input/loads/load_model.dart';
import '../../engine/input/loads/loads_inputs.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/project_inputs.dart';

/// The project: grid, storeys, loads, grades, the column's ends.
Project referenceProject() {
  final Project p = Project(name: 'REFERENCE 15x12');
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 5);
  p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1, 3.1, 3.1]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  // Without the ends the column design has no effective length, and it refuses
  // every column rather than sizing one on an assumed end condition.
  p.setValue('model', 'columnEndCase', 1);
  p.setValue('loads', 'gConc', 25.0);
  p.setValue('loads', 'finishes', 1.995);
  p.setValue('loads', 'plaster', 0.4);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.0);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 2.0);
  p.setValue('cover', 'slab', 20);
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.setValue('footings', 'qAllow', 250);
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
    beamWidthMmPerLine: beamWidthMmPerLine,
    inputs: ProjectInputs(project: p),
  );
}
