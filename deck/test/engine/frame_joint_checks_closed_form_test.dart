// The four rows of 6-8-2-3-2 (printed p.6-87), against arithmetic done by hand.
//
// frame_joint_checks (634 lines) had no numeric test. It is not a solver: it is
// the clause written as four comparisons, and what has to be right is which
// number goes against which limit and what a missing input does. So this file
// checks three things - the arithmetic of each limit, the boundary at exactly
// the limit, and the state machine that decides whether a row is asked at all.
//
// The clause's numbers, as this file reads them:
//   (أ) least side >= 300 mm; the ratio least/largest preferably >= 0.40
//   (ب) column depth along the beam >= 20 x the largest bar through the joint
//   (ج) ΣM_c >= 1.2 ΣM_g, but only where the axial compression N/(A_g f_cu)
//       exceeds 0.04 - and where it does not, the row is not asked, which is
//       not a pass
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/frame_joint_checks.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';

/// 300 x 800 column: least 300, largest 800, A_g = 240,000 mm2, f_cu = 30, so
/// A_g f_cu = 7,200,000 N.
List<FrameJointCheck> _run({
  DuctilityLevel? grade = DuctilityLevel.adequate,
  double least = 300,
  double largest = 800,
  double depth = 500,
  double? bar = 20,
  List<double>? beams = const [180, 180],
  double? below = 260,
  double? above = 260,
  double? axial = 500,
  double? grossArea = 240000,
  double? fcu = 30,
}) => frameJointChecks(
  grade: grade,
  columnLeastMm: least,
  columnLargestMm: largest,
  columnDepthAlongBeamMm: depth,
  largestBeamBarThroughJointMm: bar,
  beamCapacitiesKNm: beams,
  columnCapacityBelowKNm: below,
  columnCapacityAboveKNm: above,
  axialKN: axial,
  grossAreaMm2: grossArea,
  fcu: fcu,
);

FrameJointCheck _row(List<FrameJointCheck> checks, String key) =>
    checks.firstWhere((c) => c.key == key);

