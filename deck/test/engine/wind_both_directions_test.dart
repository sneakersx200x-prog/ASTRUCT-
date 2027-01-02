// The wind pushes on two directions, and the frames of each direction carry
// their own.
//
// The case was built once, along the axis the wind page's face gave: `wind/y`
// on the reference building. The frames along X were then designed with no
// lateral load at all - not a smaller load, a frame nobody checked - and the
// space frame said so in its own words, `19 case(s) with 2 missing`, naming
// `wind, along X`. A missing case is a sentence, and a sentence is not a
// design.
//
// The pressure is still computed once, from the face the wind page states; it
// is applied twice, because the plan has two directions and the faces are only
// the input to the pressure.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/joint_moments.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';

void main() {
  final Project p = referenceProject();
  final BuildingModel model = referenceBuilding(p);
  final LateralCases cases = lateralCasesOf(p, model: model);

  test('the wind is applied along both directions, at one pressure', () {
    final List<LateralCase> wind = cases.cases
        .where((LateralCase c) => c.name.startsWith('wind'))
        .toList();
    expect(wind.length, 2,
        reason: 'the wind cases are '
            '${cases.cases.map((LateralCase c) => c.name).toList()}');
    expect(wind.map((LateralCase c) => c.axis).toSet(), <String>{'x', 'y'});

    // One pressure, two directions: the storey forces are the same list. A
    // second, different set here would be a second wind calculation.
    expect(wind.first.storeyForcesKN, wind.last.storeyForcesKN);
    expect(wind.first.storeyForcesKN.every((double f) => f > 0), isTrue);
  });

  test('the space frame is left with no wind direction missing', () {
    final JointMoments j = jointMomentsOf(
      model,
      fcuMpa: 30,
      lateralCases: cases.cases,
    );
    expect(j.ok, isTrue, reason: j.refusal);
    // Two cases were missing before this: `wind, along X` and `seismic`. The
    // seismic one stays - the reference project is not seismic, and that is a
    // decision, not an omission - so the count falls to one and not to zero.
    expect(j.source.contains('20 case(s)'), isTrue, reason: j.source);
    expect(j.source.contains('1 missing'), isTrue,
        reason: 'the frame still reports a wind direction missing: ${j.source}');
  });
}
