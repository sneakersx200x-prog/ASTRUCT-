// The frame's refusal is a sentence the engineer can act on, and it comes out
// of every door as a value.
//
// `frame3ForModel` throws when a beam line has no design, and the sentence it
// throws names the lines. A caller that lets it through dies with `Bad state`
// on a building one input short of a design - which is what the seismic page
// did. The wrapper returns the same sentence as a value.
//
// The fixture is the reference building with the steel grade taken away: the
// beam lines then have no design, and all seven of them are named. A model
// built with `beamWidthMm: 0` does NOT refuse - the builder designs the line
// anyway - so a test on that fixture would pass on a frame that never throws.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/frame/joint_moments.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';

/// The reference building with no steel grade for the beams: seven lines, none
/// designed.
({Project project, BuildingModel model}) _undesigned() {
  final Project p = referenceProject();
  p.setValue('slab', 'fy', null);
  return (project: p, model: referenceBuilding(p));
}

void main() {
  test('the engine still throws, and the sentence names every line', () {
    final ({Project project, BuildingModel model}) f = _undesigned();
    expect(
      () => frame3ForModel(f.model, fcuMpa: 30),
      throwsA(
        isA<StateError>().having(
          (StateError e) => e.message,
          'message',
          allOf(contains('not designed'), contains('X1'), contains('Y4')),
        ),
      ),
    );
  });

  test('the wrapper gives the same sentence back as a value', () {
    final ({Project project, BuildingModel model}) f = _undesigned();
    final Frame3Attempt a = attemptFrame3ForModel(f.model, fcuMpa: 30);
    expect(a.ok, isFalse);
    expect(a.frame, isNull);
    expect(a.refusal, contains('not designed'));
    for (final String line in <String>['X1', 'X2', 'X3', 'Y1', 'Y2', 'Y3', 'Y4']) {
      expect(a.refusal, contains(line), reason: '${a.refusal}');
    }
  });

  test('the joint moments refuse by name instead of throwing', () {
    // This is the second door, and its reader was already there: the column
    // design reads `JointMoments.ok` and refuses on it. Before the wrapper the
    // throw went past that reader and killed the design instead.
    final ({Project project, BuildingModel model}) f = _undesigned();
    final LateralCases cases = lateralCasesOf(f.project, model: f.model);
    final JointMoments j = jointMomentsOf(
      f.model,
      fcuMpa: 30,
      lateralCases: cases.cases,
    );
    expect(j.ok, isFalse);
    expect(j.refusal, contains('not designed'), reason: j.refusal);
  });

  test('a model that designs still gives a frame', () {
    // The wrapper is not a refusal generator: the reference building, with its
    // grades, solves.
    final Project p = referenceProject();
    final BuildingModel m = referenceBuilding(p);
    final Frame3Attempt a = attemptFrame3ForModel(m, fcuMpa: 30);
    expect(a.ok, isTrue, reason: a.refusal);
    expect(a.frame, isNotNull);
  });
}
