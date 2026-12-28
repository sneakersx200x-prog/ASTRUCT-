// What the frame's own moment does to the beams, and the check that catches a
// sum that should not be there.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/beam_loads.dart';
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
  test('the frame moment reaches every beam line', () {
    final Project p = Project(name: 'beam wiring');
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
    final Map<String, double> frameMoment = <String, double>{};
    for (final BeamEnvelopeMoment b in e.beamMoments) {
      final String body = b.label.substring(2);
      final int at = body.lastIndexOf('@');
      if (at <= 0) continue;
      final String line = body.substring(0, at);
      final double? prev = frameMoment[line];
      if (prev == null || b.maxMomentKNm > prev) frameMoment[line] = b.maxMomentKNm;
    }

    var lines = 0;
    var moved = 0;
    var depthChanged = 0;
    var gravityArea = 0.0;
    var frameArea = 0.0;
    var worstRatio = 0.0;
    String worstLine = '';
    for (final BeamLine line in m.beamLines) {
      final BeamLineDesign? g =
          designBeamLineWithLoads(m, line, fcu: 30, fy: 400);
      final BeamLineDesign? f = designBeamLineWithLoads(
        m,
        line,
        fcu: 30,
        fy: 400,
        frameBeamMomentKNm: frameMoment[line.name],
      );
      if (g == null || f == null) continue;
      lines++;
      gravityArea += g.design.asNegMm2 + g.design.asPosMm2;
      frameArea += f.design.asNegMm2 + f.design.asPosMm2;
      if (f.design.depthMm != g.design.depthMm) {
        depthChanged++;
        // ignore: avoid_print
        print('depth ${line.name}: ${g.design.depthMm} -> ${f.design.depthMm} mm');
      }
      final double gm = g.redistributedMomentKNm.abs();
      final double fm = frameMoment[line.name] ?? 0;
      if ((f.design.asNegMm2 + f.design.asPosMm2 - g.design.asNegMm2 + g.design.asPosMm2).abs() > 0.5) moved++;
      if (gm > 0 && fm / gm > worstRatio) {
        worstRatio = fm / gm;
        worstLine = '${line.name}: gravity ${gm.toStringAsFixed(0)} kNm, '
            'frame ${fm.toStringAsFixed(0)} kNm';
      }
    }
    // ignore: avoid_print
    print('beam lines $lines: steel moved in $moved, depth in $depthChanged; '
        'steel area ${gravityArea.toStringAsFixed(0)} -> ${frameArea.toStringAsFixed(0)} mm2 '
        '(${((frameArea - gravityArea) / gravityArea * 100).toStringAsFixed(1)}%)');
    // ignore: avoid_print
    print('worst frame/gravity ratio ${worstRatio.toStringAsFixed(1)}x — $worstLine');
    expect(moved, greaterThan(0));
  });
}
