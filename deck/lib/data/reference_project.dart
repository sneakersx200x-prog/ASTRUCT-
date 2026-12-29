// The reference project: a building that is designed the moment it opens.
//
// A man who opens the app to see what it does has no building, and every page
// answers "not computed" until he types nine numbers on four screens. This is
// the building he can open instead: a 15 x 12 m frame of five storeys, the
// loads and the grades a Cairo residential building is designed with, and every
// input the engines refuse by name when it is missing.
//
// It is not a default. Nothing here is filled in for a project that holds none:
// the Projects page offers this building by name, and a project he makes is
// still empty until he enters it.
//
// The numbers are the ones the results fixtures and the plate measurements
// already run on, moved here so there is one copy of the building and not two.
// Two copies drift, and the second copy is the one nobody re-measures.
library;

import '../engine/design/loads/loads_engine.dart' show LoadsResult, ServiceRatio, computeLoads, serviceRatioOf;
import '../engine/input/loads/loads_inputs.dart';
import '../engine/input/project/project.dart';

/// The name the Projects page gives it, so the list reads as a ready building
/// and not as one of his own.
const String kReferenceProjectName = 'Reference building 15x12, 5 storeys';

/// The building itself, empty of nothing the engines need.
Project referenceProject({String name = kReferenceProjectName}) {
  final Project p = Project(name: name);
  writeReferenceValues(p);
  return p;
}

/// Writes the reference building's numbers into [p].
///
/// One function, called by the Projects page and by the plate measurements, so
/// a change to the building is a change in one place.
void writeReferenceValues(Project p) {
  // The grid and the storeys: 15 x 12 m on 5 m and 6 m bays, five storeys of
  // 3.1 m, 900 m2 of floor. These are geometry the engineer enters, and nothing
  // here is a default the app fills in for a project that holds none.
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 5);
  p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1, 3.1, 3.1]);
  // The one storey height as well as the list: the stair's geometry and the
  // plan canvas read this key, and a project created through the app's own form
  // carries both.
  p.setValue('model', 'storeyHeightM', 3.1);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  // Without the ends the column design has no effective length, and it refuses
  // every column rather than sizing one on an assumed end condition.
  p.setValue('model', 'columnEndCase', 1);
  // The stair stands in the first bay: the stair page designs and draws off a
  // marked bay, and a page with none marked has nothing to draw yet.
  p.setValue('model', 'stairI', 0);
  p.setValue('model', 'stairJ', 0);

  // The loads the building carries.
  p.setValue('loads', 'gConc', 25.0);
  p.setValue('loads', 'finishes', 1.995);
  p.setValue('loads', 'plaster', 0.4);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.0);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 2.0);

  // The cover and the grades.
  p.setValue('cover', 'slab', 20);
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);

  // The stair's landing, which the detailing reads and the page refuses by
  // name without.
  p.setValue('stair', 'landingSupport', 'beam');

  // The footings, by name: the numbers the footings screen writes as they are
  // typed, and the design refuses by name without them.
  p.setValue('footings', 'qAllow', 250);
  p.setValue('footings', 'foundingDepth', 1.5);
  p.setValue('footings', 'cover', 50);
  p.setValue('footings', 'fcu', 30);
  p.setValue('footings', 'fy', 400);
  // The soil the reference site stands on. The engine fills in no typical value
  // for this one, so the building has to state it: 18 kN/m3 is the sand the
  // reference site is described as, not a default anybody gets.
  p.setValue('footings', 'soilDensity', 18.0);
  // The concrete's own weight is the project's own unit weight, not a second
  // number: the loads and the pad are the same concrete.
  p.setValue('footings', 'concreteDensity', 25.0);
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
  final ServiceRatio? ratio = loads == null ? null : serviceRatioOf(loads);
  if (ratio != null) p.setValue('footings', 'serviceRatio', ratio.ratio);
}
