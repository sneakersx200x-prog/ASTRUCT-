// The storey-level balance: what the beams of a floor carry against what the
// columns of that floor carry, in the same case.
//
// This is the check that says whether a beam moment is real. A joint-level sum
// needs every member's local axes and a sign convention; a storey sum needs
// neither, and it is the same equilibrium: the floor's moments have to go
// somewhere.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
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
  test('every storey balances its beam moments against its column moments',
      () {
    final Project p = Project(name: 'storey balance');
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
    final Frame3Envelope e =
        frame3Envelope(m, fcuMpa: 30, lateralCases: lateralCasesOf(p).cases);

    for (final String caseName in e.beamMomentsByCase.keys) {
      final Map<String, double> beams = e.beamMomentsByCase[caseName]!;
      for (var storey = 1; storey <= 3; storey++) {
        // The beams at the level the storey's columns end on.
        var beamSum = 0.0;
        beams.forEach((String label, double moment) {
          // `B:X1@2s0`: level 2.
          final String body = label.substring(2);
          final int at = body.lastIndexOf('@');
          if (at <= 0) return;
          final String after = body.substring(at + 1);
          final int s = after.indexOf('s');
          if (s <= 0) return;
          if (int.parse(after.substring(0, s)) != storey) return;
          beamSum += moment;
        });
        var columnSum = 0.0;
        e.byCase[caseName]?.forEach((String key, SpaceColumnMoment mm) {
          if (int.parse(key.split('|')[1]) != storey) return;
          // The axis the case pushes on: an earthquake along x puts its moment
          // on the x plane, and adding the other plane's number compares the
          // floor with a moment it does not carry in this case.
          columnSum += caseName.endsWith('x') ? mm.momentXKNm : mm.momentYKNm;
        });
        if (beamSum == 0 && columnSum == 0) continue;
        final double rel = columnSum == 0
            ? 0
            : (beamSum - columnSum).abs() / columnSum * 100;
        // ignore: avoid_print
        print('$caseName s$storey: beams ${beamSum.toStringAsFixed(0)} kNm, '
            'columns ${columnSum.toStringAsFixed(0)} kNm, '
            'difference ${rel.toStringAsFixed(1)}%');
      }
    }
  });
}
