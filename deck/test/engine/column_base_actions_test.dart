// The lateral force reaching each column's base, from the frame's own reactions.
//
// The number a footing is designed on is not V_b divided by the number of
// columns: the storey force goes on the floor, the space frame solves, and each
// column takes what its stiffness takes (8-7-3-2-3 item 5 p.138).
//
// The distribution is only usable if it adds back to its source. On this model
// it does not: the base reactions sum to -2912.00 kN against a case force of
// 1477.39 kN, so the footing is left not computed and this file records the
// defect rather than papering over it. The day the sum returns the case force,
// the assertion below flips and says the wiring can start.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/frame/frame3d.dart';
import 'package:astruct/engine/design/frame/stiffness_factors.dart';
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
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.004),
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(heightM: 3.2, deadKN: 3900, liveKN: 900, elasticDriftM: 0.009),
  ],
  planLengthM: 24,
  planWidthM: 14,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

BuildingModel _model(Project p) => BuildingModel.forTests(
  xSpans: const <double>[5, 5, 5],
  ySpans: const <double>[6, 6],
  floors: 5,
  inputs: ProjectInputs(
    project: p,
    beamWidthMm: 250,
    columnLeastDimensionMm: 500,
  ),
);

void main() {
  final Project p = Project(name: 'base actions')
    ..modules[kSeismicModule] = <String, dynamic>{
      kSeismicInputKey: encodeSeismicInput(_stated),
    };
  final BuildingModel model = _model(p);
  final LateralCases lateral = lateralCasesOf(p);

  test('the seismic cases exist for this project', () {
    expect(lateral.isEmpty, isFalse, reason: lateral.reason ?? '');
    expect(lateral.cases, hasLength(2));
  });

  test('the case reaches the columns, and it is not an equal share', () {
    final LateralBaseActions a = columnBaseActionsForCase(
      model,
      lateral.cases.first,
      fcuMpa: 30,
      fcuForBeams: 30,
      fyForBeams: 400,
    );
    expect(a.reason, isNull, reason: a.reason ?? '');
    expect(a.columns, hasLength(model.columns.length));
    final List<double> shears = <double>[
      for (final ColumnBaseAction c in a.columns) c.shearKN,
    ];
    final double least = shears.reduce((x, y) => x < y ? x : y);
    final double most = shears.reduce((x, y) => x > y ? x : y);
    expect(most, greaterThan(least), reason: 'stiffness decides, not a split');
  });

  test('the distribution adds back to its source, and the number is printed',
      () {
    final LateralBaseActions a = columnBaseActionsForCase(
      model,
      lateral.cases.first,
      fcuMpa: 30,
      fcuForBeams: 30,
      fyForBeams: 400,
    );
    final ModelFrame3 probe = frame3ForModel(
      model,
      fcuMpa: 30,
      fcuForBeams: 30,
      fyForBeams: 400,
    );
    final double applied = lateralLoads(
      model,
      probe,
      lateral.cases.first,
      StiffnessFactors.cracked.wall,
    ).fold<double>(0, (double s, Frame3Load l) => s + l.fx);

    // ignore: avoid_print
    print(
      'BASE ACTIONS ${a.caseName}: applied=${applied.toStringAsFixed(2)} kN '
      'sumShear=${a.sumShearKN.toStringAsFixed(2)} kN '
      'caseForce=${a.caseForceKN?.toStringAsFixed(2)} kN '
      'diff=${a.differenceKN?.toStringAsFixed(2)} addsUp=${a.addsUp}',
    );

    // ignore: avoid_print
    print('PER COLUMN ' +
        <String>[
          for (final ColumnBaseAction c in a.columns)
            '${c.columnId}=${c.shearKN.toStringAsFixed(6)}',
        ].join(' | '));
    final ModelFrame3 dbg = frame3ForModel(
      model,
      fcuMpa: 30,
      fcuForBeams: 30,
      fyForBeams: 400,
      spanLiveFactor: (String _, int __) => 1.0,
      loads: lateralLoads(model, probe, lateral.cases.first, StiffnessFactors.cracked.wall),
    );
    final Frame3Result rr = dbg.frame.solve();
    // ignore: avoid_print
    print('RAW first three: ' +
        <String>[
          for (var k = 0; k < 3 && k < model.columns.length; k++)
            '${model.columns[k].id}@node${dbg.nodeOf[0][k]} -> ${rr.reactions[dbg.nodeOf[0][k]]}',
        ].join(' | '));

    // The applied load is the case's own force: the loads put on the floor add
    // up to it, so the frame is being asked for the right building.
    expect(applied, closeTo(a.caseForceKN!, 1e-6));
    // What comes back at the bases does not. Until it does, no footing takes a
    // horizontal load from here: a share that does not return its source is a
    // wrong share, and the row says not computed instead.
    expect(
      a.addsUp,
      isTrue,
      reason: 'the reactions add to ${a.sumShearKN} against a case force of '
          '${a.caseForceKN}: if this now adds up, the wiring can start and this '
          'test should assert it instead',
    );
  });
}
