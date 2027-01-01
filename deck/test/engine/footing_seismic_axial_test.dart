// The footing's seismic axial: 0.90 D - Ev, with the vertical action carried
// down the columns in proportion to the dead each one brings.
//
// The two numbers that judge the wiring: a corner column and an interior column
// must not land on the same axial, and the shares must add back to Ev exactly.
// And with no dead, or no use, or no Ev, there is no number - not a zero.
//
// The Ev is not typed in by the footing: it comes from the project's own
// seismic run, the same run the seismic page prints.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/foundation/footing_seismic.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/footing_seismic.dart';
import 'package:astruct/engine/results/seismic_base_shear.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart'
    show LateralCase;
import 'package:astruct/engine/design/column/columns_config_of.dart';

import '../fixtures/cover_fixture.dart';
import '../support/footing_refusal.dart';

const _config = FootingsConfig(
qAllow: 250,
  foundingDepth: 1.5,
  fcu: 30,
  fy: 400,
  serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    );

const SeismicInput _stated = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  // Five rows for the five floors the model has. The table and the model
  // describe one building, and a seismic table one storey shorter is the
  // mismatch [footingStoreyMismatch] refuses.
  storeys: <SeismicStorey>[
    SeismicStorey(
        heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.004),
    SeismicStorey(
        heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(
        heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(
        heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(
        heightM: 3.2, deadKN: 3900, liveKN: 900, elasticDriftM: 0.009),
  ],
  planLengthM: 24,
  planWidthM: 14,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

/// His 15 x 12 m plan: three 5 m bays by two 6 m bays, five floors.
BuildingModel _model({Project? project, int floors = 5}) {
  final Project p = project ?? Project(name: 'footing seismic');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  // The building this fixture describes is a moment frame, so it is unbraced
  // in both directions (cl 6-4-2, p.6-41): 2 is unbraced, 1 is braced, and
  // absent is "nobody said". With nobody saying, the column engine refuses
  // every column - "bracing not stated in directions X and Y" - so the footing
  // set came back empty and every row below read an empty list. The bracing is
  // the project's own answer, and this fixture is a project.
  p.setValue('model', 'columnBraceX', 2);
  p.setValue('model', 'columnBraceY', 2);
  // The cover is the project's, and the column engine refuses a section whose
  // cover nobody stated: `columnsConfigOf` builds `coverMm = 0` when the project
  // has not written `cover/column`, `ColumnsConfig.missing` carries «the
  // concrete cover», and the refusal comes before the loads are looked at - so
  // every column was refused, the footing set came back empty, and each test
  // below read an empty list as an answer. The bracing above was already here
  // and was not the cause: this fixture is a project, and it states its cover
  // the way the reference building does.
  p.setValue('cover', 'column', testCoverMm);
  p.setValue('cover', 'beam', testCoverMm);
  p.setValue('cover', 'crackSection', 'second');
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: floors,
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

FootingsDesign _footings(BuildingModel model, FootingSeismic? seismic) =>
    footingsForModel(
      model,
      lateralCases: const [],
      seismic: seismic,
      config: _config,
      columnsConfig: columnsConfigOf(
      model: model,
      project: model.inputs?.project,
      fcu: _config.fcu,
      fy: _config.fy,
      lateralCases: const <LateralCase>[],
      seismicProject: false,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    ),
    );

void main() {
  final model = _model();
  const ev = 200.0;
  final withCase = _footings(
    model,
    const FootingSeismic(evKN: ev, use: BuildingUse.residential),
  );

  test('the footings carry a dead at the base', () {
    expect(withCase.inputs, isNotEmpty, reason: whyNoFootings(withCase));
    for (final i in withCase.inputs) {
      expect(i.deadKN, isNotNull, reason: i.code);
      expect(i.deadKN, greaterThan(0), reason: i.code);
    }
  });

  test('a corner column and an interior column do not get the same axial', () {
    final corner = withCase.inputs.firstWhere(
      (i) => i.type == FootingType.corner,
    );
    final interior = withCase.inputs.firstWhere(
      (i) => i.type == FootingType.interior,
    );
    expect(corner.deadKN!, lessThan(interior.deadKN!));
    expect(corner.seismicAxialKN, isNotNull);
    expect(interior.seismicAxialKN, isNotNull);
    expect(
      (corner.seismicAxialKN! - interior.seismicAxialKN!).abs(),
      greaterThan(1.0),
      reason: 'a corner and an interior column are not one number',
    );
    expect(corner.seismicAxialKN!, lessThan(interior.seismicAxialKN!));
  });

  test('the shares add back to Ev', () {
    final deadTotal = withCase.inputs.fold<double>(
      0,
      (a, i) => a + (i.deadKN ?? 0),
    );
    final axialSum = withCase.inputs.fold<double>(
      0,
      (a, i) => a + (i.seismicAxialKN ?? 0),
    );
    expect(axialSum, closeTo(0.90 * deadTotal - ev, 1e-6));
  });

  test('no use, no number', () {
    final noUse = _footings(model, const FootingSeismic(evKN: ev, use: null));
    for (final i in noUse.inputs) {
      expect(i.seismicAxialKN, isNull, reason: i.code);
    }
  });

  test('no Ev, no number', () {
    final noEv = _footings(
      model,
      const FootingSeismic(evKN: null, use: BuildingUse.residential),
    );
    for (final i in noEv.inputs) {
      expect(i.seismicAxialKN, isNull, reason: i.code);
      expect(i.deadKN, isNotNull, reason: 'the dead is still a recorded fact');
    }
  });

  test('no seismic case at all, no number', () {
    for (final i in _footings(model, null).inputs) {
      expect(i.seismicAxialKN, isNull, reason: i.code);
    }
  });

  test('the project that never had a seismic input gives no case', () {
    expect(footingSeismicOf(Project(name: 'never stated')), isNull);
  });

  test('the project with a stated run gives its own Ev and its own use', () {
    final p = Project(name: 'stated')
      ..modules[kSeismicModule] = <String, dynamic>{
        kSeismicInputKey: encodeSeismicInput(_stated),
      };
    final FootingSeismic? s = footingSeismicOf(p);
    expect(s, isNotNull);
    expect(s!.use, BuildingUse.residential);
    expect(s.evKN, isNotNull, reason: s.reason ?? '');
    expect(s.evKN!, greaterThan(0));
    expect(s.designBaseShearKN, isNotNull);
    expect(s.hasEv, isTrue);
  });

  test('the footings of a stated project come out with a seismic axial', () {
    final p = Project(name: 'stated')
      ..modules[kSeismicModule] = <String, dynamic>{
        kSeismicInputKey: encodeSeismicInput(_stated),
      };
    final design = _footings(_model(project: p), footingSeismicOf(p));
    expect(design.inputs, isNotEmpty, reason: whyNoFootings(design));
    final corner = design.inputs.firstWhere(
      (i) => i.type == FootingType.corner,
    );
    expect(corner.seismicAxialKN, isNotNull);
    expect(corner.deadKN, isNotNull);
  });

  test('the factors the project states reach the footing', () {
    final p = Project(name: 'stated')
      ..modules[kSeismicModule] = <String, dynamic>{
        kSeismicInputKey: encodeSeismicInput(_stated),
      };
    final design = _footings(_model(project: p), footingSeismicOf(p));
    for (final i in design.inputs) {
      expect(i.frictionCoefficient, 0.55, reason: i.code);
      expect(i.requiredSlidingFactor, 1.5, reason: i.code);
      expect(i.requiredOverturningFactor, 1.5, reason: i.code);
    }
    // And the rows blame nothing the project stated. This fixture gives the
    // footing no lateral case at all, so the honest note is that one: it used
    // to be read as «the horizontal load is missing», and the row is now
    // specific about which of the two is absent. What the test is about is the
    // factor, and the factor must not appear in the note.
    final eq = design.results.first.equilibrium!;
    expect(eq.sliding.noteEn, contains('no lateral case'));
    expect(eq.sliding.noteEn, isNot(contains('friction coefficient')));
    expect(eq.overturning.noteEn, contains('no lateral case'));
    expect(
      eq.overturning.noteEn,
      isNot(contains('required overturning factor')),
    );
  });

  test('the footing and the frame stand on one base shear', () {
    // Not two calculations of the same building: the footing's case is built
    // from the same report the frame reads, so the two numbers are one number.
    final p = Project(name: 'stated')
      ..modules[kSeismicModule] = <String, dynamic>{
        kSeismicInputKey: encodeSeismicInput(_stated),
      };
    expect(
      footingSeismicOf(p)!.designBaseShearKN,
      designBaseShearKNOf(p),
    );
    expect(footingSeismicOf(p)!.evKN, isNotNull);
  });

  test('a run that stops gives a reason, not a zero', () {
    const SeismicInput partial = SeismicInput(
      place: 'القاهرة',
      spectralType: SpectralType.type1,
      importance: ImportanceGroup.ii,
      use: BuildingUse.residential,
      system: StructuralSystem.momentFrames,
      ductility: DuctilityLevel.limited,
      storeys: <SeismicStorey>[
        SeismicStorey(
            heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.004),
      ],
      planLengthM: 24,
      planWidthM: 14,
      regularInPlan: true,
      regularInElevation: true,
    );
    final p = Project(name: 'refused')
      ..modules[kSeismicModule] = <String, dynamic>{
        kSeismicInputKey: encodeSeismicInput(partial),
      };
    final FootingSeismic? s = footingSeismicOf(p);
    expect(s, isNotNull, reason: 'the page was filled, so the case exists');
    expect(s!.evKN, isNull, reason: 'no soil class, so no spectrum');
    expect(s.reason, isNotNull);
    expect(s.reason, isNotEmpty);
    expect(s.hasEv, isFalse);
  });

  test('the seismic table and the model must be one building', () {
    // A five-storey seismic input on a six-storey model: Ev is the vertical
    // action of a building the footings do not stand under, so the set refuses
    // and names both counts. The refusal is not a skip of one column - it is
    // the whole set, because every row would share the wrong Ev.
    final p = Project(name: 'stated')
      ..modules[kSeismicModule] = <String, dynamic>{
        kSeismicInputKey: encodeSeismicInput(_stated),
      };
    final design =
        _footings(_model(project: p, floors: 6), footingSeismicOf(p));
    expect(design.inputs, isEmpty);
    expect(design.results, isEmpty);
    expect(design.skipped, isNotEmpty);
    expect(
      design.skipped.first.reasons.map((FootingReason r) => r.en).join("; "),
      'the seismic input is for 5 storeys and the model has 6',
    );
    expect(design.skipped.first.column, 'all');
  });

  test('one storey is said as one storey', () {
    expect(
      footingStoreyMismatch(1, 3),
      'the seismic input is for 1 storey and the model has 3',
    );
  });

  test('a count nobody recorded is not a mismatch', () {
    // A FootingSeismic formed without a storey count carries no claim about the
    // building's height, and an unrecorded number is not compared: the set is
    // designed and the missing count is not invented.
    final design = _footings(
      _model(floors: 6),
      const FootingSeismic(evKN: 200, use: BuildingUse.residential),
    );
    expect(design.inputs, isNotEmpty, reason: whyNoFootings(design));
    expect(design.skipped, isEmpty);
  });

  test('the page line says not computed, and names the clauses', () {
    final String line =
        footingEquilibriumLine(const <FootingEquilibrium?>[null]);
    // The meaning, not the sentence: the row says the check is not computed and
    // names the clauses. Pinning 'not computed yet' broke the moment the row got
    // more specific about what it is waiting for, which is a better row.
    expect(line, contains('not computed'));
    expect(line, contains('8-7-3-2-3'));
    expect(line, contains('8-7-3-2-4'));
  });

  test('the page line says computed only over a computed row', () {
    final FootingEquilibrium eq = footingEquilibrium(
      axialKN: 900,
      horizontalKN: 120,
      overturningMomentKNm: 300,
      footingBM: 2.4,
      frictionCoefficient: 0.55,
      requiredSlidingFactor: 1.5,
      requiredOverturningFactor: 1.5,
      padWeightKN: 100,
      soilWeightKN: 50,
    );
    expect(eq.computed, isTrue);
    expect(
      footingEquilibriumLine(<FootingEquilibrium?>[eq]),
      contains('are computed on the horizontal load'),
    );
  });

  test('the row says which combination sized it', () {
    // Both combinations are sized and the row names the one it stands on. With
    // one moment a smaller axial is a smaller pressure, so gravity wins on
    // pressure; the seismic combination wins as soon as it is the one that puts
    // the resultant outside the kern, which is what 0.90 D - E_v does.
    final gravity = FootingsDesign(_config, <FootingInput>[
      const FootingInput(
        code: 'G-G1',
        type: FootingType.interior,
        puKN: 1000,
        deadKN: 800,
        columnBMm: 500,
        columnHMm: 500,
        mxKNm: 60,
        myKNm: 0,
        seismicAxialKN: 700,
      ),
    ]).results.first;
    expect(gravity.governingCombination, 'gravity');
    expect(gravity.designAxialKN, 1000);

    final seismic = FootingsDesign(_config, <FootingInput>[
      const FootingInput(
        code: 'S-G1',
        type: FootingType.interior,
        puKN: 1000,
        deadKN: 800,
        columnBMm: 500,
        columnHMm: 500,
        mxKNm: 200,
        myKNm: 0,
        seismicAxialKN: 250,
      ),
    ]).results.first;
    expect(seismic.governingCombination, '0.90 D - E_v');
    expect(seismic.designAxialKN, 250);
    expect(seismic.kernRefusal, isNotNull);
  });
}
