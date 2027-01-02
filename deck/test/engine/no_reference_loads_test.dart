// A building nobody gave loads does not get the workbook's.
//
// `hasLoads` was written for this and read by nothing, and under it the model
// carried `LoadModel.reference()` whenever a caller passed no loads: a project
// that had entered nothing designed on his sheet's 12.853 kN/m2, and no screen
// said so. The getter is gone and the substitution is gone with it. What holds
// the rule now is the reader: a project with no loads reads as a model with no
// loads, every engine refuses by name, and the required-inputs card names each
// load that is missing.
//
// `BuildingModel.forTests` still carries the reference loads on purpose - a
// test that measures something else wants a known building - and
// `no_for_tests_in_lib_test` is what keeps that name out of `lib`.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';

/// The geometry of a building, and not one load.
Project _geometry() => Project(
  name: 'no loads',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.1, 3.1],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
  },
);

void main() {
  test('a project with geometry and no loads reads as a model with no loads',
      () {
    final BuildingModel? m = modelFor3D(_geometry());
    expect(m, isNotNull, reason: 'the geometry is entered, so there is a model');
    expect(
      m!.loads.factoredKnm2,
      isNull,
      reason: '12.853 kN/m2 here is his sheet\'s building, not this one',
    );
    expect(m.designLoadMissing, isNotNull);
    expect(
      m.designLoadMissing,
      contains('the live load'),
      reason: 'the refusal names what is missing in words, not as a blank',
    );
    expect(m.designLoadMissing, contains('the dead load'));
  });

  test('the reference loads are only what a caller asks for by name', () {
    // The test path says so in its own name, and it is the only place the
    // workbook's numbers are reached without being asked for.
    final BuildingModel m = BuildingModel.forTests(
      xSpans: <double>[5, 5],
      ySpans: <double>[6, 6],
      floors: 2,
      storeyHeights: <double>[3.1, 3.1],
    );
    expect(m.loads.factoredKnm2, isNotNull);
    // And the production path, handed the reference by name, carries it.
    final BuildingModel named = BuildingModel.forTests(
      xSpans: <double>[5, 5],
      ySpans: <double>[6, 6],
      floors: 2,
      storeyHeights: <double>[3.1, 3.1],
      loads: LoadModel.reference(),
    );
    expect(named.loads.factoredKnm2, m.loads.factoredKnm2);
  });
}
