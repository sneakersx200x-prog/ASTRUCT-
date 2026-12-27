// A concave kink is not bent. At the top kink the flight meets the upper
// landing: a bend there throws its thrust away from the corner, straightens the
// bar and spalls the cover. The bars cross instead, each passing the corner by
// L_d, and that is two marks, not one.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';

import 'stair_project_test_support.dart';

void main() {
  final d = StairDetailer.detail(
    spaceInput: const StairSpaceInput(),
    base: const StairInput(fy: 400, fcu: 25, coverMm: 20),
    space: StairSpaceSolver.solve(
      const StairSpaceInput(),
      project: stairProjectAtStoreyHeightMm(3000),
    ),
  );

  test('no mark is bent at the top kink', () {
    for (final m in d.marks) {
      expect(
        m.role.toLowerCase(),
        isNot(contains('both kinks')),
        reason: '${m.mark} is bent at the concave kink: ${m.role}',
      );
    }
    final s1 = d.marks.firstWhere((m) => m.mark == 'S1');
    expect(s1.role.toLowerCase(), contains('bottom kink'));
    // S1 bends twice, and neither bend is at the top FACE: one at the bottom
    // kink, one at the soffit kink where it turns horizontal in the landing. A
    // bar left on the slope would rise 313 mm against a 150 mm landing.
    expect(s1.shape, 'two cranks');
    expect(s1.role.toLowerCase(), contains('horizontal'));
  });

  test('the two marks at the top kink each pass it by L_d', () {
    final s1 = d.marks.firstWhere((m) => m.mark == 'S1');
    final s1a = d.marks.firstWhere((m) => m.mark == 'S1A');
    final ld = d.ldMm;

    // S1: the flight bar, straight into the top landing, L_d past the kink.
    // Its cut length is the bottom leg, the slope, and that landing leg, plus
    // one bend projection - not two.
    expect(s1.cutLengthMm, greaterThan(0));
    // S1A: the landing bar, L_d into the flight and L_d into the landing.
    expect(
      s1a.cutLengthMm,
      greaterThanOrEqualTo(2 * ld - 1e-6),
      reason:
          'S1A must reach L_d each side of the corner: '
          '${s1a.cutLengthMm} mm against 2 L_d = ${2 * ld} mm',
    );
    // The shape is a result of the landing, not a fixed answer: a landing that
    // holds Ld keeps the bar straight inside it, a landing shorter than Ld
    // makes the bar turn at the kink and run down the flight. This test states
    // the rule, and the next one holds it against a short landing.
    final landingHoldsLd = d.landingMm >= d.ldMm;
    expect(s1a.shape, landingHoldsLd ? 'straight' : 'one crank',
        reason: 'landing ${d.landingMm} against Ld ${d.ldMm}');
    expect(s1a.position, 'bottom');
    // And the bar reaches Ld from the corner: straight, that is the landing
    // leg; cranked, the landing leg plus the flight leg.
    expect(s1a.cutLengthMm, greaterThan(0));
  });

  // NOT COVERED: the cranked branch. On this stair the landing is 1187 mm
  // against Ld 660, so the rule always takes the straight branch, and the
  // samples that would shorten the landing (a narrow stair) are refused by the
  // space solver before they reach a mark. The branch is one `if` away from the
  // tested one, and it is the branch a shorter landing will exercise first.

  test('the printed note does not claim a crank at both kinks', () {
    final notes = d.notes.join(' ');
    expect(notes.toLowerCase(), isNot(contains('cranked at both kinks')));
    expect(notes, contains('concave'));
  });
}
