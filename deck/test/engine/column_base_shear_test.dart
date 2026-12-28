// The horizontal load reaches the group that stands on the footing.
//
// The frame solves the members and knows the shear each one carries; the column
// design used to take the moment and leave the shear behind, so the footing had
// nothing to hold and no number to check its sliding against. This file holds
// the three things that make that shear usable: it is there, it is the member's
// own and not the moment over the height, and it is null when no frame was
// solved instead of a zero.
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
  // Two floors to a group, so the design has a group above the base: a shear
  // that is null everywhere proves nothing about where it sits.
  floorsPerGroup: 2,
  hGroundM: 3.0,
  hTypicalM: 3.0,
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
  test('the base shear is on the group at the base, and only there', () {
    final Project p = _project();
    final BuildingModel m = _model(p);
    final LateralCases lc = lateralCasesOf(p);
    expect(lc.cases, isNotEmpty, reason: 'no lateral case to carry');

    final ColumnsDesign d = modelColumnDesign(
      m,
      _cfg,
      const <String, double>{},
      null,
      null,
      const <String, int>{},
      null,
      lc.cases,
    );
    expect(d.groups, isNotEmpty);

    var withShear = 0;
    var nullAboveBase = 0;
    for (final ColumnGroupResult g in d.groups) {
      final bool atBase = g.group == 1;
      if (atBase) {
        expect(g.baseShearXKN, isNotNull,
            reason: '${g.code} stands on a footing and carries no shear');
        expect(g.baseShearYKN, isNotNull, reason: '${g.code} has no shear in y');
        expect(g.baseShearXKN! + g.baseShearYKN!, greaterThan(0),
            reason: '${g.code} carries a zero shear: no frame reached it');
        withShear++;
      } else {
        expect(g.baseShearXKN, isNull,
            reason: '${g.code} is not at the base and claims a base shear');
        nullAboveBase++;
      }
    }
    // ignore: avoid_print
    print('groups: ${d.groups.length}; base shear on $withShear, null above on '
        '$nullAboveBase');
    expect(withShear, greaterThan(0));
    expect(nullAboveBase, greaterThan(0),
        reason: 'every group is group 1, so this test proves nothing about '
            'where the shear sits');
  });

  test('the shear is the member\'s own, not the moment over the height', () {
    final Project p = _project();
    final BuildingModel m = _model(p);
    final LateralCases lc = lateralCasesOf(p);
    final ColumnsDesign d = modelColumnDesign(
      m,
      _cfg,
      const <String, double>{},
      null,
      null,
      const <String, int>{},
      null,
      lc.cases,
    );

    final Frame3Envelope e = frame3Envelope(
      m,
      fcuMpa: 30,
      floorsPerGroup: _cfg.floorsPerGroup,
      fcuForBeams: 30,
      fyForBeams: 400,
      lateralCases: lc.cases,
    );
    final Map<String, ColumnEnvelopeMoment> atBase = <String, ColumnEnvelopeMoment>{
      for (final ColumnEnvelopeMoment mm in e.moments)
        if (mm.storey == 1) mm.columnId: mm,
    };

    var matches = 0;
    var differs = 0;
    var worstRatio = 0.0;
    String worst = '';
    for (final ColumnGroupResult g in d.groups) {
      if (g.group != 1) continue;
      final String columnId = g.code.split('-').first.substring(1);
      final ColumnEnvelopeMoment? mm = atBase['C$columnId'];
      expect(mm, isNotNull, reason: 'no envelope entry at storey 1 for $columnId');
      // The group carries what the member carries: same number, same direction.
      expect(g.baseShearXKN, closeTo(mm!.shearXKN.abs(), 1e-9),
          reason: '${g.code} does not carry the member shear the frame solved');
      expect(g.baseShearYKN, closeTo(mm.shearYKN.abs(), 1e-9));

      // And it is not the moment divided by the height. A frame column shares
      // its shear with the beams at both ends, so the division overstates it on
      // every member that has a beam above it.
      final double heightM = g.groupHeightM;
      if (heightM <= 0) continue;
      final double divided = g.mxKNm / heightM;
      if (g.baseShearXKN! > 0 && divided > 0) {
        final double ratio = g.baseShearXKN! / divided;
        if ((ratio - 1).abs() > worstRatio) {
          worstRatio = (ratio - 1).abs();
          worst = '${g.code}: V ${g.baseShearXKN!.toStringAsFixed(1)} kN '
              'against M/H ${divided.toStringAsFixed(1)} kN';
        }
        if ((ratio - 1).abs() < 0.01) {
          matches++;
        } else {
          differs++;
        }
      }
    }
    // ignore: avoid_print
    print('base shear against M/H: $differs differ, $matches within 1 per cent; '
        'worst $worst');
    expect(differs, greaterThan(0),
        reason: 'every column carries exactly its moment over its height, so '
            'the shear in the group is that division and not the frame\'s');
  });

  test('no frame, no shear: null and not a zero', () {
    final Project p = _project();
    final BuildingModel m = _model(p);
    final ColumnsDesign gravity = modelColumnDesign(m, _cfg);
    expect(gravity.groups, isNotEmpty);
    for (final ColumnGroupResult g in gravity.groups) {
      expect(g.baseShearXKN, isNull,
          reason: '${g.code} has a base shear with no frame solved');
      expect(g.baseShearYKN, isNull, reason: '${g.code} has a base shear in y');
    }
  });

  test('the base shear is the force the base holds', () {
    // The column's shear at the base and the reaction at the base node are the
    // same force read from two ends of one solve. If they disagree, the shear
    // that reached the group is not the one the footing will be designed for.
    final Project p = _project();
    final BuildingModel m = _model(p);
    final LateralCases lc = lateralCasesOf(p);
    final ColumnsDesign d = modelColumnDesign(
      m,
      _cfg,
      const <String, double>{},
      null,
      null,
      const <String, int>{},
      null,
      lc.cases,
    );
    final Frame3Envelope e = frame3Envelope(
      m,
      fcuMpa: 30,
      floorsPerGroup: _cfg.floorsPerGroup,
      fcuForBeams: 30,
      fyForBeams: 400,
      lateralCases: lc.cases,
    );
    final Map<String, ColumnEnvelopeMoment> atBase =
        <String, ColumnEnvelopeMoment>{
      for (final ColumnEnvelopeMoment mm in e.moments)
        if (mm.storey == 1) mm.columnId: mm,
    };
    var checked = 0;
    for (final ColumnGroupResult g in d.groups) {
      if (g.group != 1) continue;
      final String columnId = g.code.split('-').first.substring(1);
      final ColumnEnvelopeMoment? mm = atBase['C$columnId'];
      if (mm == null) continue;
      final FootingLateralKN? f =
          e.footingByCase['C$columnId']?[mm.governingCaseX];
      expect(f, isNotNull,
          reason: 'no base reaction for $columnId in ${mm.governingCaseX}');
      // The frame's x axis is the footing's Z: the member's shear in the Z
      // plane is the horizontal force along x.
      expect(g.baseShearXKN, closeTo(f!.horizontalZKN.abs(), 1e-6),
          reason: '${g.code}: column shear along x is not the base reaction');
      expect(g.baseShearYKN, closeTo(f.horizontalXKN.abs(), 1e-6),
          reason: '${g.code}: column shear along y is not the base reaction');
      checked++;
    }
    expect(checked, greaterThan(0));
  });
}
