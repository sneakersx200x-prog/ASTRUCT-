// The two inputs an element adds for a check that cannot run without them, and
// the three rows they unblock.
//
// The rule the tests hold: a row that waits on a field says which field, in the
// page's language, and computes the moment the field holds a number. A field
// that reaches the screen and not the engine is a field that changes nothing.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_engine.dart';
import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/input/project/element_fields.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';

Project _project() => Project(name: 'a building');

PileCapInput _cap() => const PileCapInput(fcu: 30, fy: 420, maxAggregateMm: 20);

CapCheck _row(PileCapResult result, String name) =>
    result.checks.firstWhere((CapCheck c) => c.name == name);

BeamResult _beam({double supportWidthMm = 0}) => designBeam(
  width: 250,
  depth: 600,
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
);

void main() {
  tearDown(clearLanguageOverride);

  group('the field itself', () {
    test('carries a module, a key, a unit and a range, and a name in both '
        'languages', () {
      expect(kCapServiceLoadKN.module, 'pileCap');
      expect(kCapServiceLoadKN.key, 'serviceLoadKN');
      expect(kCapServiceLoadKN.unit, 'kN');
      expect(kCapServiceLoadKN.min, lessThan(kCapServiceLoadKN.max));
      expect(kCapServiceLoadKN.label, 'Service axial load on the cap');
      useLanguageForSession('ar');
      expect(kCapServiceLoadKN.label, 'حمل الخدمة الرأسي على الكاب');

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
        contains('حمل الخدمة الرأسي على الكاب'),
      );
    });

    test('stores into the project and reads back', () {
      final Project p = _project();
      kCapServiceLoadKN.store(p, 2100);
      expect(kCapServiceLoadKN.read(p), 2100);
      expect(kBeamSupportWidthMm.read(p), isNull);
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
        'build, and the column in the model does not stand in for it', () {
      // The design input is what carries the number into the engine; the
      // bearing check itself is the two tests around this one.
      // No field: the line carries no bearing length, even with a column.
      final BeamLineDesign bare = designBeamLineWithLoads(
        BuildingModel(),
        BuildingModel().beamLines.first,
        fcu: 30,
        fy: 420,
        columnWidthM: 0.5,
      )!;
      expect(bare.inputs.supportWidthMm, 0);

      // Entered: the same line carries the typed width, not the column's.
      final Project p = _project();
      kBeamSupportWidthMm.store(p, 300);
      final BuildingModel model = BuildingModel(
        inputs: ProjectInputs(project: p),
      );
      final BeamLineDesign held = designBeamLineWithLoads(
        model,
        model.beamLines.first,
        fcu: 30,
        fy: 420,
        columnWidthM: 0.5,
      )!;
      expect(held.inputs.supportWidthMm, 300);
    });

    test('computes the bearing check when the width is entered', () {
      final BeamResult result = _beam(supportWidthMm: 300);
      expect(result.bearing, isNotNull);
      expect(result.bearingLine, contains('4-2-4-1'));
      expect(result.bearingLine, isNot(contains('not entered')));
    });
  });
}
