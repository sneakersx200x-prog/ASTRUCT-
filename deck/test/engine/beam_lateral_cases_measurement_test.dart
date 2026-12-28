// What the beams are missing while they are designed on gravity alone.
//
// The column screen now designs with the project's lateral cases. The beams
// still take their moment from a gravity solve (beam_loads.dart) and the frame's
// own beam moments are handed in only where a caller passes them. This measures
// the required steel area both ways on the same building.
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

import 'measurement_log.dart';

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
  final Project p = Project(name: 'beam cases');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.modules[kSeismicModule] = <String, dynamic>{
    kSeismicInputKey: encodeSeismicInput(_stated),
  };
  return p;
}

BuildingModel _model(Project p) => BuildingModel(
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

void main() {
  test('the beams: required steel area with and without the frame moments', () {
    final Project p = _project();
    final BuildingModel m = _model(p);
    final List<LateralCase> cases = lateralCasesOf(p).cases;
    final Frame3Envelope envelope = frame3Envelope(
      m,
      fcuMpa: 30,
      lateralCases: cases,
    );
    final Map<String, double> byLine = <String, double>{};
    for (final BeamEnvelopeMoment b in envelope.beamMoments) {
      final String body = b.label.substring(2);
      final int at = body.lastIndexOf('@');
      if (at <= 0) continue;
      final String line = body.substring(0, at);
      final double? prev = byLine[line];
      if (prev == null || b.maxMomentKNm > prev) byLine[line] = b.maxMomentKNm;
    }

    double gravity = 0;
    double withFrame = 0;
    var grew = 0;
    var beams = 0;
    for (final BeamLine line in m.beamLines) {
      final BeamLineDesign? g = designBeamLineWithLoads(m, line, fcu: 30, fy: 400);
      final BeamLineDesign? f = designBeamLineWithLoads(
        m,
        line,
        fcu: 30,
        fy: 400,
        frameBeamMomentKNm: byLine[line.name],
      );
      if (g == null || f == null) continue;
      final double ag = g.design.asPosMm2 + g.design.asNegMm2;
      final double af = f.design.asPosMm2 + f.design.asNegMm2;
      gravity += ag;
      withFrame += af;
      beams++;
      if (af > ag + 1e-6) grew++;
    }
    final double pct = gravity == 0 ? 0 : (withFrame - gravity) / gravity * 100;
    // ignore: avoid_print
    print('beams $beams: required steel area ${gravity.toStringAsFixed(0)} -> '
        '${withFrame.toStringAsFixed(0)} mm2 '
        '(${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(1)}%), $grew grew');
    recordMeasurement(
      'beam-lateral-cases',
      'Beam steel on gravity alone against the frame moments',
      <String>[
        'The same building as the column measurement: 3 storeys, 3x5 m by 2x6 m, '
            'Cairo seismic, four cases.',
        'Required steel area, gravity solve only: '
            '${gravity.toStringAsFixed(0)} mm2.',
        'With the frame\'s own beam end moments handed in: '
            '${withFrame.toStringAsFixed(0)} mm2 '
            '(${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(1)}%).',
        'Lines that grew: $grew of $beams.',
      ],
    );
    expect(beams, greaterThan(0));
  });
}
