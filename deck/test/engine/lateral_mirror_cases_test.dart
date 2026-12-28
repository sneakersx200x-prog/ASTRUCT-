// cl 8-7-3-2-4: the accidental eccentricity works both ways.
//
// The push that turns the floor one way and the push that turns it the other
// are two cases. A single sign designs every column on one side of the twist,
// and the columns it leaves out are the ones the other sign loads.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';

const SeismicInput _stated = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.0, deadKN: 5200, liveKN: 1600, elasticDriftM: 0.005),
    SeismicStorey(heightM: 3.0, deadKN: 5200, liveKN: 1600, elasticDriftM: 0.009),
    SeismicStorey(heightM: 3.0, deadKN: 4800, liveKN: 1000, elasticDriftM: 0.012),
  ],
  planLengthM: 15,
  planWidthM: 12,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

Project _project() {
  final Project p = Project(name: 'mirror');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.modules[kSeismicModule] = <String, dynamic>{
    kSeismicInputKey: encodeSeismicInput(_stated),
  };
  return p;
}

void main() {
  test('each direction carries the push and its mirror', () {
    final LateralCases lc = lateralCasesOf(_project());
    expect(lc.isEmpty, isFalse);
    final List<LateralCase> cases = lc.cases;
    expect(cases, hasLength(4), reason: 'two directions, two signs each');
    for (final String axis in <String>['x', 'y']) {
      final List<LateralCase> ofAxis = cases
          .where((LateralCase c) => c.axis == axis)
          .toList();
      expect(ofAxis, hasLength(2), reason: 'axis $axis');
      final LateralCase plus = ofAxis.first;
      final LateralCase minus = ofAxis.last;
      expect(plus.storeyTorsionKNm, isNotEmpty);
      expect(minus.storeyTorsionKNm, hasLength(plus.storeyTorsionKNm.length));
      for (var i = 0; i < plus.storeyTorsionKNm.length; i++) {
        expect(minus.storeyTorsionKNm[i], closeTo(-plus.storeyTorsionKNm[i], 1e-9),
            reason: 'axis $axis storey $i: the mirror is the same moment, '
                'turned the other way');
      }
      expect(minus.name, contains('e negative'));
    }
  });
}
