// One beam, one number: the screen and the schedule must size it the same way.
//
// The beams screen hands the frame's own moment to the design; the schedule fed
// the bill did not, so the same beam was one thing on a page and another in the
// quantities. Both now read the model's single map, and this is the guard that
// they keep agreeing - no reference number needed, only that two readers of one
// beam give one answer.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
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

BuildingModel _model() {
  final Project p = Project(name: 'agree');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.modules[kSeismicModule] = <String, dynamic>{
    kSeismicInputKey: encodeSeismicInput(_stated),
  };
  return BuildingModel(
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
}

void main() {
  test('the model solves one frame and keeps it', () {
    final BuildingModel m = _model();
    final Map<String, double>? first = m.beamFrameMomentKNm;
    expect(first, isNotNull, reason: 'the project states fcu and its cases');
    expect(first, isNotEmpty);
    expect(identical(m.beamFrameMomentKNm, first), isTrue,
        reason: 'the map is solved once and kept, not solved per read');
  });

  test('the screen and the schedule size the same beam the same way', () {
    final BuildingModel m = _model();
    final BarSchedule schedule = scheduleForModel(m);
    final Map<String, ScheduleRow> byMember = <String, ScheduleRow>{
      for (final ScheduleRow r in schedule.rows)
        if (r.member.startsWith('Beam '))
          r.member.substring(5).split(RegExp(r'[ ,]')).first: r,
    };
    var compared = 0;
    for (final BeamLine line in m.beamLines) {
      final BeamLineDesign? screen = designBeamLineWithLoads(
        m,
        line,
        frameBeamMomentKNm: m.beamFrameMomentKNm?[line.name],
      );
      if (screen == null) continue;
      final ScheduleRow? row = byMember[line.name];
      if (row == null) continue;
      compared++;
      expect(row.section, contains(screen.design.depthMm.round().toString()),
          reason: '${line.name}: the schedule sizes a different depth');
    }
    expect(compared, greaterThan(0), reason: 'no beam reached both readers');
  });
}
