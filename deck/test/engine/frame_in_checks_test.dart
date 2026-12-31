// The frame's lateral analysis is what every number above it rests on: if the
// storey forces do not add up to the base shear, the run does not close and
// nothing carried from it can be trusted. It ran, and it reached no row in the
// checks list at all.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

const SeismicInput _seismic = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.004),
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
  ],
  planLengthM: 15,
  planWidthM: 12,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

/// The reference building with a seismic run, so the frame has cases to close.
Project _withSeismic() {
  final Project base = referenceProject();
  return Project(
    name: 'seismic',
    modules: <String, Map<String, dynamic>>{
      ...base.modules,
      kSeismicModule: <String, dynamic>{
        kSeismicInputKey: encodeSeismicInput(_seismic),
      },
    },
  );
}

List<ElementCheck> _frameRows(AppState app) => checksForModel(app.reading()!)
    .where((ElementCheck r) => r.elementKey == 'Frame {0}')
    .toList();

void main() {
  test('a building with no seismic run says so by name', () {
    final app = AppState();
    app.openProject(referenceProject());
    final rows = _frameRows(app);
    expect(rows, hasLength(1),
        reason: 'the frame carries ${rows.length} rows in the checks list');
    final Check c = rows.single.check;
    expect(c.verdict, CheckVerdict.notComputed);
    expect(c.hasFillIn, isTrue,
        reason: 'no lateral case and no sentence naming what is missing');
  });

  test('with a seismic run, the storey forces are summed against the base '
      'shear', () {
    final app = AppState();
    app.openProject(_withSeismic());
    final reading = app.reading()!;
    expect(reading.lateralCases.cases, isNotEmpty);

    final rows = _frameRows(app);
    expect(rows, hasLength(1));
    final Check c = rows.single.check;
    expect(c.id, 'lateral_equilibrium');
    expect(c.value, isNotNull, reason: 'the sum is null: the row was not built');
    expect(c.value, closeTo(c.limit!, 1e-6));
    expect(c.verdict, CheckVerdict.pass,
        reason: 'the forces sum to ${c.value} and the base shear is ${c.limit}');
  });
}
