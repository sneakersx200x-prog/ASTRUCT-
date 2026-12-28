// The marks check: the drawing and the schedule must name the same bars, and
// the check says which side is missing one.
//
// Acceptance test 2 of the user's list - "Bar Marks match between the drawing
// and the BBS". The two directions are two faults and are reported apart: a
// mark on the drawing with no row is a bar a man cannot cut, and a row with no
// mark on the drawing is steel nobody can find to fix.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/plate_kernel/plate_kernel.dart';

void main() {
  const SelfCheck check = SelfCheck();

  test('a mark on the drawing with no row is named, and the other side passes',
      () {
    final List<Finding> f = check.marksAgree(
      onViews: <String>['S1-B1', 'S1-T'],
      inSchedule: <String>['S1-B1'],
    );
    expect(f.length, 2);
    expect(f.first.pass, isFalse, reason: f.first.detail);
    expect(f.first.detail, contains('S1-T'),
        reason: 'the finding names the mark with no row');
    expect(f.last.pass, isTrue, reason: f.last.detail);
  });

  test('a row with no mark on the drawing is named', () {
    final List<Finding> f = check.marksAgree(
      onViews: <String>['S1-B1'],
      inSchedule: <String>['S1-B1', 'S1-B2'],
    );
    expect(f.first.pass, isTrue, reason: f.first.detail);
    expect(f.last.pass, isFalse, reason: f.last.detail);
    expect(f.last.detail, contains('S1-B2'),
        reason: 'the finding names the row nobody drew');
  });

  test('the same marks on both sides pass, whatever the order', () {
    final List<Finding> f = check.marksAgree(
      onViews: <String>['B', 'A', 'B'],
      inSchedule: <String>['A', 'B'],
    );
    for (final Finding x in f) {
      expect(x.pass, isTrue, reason: x.detail);
    }
  });

  test('a schedule with no rows at all fails the drawing side', () {
    final List<Finding> f = check.marksAgree(
      onViews: <String>['S1-B1'],
      inSchedule: const <String>[],
    );
    expect(f.first.pass, isFalse);
    expect(f.first.detail, contains('S1-B1'));
  });

  test('blank tags are not marks', () {
    final List<Finding> f = check.marksAgree(
      onViews: <String>['S1-B1', '  '],
      inSchedule: <String>['S1-B1', ''],
    );
    for (final Finding x in f) {
      expect(x.pass, isTrue, reason: x.detail);
    }
  });
}
