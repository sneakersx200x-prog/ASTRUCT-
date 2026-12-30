// The joint's moments, written once.
//
// Measured on the reference building before this file existed: C8 at the first
// storey was 200.01 kN.m from the space frame, 59.47 from the plane frame's top
// envelope on its line, and the section was sized on a biaxial equivalent of
// 176.22. Three numbers for one joint, and the design read whichever solver the
// project happened to reach.
//
// These are the guards: the record exists, the design reads the record's number
// and not a second solve's, and a record with no joints says why it has none.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/frame/joint_moments.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart' show LateralCase;
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

const double _h = 3.2;

(Project, BuildingModel) _reference() {
  final Project p = Project(name: 'joints')
    ..modules['model'] = <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[6, 6],
      'floors': 5,
      'storeyHeights': <double>[_h, _h, _h, _h, _h],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'columnEndCase': 1,
      'brace': 'unbraced',
    }
    ..modules['loads'] = <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.995,
      'plaster': 0.4,
      'partitions': 1.0,
      'extra': 0.0,
      'roofFinishes': 2.0,
      'live': 2.0,
      'roofLive': 2.0,
    };
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 400);
  const double t = 0.14;
  final BuildingModel model = BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    storeyHeightM: _h,
    storeyHeights: const <double>[_h, _h, _h, _h, _h],
    columnSideM: 0.5,
    beamWidthM: 0.25,
    slabThicknessM: t,
    loads: LoadModel.of(
      const LoadsInputs(
        gConc: 25,
        tSlab: 140,
        finishes: 1.995,
        plaster: 0.4,
        partitions: 1.0,
        extra: 0.0,
        roofFinishes: 2.0,
        live: 2.0,
        roofLive: 2.0,
      ),
      slabThicknessM: t,
      wallKnm2: 11.024 / 2.96,
      wallHeightM: 2.96,
    ),
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
  const double area = 180;
  final double deadKN = 0.14 * 25 * area +
      (1.995 + 0.4 + 1.0) * area +
      93 * 0.25 * 0.5 * 25 +
      model.columns.length * 0.25 * _h * 25;
  p.modules[kSeismicModule] = <String, dynamic>{
    kSeismicInputKey: encodeSeismicInput(
      SeismicInput(
        place: 'القاهرة',
        spectralType: SpectralType.type1,
        soil: SoilClass.c,
        importance: ImportanceGroup.ii,
        use: BuildingUse.residential,
        system: StructuralSystem.momentFrames,
        ductility: DuctilityLevel.limited,
        storeys: <SeismicStorey>[
          for (var i = 0; i < 5; i++)
            SeismicStorey(
              heightM: _h,
              deadKN: i == 4
                  ? deadKN - 0.2 * (1.995 + 0.4 + 1.0) * area
                  : deadKN,
              liveKN: 2.0 * area,
              elasticDriftM: 0.004 + 0.001 * i,
            ),
        ],
        planLengthM: 15,
        planWidthM: 12,
        regularInPlan: true,
        regularInElevation: true,
        frictionCoefficient: 0.55,
        requiredOverturningFactor: 1.5,
        requiredSlidingFactor: 1.5,
      ),
    ),
  };
  return (p, model);
}

void main() {
  test('the record carries every joint the space frame reached', () {
    final (Project p, BuildingModel model) = _reference();
    final LateralCases lc = lateralCasesOf(p);
    final JointMoments j = jointMomentsOf(
      model,
      fcuMpa: 30,
      lateralCases: lc.cases,
      fcuForBeams: 30,
      fyForBeams: 400,
    );
    expect(j.ok, isTrue, reason: j.refusal);
    // Twelve columns over five storeys.
    expect(j.length, 60);
    expect(j.storeysOf('C8'), <int>[1, 2, 3, 4, 5]);
    final JointMoment? c8 = j.at('C8', 1);
    expect(c8, isNotNull);
    // The number the space frame wrote for this joint before the record
    // existed, so a change to the frame shows up here and not in a table.
    expect(c8!.mxKNm.toStringAsFixed(2), '200.01');
    expect(c8.myKNm.toStringAsFixed(2), '197.68');
    expect(c8.caseX, 'seismic x');
    // A joint nobody analysed is null, not a zero.
    expect(j.at('C99', 1), isNull);
    expect(j.at('C8', 9), isNull);
  });

  test('the column design reads the record, and the number does not move', () {
    final (Project p, BuildingModel model) = _reference();
    final LateralCases lc = lateralCasesOf(p);
    final ColumnsConfig cfg =
        columnsConfigOf(model: model, project: p, fcu: 30, fy: 400);
    final JointMoments j = jointMomentsOf(
      model,
      fcuMpa: 30,
      lateralCases: lc.cases,
      columnSideMmByCode: null,
      floorsPerGroup: cfg.floorsPerGroup,
      fcuForBeams: 30,
      fyForBeams: 400,
    );
    final ColumnsDesign own = modelColumnDesign(model, lc.cases, cfg);
    final ColumnsDesign fromRecord = modelColumnDesign(
      model,
      lc.cases,
      cfg,
      const <String, double>{},
      null,
      null,
      const <String, int>{},
      null,
      j,
    );

    // The same design whether the record is built inside or handed in: one
    // source, so the four readers cannot see four numbers.
    for (final String code in <String>['C5-G1', 'C8-G1', 'C12-G1']) {
      final ColumnGroupResult a =
          own.groups.firstWhere((ColumnGroupResult g) => g.code == code);
      final ColumnGroupResult b = fromRecord.groups
          .firstWhere((ColumnGroupResult g) => g.code == code);
      expect(b.mxKNm, a.mxKNm, reason: '$code mx');
      expect(b.myKNm, a.myKNm, reason: '$code my');
      expect(b.bMm, a.bMm, reason: '$code section');
    }
    expect(fromRecord.groups.first.mxKNm, greaterThan(0));
  });

  test('a record with no joints says why it has none', () {
    final (Project p, BuildingModel model) = _reference();
    final JointMoments noGrade = jointMomentsOf(
      model,
      fcuMpa: null,
      lateralCases: lateralCasesOf(p).cases,
    );
    expect(noGrade.ok, isFalse);
    expect(noGrade.isEmpty, isTrue);
    expect(noGrade.refusal, contains('concrete grade'));

    final JointMoments noCases = jointMomentsOf(
      model,
      fcuMpa: 30,
      lateralCases: const <LateralCase>[],
    );
    expect(noCases.ok, isFalse);
    expect(noCases.refusal, contains('lateral cases'));
  });
}
