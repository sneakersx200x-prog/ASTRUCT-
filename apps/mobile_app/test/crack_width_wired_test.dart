// Ec is the code's number, and the crack check runs on it.
//
// Read at printed 2-23 (PDF 51), cl. 2-3-3-1 «معايير المرونة», Eq [2-1]: E_c = 4400 sqrt(f_cu).
// The app had no source for Ec at all - BeamDesignInputs.concreteModulusMpa was
// declared and never assigned by any screen - so no member's crack width had
// ever been computed and every crack row said so. That is a wiring defect, not a
// missing input: a user told to enter Ec would be doing arithmetic the code
// already gives.
//
// These are the first crack-width numbers the app prints. One of them fails,
// because a check that cannot fail is not a check.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/concrete_modulus.dart';
import 'package:astruct/crack_width.dart';
import 'package:astruct/stair_detailing.dart';
import 'package:astruct/stair_engine.dart';
import 'package:astruct/stair_space.dart';

StairDetail _detail(StairInput base) => StairDetailer.detail(
  spaceInput: const StairSpaceInput(),
  base: base,
  space: StairSpaceSolver.solve(const StairSpaceInput()),
);

void main() {
  test('Ec is 4400 sqrt(f_cu), Eq [2-1] on p.2-23', () {
    expect(ecMpaFromCode(fcu: 30), closeTo(24099.8, 0.5));
    expect(ecMpaFromCode(fcu: 25), closeTo(22000, 0.5));
    // The override is used only when it is given, and the basis says which.
    final code = ecFor(fcu: 30);
    expect(code.mpa, closeTo(24099.8, 0.5));
    expect(code.basis, contains('Eq [2-1]'));
    expect(code.basis, contains('p.2-23'));
    final measured = ecFor(fcu: 30, measuredMpa: 30000);
    expect(measured.mpa, 30000);
    expect(measured.basis, contains('measured'));
  });

  test('no section: the row names the section, and prints no width', () {
    final d = _detail(const StairInput(fy: 400, fcu: 30, coverMm: 20));
    final row = d.checks.firstWhere((c) => c.name == 'Crack width');
    expect(row.detail, contains('NOT CALCULATED'));
    expect(row.detail, contains('table 4-11'));
    expect(row.detail, isNot(contains('w_k =')));
  });

  test('a section and a grade: the width is computed, with Ec named', () {
    final d = _detail(
      const StairInput(
        fy: 400,
        fcu: 30,
        coverMm: 20,
        exposureSection: ExposureSection.first,
      ),
    );
    final row = d.checks.firstWhere((c) => c.name == 'Crack width');
    expect(row.passes, isTrue);
    expect(row.detail, contains('w_max = 0.30 mm'));
    expect(row.detail, contains('section 1 of table 4-11'));
    expect(row.detail, contains('Ec = 24100 N/mm2'));
    expect(row.detail, contains('Eq [2-1]'));
    // A zero width is said in words, not printed as 0.000 mm.
    expect(row.detail, contains('no crack'));
    print(row.detail);
  });

  test('the crack check fails when the limit is tight and the waist thin', () {
    // Section 4 allows 0.10 mm; a 90 mm waist on the same flight opens 0.168.
    final d = _detail(
      const StairInput(
        fy: 400,
        fcu: 30,
        coverMm: 20,
        thicknessMm: 90,
        thicknessMode: StairThicknessMode.manual,
        exposureSection: ExposureSection.fourth,
      ),
    );
    final row = d.checks.firstWhere((c) => c.name == 'Crack width');
    expect(row.passes, isFalse);
    expect(row.detail, contains('FAIL'));
    expect(row.detail, contains('w_k = 0.168 mm'));
    expect(row.detail, contains('w_max = 0.10 mm'));
    print(row.detail);
  });
}
