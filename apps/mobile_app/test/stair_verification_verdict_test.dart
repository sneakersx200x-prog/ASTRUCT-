// The badge is the verdict, not a boolean.
//
// A row that was never computed used to wear a red FAIL, which reads to an
// engineer as "your design failed" when the truth is "nothing was compared".
// These cases hold the difference: a missing exposure section and a stair with
// no lap splices are not failures, and a row that really is over its limit
// still is.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/stair_detailing.dart';
import 'package:astruct/stair_engine.dart';
import 'package:astruct/stair_space.dart';
import 'package:astruct/verification/element_checks.dart';
import 'package:astruct/verification/verification_check.dart';

void main() {
  StairDetail detail({double? share}) => StairDetailer.detail(
    spaceInput: const StairSpaceInput(),
    base: StairInput(
      fcu: 25,
      fy: 400,
      coverMm: 20,
      thicknessMm: 90,
      thicknessMode: StairThicknessMode.manual,
      liveSustainedShare: share,
    ),
    space: StairSpaceSolver.solve(const StairSpaceInput()),
  );

  test('a row that was not computed is never a fail', () {
    final sheet = stairVerification(
      StairEngine.run(
        const StairInput(fcu: 25, fy: 400, coverMm: 20),
      ),
      detail(),
    );
    final byName = {
      for (final c in sheet.checks) c.nameEn: c.verdict,
    };
    expect(byName['Crack width'], CheckVerdict.notComputed);
    expect(byName['Lap splices staggered'], CheckVerdict.notApplicable);
    // And the failure count the tab shows counts only real failures.
    final fails = sheet.checks.where((c) => c.verdict == CheckVerdict.fail);
    expect(fails.map((c) => c.nameEn), isNot(contains('Crack width')));
    expect(
      fails.map((c) => c.nameEn),
      isNot(contains('Lap splices staggered')),
    );
  });

  test('a row that is over its limit is still a fail', () {
    final sheet = stairVerification(
      StairEngine.run(
        const StairInput(fcu: 25, fy: 400, coverMm: 20),
      ),
      detail(share: 0.3),
    );
    final deflection = sheet.checks.firstWhere(
      (c) => c.nameEn == 'Deflection',
    );
    expect(deflection.verdict, CheckVerdict.fail);
  });

  test('the sentence is what decides, in every state the stair uses', () {
    StairCheck row(String detail, {bool passes = false, bool unverified = false}) =>
        StairCheck(
          name: 'x',
          passes: passes,
          detail: detail,
          source: 's',
          unverified: unverified,
        );
    expect(stairVerdict(row('PASS  a')), CheckVerdict.pass);
    expect(stairVerdict(row('FAIL  a')), CheckVerdict.fail);
    expect(stairVerdict(row('NOT CALCULATED  a')), CheckVerdict.notComputed);
    expect(stairVerdict(row('NOT APPLICABLE  a')), CheckVerdict.notApplicable);
    expect(stairVerdict(row('EXEMPT BY TABLE 4-10  a')), CheckVerdict.pass);
    expect(stairVerdict(row('REVIEW  a')), CheckVerdict.review);
    // A pass flag on a sentence that says nothing was computed is not a pass.
    expect(
      stairVerdict(row('NOT CALCULATED  a', passes: true)),
      CheckVerdict.notComputed,
    );
    // A row that prints its two numbers without a state word is judged by the
    // comparison it made, which is what its flag holds.
    expect(stairVerdict(row('167 mm not more than 170 mm', passes: true)),
        CheckVerdict.pass);
    expect(stairVerdict(row('180 mm more than 170 mm', passes: false)),
        CheckVerdict.fail);
  });
}
