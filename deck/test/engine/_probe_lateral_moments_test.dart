import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/frame/frame3d.dart';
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
  test('probe: per storey moments and the shear they imply', () {
    final Project p = Project(name: 'probe');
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
    // The base shear the frame itself balances, against the case it was given.
    final ModelFrame3 mf = frame3ForModel(
      m,
      fcuMpa: 30,
      loads: <Frame3Load>[],
    );
    final r0 = mf.frame.solve();
    var rx = 0.0;
    var ry = 0.0;
    r0.reactions.forEach((int n, List<double> r) {
      rx += r[0];
      ry += r[1];
    });
    // ignore: avoid_print
    print('reactions gravity: sum Fx ${rx.toStringAsFixed(1)} Fy ${ry.toStringAsFixed(1)} '
        'over ${r0.reactions.length} nodes');
    final e = frame3Envelope(m, fcuMpa: 30, lateralCases: lc.cases);
    // ignore: avoid_print
    print('cases ${e.casesSolved.length}: ${e.casesSolved.join(", ")}');
    for (final m0 in e.moments) {
      // ignore: avoid_print
      print('${m0.columnId} s${m0.storey} Mx ${m0.momentXKNm.toStringAsFixed(0)} '
          '(${m0.governingCaseX}) My ${m0.momentYKNm.toStringAsFixed(0)} '
          '(${m0.governingCaseY})');
    }
  });
}