void main() {
  group('a 300 x 800 column, 500 mm deep along the beam, 20 mm bars', () {
    final checks = _run();

    test('the clause asks all four rows of an adequate frame', () {
      expect(checks.map((c) => c.key).toList(), ['a1', 'a2', 'b', 'c']);
      expect(checks.map((c) => c.item).toList(), ['أ', 'أ', 'ب', 'ج']);
    });

    test('(أ) least side 300 against 300 passes on the boundary', () {
      final a1 = _row(checks, 'a1');
      expect(a1.value, 300);
      expect(a1.limit, 300);
      expect(a1.state, FrameJointCheckState.passed);
      // 300 mm is not under 300: the clause says «لا يقل عن», so equal passes.
      expect(a1.pass, isTrue);
    });

    test('(أ) the ratio 300/800 = 0.375 is advisory, not a failure', () {
      final a2 = _row(checks, 'a2');
      expect(a2.value, closeTo(0.375, 1e-12));
      expect(a2.limit, 0.40);
      expect(a2.state, FrameJointCheckState.advisory);
      // The clause prefers it (يفضل): the number is printed and the design is
      // not failed for it.
      expect(a2.pass, isFalse);
      expect(frameJointFailures(checks), isEmpty);
    });

    test('(ب) 500 mm against 20 x 20 = 400 mm passes', () {
      final b = _row(checks, 'b');
      expect(b.value, 500);
      expect(b.limit, closeTo(400, 1e-12));
      expect(b.state, FrameJointCheckState.passed);
    });

    test('(ج) N/(A_g f_cu) = 500000/7200000 = 0.069444, so the row is asked',
        () {
      final c = _row(checks, 'c');
      expect(c.value, closeTo(520, 1e-12));
      // ΣM_c = 260 + 260 = 520 against 1.2 x (180 + 180) = 432
      expect(c.limit, closeTo(432, 1e-12));
      expect(c.state, FrameJointCheckState.passed);
      expect(c.note, contains('0.069'));
    });

    test('the row prints its two numbers with the clause relation', () {
      expect(_row(checks, 'a1').valueLine, '300 mm ≥ 300 mm');
      expect(_row(checks, 'b').valueLine, '500 mm ≥ 400 mm');
      expect(_row(checks, 'c').valueLine, '520.0 kN.m ≥ 432.0 kN.m');
      // 300/800 to two decimals is 0.38, and the advisory row still prints it.
      expect(_row(checks, 'a2').valueLine, '0.38 < 0.40');
    });
  });

  group('the compression that decides whether (ج) is asked', () {
    test('exactly 0.04 A_g f_cu is not over 0.04, so the row is not asked',
        () {
      // 0.04 * 7,200,000 = 288,000 N = 288 kN
      final c = _row(_run(axial: 288), 'c');
      expect(c.state, FrameJointCheckState.notAsked);
      // Not asked is not a pass, and a row nobody compared prints no relation
      // even though both numbers are there.
      expect(c.pass, isFalse);
      expect(c.hasBothNumbers, isTrue);
      expect(c.valueLine, '');
    });

    test('one newton over the line asks it', () {
      final c = _row(_run(axial: 288.001), 'c');
      expect(c.state, FrameJointCheckState.passed);
      expect(c.valueLine, isNotEmpty);
    });

    test('a column that cannot carry the beams fails (ج): 400 < 432', () {
      final checks = _run(below: 200, above: 200);
      final c = _row(checks, 'c');
      expect(c.value, closeTo(400, 1e-12));
      expect(c.state, FrameJointCheckState.failed);
      expect(c.valueLine, '400.0 kN.m < 432.0 kN.m');
      expect(frameJointFailures(checks).map((f) => f.key).toList(), ['c']);
    });
  });

  group('a missing input is not a zero and not a pass', () {
    test('no bar diameter: (ب) is not computed and its limit is null', () {
      final b = _row(_run(bar: null), 'b');
      expect(b.state, FrameJointCheckState.notComputed);
      expect(b.value, 500);
      expect(b.limit, isNull);
      expect(b.hasBothNumbers, isFalse);
      expect(b.valueLine, '');
      expect(b.note, contains('قطر أكبر سيخ'));
    });

    test('no column above the joint: one number is not a sum', () {
      final c = _row(_run(above: null), 'c');
      expect(c.state, FrameJointCheckState.notComputed);
      expect(c.limit, isNull);
      expect(c.note, contains('رقم واحد مش مجموع'));
      expect(c.noteEn, contains('one number is not a sum'));
    });

    test('no beam capacities: (ج) has no required column moment', () {
      final c = _row(_run(beams: const []), 'c');
      expect(c.state, FrameJointCheckState.notComputed);
      // The sum of the columns is still known; the limit is not.
      expect(c.value, closeTo(520, 1e-12));
      expect(c.limit, isNull);
    });

    test('a 250 mm column fails (أ) on the section, not on the steel', () {
      final checks = _run(least: 250);
      final a1 = _row(checks, 'a1');
      expect(a1.state, FrameJointCheckState.failed);
      expect(a1.valueLine, '250 mm < 300 mm');
      expect(frameJointFailures(checks).map((f) => f.key).toList(), ['a1']);
      // And the ratio 250/800 = 0.3125 is still only advisory.
      expect(_row(checks, 'a2').state, FrameJointCheckState.advisory);
    });
  });

  group('the clause is not asked of a frame that did not declare the grade',
      () {
    test('a limited frame gets four rows, no numbers, and a reason', () {
      final checks = _run(grade: DuctilityLevel.limited);
      expect(checks.length, 4);
      for (final c in checks) {
        expect(c.state, FrameJointCheckState.notAsked);
        expect(c.hasBothNumbers, isFalse);
        expect(c.valueLine, '');
        expect(c.note, contains('٦-٨-٢-٢-٣'));
      }
      expect(frameJointFailures(checks), isEmpty);
    });

    test('an undeclared grade is not a limited one, and says so', () {
      final checks = _run(grade: null);
      expect(checks.every((c) => c.state == FrameJointCheckState.notAsked),
          isTrue);
      expect(checks.first.note, contains('مستوى المطاولة مش معلن'));
      expect(checks.first.noteEn, contains('not declared'));
    });

    test('below the limited grade the same four rows are still not asked', () {
      final checks = _run(grade: DuctilityLevel.belowLimited);
      expect(checks.every((c) => c.state == FrameJointCheckState.notAsked),
          isTrue);
    });
  });
}
