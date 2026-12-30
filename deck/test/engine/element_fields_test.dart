// The two inputs an element adds for a check that cannot run without them, and
// the three rows they unblock.
//
// The rule the tests hold: a row that waits on a field says which field, in the
// page's language, and computes the moment the field holds a number. A field
// that reaches the screen and not the engine is a field that changes nothing.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

import 'package:astruct/engine/design/beam/beam_engine.dart';
import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/input/project/element_fields.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

Project _project() => Project(name: 'a building');

PileCapInput _cap() => const PileCapInput(
  exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 420, maxAggregateMm: 20);

CapCheck _row(PileCapResult result, String name) =>
    result.checks.firstWhere((CapCheck c) => c.name == name);

BeamResult _beam({double supportWidthMm = 0, bool assumed = false}) =>
    designBeam(
  width: 250,
  depth: 600,
  fys: 240,
          fcu: 30,
  fy: 420,
  cover: 50,
  bottomBar: 16,
  topBar: 12,
  stirrup: 8,
  muPos: 60,
  muNegLeft: 40,
  muNegRight: 40,
  qSupport: 90,
  supportWidthMm: supportWidthMm,
  supportWidthAssumed: assumed,
);

void main() {
  tearDown(clearLanguageOverride);

  group('the field itself', () {
    test('carries a module, a key, a unit and a range, and a name in both '
        'languages', () {
      expect(kCapServiceLoadKN.module, 'pileCap');
      // The key the screen writes. It was 'serviceLoadKN', a key no screen
      // ever stored, so the reader read an empty box and the cap's two service
      // rows stayed not computed on a project that had entered the load.
      expect(kCapServiceLoadKN.key, 'ps');
      expect(kCapServiceLoadKN.unit, 'kN');
      expect(kCapServiceLoadKN.min, lessThan(kCapServiceLoadKN.max));
      expect(kCapServiceLoadKN.label, 'Service axial load on the cap');
      useLanguageForSession('ar');
      expect(kCapServiceLoadKN.label, 'حمل الخدمة الرأسي على الهامة');

      expect(kBeamSupportWidthMm.unit, 'mm');
      expect(kBeamSupportWidthMm.label, 'عرض ركيزة الارتكاز');
    });

    test('refuses what it cannot use, and says why in words', () {
      expect(kCapServiceLoadKN.validate(null)!.problem, FieldProblem.missing);
      expect(kCapServiceLoadKN.validate('')!.problem, FieldProblem.missing);
      expect(
        kCapServiceLoadKN.validate('كتير')!.problem,
        FieldProblem.notANumber,
      );
      expect(kCapServiceLoadKN.validate(0)!.problem, FieldProblem.belowRange);
      expect(kCapServiceLoadKN.validate(-5)!.problem, FieldProblem.belowRange);
      expect(
        kCapServiceLoadKN.validate(900000)!.problem,
        FieldProblem.aboveRange,
      );
      expect(kCapServiceLoadKN.validate(2100), isNull);
      expect(kCapServiceLoadKN.validate('2100'), isNull);

      final String message = kCapServiceLoadKN.validate(0)!.message;
      expect(message, contains('Service axial load on the cap'));
      expect(message, contains('1'));
      expect(message, contains('500000'));
      expect(message, contains('kN'));
      useLanguageForSession('ar');
      expect(
        kCapServiceLoadKN.validate(0)!.message,
        contains('حمل الخدمة الرأسي على الهامة'),
      );
    });

    test('stores into the project and reads back', () {
      final Project p = _project();
      kCapServiceLoadKN.store(p, 2100);
      expect(kCapServiceLoadKN.read(p), 2100);
      expect(kBeamSupportWidthMm.read(p), isNull);
    });
  });

  group('the rule for any missing field', () {
    test('an entered value passes or fails on its own comparison', () {
      expect(verdictUnder(CheckVerdict.pass, FieldStanding.entered),
          CheckVerdict.pass);
      expect(verdictUnder(CheckVerdict.fail, FieldStanding.entered),
          CheckVerdict.fail);
    });

    test('an assumed value is held in review, and a failure is not softened',
        () {
      expect(verdictUnder(CheckVerdict.pass, FieldStanding.assumed),
          CheckVerdict.review);
      expect(verdictUnder(CheckVerdict.fail, FieldStanding.assumed),
          CheckVerdict.fail);
    });

    test('a missing value is not computed, whatever the comparison would say',
        () {
      expect(verdictUnder(CheckVerdict.pass, FieldStanding.missing),
          CheckVerdict.notComputed);
      expect(verdictUnder(CheckVerdict.fail, FieldStanding.missing),
          CheckVerdict.notComputed);
    });
  });

  group('the cap', () {
    test('says the two service rows are not computed and names the field '
        'before it is entered', () {
      final PileCapResult result = designPileCap(_cap())!;
      for (final String name in <String>['PILE CAPACITY', 'PILE IN UPLIFT']) {
        final CapCheck row = _row(result, name);
        expect(row.verdict, CapVerdict.notComputed, reason: name);
        expect(row.note, contains(kCapServiceLoadKN.labelEn), reason: name);
      }
      expect(
        _row(result, 'PILE CAPACITY').note,
        contains(kCapServiceLoadKN.unit),
      );
    });

    test('computes both the moment the field is entered', () {
      final Project p = _project();
      kCapServiceLoadKN.store(p, 2100);
      final PileCapResult result = designPileCap(_cap().withProjectFields(p))!;

      final CapCheck capacity = _row(result, 'PILE CAPACITY');
      expect(capacity.verdict, isNot(CapVerdict.notComputed));
      expect(capacity.demand, isNotNull);
      expect(capacity.capacity, 1500);
      expect(capacity.ratio, isNotNull);

      final CapCheck uplift = _row(result, 'PILE IN UPLIFT');
      expect(uplift.verdict, isNot(CapVerdict.notComputed));
    });

    test('every key the screen saves is read back into the cap', () {
      // One value per key, each distinct, so a key read into the wrong field
      // cannot pass: the cap is the project's cap and not the constructor's.
      final Project p = _project();
      const Map<String, double> saved = <String, double>{
        'length': 6000,
        'width': 5400,
        'thickness': 1700,
        'cover': 80,
        'column': 700,
        'pu': 7000,
        'ps': 4200,
        'pileDia': 800,
        'pileCount': 5,
        'pileCapacity': 1800,
        'bottomBar': 22,
        'fcu': 35,
        'fy': 450,
        'aggregate': 25,
      };
      expect(saved.keys.toSet(), kPileCapKeys.toSet(),
          reason: 'the screen and the reader are two ends of one key list');
      for (final MapEntry<String, double> e in saved.entries) {
        p.put(StorageKey.of(kPileCapModule, e.key)!,  e.value);
      }

      final PileCapInput i = _cap().withProjectFields(p);
      expect(i.lengthMm, 6000);
      expect(i.widthMm, 5400);
      expect(i.thicknessMm, 1700);
      expect(i.coverMm, 80);
      expect(i.columnXMm, 700);
      expect(i.columnYMm, 700);
      expect(i.puKn, 7000);
      expect(i.psKn, 4200);
      expect(i.pileDiameterMm, 800);
      expect(i.pileCount, 5);
      expect(i.pileCapacityKn, 1800);
      expect(i.bottomBarMm, 22);
      expect(i.fcu, 35);
      expect(i.fy, 450);
      expect(i.maxAggregateMm, 25);
    });

    test('a project with nothing stored leaves the cap as it was', () {
      final PileCapInput before = _cap();
      final PileCapInput after = before.withProjectFields(_project());
      expect(after.lengthMm, before.lengthMm);
      expect(after.puKn, before.puKn);
      expect(after.psKn, isNull);
    });

    test('the field reaches the engine and nothing else is invented', () {
      final Project p = _project();
      kCapServiceLoadKN.store(p, 2100);
      final PileCapInput i = _cap().withProjectFields(p);
      expect(i.psKn, 2100);
      expect(i.msXKnm, isNull, reason: 'no service moment was entered');
      expect(i.puKn, 6000, reason: 'the ultimate load is not converted');
      expect(_cap().withProjectFields(null).psKn, isNull);
    });
  });

  group('the beam', () {
    test('names the field when the bearing width is not entered', () {
      final BeamResult result = _beam();
      expect(result.bearing, isNull);
      expect(result.bearingLine, contains(kBeamSupportWidthMm.labelEn));
      expect(result.bearingLine, contains('4-2-4-1'));
      expect(result.bearingOk, isFalse);
    });

    test('the field reaches the beam design through the model the screens '
        'build, and the column only ever stands in as a stated assumption', () {
      BeamLineDesign design({Project? project, double columnWidthM = 0.5}) {
        final BuildingModel model = BuildingModel.forTests(
          inputs: project == null
              ? const ProjectInputs.empty()
              : ProjectInputs(project: project),
        );
        return designBeamLineWithLoads(
          model,
          model.beamLines.first,
          fcu: 30,
          fy: 420,
          columnWidthM: columnWidthM,
        )!;
      }

      // Entered: the typed width, and nothing assumed.
      final Project held = _project();
      kBeamSupportWidthMm.store(held, 300);
      final BeamLineDesign entered = design(project: held);
      expect(entered.inputs.supportWidthMm, 300);
      expect(entered.inputs.supportWidthAssumed, isFalse);

      // Missing, with a column: the column stands in, and the row says so.
      final BeamLineDesign assumed = design(project: _project());
      expect(assumed.inputs.supportWidthMm, 500);
      expect(assumed.inputs.supportWidthAssumed, isTrue);

      // Missing, with no column: nothing stands in.
      final BeamLineDesign none = design(project: _project(), columnWidthM: 0);
      expect(none.inputs.supportWidthMm, 0);
      expect(none.inputs.supportWidthAssumed, isFalse);
    });

    test('computes the bearing check when the width is entered, and passes it '
        'as a reading', () {
      final BeamResult result = _beam(supportWidthMm: 300);
      expect(result.bearing, isNotNull);
      expect(result.bearingLine, contains('4-2-4-1'));
      expect(result.bearingLine, isNot(contains('not entered')));
      expect(result.bearingLine, startsWith('PASS |'));
      expect(result.bearingOk, isTrue);
    });

    test('a width assumed from the column is a REVIEW that says so, never a '
        'PASS', () {
      final BeamResult result = _beam(supportWidthMm: 500, assumed: true);
      expect(result.bearing, isNotNull, reason: 'the check still runs');
      expect(result.bearingLine, startsWith('REVIEW |'));
      expect(result.bearingLine, contains('assumed from the column'));
      expect(result.bearingLine, contains(kBeamSupportWidthMm.labelEn));
      expect(result.bearingLine, contains(kBeamSupportWidthMm.unit));
      expect(result.bearingOk, isFalse, reason: 'an assumption is not a reading');
    });

    test('an assumed width that comes out over the limit is a FAIL, not a '
        'review', () {
      final BeamResult result = _beam(supportWidthMm: 10, assumed: true);
      expect(result.bearing!.ok, isFalse);
      expect(result.bearingLine, startsWith('FAIL |'));
      expect(result.bearingLine, contains('assumed from the column'));
    });
  });
}
