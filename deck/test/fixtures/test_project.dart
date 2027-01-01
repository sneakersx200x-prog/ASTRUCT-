// One project that designs, for every test that needs a building.
//
// Every footing test used to build its own project out of the cells it happened
// to need, and each one was missing a different cell: the cover, the bracing,
// the end case. The engine refused every column, the footing set came back
// empty, and the test read the empty set as an answer - so a test that was
// meant to measure the seismic axial was measuring nothing at all, and it took
// three rounds to find out why.
//
// This is the building a test starts from: every cell the column and footing
// engines ask for is stated, and `test_project_is_designable_test` proves it
// designs - a real result with a real number, no skip and no refusal. A test
// takes it and changes the one thing it is about.
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/climate_project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';

import 'cover_fixture.dart';

/// The cells the fixture states, named, so a test that changes one says which.
class TestProjectCells {
  static const double fcu = 30;
  static const double fy = 400;
  static const double bearing = 250;
  static const double foundingDepth = 1.5;
  static const double soilUnitWeight = 18;
  static const double concreteDensity = 25;
  static const double serviceRatio = 1.4;
}

/// His 15 x 12 m plan: three 5 m bays by two 6 m bays, five floors.
///
/// A moment frame is unbraced in both directions (cl 6-4-2, p.6-41): 2 is
/// unbraced, and absent is "nobody said", which refuses every column.
Project testProject({
  SeismicInput? seismic,
  double slabThicknessM = 0.3,
  int floors = 5,
  double columnSideM = 0.5,
  double beamWidthM = 0.25,
}) {
  final Project p = Project(name: 'test project');
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', floors);
  p.setValue('model', 'storeyHeights', List<double>.filled(floors, 3.2));
  p.setValue('model', 'columnSideM', columnSideM);
  p.setValue('model', 'beamWidthM', beamWidthM);
  p.setValue('model', 'slabThicknessM', slabThicknessM);
  p.setValue('model', 'columnEndCase', 1);
  p.setValue('model', 'columnBraceX', 2);
  p.setValue('model', 'columnBraceY', 2);

  // The areal loads, all eight: a load nobody entered makes the chain return
  // nothing at all, and every element below it refuses by name.
  p.setValue('loads', 'gConc', 25.0);
  p.setValue('loads', 'finishes', 1.995);
  p.setValue('loads', 'plaster', 0.4);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.5);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 2.0);

  p.setValue('slab', 'fcu', TestProjectCells.fcu);
  p.setValue('slab', 'fy', TestProjectCells.fy);

  p.setValue('soil', 'bearing', TestProjectCells.bearing);
  p.setValue('soil', 'foundingDepth', TestProjectCells.foundingDepth);
  p.setValue('soil', 'unitWeight', TestProjectCells.soilUnitWeight);

  p.setValue('footings', 'cover', 75.0);
  p.setValue('footings', 'fcu', TestProjectCells.fcu);
  p.setValue('footings', 'fy', TestProjectCells.fy);
  p.setValue('footings', 'serviceRatio', TestProjectCells.serviceRatio);
  p.setValue('footings', 'concreteDensity', TestProjectCells.concreteDensity);

  // The cover of each element. `footings/cover` is the pad's own and is not
  // what the column design reads: `columnsConfigOf` reads `cover/column`, and
  // an unstated cover refuses every column before the loads are looked at.
  p.setValue('cover', 'column', testCoverMm);
  p.setValue('cover', 'beam', testCoverMm);
  p.setValue('cover', 'crackSection', 'second');

  // The place. Every page under the seismic tab refuses to design until the
  // project names one - the wind speed, the exposure and the seismic zone all
  // come from it - and a project without a place printed five lines of refusal
  // where the page should have been. `cairo` is a row of ECP 201's tables, not
  // a name invented here.
  p.modules[kClimateModule] = <String, dynamic>{
    kClimateInputKey: encodeClimateInput(
      const ClimateInput(placeId: 'cairo', windSite: 'cairo'),
    ),
  };

  if (seismic != null) {
    p.modules[kSeismicModule] = <String, dynamic>{
      kSeismicInputKey: encodeSeismicInput(seismic),
    };
  }
  return p;
}

/// The footing config this project states, read from it and not retyped.
FootingsConfig testFootingsConfig(Project p) => FootingsConfig(
  qAllow: p.maybeNumber('soil', 'bearing') ?? 0,
  foundingDepth: p.maybeNumber('soil', 'foundingDepth') ?? 0,
  fcu: p.maybeNumber('footings', 'fcu') ?? 0,
  fy: p.maybeNumber('footings', 'fy') ?? 0,
  serviceRatio: p.maybeNumber('footings', 'serviceRatio') ?? 0,
  soilDensity: p.maybeNumber('soil', 'unitWeight') ?? 0,
  concreteDensity: p.maybeNumber('footings', 'concreteDensity') ?? 0,
);

/// The end case the fixture states, so a test that changes it says so.
const ColumnEndCase testColumnEndCase = ColumnEndCase.one;
