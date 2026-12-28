// The horizontal force each footing has to hold, per column, from the lateral
// cases the project's own seismic input produces.
//
// Sliding and overturning were "not computed" on the footing screen because
// nothing handed them a horizontal force per footing. The building's base shear
// is not that number: it is the sum over every column, and dividing it by a
// count is a distribution nobody computed.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/engine/results/seismic_base_shear.dart';
import 'package:astruct/engine/input/loads/load_model.dart';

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

void main() {
  test('every column gets a horizontal force, and they add up to the base shear',
      () {
    final Project p = Project(name: 'footing lateral');
    p.setValue('slab', 'fcu', 30);
    p.setValue('slab', 'fy', 400);
    p.modules[kSeismicModule] = <String, dynamic>{
      kSeismicInputKey: encodeSeismicInput(_stated),
    };
    final BuildingModel m = BuildingModel(
        loads: LoadModel.reference(),
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 3,
      inputs: ProjectInputs(
        project: p,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );
    final Map<String, FootingLateral>? lateral =
        footingLateralOf(p, m, fcuMpa: 30);
    expect(lateral, isNotNull);
    expect(lateral!.length, 12, reason: 'a footing per column');
    for (final FootingLateral f in lateral.values) {
      expect(f.horizontalKN, greaterThan(0),
          reason: '${f.columnId}: no horizontal force, so no sliding check');
      expect(f.overturningKNm, greaterThan(0), reason: f.columnId);
    }

    // A sample: the interior column, which takes the largest share.
    final FootingLateral c5 = lateral['C5']!;
    // ignore: avoid_print
    print('C5: ${c5.caseName} H ${c5.horizontalKN.toStringAsFixed(1)} kN, '
        'overturning ${c5.overturningKNm.toStringAsFixed(1)} kNm, '
        'axial ${c5.axialKN.toStringAsFixed(1)} kN');

    // The equilibrium that says the numbers are the frame's and not a share of
    // a share: the columns' horizontal forces add up to the design base shear
    // the seismic module computed.
    // Signed, and per case: adding magnitudes counts the two directions as if
    // they pushed together, and a floor has both. The check is one case at a
    // time - every column's reaction under that case against the case's own
    // base shear.
    final LateralCases lc = lateralCasesOf(p);
    final Frame3Envelope e = frame3Envelope(
      m,
      fcuMpa: 30,
      lateralCases: lc.cases,
    );
    final double vb = designBaseShearKNOf(p)!;
    final LateralCase first = lc.cases.first;
    final double caseSum = e.footingByCase.values.fold(
      0.0,
      (double a, Map<String, FootingLateralKN> byCase) =>
          a + (byCase[first.name]?.horizontalXKN ?? 0),
    );
    // ignore: avoid_print
    print('${first.name}: sum of base reactions '
        '${caseSum.toStringAsFixed(1)} kN against V_b '
        '${vb.toStringAsFixed(1)} kN '
        '(${((caseSum - vb) / vb * 100).toStringAsFixed(1)}%)');
    expect((caseSum - vb).abs() / vb, lessThan(0.05),
        reason: 'the base reactions do not add up to the base shear');
 });

  test('a project with no lateral case gets null, not zeros', () {
    final Project p = Project(name: 'no lateral');
    p.setValue('slab', 'fcu', 30);
    p.setValue('slab', 'fy', 400);
    final BuildingModel m = BuildingModel(
        loads: LoadModel.reference(),
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 3,
      inputs: ProjectInputs(
        project: p,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );
    expect(footingLateralOf(p, m, fcuMpa: 30), isNull);
  });
}
