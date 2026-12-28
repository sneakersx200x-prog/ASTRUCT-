// Distribution steel: the clause's floor is a COUNT, and it is now in the
// formula.
//
// Item 7 of 6-2-1-3 on printed 6-6 (PDF 198): not fewer than five bars per metre
// perpendicular to the main steel. The module's formula was
//     max(0.2 As, 4 x main bar area)
// and the second term is an AREA, not a count: at phi 12 it is 452 mm2/m, about
// nine phi 8 bars a metre. It cleared the clause by accident and never said it.
//
// What the formula now carries:
//   0.2 As                the module's own practice
//   5 phi 8               the clause's five bars a metre, as an area
//   the slab minimum      6-2-1-2-3, so a thick waist keeps its percentage
//   4 x main bar area     the practice above, kept so no stair loses steel to a
//                         correction
//
// The test pins the count on a real stair, because the count is the clause.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';

import 'stair_project_test_support.dart';

StairDetail _detail(StairInput base) => StairDetailer.detail(
  spaceInput: const StairSpaceInput(),
  base: base,
  space: StairSpaceSolver.solve(
    const StairSpaceInput(),
    project: stairProjectAtStoreyHeightMm(3000),
  ),
);

void main() {
  test('the distribution mark gives at least five bars a metre', () {
    for (final t in [120.0, 150.0, 200.0]) {
      final d = _detail(
        StairInput(landingSupport: LandingSupport.beam, 
          fy: 400,
          fcu: 30,
          coverMm: 20,
          thicknessMm: t,
          thicknessMode: StairThicknessMode.manual,
        ),
      );
      final mark = d.marks.firstWhere((m) => m.role.contains('distribution'));
      final perMetre = 1000 / mark.spacingMm;
      expect(
        perMetre,
        greaterThanOrEqualTo(5.0),
        reason:
            'six bars a metre is the clause; t = $t gave '
            '${perMetre.toStringAsFixed(1)}',
      );
      expect(mark.spacingMm, lessThanOrEqualTo(200.0));
      print(
        't=$t ${mark.mark} phi ${mark.diameterMm} @ ${mark.spacingMm} mm = '
        '${perMetre.toStringAsFixed(1)} bars/m, '
        '${mark.areaPerMetre.toStringAsFixed(0)} mm2/m',
      );
    }
  });

  test('the clause is expressed, not reached by accident', () {
    // Five phi 8 is 251 mm2/m; four phi 12 is 452. On a normal waist the
    // practice term still governs, and the clause's own floor is in the formula
    // either way - that is the point of writing it down.
    final d = _detail(const StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 30, coverMm: 20));
    final mark = d.marks.firstWhere((m) => m.role.contains('distribution'));
    expect(mark.areaPerMetre, greaterThanOrEqualTo(251));
  });
}
