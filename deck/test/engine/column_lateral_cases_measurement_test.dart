// What the columns screen was leaving out: the lateral cases.
//
// columns_screen.dart designed every column with modelColumnDesign(model,
// config) - no lateralCases - so a column in a seismic building was sized on
// gravity alone and its rows still read PASS. This measures the difference on
// the same building the wiring test uses.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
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

const ColumnsConfig _cfg = ColumnsConfig(
  fcu: 30,
  fy: 400,
  nFloors: 3,
  hGroundM: 3.0,
  hTypicalM: 3.0,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

Project _project() {
  final Project p = Project(name: 'lateral columns');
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
  test('the column steel with and without the lateral cases', () {
    final Project p = _project();
    final BuildingModel m = _model(p);
    final List<LateralCase> cases = lateralCasesOf(p).cases;
    expect(cases, isNotEmpty, reason: 'the project states a seismic case');

    final ColumnsDesign gravity = modelColumnDesign(m, _cfg);
    final ColumnsDesign lateral = modelColumnDesign(
      m,
      _cfg,
      const <String, double>{},
      null,
      null,
      const <String, int>{},
      null,
      cases,
    );

    double steel(ColumnsDesign d) =>
        d.groups.fold<double>(0, (double a, ColumnGroupResult g) => a + g.steelKg);
    final double sg = steel(gravity);
    final double sl = steel(lateral);
    final double pct = sg == 0 ? 0 : (sl - sg) / sg * 100;
    var bigger = 0;
    final Map<String, ColumnGroupResult> byCode = <String, ColumnGroupResult>{
      for (final ColumnGroupResult g in gravity.groups) g.code: g,
    };
    for (final ColumnGroupResult g in lateral.groups) {
      final ColumnGroupResult? b = byCode[g.code];
      if (b != null && (g.bMm > b.bMm || g.hMm > b.hMm)) bigger++;
    }
    // ignore: avoid_print
    print('cases ${cases.map((LateralCase c) => c.name).toList()}');
    // ignore: avoid_print
    print('column steel: gravity ${sg.toStringAsFixed(0)} kg -> with the cases '
        '${sl.toStringAsFixed(0)} kg (${pct >= 0 ? '+' : ''}'
        '${pct.toStringAsFixed(1)}%), $bigger of ${lateral.groups.length} '
        'groups bigger');

    recordMeasurement(
      'column-lateral-cases',
      'Column steel on gravity alone against the lateral cases',
      <String>[
        'The building of lateral_column_wiring_test: 3 storeys, 3x5 m by 2x6 m, '
            'ends case 1, Cairo seismic.',
        'Cases: ${cases.map((LateralCase c) => c.name).join(', ')}.',
        'Gravity only: ${sg.toStringAsFixed(0)} kg.',
        'With the cases: ${sl.toStringAsFixed(0)} kg '
            '(${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(1)}%).',
        'Sections bigger in $bigger of ${lateral.groups.length} groups.',
      ],
    );
    expect(lateral.groups, isNotEmpty);
  });
}
