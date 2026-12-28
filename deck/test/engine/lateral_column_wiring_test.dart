// What the lateral cases do to the columns, measured before anything walks on
// them.
//
// The cases come out of the seismic run the project itself states - not out of
// a number typed here - so the difference this prints is the difference the
// earthquake makes, and not the difference between two constants.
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
  test('the lateral cases come from the seismic run, not from a constant', () {
    final LateralCases lc = lateralCasesOf(_project());
    // ignore: avoid_print
    print(lc.notes.join('\n'));
    expect(lc.cases, isNotEmpty,
        reason: 'the seismic run gave no case: ${lc.sourceNote}');
    for (final LateralCase c in lc.cases) {
      expect(c.storeyForcesKN.length, 3);
      expect(c.storeyForcesKN.every((double f) => f > 0), isTrue,
          reason: 'a storey the earthquake does not push is not a storey');
    }
    // ignore: avoid_print
    print('cases: ${lc.cases.map((LateralCase c) => '${c.name} '
        '${c.storeyForcesKN.map((double f) => f.toStringAsFixed(1)).join("/")} kN').join(' | ')}');
  });

  test('what the columns cost with the earthquake in them', () {
    final Project p = _project();
    final BuildingModel m = _model(p);
    final LateralCases lc = lateralCasesOf(p);

    final ColumnsDesign gravity = modelColumnDesign(m, _cfg);
    final ColumnsDesign lateral = modelColumnDesign(
      m,
      _cfg,
      const <String, double>{},
      null,
      null,
      const <String, int>{},
      null,
      lc.cases,
    );

    double steel(ColumnsDesign d) =>
        d.groups.fold(0.0, (double a, ColumnGroupResult g) => a + g.steelKg);
    double concrete(ColumnsDesign d) =>
        d.groups.fold(0.0, (double a, ColumnGroupResult g) => a + g.concreteM3);

    final Map<String, ColumnGroupResult> before = <String, ColumnGroupResult>{
      for (final ColumnGroupResult g in gravity.groups) g.code: g,
    };
    var sizeChanged = 0;
    var steelChanged = 0;
    var worstSteelPct = 0.0;
    String worstCode = '';
    for (final ColumnGroupResult g in lateral.groups) {
      final ColumnGroupResult? b = before[g.code];
      if (b == null) continue;
      if (b.bMm != g.bMm || b.hMm != g.hMm) sizeChanged++;
      if ((g.steelKg - b.steelKg).abs() > 0.5) {
        steelChanged++;
        final double pct = b.steelKg == 0 ? 0 : (g.steelKg - b.steelKg) / b.steelKg * 100;
        if (pct.abs() > worstSteelPct.abs()) {
          worstSteelPct = pct;
          worstCode = g.code;
        }
      }
    }
    // ignore: avoid_print
    print('columns ${lateral.groups.length}: section moved in $sizeChanged, '
        'steel moved in $steelChanged; steel '
        '${steel(gravity).toStringAsFixed(0)} -> ${steel(lateral).toStringAsFixed(0)} kg '
        '(${((steel(lateral) - steel(gravity)) / steel(gravity) * 100).toStringAsFixed(1)}%), '
        'concrete ${concrete(gravity).toStringAsFixed(1)} -> '
        '${concrete(lateral).toStringAsFixed(1)} m3, worst $worstCode '
        '${worstSteelPct.toStringAsFixed(1)}%');
    for (final ColumnGroupResult g in lateral.groups) {
      final ColumnGroupResult? b = before[g.code];
      if (b == null) continue;
      // ignore: avoid_print
      print('${g.code}: ${b.bMm}x${b.hMm} -> ${g.bMm}x${g.hMm}  '
          'Pu ${b.puKN.toStringAsFixed(0)} -> ${g.puKN.toStringAsFixed(0)}  '
          'Mx ${b.mxKNm.toStringAsFixed(0)} -> ${g.mxKNm.toStringAsFixed(0)}  '
          'My ${b.myKNm.toStringAsFixed(0)} -> ${g.myKNm.toStringAsFixed(0)}  '
          'steel ${b.steelKg.toStringAsFixed(0)} -> ${g.steelKg.toStringAsFixed(0)} kg');
    }
    final loc = lateral.locations.firstWhere((l) => l.id == 1);
    // ignore: avoid_print
    print('C1 location: mx ${loc.mxKNm.toStringAsFixed(0)} my ${loc.myKNm.toStringAsFixed(0)} '
        'mxByStorey ${loc.mxByStoreyKNm.map((e) => e.toStringAsFixed(0)).join("/")} '
        'myByStorey ${loc.myByStoreyKNm.map((e) => e.toStringAsFixed(0)).join("/")} '
        'combo ${loc.combinationAxialKN?.map((e) => e.toStringAsFixed(0)).join("/")} '
        '${loc.combinationLabel}');
    final c5 = lateral.locations.firstWhere((l) => l.id == 5);
    // ignore: avoid_print
    print('C5 combo axial by storey ${c5.combinationAxialKN?.map((e) => e.toStringAsFixed(0)).join("/")} '
        '| reaction ${c5.reactionKN.toStringAsFixed(0)} | ${c5.combinationLabel}');
    expect(lateral.groups, isNotEmpty);
  });

  test('how many beams the same earthquake moves', () {
    final Project p = _project();
    final BuildingModel m = _model(p);
    final Frame3Envelope gravity = frame3Envelope(m, fcuMpa: 30);
    final Frame3Envelope lateral = frame3Envelope(
      m,
      fcuMpa: 30,
      lateralCases: lateralCasesOf(p).cases,
    );
    final Map<String, double> g = <String, double>{
      for (final BeamEnvelopeMoment b in gravity.beamMoments) b.label: b.maxMomentKNm,
    };
    var moved = 0;
    var worst = 0.0;
    String worstLabel = '';
    for (final BeamEnvelopeMoment b in lateral.beamMoments) {
      final double? before = g[b.label];
      if (before == null) continue;
      if ((b.maxMomentKNm - before).abs() > 0.5) {
        moved++;
        final double pct = before == 0 ? 0 : (b.maxMomentKNm - before) / before * 100;
        if (pct.abs() > worst.abs()) {
          worst = pct;
          worstLabel = b.label;
        }
      }
    }
    // ignore: avoid_print
    print('beams whose moment moved: $moved of ${lateral.beamMoments.length}; '
        'worst $worstLabel ${worst.toStringAsFixed(0)}%');
    expect(moved, greaterThan(0));
  });

  test('one direction at a time: how much of the growth is the two earthquakes '
      'designed together', () {
    final Project p = _project();
    final BuildingModel m = _model(p);
    final LateralCases lc = lateralCasesOf(p);
    double steel(ColumnsDesign d) =>
        d.groups.fold(0.0, (double a, ColumnGroupResult g) => a + g.steelKg);
    int worstSection(ColumnsDesign d) =>
        d.groups.map((ColumnGroupResult g) => g.hMm.toInt()).reduce((a, b) => a > b ? a : b);
    ColumnsDesign run(List<LateralCase> c) => modelColumnDesign(
          m,
          _cfg,
          const <String, double>{},
          null,
          null,
          const <String, int>{},
          null,
          c,
        );
    final ColumnsDesign both = run(lc.cases);
    final ColumnsDesign xOnly = run(<LateralCase>[lc.cases.first]);
    final ColumnsDesign yOnly = run(<LateralCase>[lc.cases.last]);
    // ignore: avoid_print
    print('steel both ${steel(both).toStringAsFixed(0)} kg (worst section '
        '${worstSection(both)}), x only ${steel(xOnly).toStringAsFixed(0)} '
        '(${worstSection(xOnly)}), y only ${steel(yOnly).toStringAsFixed(0)} '
        '(${worstSection(yOnly)})');
    expect(steel(xOnly), greaterThan(0));
  });
}
