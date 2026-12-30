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

import '../engine/input/project/crack_section.dart' show kCrackSectionKey;
import '../engine/input/project/geotech_project.dart';
import '../engine/input/project/soil_layers.dart' show SoilKind;
import '../engine/input/project/project.dart';
import '../engine/input/project/soil_inputs.dart'
    show kSoilBearingKey, kSoilFoundingDepthKey, kSoilUnitWeightKey, setSoilNumber;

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
  // The bracing, both directions: UNBRACED (2). A five-storey rigid frame in
  // Cairo with no wall in it is a moment frame - that is the clause's
  // definition, not a preference - and 'braced' on a building with nothing to
  // brace it is a claim that would design every column on the shorter effective
  // length and print sections smaller than the building needs. Unbraced needs
  // none of the five conditions of cl 6-4-2, which is the other reason it is
  // the honest answer here: 1 = braced, 2 = unbraced, absent = not stated and
  // the engine refuses the column.
  p.setValue('model', 'columnBraceX', 2);
  p.setValue('model', 'columnBraceY', 2);
  // The stair stands in the first bay: the stair page designs and draws off a
  // marked bay, and a page with none marked has nothing to draw yet.
  p.setValue('model', 'stairI', 0);
  p.setValue('model', 'stairJ', 0);

  // The ground the piles stand in. Every number here is WRITTEN, not read from
  // a soil report: the reference building is a fixture, and a fixture that
  // leaves the ground empty designs no pile cap at all - the design names the
  // boreholes as missing and stops. The profile is the one the pile-cap tests
  // have used: fill to 2 m, a stiff clay to 9 m, medium sand below.
  //
  //   fill   SPT 4, gamma 17 kN/m3                     - the made ground on site
  //   clay   cu 60 kPa, gamma 18, q_all 120 kN/m2      - a stiff Cairo clay
  //   sand   phi 32 deg, SPT 25, gamma 19, q_all 200   - medium dense
  //
  // The groundwater table at 6 m is the depth the same tests carry. None of the
  // three is a measurement: they are the fixture's stated ground, and a real
  // project enters its own report here.
  p.setValue(kGeotechModule, 'gwt', 6.0);
  p.setValue(kGeotechModule, 'layers', <Map<String, dynamic>>[
    geotechLayerRow(
      fromM: 0, toM: 2, kind: SoilKind.fill, sptN: 4, gammaKnm3: 17,
    ),
    geotechLayerRow(
      fromM: 2, toM: 9, kind: SoilKind.clay, cuKpa: 60, gammaKnm3: 18,
      qAllKpa: 120,
    ),
    geotechLayerRow(
      fromM: 9, toM: 20, kind: SoilKind.sand, sptN: 25, phiDeg: 32,
      gammaKnm3: 19, qAllKpa: 200,
    ),
  ]);
  // The nominal maximum aggregate size, 20 mm. A stated assumption, not a
  // clause value: the cap's clear-spacing floor is the greater of the bar and
  // 1.5 times this, so it has to be a number the project states.
  p.setValue('pileCap', 'aggregate', 20.0);
  p.setValue('footings', 'aggregate', 20.0);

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
  // The exposure section of table 4-11, p.4-69, which is where the crack width
  // limit w_kmax is read from. Section 2 is the unprotected tension face - the
  // roof of this building stands in the open air and is not insulated against
  // damp - and its limit is 0.20 mm. Section 1 (0.30 mm) is the protected
  // internal member, and taking it for the roof would design the building's
  // most exposed slab to the wrong limit.
  //
  // One field for the project, not one per member: two slabs in one building
  // are exposed the same way, and a value written on each of them is two
  // values that drift.
  p.setValue('cover', kCrackSectionKey, 'second');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);

  // The deflection's three designer's inputs, and they are **sample entries**,
  // not code values. ECP 203-2025 p.4-64 names «الجزء الدائم من الأحمال الحية»
  // and gives it no number: the fraction is the designer's, and the print has
  // no table for it (checked - table (4-1), pp.31-32, is live loads by
  // occupancy and has no such column). Without a value the reference building's
  // deflection row reads "not computed" on every panel, which is honest and
  // useless for a building whose whole job is to be designed the moment it
  // opens.
  //
  // So the example carries an example's number, and it is written here as
  // exactly that: 0.30 of the live load sustained, the long-term age five years
  // or more (xi = 2.00) and the finishes going on at six months (xi = 1.20),
  // both read off figure (4-31) p.4-62. A real project gets none of this from
  // here - the fields are its own, with no default, and a project that has not
  // entered them says so on the row.
  p.setValue('slab', 'sustainedLiveFraction', 0.30);
  p.setValue('slab', 'zeta1', 2.00);
  p.setValue('slab', 'zeta2', 1.20);

  // The stair's landing, which the detailing reads and the page refuses by
  // name without.
  p.setValue('stair', 'landingSupport', 'beam');

  // The footings, by name: the numbers the footings screen writes as they are
  // typed, and the design refuses by name without them. The three that live on
  // the soil card are written there, through the one writer, so this fixture is
  // not an old project on the pages that print where a number came from.
  setSoilNumber(p, kSoilBearingKey, 250);
  setSoilNumber(p, kSoilFoundingDepthKey, 1.5);
  p.setValue('footings', 'cover', 50);
  p.setValue('footings', 'fcu', 30);
  p.setValue('footings', 'fy', 400);
  // The soil the reference site stands on. The engine fills in no typical value
  // for this one, so the building has to state it: 18 kN/m3 is the sand the
  // reference site is described as, not a default anybody gets.
  setSoilNumber(p, kSoilUnitWeightKey, 18.0);
  // The concrete's own weight is the project's own unit weight, not a second
  // number: the loads and the pad are the same concrete.
  p.setValue('footings', 'concreteDensity', 25.0);
}
