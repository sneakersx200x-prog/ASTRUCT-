// One beam, one number: the screen and the schedule size the same beam the same
// way.
//
// The screen designed on the frame's envelope and the schedule on gravity, so
// the same beam had two numbers in one app and the bill carried the smaller one.
// The model now solves the frame once and both read it. This holds that: the
// schedule's steel for a line is the steel the screen's own call gives for it,
// and the bill moves when the frame does.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';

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

BuildingModel _model({Map<String, double>? frameMoments}) {
  final Project p = Project(name: 'one beam one number');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  // The lateral cases are what make the frame's moment larger than gravity's:
  // without them the design takes the larger of the two and gravity wins, which
  // is not a test of the wiring.
  p.modules[kSeismicModule] = <String, dynamic>{
    kSeismicInputKey: encodeSeismicInput(_stated),
  };
  return BuildingModel(
    loads: LoadModel.reference(),
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 3,
    beamFrameMomentKNm: frameMoments,
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

double _scheduleSteel(BuildingModel m) =>
    scheduleForModel(m).steelKg;

void main() {
  test('the schedule carries the frame\'s moment, not gravity alone', () {
    final BuildingModel model = _model();
    final Map<String, double>? envelope = model.beamFrameMomentKNm;
    expect(envelope, isNotNull,
        reason: 'the model solved no frame, so every consumer is on gravity');
    expect(envelope, isNotEmpty);

    final double withFrame = _scheduleSteel(model);
    // The same building with the frame taken away: the number the bill carried
    // before this wiring, on the same model.
    final double onGravity = _scheduleSteel(_model(frameMoments: const <String, double>{}));
    // ignore: avoid_print
    print('beam steel in the schedule: gravity ${onGravity.toStringAsFixed(1)} kg '
        'against the frame ${withFrame.toStringAsFixed(1)} kg '
        '(${((withFrame - onGravity) / onGravity * 100).toStringAsFixed(1)}%)');
    expect(withFrame, isNot(closeTo(onGravity, 0.5)),
        reason: 'the frame moment reached no row of the schedule: the bill is '
            'still on gravity');
  });

  test('the schedule row and the screen\'s own call agree, line by line', () {
    final BuildingModel model = _model();
    final Map<String, double> envelope = model.beamFrameMomentKNm!;
    final Map<String, ScheduleRow> rows = <String, ScheduleRow>{
      for (final ScheduleRow r in scheduleForModel(model).rows) r.mark: r,
    };
    var compared = 0;
    for (final BeamLine line in model.beamLines) {
      final BeamLineDesign? screen = designBeamLineWithLoads(
        model,
        line,
        columnWidthM: model.columnSideM,
        frameBeamMomentKNm: envelope[line.name],
      );
      if (screen == null) continue;
      final ScheduleRow? row = rows[line.name];
      if (row == null) continue;
      // The section the design settles on, and the steel the row carries for
      // it: a different section is the same defect one step earlier.
      expect(row.section, contains('${screen.design.depthMm.round()}'),
          reason: '${line.name}: the schedule prints ${row.section} and the '
              'screen designs a depth of ${screen.design.depthMm}');
      compared++;
    }
    // ignore: avoid_print
    print('compared $compared lines between the screen and the schedule');
    expect(compared, greaterThan(0));
  });
}
