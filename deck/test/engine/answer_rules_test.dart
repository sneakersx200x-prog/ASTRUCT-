// The three rules as tests, because each one was broken in the app before it
// was written here: a default span that entered a design, a row that read PASS
// on a check whose input was missing, and a number on a report with no clause
// under it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/analysis/answer.dart';

void main() {
  group('a number cannot exist without its clause and page', () {
    test('a computed answer carries both', () {
      final Answer a = Answer.of(45.0,
          unit: 'kN*m', clause: 'cl. 4-2-1', page: '4-12');
      expect(a.isComputed, isTrue);
      expect(a.value, 45.0);
      expect(a.clause, 'cl. 4-2-1');
      expect(a.page, '4-12');
    });

    test('a number with no clause is refused at construction', () {
      expect(
          () => Answer.of(45.0, unit: 'kN*m', clause: '  ', page: '4-12'),
          throwsA(isA<ArgumentError>()));
    });

    test('a number with no unit is refused at construction', () {
      expect(() => Answer.of(45.0, unit: '', clause: 'cl. 4-2-1', page: '4-12'),
          throwsA(isA<ArgumentError>()));
    });

    test('a NaN or an infinity is not a number the screen can print', () {
      expect(
          () => Answer.of(double.nan,
              unit: 'kN*m', clause: 'cl. 4-2-1', page: '4-12'),
          throwsA(isA<ArgumentError>()));
    });
  });

  group('an empty field is a question, not a default', () {
    test('needsInput names the field and carries no number', () {
      final Answer a = Answer.needsInput(
          field: 'span', why: 'the beam has no span typed on it');
      expect(a.isComputed, isFalse);
      expect(a.value, isNull);
      expect(a.field, 'span');
      expect(a.absence, contains('span'));
    });

    test('asking for the number throws instead of returning zero', () {
      final Answer a = Answer.needsInput(field: 'span', why: 'empty');
      expect(() => a.require, throwsA(isA<StateError>()));
    });
  });

  group('a row cannot pass on a check that was not computed', () {
    test('a check on a missing input is REVIEW, not PASS and not FAIL', () {
      final CheckRow row = CheckRow.of(
        Answer.needsInput(field: 'span', why: 'the span is empty'),
        label: 'span/depth',
        holds: (double v) => v <= 20,
      );
      expect(row.verdict, Verdict.review);
      expect(row.countsAsPass, isFalse);
      expect(row.note, contains('no computed number'));
    });

    test('a check on a computed number passes or fails on the number', () {
      final Answer a =
          Answer.of(18.0, unit: '-', clause: 'cl. 4-3-1', page: '4-65');
      expect(
          CheckRow.of(a, label: 'span/depth', holds: (double v) => v <= 20)
              .verdict,
          Verdict.pass);
      expect(
          CheckRow.of(a, label: 'span/depth', holds: (double v) => v <= 15)
              .verdict,
          Verdict.fail);
    });

    test('a quantity the engine does not compute is REVIEW and named', () {
      final CheckRow row = CheckRow.stated(
        Answer.notComputed(what: 'deflection of a cantilever under a point load'),
        label: 'deflection',
      );
      expect(row.verdict, Verdict.review);
      expect(row.note, contains('deflection of a cantilever'));
    });

    test('a judged row prints the clause and page it was judged on', () {
      final CheckRow row = CheckRow.of(
        Answer.of(0.24, unit: 'mm', clause: 'cl. 4-2-6', page: '4-31'),
        label: 'crack width',
        holds: (double v) => v <= 0.3,
      );
      expect(row.provenance, 'cl. 4-2-6, p.4-31');
    });

    test('a row with no provenance says so instead of leaving a blank', () {
      final CheckRow row = CheckRow.of(
        Answer.needsInput(field: 'fcu', why: 'no concrete grade'),
        label: 'shear',
        holds: (double v) => true,
      );
      expect(row.provenance, '—');
    });
  });
}
