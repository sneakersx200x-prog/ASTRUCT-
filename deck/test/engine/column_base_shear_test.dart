// The lateral force the frame produces at the base is the force the footing
// holds, and it is not the moment over the height.
//
// This file guards the relationship, not a field. The design path used to carry
// a second copy of the base shear on `ColumnGroupResult`; it was removed because
// the footing already reads the same number from the frame's own base reaction
// (`FootingLateralKN`), and two fields for one number end with one of them stale.
// What stays is the frame's member shear on `SpaceColumnMoment` and
// `ColumnEnvelopeMoment`, and the two statements below - which is what makes the
// removal safe rather than merely tidy.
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
  floorsPerGroup: 2,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

Project _project() {
  final Project p = Project(name: 'base shear');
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

Frame3Envelope _envelope(BuildingModel m, List<LateralCase> cases) =>
    frame3Envelope(
      m,
      fcuMpa: 30,
      floorsPerGroup: _cfg.floorsPerGroup,
      fcuForBeams: 30,
      fyForBeams: 400,
      lateralCases: cases,
    );

void main() {
  test('the frame\'s shear at the base is the reaction the footing holds', () {
    final Project p = _project();
    final BuildingModel m = _model(p);
    final LateralCases lc = lateralCasesOf(p);
    expect(lc.cases, isNotEmpty, reason: 'no lateral case to carry');
    final Frame3Envelope e = _envelope(m, lc.cases);

    final Map<String, ColumnEnvelopeMoment> atBase =
        <String, ColumnEnvelopeMoment>{
      for (final ColumnEnvelopeMoment mm in e.moments)
        if (mm.storey == 1) mm.columnId: mm,
    };
    expect(atBase, isNotEmpty);
    var checked = 0;
    for (final MapEntry<String, ColumnEnvelopeMoment> entry in atBase.entries) {
      final ColumnEnvelopeMoment mm = entry.value;
      final FootingLateralKN? f = e.footingByCase[entry.key]?[mm.governingCaseX];
      expect(f, isNotNull,
          reason: 'no base reaction for ${entry.key} in ${mm.governingCaseX}');
      // The frame's x axis is the footing's Z: the member's shear in the Z
      // plane is the horizontal force along x, and its Y shear is the force
      // along z.
      expect(mm.shearXKN, closeTo(f!.horizontalZKN.abs(), 1e-6),
          reason: '${entry.key}: member shear along x is not the base reaction');
      expect(mm.shearYKN, closeTo(f.horizontalXKN.abs(), 1e-6),
          reason: '${entry.key}: member shear along y is not the base reaction');
      checked++;
    }
    expect(checked, atBase.length);
  });

  test('the shear is the member\'s own, not the moment over the height', () {
    final Project p = _project();
    final BuildingModel m = _model(p);
    final LateralCases lc = lateralCasesOf(p);
    final Frame3Envelope e = _envelope(m, lc.cases);

    var matches = 0;
    var differs = 0;
    var worstRatio = 0.0;
    String worst = '';
    for (final ColumnEnvelopeMoment mm in e.moments) {
      if (mm.storey != 1) continue;
      final double heightM = _cfg.hGroundM;
      final double divided = mm.momentXKNm / heightM;
      if (mm.shearXKN <= 0 || divided <= 0) continue;
      final double ratio = mm.shearXKN / divided;
      if ((ratio - 1).abs() < 0.01) {
        matches++;
      } else {
        differs++;
        if ((ratio - 1).abs() > worstRatio) {
          worstRatio = (ratio - 1).abs();
          worst = '${mm.columnId}: V ${mm.shearXKN.toStringAsFixed(1)} kN '
              'against M/H ${divided.toStringAsFixed(1)} kN';
        }
      }
    }
    // ignore: avoid_print
    print('base shear against M/H: $differs differ, $matches within 1 per cent; '
        'worst $worst');
    expect(differs, greaterThan(0),
        reason: 'every column carries exactly its moment over its height, so '
            'the shear is that division and not the frame\'s own force');
  });
}
