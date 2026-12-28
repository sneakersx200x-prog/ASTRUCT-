import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_combinations.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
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

void main() {
  test('probe: the combinations against the demand the design carries', () {
    final Project p = Project(name: 'combos');
    p.setValue('slab', 'fcu', 30);
    p.setValue('slab', 'fy', 400);
    p.modules[kSeismicModule] = <String, dynamic>{
      kSeismicInputKey: encodeSeismicInput(_stated),
    };
    final BuildingModel m = BuildingModel(
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 3,
      inputs: ProjectInputs(
        project: p,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );
    final LateralCases lc = lateralCasesOf(p);
    final Frame3Envelope e = frame3Envelope(m, fcuMpa: 30, lateralCases: lc.cases);
    final Map<String, ColumnCombinations> combos = columnCombinations(
      e,
      use: BuildingUse.residential,
      deadTotalKN: 15200,
      liveTotalKN: 4200,
    );
    final ColumnsDesign design = modelColumnDesign(
      m,
      const ColumnsConfig(
        fcu: 30,
        fy: 400,
        nFloors: 3,
        hGroundM: 3.0,
        hTypicalM: 3.0,
        topEndCase: ColumnEndCase.one,
        bottomEndCase: ColumnEndCase.one,
      ),
      const <String, double>{},
      null,
      null,
      const <String, int>{},
      null,
      lc.cases,
    );
    final Map<String, ColumnGroupResult> byCode = <String, ColumnGroupResult>{
      for (final ColumnGroupResult g in design.groups) g.code.split('-').first: g,
    };
    for (final String code in <String>['C5', 'C2', 'C1', 'C12']) {
      final ColumnGroupResult? g = byCode[code];
      final ColumnCombinations? c = combos['$code|1'];
      final ColumnCombinationDemand? gov = c?.governing;
      // ignore: avoid_print
      print('$code design: N ${g?.puKN.toStringAsFixed(0)} Mx ${g?.mxKNm.toStringAsFixed(0)} '
          'My ${g?.myKNm.toStringAsFixed(0)} | combination ${gov?.combinationId} '
          '(${gov?.page}): N ${gov?.axialKN.toStringAsFixed(0)} '
          'Mx ${gov?.mxKNm.toStringAsFixed(0)} My ${gov?.myKNm.toStringAsFixed(0)}');
    }
    // ignore: avoid_print
    print('C5 combinations: ${combos["C5|1"]?.demands.map((d) => "${d.combinationId}:N${d.axialKN.toStringAsFixed(0)}/M${d.resultantKNm.toStringAsFixed(0)}").join(" ")}');
  });
}
