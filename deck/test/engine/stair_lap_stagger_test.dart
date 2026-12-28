// Item ب of 4-2-5-4-1 on printed 4-57 (PDF 137), with fig (4-28-c): tension
// laps are staggered, and the distance between lap centres is not less than 1.3
// times the lap length.
//
// It is not item ج on 4-58. ج sets the lap LENGTH (1.3 Ld under its two
// conditions); ب sets where the laps sit relative to one another. A stair can
// satisfy ج and fail ب, so the two are separate rows and the staggering row
// never says "covered by ج".
//
// The row has four states: PASS, FAIL with both numbers, NOT APPLICABLE when the
// model has no splices, and it says which one it is - it does not go quiet.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/development_length.dart';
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
  test('the rule: centres at least 1.3 laps apart', () {
    expect(lapStaggerOk(lapMm: 500, centresMm: 650), isTrue);
    expect(lapStaggerOk(lapMm: 500, centresMm: 650.0001), isTrue);
    expect(lapStaggerOk(lapMm: 500, centresMm: 649), isFalse);
    expect(lapStaggerOk(lapMm: 500, centresMm: 500), isFalse);
  });

  test('no splices: the row says NOT APPLICABLE, not PASS', () {
    final d = _detail(const StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 30, coverMm: 20));
    final row = d.checks.firstWhere((c) => c.name == 'Lap splices staggered');
    expect(row.passes, isFalse);
    expect(row.detail, contains('NOT APPLICABLE'));
    expect(row.detail, contains('no lap splices'));
    expect(row.detail, isNot(contains('PASS')));
    print(row.detail);
  });

  test('a lap that is staggered passes with both numbers', () {
    final d = _detail(
      const StairInput(landingSupport: LandingSupport.beam, 
        fy: 400,
        fcu: 30,
        coverMm: 20,
        lapLengthMm: 600,
        lapCentresMm: 800,
      ),
    );
    final row = d.checks.firstWhere((c) => c.name == 'Lap splices staggered');
    expect(row.passes, isTrue);
    expect(row.detail, contains('PASS'));
    expect(row.detail, contains('800 mm'));
    expect(row.detail, contains('780 mm floor'));
  });

  test('a lap too close fails, and says by how much', () {
    final d = _detail(
      const StairInput(landingSupport: LandingSupport.beam, 
        fy: 400,
        fcu: 30,
        coverMm: 20,
        lapLengthMm: 600,
        lapCentresMm: 700,
      ),
    );
    final row = d.checks.firstWhere((c) => c.name == 'Lap splices staggered');
    expect(row.passes, isFalse);
    expect(row.detail, contains('FAIL'));
    expect(row.detail, contains('short by 80 mm'));
    print(row.detail);
  });

  test('the lap inputs survive the project file', () {
    const input = StairInput(landingSupport: LandingSupport.beam, 
      fy: 400,
      fcu: 30,
      coverMm: 20,
      lapLengthMm: 600,
      lapCentresMm: 800,
    );
    final back = StairInput.fromJson(input.toJson());
    expect(back.lapLengthMm, 600);
    expect(back.lapCentresMm, 800);
    final none = StairInput.fromJson(
      const StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 30, coverMm: 20).toJson(),
    );
    expect(none.lapLengthMm, isNull);
  });
}
